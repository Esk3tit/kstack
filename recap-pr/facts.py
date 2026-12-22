#!/usr/bin/env python3
"""Write a PR's facts block from its sources, between <!-- pr-facts:start --> and <!-- pr-facts:end -->.

    facts.py <pr> [--dry-run | --record-only]
    facts.py <pr> --checks <head sha>
    facts.py <pr> --evidence <head sha> [<sibling PR's head sha>]

Run it in the PR's checkout. The block holds the head's check runs, workflow runs and commit statuses
with their results, the PRs a base merge brought in since the branch point, each section the repo declares in
docs/agents/pr-loop.md, and, between <!-- pr-facts:record:start/end -->, the review passes recorded
on the head (log.sh --check) and the time it was written. Sections are read from the declaration on the
default branch GitHub names, fetched fresh, never the PR's, because their commands run on this machine with
its credentials. When that declaration has facts lines, a full run or --dry-run from a checkout away from
the PR head stops with an error, printing and writing nothing:

    - facts: <title> = run: <command and arguments>   (run without a shell and within FACTS_COMMAND_SECONDS,
      default 600, its stdout as Markdown; {pr}, {head}, {base} filled in; it still runs the checkout's
      code, as the PR's tests do)
    - facts: <title> = file: <path from the repo root>   (refused if it resolves outside the checkout)

A comment marker in any outside text (check names, PR titles, command output) is escaped, so it cannot end
or hide part of the block.

It reads the live body, replaces only its own block (inserting it before the bots' summaries the first
time), writes, and reads the body back; a bot that rewrites the body from an older copy is outrun by
fetching and writing again, up to three times. It reads the body again just before each write and
stops if the description's own text changed meanwhile, rather than write an older copy back; GitHub has
no conditional write, so an edit landing in the moment between that read and the write can still be lost,
without a warning. --dry-run prints the block and writes nothing.
--record-only rewrites only the review record, keeping every fact as it stands, so a pass that read
the facts stays clean; a full write ends with one, so its record describes the description it left.

--checks reads the check runs (the newest attempt per check suite and name), workflow runs and commit
statuses on <head>, which must be the PR's live head as a full 40-character SHA, and prints one
`<kind>\t<name>\t<result>` line each, then a last `verdict: green|red|pending`. It exits 0 for green
(every result success, neutral or skipped; a commit status only success), 3 for red (any other finished
result, including cancelled), 4 for pending (nothing red, something unfinished or waiting for approval),
and 1 for an error, including any failed read. It fetches, runs and writes nothing else.

--evidence reads the /no-mistakes verdict blocks (markers starting `no-mistakes`) in the live description
of the PR whose head is <head>, prints one `<marker>\t<verdict>\t<commits>\t<intent>` line each, then a last
`verdict:` line. It exits 3 when any block reads FAIL, whatever commit it tested; else 0 when the wide-merge
evidence holds, else 5 with what is missing. The evidence is the full-stack block when there is one,
otherwise the `no-mistakes-frontend` block: it reads PASS, its intent is exactly `wide merge`, one side's
commit is a bare SHA that <head> starts with, and, given a sibling head (a cross-repo set), the other side's
is too. A block it cannot read, or a head that is not the live head, exits 1. It writes nothing.
"""

import datetime
import json
import os
import re
import shlex
import signal
import stat
import subprocess
import sys
import tempfile
import time
from pathlib import Path

START, END = "<!-- pr-facts:start -->", "<!-- pr-facts:end -->"
RECORD_START, RECORD_END = "<!-- pr-facts:record:start -->", "<!-- pr-facts:record:end -->"
BOT_STARTS = (
    "<!-- Macroscope's pull request summary starts here -->",
    "<!-- This is an auto-generated comment: release notes by coderabbit.ai -->",
    "<!-- CURSOR_SUMMARY -->",
)
DECLARATION = "docs/agents/pr-loop.md"
FACT_LINE = re.compile(r"^- facts: (?P<title>.+?) = (?P<kind>run|file): (?P<source>.+?)\s*$")
SQUASHED = re.compile(r"^(?P<title>.*?)\s*\(#(?P<pr>\d+)\)\s*$")
MERGED = re.compile(r"^Merge pull request #(?P<pr>\d+)\b")
WRITE_ATTEMPTS = 3


def fail(message):
    print(f"facts.py: {message}", file=sys.stderr)
    sys.exit(1)


def run(args, check=True, **kw):
    result = subprocess.run(args, capture_output=True, text=True, **kw)
    if check and result.returncode != 0:
        fail(f"{' '.join(args[:4])} failed: {result.stderr.strip() or result.stdout.strip()}")
    return result


def git(*args, check=True):
    return run(["git", *args], check=check).stdout.strip()


def gh_json(*args):
    return json.loads(run(["gh", *args]).stdout)


def pr_view(pr, fields):
    return gh_json("pr", "view", str(pr), "--json", fields)


def inert(lines):
    """Outside text with any comment opener escaped, so a check name or output can't end or hide part of the block."""
    return [line.replace("<!--", "&lt;!--") for line in lines]


def cell(text):
    return str(text).replace("|", "\\|").replace("\n", " ")


def api_items(endpoint, key):
    """Every item under `key` across all pages of a paginated read; a failed or malformed read fails."""
    out, decoder, items, i = run(["gh", "api", endpoint, "--paginate"]).stdout, json.JSONDecoder(), [], 0
    pages = 0
    while True:
        while i < len(out) and out[i].isspace():
            i += 1
        if i >= len(out):
            break
        try:
            page, i = decoder.raw_decode(out, i)
        except ValueError as problem:
            fail(f"gh api {endpoint} returned unreadable JSON: {problem}")
        if not isinstance(page, dict) or not isinstance(page.get(key), list):
            fail(f"gh api {endpoint} returned a page without a `{key}` list")
        items += page[key]
        pages += 1
    if not pages:
        fail(f"gh api {endpoint} returned nothing")
    return items


def finished_or_state(item):
    return (item["conclusion"] or "completed") if item["status"] == "completed" else item["status"]


def read_checks(slug, head):
    """Every CI result on the head as (kind, name, result), sorted by name: a conclusion once finished, else its state."""
    rows = []
    newest = {}
    # filter=all, then the newest attempt per suite and name: the default filter can drop a same-named run.
    for item in api_items(f"repos/{slug}/commits/{head}/check-runs?filter=all&per_page=100", "check_runs"):
        key = ((item.get("check_suite") or {}).get("id"), item["name"])
        if key not in newest or item["id"] > newest[key]["id"]:
            newest[key] = item
    for item in newest.values():
        rows.append(("check", item["name"], finished_or_state(item)))
    for item in api_items(f"repos/{slug}/actions/runs?head_sha={head}&per_page=100", "workflow_runs"):
        rows.append(("workflow", item.get("name") or item.get("path") or "unnamed workflow", finished_or_state(item)))
    for item in api_items(f"repos/{slug}/commits/{head}/status?per_page=100", "statuses"):
        rows.append(("status", item["context"], item["state"]))
    return sorted(rows, key=lambda row: (row[1], row[0], row[2]))


IN_FLIGHT = {"queued", "in_progress", "waiting", "requested", "pending", "action_required"}
PASSING = {"success", "neutral", "skipped"}


def verdict(rows):
    """green, pending or red; a status passes only with success, and any result not named here is red."""
    red = pending = False
    for kind, _, result in rows:
        waiting, passing = ({"pending"}, {"success"}) if kind == "status" else (IN_FLIGHT, PASSING)
        if result in waiting:
            pending = True
        elif result not in passing:
            red = True
    return "red" if red else "pending" if pending else "green"


def checks_section(slug, head):
    rows = read_checks(slug, head)
    if not rows:
        return ["**Checks:** none reported on this head."]
    tally = {}
    for _, _, result in rows:
        tally[result] = tally.get(result, 0) + 1
    counts = ", ".join(f"{n} {result}" for result, n in sorted(tally.items(), key=lambda kv: (-kv[1], kv[0])))
    lines = [f"**Checks:** {len(rows)} on this head: {counts}.", "", "| Check | Kind | Result |", "| --- | --- | --- |"]
    lines += [f"| {cell(name)} | {kind} | {cell(result)} |" for kind, name, result in rows]
    return lines


def passes_section(pr, head, body=None):
    """log.sh --check on the head, against the live PR body or, when given, the body facts.py wrote."""
    log_sh = Path(__file__).resolve().with_name("log.sh")
    with tempfile.NamedTemporaryFile("w", suffix=".md", delete=False) as f:
        f.write(body or "")
    try:
        result = run([str(log_sh), "--check", head, f.name if body is not None else str(pr)], check=False)
    finally:
        os.unlink(f.name)
    output = (result.stdout + result.stderr).strip() or f"log.sh --check exited {result.returncode} with no output"
    return ["**Review passes:**", "", "```text", output, "```"]


def brought_in_section(base, head):
    own = git("rev-list", "--first-parent", head, "--not", f"origin/{base}").splitlines()
    merge_base = git("merge-base", f"origin/{base}", head)
    if not own:
        return [f"**Brought in from `{base}`:** none; the head is on `{base}`."]
    branch_point = git("rev-parse", f"{own[-1]}^1")
    commits = [c for c in git("log", "--first-parent", "--format=%s%x1f%b%x1e",
                               f"{branch_point}..{merge_base}").split("\x1e") if c.strip()]
    prs = []
    for commit in commits:
        subject, _, message = commit.strip("\n").partition("\x1f")
        squashed, merged = SQUASHED.match(subject), MERGED.match(subject)
        if squashed:
            prs.append(f"#{squashed['pr']} {squashed['title']}")
        elif merged:
            prs.append(f"#{merged['pr']} {(message.strip().splitlines() or [subject])[0]}")
    lead = f"**Brought in from `{base}` since the branch point `{branch_point[:8]}`:**"
    if not commits:
        return [f"{lead} none."]
    others = len(commits) - len(prs)
    lines = [lead, ""] + [f"- {cell(p)}" for p in reversed(prs)]
    if others:
        lines.append(f"- {others} commit{'s' if others != 1 else ''} naming no PR")
    return lines


def fetch_tracking(branch):
    """Fetch a branch into its tracking ref and name that ref."""
    # An explicit refspec updates the tracking ref even in a clone that fetches only its own branch.
    git("fetch", "--quiet", "origin", f"+refs/heads/{branch}:refs/remotes/origin/{branch}")
    return f"origin/{branch}"


def declaration(slug):
    """The declaration on the default branch GitHub names, fetched fresh: a PR can't add or change its commands."""
    default = run(["gh", "api", f"repos/{slug}", "--jq", ".default_branch"]).stdout.strip()
    shown = run(["git", "show", f"{fetch_tracking(default)}:{DECLARATION}"], check=False)
    return shown.stdout if shown.returncode == 0 else ""


def run_declared(argv, top):
    """Run a declared command in its own process group; past FACTS_COMMAND_SECONDS, stop the whole group."""
    limit = float(os.environ.get("FACTS_COMMAND_SECONDS", "600"))
    proc = subprocess.Popen(argv, cwd=top, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                            encoding="utf-8", errors="replace", start_new_session=True)
    try:
        out, err = proc.communicate(timeout=limit)
    except subprocess.TimeoutExpired:
        try:
            os.killpg(proc.pid, signal.SIGKILL)
        except (ProcessLookupError, PermissionError):
            pass  # The group is gone, or holds only an exited process (macOS answers EPERM then).
        proc.wait()
        # A child that left the group may still hold the pipes, so they are closed rather than read.
        proc.stdout.close()
        proc.stderr.close()
        raise
    return subprocess.CompletedProcess(argv, proc.returncode, out, err)


def declared_sections(pr, slug, head, base, top):
    declared = [match for match in map(FACT_LINE.match, declaration(slug).splitlines()) if match]
    if not declared:
        return []
    at = git("rev-parse", "HEAD")
    if at != head:
        fail(f"the checkout is at {at[:8]}, not the PR head {head[:8]}, so its declared facts would describe "
             "another commit: check out the PR head and rerun")
    lines = []
    for match in declared:
        title, kind, source = match["title"], match["kind"], match["source"]
        if kind == "run":
            try:
                argv = [arg.replace("{pr}", str(pr)).replace("{head}", head).replace("{base}", base)
                        for arg in shlex.split(source)]
                if not argv:
                    raise ValueError("no command")
                result = run_declared(argv, top)
            except subprocess.TimeoutExpired as problem:
                text = f"_`{source}` timed out after {problem.timeout:g} s._"
            except (ValueError, OSError) as problem:
                text = f"_`{source}` could not run: {cell(str(problem))}_"
            else:
                error = cell(result.stderr.strip()[-300:])
                text = result.stdout.strip() if result.returncode == 0 else (
                    f"_`{source}` failed with exit {result.returncode}{': ' + error if error else ''}_")
        else:
            try:
                path = Path(top, source).resolve()
                if not path.is_relative_to(Path(top).resolve()):
                    text = f"_`{source}` is outside the checkout._"
                else:
                    mode = path.stat().st_mode
                    if stat.S_ISDIR(mode):
                        text = f"_`{source}` is a folder, not a file._"
                    elif not stat.S_ISREG(mode):
                        text = f"_`{source}` is not a regular file._"
                    else:
                        text = path.read_text(encoding="utf-8", errors="replace").strip()
            except FileNotFoundError:
                text = f"_`{source}` does not exist._"
            except RuntimeError:
                text = f"_`{source}` could not be read: a symlink loop_"
            except ValueError:
                text = f"_`{source}` is not a usable path._"
            except OSError as problem:
                # The reason alone: the error's own text names the local path.
                text = f"_`{source}` could not be read: {cell(problem.strerror or type(problem).__name__)}_"
        lines += ["", f"**{title}** (`{source}`):", "", text or "_empty_"]
    return lines


def build_block(pr, slug, head, base, top):
    lines = [START,
             f"**Facts on `{head[:8]}`**, written by `facts.py` from their sources; "
             "rerun it to refresh them rather than editing this block.", ""]
    lines += inert(checks_section(slug, head) + [""] + brought_in_section(base, head)
                   + declared_sections(pr, slug, head, base, top))
    # The review record changes as passes land; log.sh leaves it out of the body hash.
    lines += ["", record(pr, head), END]
    return "\n".join(lines)


def record(pr, head, body=None):
    now = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d %H:%MZ")
    return "\n".join([RECORD_START] + inert(passes_section(pr, head, body)) + ["", f"_Written at {now}._", RECORD_END])


def with_record(block, new_record):
    """The block as it stands, its review record replaced and every fact kept."""
    start, end = (block or "").find(RECORD_START), (block or "").find(RECORD_END)
    if start == -1 or end < start:
        fail("the description has no facts block with a review record yet: run facts.py <pr> first")
    return block[:start] + new_record + block[end + len(RECORD_END):]


def splice(body, block):
    start, end = body.find(START), body.find(END)
    if start != -1 and end != -1 and start < end and body.count(START) == 1 and body.count(END) == 1:
        return body[:start] + block + body[end + len(END):]
    if start != -1 or end != -1:
        fail(f"the body's facts markers are broken: keep exactly one {START} before one {END}, then rerun")
    bots = [i for i in (body.find(marker) for marker in BOT_STARTS) if i != -1]
    if not bots:
        return f"{body.rstrip()}\n\n{block}\n"
    return f"{body[:min(bots)].rstrip()}\n\n{block}\n\n{body[min(bots):]}"


def own_block(body):
    start, end = body.find(START), body.find(END)
    return body[start:end + len(END)] if start != -1 and end > start else None


UNHASHED = re.compile(r"^[ \t]*<!-- (council|no-mistakes[a-z0-9-]*):start -->[ \t]*$.*?^[ \t]*<!-- \1:end -->[ \t]*$", re.M | re.S)


def own_text(body):
    """log.sh's hash of the body without this block, so bots' summaries and blank lines don't count, plus the
    council's tables and /no-mistakes' verdict blocks, which that hash leaves out for Spec but a bot's stale
    copy must not drop or replace unseen."""
    start, end = body.find(START), body.find(END)
    rest = body[:start] + body[end + len(END):] if start != -1 and end > start else body
    with tempfile.NamedTemporaryFile("w", suffix=".md", delete=False) as f:
        f.write(rest)
    try:
        tables = "".join(m.group(0) for m in UNHASHED.finditer(rest.replace("\r", "")))
        return run([str(Path(__file__).resolve().with_name("log.sh")), "--body-hash", f.name]).stdout.strip() + tables
    finally:
        os.unlink(f.name)


def live_body(pr, head):
    """The PR's live body, read with its head so a push mid-write fails rather than leaving another head's facts."""
    view = pr_view(pr, "headRefOid,body")
    if view["headRefOid"] != head:
        fail(f"the PR's head moved to {view['headRefOid'][:8]} while facts.py ran for {head[:8]}: rerun it for the new head")
    return view.get("body") or ""


def fresh_record(pr, head, facts=None):
    """A make_block for write(): keeps the facts it first sees, and on every attempt reads the review record
    from the body that attempt publishes, wherever a retry puts the block."""
    kept = [facts]

    def make(live):
        kept[0] = kept[0] or own_block(live)
        placeholder = with_record(kept[0], RECORD_START + "\n" + RECORD_END)
        return with_record(kept[0], record(pr, head, splice(live, placeholder)))
    return make


def write(slug, pr, head, make_block, first=None):
    """Write the block into the live body and read it back; returns (attempts, author-text baseline)."""
    changed = ("the description's own text changed while facts.py was writing (a bot may have restored an "
               "older copy, or someone edited it): compare it with the last edit, restore it if needed, and rerun")
    for attempt in range(1, WRITE_ATTEMPTS + 1):
        live = live_body(pr, head)
        text = own_text(live)
        first = first or text
        if text != first:
            fail(changed)
        block = make_block(live)
        updated = splice(live, block)
        # GitHub has no conditional write, so a body that changed while the block was built is read again.
        if live_body(pr, head) != live:
            continue
        with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False) as payload:
            json.dump({"body": updated}, payload)
        try:
            run(["gh", "api", "-X", "PATCH", f"repos/{slug}/pulls/{pr}", "--input", payload.name])
        finally:
            os.unlink(payload.name)
        back = live_body(pr, head)
        if own_text(back) != first:
            fail(changed)
        if own_block(back) == block:
            return attempt, first
        time.sleep(float(os.environ.get("FACTS_RETRY_SECONDS", "5")))
    fail(f"the body kept changing or losing the facts block over {WRITE_ATTEMPTS} attempts; a bot is rewriting it, so rerun once it settles")


NM_MARKER = re.compile(r"<!--\s*(no-mistakes[a-z0-9-]*)\s*:\s*(start|end)\s*-->")
NM_BLOCK = re.compile(r"^[ \t]*<!-- (no-mistakes[a-z0-9-]*):start -->[ \t]*\n(.*?)^[ \t]*<!-- \1:end -->[ \t]*$", re.M | re.S)
WIDE_SOURCES = {
    "no-mistakes": re.compile(r"\*\*Verified at:\*\* FE `([^`]*)` · BE `([^`]*)`  ·  \*\*Intent:\*\* (.*)"),
    "no-mistakes-frontend": re.compile(r"\*\*Verified at:\*\* `([^`]*)`  ·  \*\*Intent:\*\* (.*)"),
}


def read_verdicts(body):
    """{marker: (verdict, commits, intent)} for each /no-mistakes block in the description."""
    body = body.replace("\r", "")
    markers = [m.groups() for m in NM_MARKER.finditer(body)]
    starts, ends = markers[0::2], markers[1::2]
    found = list(NM_BLOCK.finditer(body))
    if len(starts) != len(ends) or len(found) != len(starts) or any(s[1] != "start" or e != (s[0], "end") for s, e in zip(starts, ends)):
        fail("a /no-mistakes block in the description has a missing, extra or nested marker: the run stops here and a person repairs the description (rerunning /no-mistakes first can overwrite a FAIL)")
    blocks = {}
    for m in found:
        marker, lines = m.group(1), m.group(2).strip("\n").split("\n")
        heading = re.match(rf"### {re.escape(marker)}: \S+ (PASS|FAIL|BLOCKED)\b", lines[0])
        one_verdict = len(re.findall(r"no-mistakes[a-z0-9-]*\s*:", m.group(2))) == 1 and ("❌" not in m.group(2) or heading and heading.group(1) == "FAIL")
        if not heading or marker in blocks or not one_verdict:
            fail(f"cannot read the {marker} block in the description: it appears twice or holds more than one verdict: the run stops here and a person repairs the description (rerunning /no-mistakes first can overwrite a FAIL)")
        verified = WIDE_SOURCES[marker].fullmatch(lines[1].strip()) if marker in WIDE_SOURCES and len(lines) > 1 else None
        blocks[marker] = (heading.group(1), verified.groups()[:-1] if verified else (), verified.group(verified.lastindex).strip() if verified else "")
    return blocks


def tested_at(commit, head):
    return bool(re.fullmatch(r"[0-9a-f]{7,40}", commit)) and head.startswith(commit)


def wide_gap(blocks, head, sibling):
    """None when the wide-merge evidence holds, else what is missing."""
    marker = next((m for m in WIDE_SOURCES if m in blocks), None)
    if not marker:
        return "no full-stack or no-mistakes-frontend block"
    verdict, commits, intent = blocks[marker]
    if verdict != "PASS":
        return f"the {marker} block reads {verdict}"
    if intent != "wide merge":
        return f"the {marker} block's intent is {intent!r}, not 'wide merge'"
    if not any(tested_at(c, head) for c in commits):
        return f"the {marker} block was verified at {' / '.join(commits) or 'no commit it names'}, not exactly {head[:8]}"
    if sibling and not any(tested_at(c, sibling) for c in commits):
        return f"the {marker} block was verified at {' / '.join(commits)}, not the sibling head {sibling[:8]}"
    return None


def evidence_mode(pr, head, sibling=None):
    for sha in (head, sibling or "0" * 40):
        if not re.fullmatch(r"[0-9a-f]{40}", sha):
            fail(f"{sha} is not a full 40-character SHA")
    blocks = read_verdicts(live_body(pr, head))
    for marker, (verdict, commits, intent) in blocks.items():
        print("\t".join([marker, verdict, " / ".join(commits), re.sub(r"[\t\r\n]", " ", intent)]))
    if any(verdict == "FAIL" for verdict, _, _ in blocks.values()):
        print("verdict: fail")
        sys.exit(3)
    gap = wide_gap(blocks, head, sibling)
    print(f"verdict: no wide evidence: {gap}" if gap else "verdict: wide evidence holds")
    sys.exit(5 if gap else 0)


def repo_slug(view):
    return "/".join(view["url"].split("/")[3:5])


def checks_mode(pr, head):
    view = pr_view(pr, "headRefOid,url")
    if not re.fullmatch(r"[0-9a-f]{40}", head) or head != view["headRefOid"]:
        fail(f"{head} is not the PR's live head {view['headRefOid']}: pass the full 40-character SHA of the current head")
    slug = repo_slug(view)
    rows = read_checks(slug, head)
    for row in rows:
        print("\t".join(re.sub(r"[\t\r\n]", " ", part) for part in row))
    result = verdict(rows)
    print(f"verdict: {result}")
    sys.exit({"green": 0, "red": 3, "pending": 4}[result])


def main(argv):
    if len(argv) == 3 and argv[0].isdigit() and argv[1] == "--checks":
        return checks_mode(int(argv[0]), argv[2])
    if len(argv) in (3, 4) and argv[0].isdigit() and argv[1] == "--evidence":
        return evidence_mode(int(argv[0]), *argv[2:])
    flags = {"--dry-run", "--record-only"}
    args = [a for a in argv if a not in flags]
    if len(args) != 1 or not args[0].isdigit() or len(flags & set(argv)) > 1:
        fail("usage: facts.py <pr number> [--dry-run | --record-only | --checks <head sha> | --evidence <head sha> [<sibling head sha>]]")
    pr = int(args[0])
    view = pr_view(pr, "headRefOid,baseRefName,url")
    head, base = view["headRefOid"], view["baseRefName"]
    slug = repo_slug(view)
    top = git("rev-parse", "--show-toplevel")
    fetch_tracking(base)
    if run(["git", "cat-file", "-e", f"{head}^{{commit}}"], check=False).returncode != 0:
        git("fetch", "--quiet", "origin", head)
    if "--record-only" in argv:
        attempts, _ = write(slug, pr, head, fresh_record(pr, head))
        print(f"review record refreshed on PR #{pr} for {head[:8]}" + (f" after {attempts} writes" if attempts > 1 else ""))
        return
    block = build_block(pr, slug, head, base, top)
    if "--dry-run" in argv:
        print(block)
        return
    attempts, first = write(slug, pr, head, lambda live: block)
    # The record read the description before these facts landed: write the same facts again with a fresh
    # record and the same author-text baseline, so a bot's older copy can't slip in.
    write(slug, pr, head, fresh_record(pr, head, block), first)
    print(f"facts block written to PR #{pr} for {head[:8]}" + (f" after {attempts} writes" if attempts > 1 else ""))


if __name__ == "__main__":
    main(sys.argv[1:])
