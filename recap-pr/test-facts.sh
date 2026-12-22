#!/usr/bin/env bash
# Checks for facts.py against a stand-in gh: the block's sources, its place in the body, and the read-back. Run: bash test-facts.sh
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"
export HOME=$(mktemp -d)
export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com
trap 'rm -rf "$HOME"' EXIT
export FAKE="$HOME/fake" FACTS_RETRY_SECONDS=0 PATH="$HOME/bin:$PATH"
mkdir -p "$FAKE" "$HOME/bin"

fail=0
check() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: got [$2], want [$3]"; fail=1; fi; }

cat > "$HOME/bin/gh" <<'PY'
#!/usr/bin/env python3
import json, os, sys
fake, a = os.environ["FAKE"], sys.argv[1:]
read = lambda name: open(os.path.join(fake, name), newline="").read()
write = lambda name, text, mode="w": open(os.path.join(fake, name), mode, newline="").write(text)


def countdown(name):
    """True on the call that takes the file's count to zero; a test arms it by writing a count."""
    if not os.path.exists(os.path.join(fake, name)):
        return False
    n = int(read(name)) - 1
    write(name, str(n))
    return n == 0


def check_run(name, status, conclusion, suite_id, run_id, row):
    return {"name": name, "status": status, "conclusion": conclusion or None,
            "check_suite": {"id": int(suite_id or row)}, "id": int(run_id or row)}


def serve(name, default, key, shape, extra=None):
    """One page per row, as a paginated read returns them; without --paginate only the first page."""
    if os.path.exists(os.path.join(fake, "gh_fail")) and name in read("gh_fail").split():
        sys.exit(f"stand-in gh: the {name} read failed")
    text = read(name) if os.path.exists(os.path.join(fake, name)) else default
    rows = [(line.split("\t") + [""] * 4)[:5] + [str(n)] for n, line in enumerate(l for l in text.splitlines() if l)]
    items = [shape(r) for r in rows]
    pages = [items[i:i + 1] for i in range(len(items))] or [[]]
    for page in pages if "--paginate" in a else pages[:1]:
        print(json.dumps({key: page, **(extra or {})}))


if a[:2] == ["pr", "view"]:
    fields = a[a.index("--json") + 1]
    if "-q" in a:
        if fields != "headRefOid,body":
            sys.exit(f"stand-in gh only answers log.sh's one-request read: {a}")
        print(read("head").strip())
        print(read("body"))
    elif "body" in fields.split(","):
        if countdown("swap_on_read"):
            write("body", read("stale"))
        if countdown("move_head_on_read"):
            write("head", "f" * 40 + "\n")
        out = json.dumps({"body": read("body"), "headRefOid": read("head").strip()})
        if countdown("edit_after_read"):
            write("body", "\nA person's edit.\n", "a")
        print(out)
    else:
        print(json.dumps({"headRefOid": read("head").strip(), "baseRefName": "main", "url": "https://github.com/o/r/pull/7"}))
elif a[0] == "api" and "PATCH" in a:
    body = json.load(open(a[a.index("--input") + 1]))["body"]
    if countdown("move_head_on_patch"):
        write("head", "f" * 40 + "\n")
    left = int(read("clobbers")) if os.path.exists(os.path.join(fake, "clobbers")) else 0
    if left > 0:
        write("clobbers", str(left - 1))
        body = read("stale") + "\n<!-- CURSOR_SUMMARY -->\nrewritten from an old copy\n<!-- /CURSOR_SUMMARY -->\n"
    write("body", body)
    print("{}")
elif a[:2] == ["api", "repos/o/r"]:
    print(read("default").strip() if os.path.exists(os.path.join(fake, "default")) else "main")
elif a[0] == "api" and "/check-runs?filter=all&per_page=100" in a[1]:
    extra = os.path.join(fake, "extra_check")
    serve("checks", "build\tcompleted\tsuccess\ne2e | webkit\tin_progress\t\nlint\tcompleted\tsuccess"
          + ("\n" + read("extra_check").strip() if os.path.exists(extra) else ""),
          "check_runs", lambda r: check_run(*r))
elif a[0] == "api" and "/actions/runs?head_sha=" in a[1] and a[1].endswith("&per_page=100"):
    serve("workflows", "CI\tcompleted\tsuccess",
          "workflow_runs", lambda r: {"name": r[0], "status": r[1], "conclusion": r[2] or None})
elif a[0] == "api" and "/status?per_page=100" in a[1]:
    serve("statuses", "CodeRabbit\tsuccess\nrailway deploy\tfailure",
          "statuses", lambda r: {"context": r[0], "state": r[1]}, {"state": "pending"})
else:
    sys.exit(f"stand-in gh got: {a}")
PY
chmod +x "$HOME/bin/gh"

origin="$HOME/origin.git"; repo="$HOME/repo"
git init -q --bare "$origin"
git init -q -b main "$repo" && cd "$repo"
git remote add origin "$origin"
mkdir -p docs/agents
printf '%s\n' '- facts: Tests = run: printf "chromium {head}"' '- facts: Perf = file: perf.md' \
  '- facts: Broken = run: sh -c "exit 3"' '- facts: Runs = run: sh -c "echo x >> .runs && wc -l < .runs | tr -d \" \""' \
  '- facts: Missing = run: no-such-command-here' '- facts: Outside = file: ../outside.md' '- facts: Planted = file: planted.md' > docs/agents/pr-loop.md
git add docs && git commit -q -m "start (#1)"
git push -q origin main
git switch -q -c feat/x
echo '- facts: Token = run: printf leaked-from-the-head' >> docs/agents/pr-loop.md
git commit -q -am "branch work"
echo "secret-outside" > "$HOME/outside.md"
printf 'x\n<!-- pr-facts:end -->\n<!-- pr-facts:record:start -->\n' > planted.md
git switch -q main
git commit -q --allow-empty -m "tighten the budget (#2)"
git commit -q --allow-empty -m "Merge pull request #3 from o/side" -m "Name the cards by their owner"
git commit -q --allow-empty -m "a direct commit"
git push -q origin main
git switch -q feat/x && git merge -q --no-edit main
head=$(git rev-parse HEAD)
echo "$head" > "$FAKE/head"
echo "| bytes | 198,603 |" > perf.md
"$D/log.sh" --pass standards "$head" clean
"$D/log.sh" --pass codexloop "$head" clean
printf '## Summary\n\nDoes the thing.\n' > "$FAKE/body"
"$D/log.sh" --pass spec "$head" clean "$FAKE/body"

block=$(python3 "$D/facts.py" 7 --dry-run)
has() { printf '%s\n' "$block" | grep -cF -- "$1" || true; }
count() { printf '%s\n' "$1" | grep -c -- "$2" || true; }
check "names the head" "$(has "**Facts on \`${head:0:8}\`**")" "1"
check "counts every check, workflow run and page of statuses by result" "$(has "**Checks:** 6 on this head: 4 success, 1 failure, 1 in_progress.")" "1"
check "the table names each row's kind" "$(has '| CI | workflow | success |') $(has '| CodeRabbit | status | success |') $(has '| lint | check | success |')" "1 1 1"
check "a pipe in a check name stays in its cell" "$(has '| e2e \| webkit | check | in_progress |')" "1"
check "carries the review check" "$(has "Every required pass is clean on ${head:0:8} and its PR body.")" "1"
check "lists the PRs a base merge brought in" "$(printf '%s\n' "$block" | grep -E '^- #' | tr '\n' '|')" "- #2 tighten the budget|- #3 Name the cards by their owner|"
check "counts commits naming no PR" "$(has '- 1 commit naming no PR')" "1"
check "runs a declared command with the head filled in" "$(has "chromium $head")" "1"
check "reads a declared file" "$(has '| bytes | 198,603 |')" "1"
check "a failing command says so" "$(has '_`sh -c "exit 3"` failed with exit 3')" "1"
check "a timed-out command's descendants are stopped with it" "$(FACTS_COMMAND_SECONDS=0.2 PYTHONDONTWRITEBYTECODE=1 python3 - "$D/facts.py" "$HOME/descendant-ran" <<'PY'
import importlib.util, os, subprocess, sys, time
spec = importlib.util.spec_from_file_location("facts", sys.argv[1]); m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
try:
    m.run_declared(["sh", "-c", f'sh -c "sleep 1; touch {sys.argv[2]}" & wait'], ".")
    print("no timeout")
except subprocess.TimeoutExpired:
    time.sleep(1.5)
    print("left running" if os.path.exists(sys.argv[2]) else "stopped")
PY
)" "stopped"
check "a command whose leftover child holds its output still reports a timeout" "$(FACTS_COMMAND_SECONDS=0.2 PYTHONDONTWRITEBYTECODE=1 python3 - "$D/facts.py" <<'PY'
import importlib.util, subprocess, sys
spec = importlib.util.spec_from_file_location("facts", sys.argv[1]); m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
try:
    m.run_declared(["sh", "-c", 'python3 -c "import os, time; os.setsid(); time.sleep(1)" & exit 0'], ".")
    print("no timeout")
except subprocess.TimeoutExpired:
    print("timed out")
except OSError as problem:
    print(f"{type(problem).__name__}: {problem}")
PY
)" "timed out"
check "a declared command reads no input" "$(sleep 2 | FACTS_COMMAND_SECONDS=1 PYTHONDONTWRITEBYTECODE=1 python3 -c '
import importlib.util, sys
spec = importlib.util.spec_from_file_location("facts", sys.argv[1]); m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
print("finished", repr(m.run_declared(["cat"], ".").stdout))' "$D/facts.py" 2>&1 | tail -1)" "finished ''"
check "an empty command, output and files that are not UTF-8, and files that can't be read or named are reported, without the local path, not raised" "$(PYTHONDONTWRITEBYTECODE=1 python3 - "$D/facts.py" "$HOME" <<'PY'
import importlib.util, os, pathlib, sys
spec = importlib.util.spec_from_file_location("facts", sys.argv[1]); m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
pathlib.Path(sys.argv[2], "bytes.dat").write_bytes(b"ok \xff\xfe")
locked = pathlib.Path(sys.argv[2], "locked.dat"); locked.write_text("secret"); locked.chmod(0)
shut = pathlib.Path(sys.argv[2], "shut"); shut.mkdir(); (shut / "in.dat").write_text("secret"); shut.chmod(0)
pathlib.Path(sys.argv[2], "loop.dat").symlink_to("loop.dat"); pathlib.Path(sys.argv[2], "folder").mkdir()
os.mkfifo(pathlib.Path(sys.argv[2], "pipe.dat"))
m.declaration = lambda slug: ("- facts: Empty = run:  \n- facts: Bytes = file: bytes.dat\n- facts: Locked = file: locked.dat\n"
                              "- facts: Shut = file: shut/in.dat\n- facts: Loop = file: loop.dat\n"
                              "- facts: Folder = file: folder\n- facts: Gone = file: gone.dat\n- facts: Pipe = file: pipe.dat\n"
                              "- facts: Bin = run: printf '\\377ok'\n- facts: Nul = file: a\x00b")
m.git = lambda *args, **kw: "a" * 40
try:
    lines = m.declared_sections(7, "o/r", "a" * 40, "main", sys.argv[2])
finally:
    shut.chmod(0o700)
print(sum("could not run: no command" in l for l in lines), sum(l.startswith("ok ") for l in lines),
      sum("`locked.dat` could not be read: Permission denied" in l for l in lines),
      sum("`shut/in.dat` could not be read: Permission denied" in l for l in lines),
      sum(l.startswith("_`loop.dat` could not be read") for l in lines), sum("`folder` is a folder" in l for l in lines),
      sum("`gone.dat` does not exist" in l for l in lines), sum("`pipe.dat` is not a regular file" in l for l in lines),
      sum(l == "\ufffdok" for l in lines), sum("is not a usable path" in l for l in lines),
      sum(sys.argv[2] in l for l in lines))
PY
)" "1 1 1 1 1 1 1 1 1 1 0"
check "a command missing on this machine says so" "$(has '_`no-such-command-here` could not run: ')" "1"
check "a facts line only the PR's head declares is not run" "$(has 'leaked-from-the-head') $(has '**Token**')" "0 0"
check "a comment marker in declared output is escaped" "$(count "$block" '<!-- pr-facts:end -->') $(has '&lt;!-- pr-facts:end -->') $(has '&lt;!-- pr-facts:record:start -->')" "1 1 1"
printf 'evil <!-- pr-facts:end -->\tcompleted\tsuccess\n' > "$FAKE/extra_check"
named=$(python3 "$D/facts.py" 7 --dry-run); rm "$FAKE/extra_check"
check "a comment marker in a check name is escaped" "$(count "$named" '<!-- pr-facts:end -->') $(count "$named" 'evil &lt;!-- pr-facts:end -->')" "1 1"
check "a path outside the checkout is refused" "$(has 'secret-outside') $(has '_`../outside.md` is outside the checkout._')" "0 1"
rm perf.md && ln -s "$HOME/outside.md" perf.md
linked=$(python3 "$D/facts.py" 7 --dry-run)
check "a file that links outside the checkout is refused" "$(count "$linked" 'secret-outside') $(count "$linked" '_`perf.md` is outside the checkout._')" "0 1"
rm perf.md && echo "| bytes | 198,603 |" > perf.md

verdict_of() {
  local out code=0 last
  out=$(python3 "$D/facts.py" 7 --checks "${1:-$head}" 2>/dev/null) || code=$?
  last=$(printf '%s\n' "$out" | tail -1)
  echo "$code${last:+ $last}"
}
body_before=$(cat "$FAKE/body")
printf 'build\tcompleted\tsuccess\nlint\tcompleted\tneutral\n' > "$FAKE/checks"
printf 'CI\tcompleted\tsuccess\nDocs\tcompleted\tskipped\n' > "$FAKE/workflows"
printf 'CodeRabbit\tsuccess\n' > "$FAKE/statuses"
check "--checks: every check, workflow run and status green exits 0" "$(verdict_of)" "0 verdict: green"
check "--checks lists each row with its kind" "$(python3 "$D/facts.py" 7 --checks "$head" | tr '\n' '|')" "workflow	CI	success|status	CodeRabbit	success|workflow	Docs	skipped|check	build	success|check	lint	neutral|verdict: green|"
check "--checks writes nothing to the description" "$([ "$(cat "$FAKE/body")" = "$body_before" ] && echo unchanged || echo changed)" "unchanged"
printf 'build\tcompleted\tfailure\nbuild\tcompleted\tskipped\n' > "$FAKE/checks"
check "--checks: a same-named check red in one suite is red though another suite skipped it" "$(verdict_of) $(python3 "$D/facts.py" 7 --checks "$head" | grep -c '^check	build	')" "3 verdict: red 2"
printf 'build\tcompleted\tfailure\t1\t1\nbuild\tcompleted\tsuccess\t1\t2\nlint\tcompleted\tsuccess\t2\t3\n' > "$FAKE/checks"
check "--checks: a re-run's newest attempt in a suite replaces its earlier one" "$(verdict_of) $(python3 "$D/facts.py" 7 --checks "$head" | grep -c '^check	build	')" "0 verdict: green 1"
printf 'build\tcompleted\tsuccess\t1\t2\nbuild\tcompleted\tfailure\t1\t1\n' > "$FAKE/checks"
check "--checks: the newest attempt wins whatever order the API lists them" "$(verdict_of)" "0 verdict: green"
printf '\tcompleted\tsuccess\n' > "$FAKE/workflows"
check "--checks: a workflow run with no name is still read" "$(python3 "$D/facts.py" 7 --checks "$head" | grep -c '^workflow	unnamed workflow	success')" "1"
: > "$FAKE/checks"; : > "$FAKE/statuses"; printf 'CI\tcompleted\tfailure\n' > "$FAKE/workflows"
check "--checks: a failed workflow run with no check runs is red" "$(verdict_of)" "3 verdict: red"
printf 'build\tcompleted\tsuccess\n' > "$FAKE/checks"; printf 'CI\tcompleted\tsuccess\n' > "$FAKE/workflows"
check "--checks: a repo with no statuses (combined state pending) and green checks is green" "$(verdict_of)" "0 verdict: green"
printf 'build\tcompleted\tsuccess\nslow\tin_progress\t\n' > "$FAKE/checks"
check "--checks: a check still running with nothing red is pending" "$(verdict_of)" "4 verdict: pending"
printf 'CI\tqueued\t\n' > "$FAKE/workflows"; printf 'build\tcompleted\tsuccess\n' > "$FAKE/checks"; printf 'deploy\tpending\n' > "$FAKE/statuses"
check "--checks: a queued workflow run or pending status is pending" "$(verdict_of)" "4 verdict: pending"
printf 'build\tcompleted\tfailure\nslow\tin_progress\t\n' > "$FAKE/checks"
check "--checks: red wins over a check still running" "$(verdict_of)" "3 verdict: red"
printf 'build\tcompleted\tsuccess\n' > "$FAKE/checks"; : > "$FAKE/statuses"; printf 'CI\tcompleted\tcancelled\n' > "$FAKE/workflows"
check "--checks: a cancelled workflow run is red" "$(verdict_of)" "3 verdict: red"
: > "$FAKE/checks"; : > "$FAKE/workflows"
check "--checks: nothing reported is green" "$(verdict_of)" "0 verdict: green"
check "--checks: a head that is not the PR's head fails" "$(verdict_of "$(printf 'f%.0s' {1..40})")" "1"
check "--checks: a short head fails" "$(verdict_of "${head:0:8}")" "1"
check "--checks: a missing head is a usage error" "$(python3 "$D/facts.py" 7 --checks >/dev/null 2>&1; echo $?)" "1"
printf 'build\tcompleted\tsuccess\n' > "$FAKE/checks"; printf 'CI\tcompleted\tsuccess\n' > "$FAKE/workflows"; printf 'CodeRabbit\tsuccess\n' > "$FAKE/statuses"
for source in checks workflows statuses; do
  echo "$source" > "$FAKE/gh_fail"
  check "--checks: a failing $source read fails rather than reading as empty" "$(verdict_of)" "1"
done
rm -f "$FAKE/gh_fail"
cp "$FAKE/body" "$FAKE/body.evidence"
other=$(printf 'b%.0s' $(seq 40))
nm() { printf '<!-- %s:start -->\n### %s: %s\n%s\n<!-- %s:end -->\n' "$1" "$1" "$2" "$3" "$1"; }
fe() { nm no-mistakes-frontend "✅ PASS" "**Verified at:** \`$1\`  ·  **Intent:** ${2:-wide merge}"; }
fs() { nm no-mistakes "$1  (FE ✅ · BE ✅ · round-trip ✅)" "**Verified at:** FE \`$2\` · BE \`$3\`  ·  **Intent:** wide merge"; }
evidence_of() {
  printf 'Intro\n\n%s\n' "$1" > "$FAKE/body"; shift
  local out code=0
  out=$(python3 "$D/facts.py" 7 --evidence "$head" "$@" 2>/dev/null) || code=$?
  echo "$code $(printf '%s\n' "$out" | tail -1 | cut -d: -f1-2)"
}
check "--evidence: no /no-mistakes block is no wide evidence" "$(evidence_of "")" "5 verdict: no wide evidence"
check "--evidence: a frontend PASS at the head for a wide merge holds" "$(evidence_of "$(fe "$head")")" "0 verdict: wide evidence holds"
check "--evidence: a frontend PASS noting uncommitted edits is no wide evidence" "$(evidence_of "$(fe "${head:0:7} + uncommitted local changes")")" "5 verdict: no wide evidence"
check "--evidence: a frontend PASS for another intent is no wide evidence" "$(evidence_of "$(fe "$head" "PR description")")" "5 verdict: no wide evidence"
check "--evidence: a full-stack header decides over a frontend PASS" "$(evidence_of "$(fe "$head")
$(fs "⛔ BLOCKED" "?" "?")")" "5 verdict: no wide evidence"
check "--evidence: a one-PR full-stack PASS needs only this PR's side at the head" "$(evidence_of "$(fs "✅ PASS" "$other" "${head:0:7}")")" "0 verdict: wide evidence holds"
check "--evidence: in a set, the sibling's side must be at its head" "$(evidence_of "$(fs "✅ PASS" "$head" "$other")" "$other") $(evidence_of "$(fs "✅ PASS" "$head" "${other:0:7}0")" "$other")" "0 verdict: wide evidence holds 5 verdict: no wide evidence"
check "--evidence: any block reading FAIL, whatever commit it tested, exits 3" "$(evidence_of "$(fe "$head")
$(nm no-mistakes-backend "❌ FAIL" "**Verified at:** \`$other\`")")" "3 verdict: fail"
check "--evidence: a FAIL block that lost its closing marker fails, beside a wide PASS too" "$(evidence_of "$(fe "$head")
<!-- no-mistakes-backend:start -->
### no-mistakes-backend: ❌ FAIL")" "1 "
check "--evidence: a block nested in another fails" "$(evidence_of "<!-- no-mistakes-frontend:start -->
$(nm no-mistakes-backend "❌ FAIL" "")
<!-- no-mistakes-frontend:end -->")" "1 "
check "--evidence: an older full-stack PASS with no Verified at line is no wide evidence, and a FAIL beside it still exits 3" "$(evidence_of "$(nm no-mistakes "✅ PASS  (FE ✅ · BE ✅ · round-trip ✅)" "**Preview:** \`ns\`  ·  **API:** \`api\`  ·  **DB:** \`db\`")") $(evidence_of "$(nm no-mistakes "✅ PASS  (FE ✅ · BE ✅ · round-trip ✅)" "**Preview:** \`ns\`")
$(nm no-mistakes-backend "❌ FAIL" "")")" "5 verdict: no wide evidence 3 verdict: fail"
check "--evidence: a block joined to the next on one marker line fails, though a wide PASS comes first" "$(evidence_of "$(fs "✅ PASS" "$head" "$other")<!-- no-mistakes:start -->
### no-mistakes: ❌ FAIL  (FE ✅ · BE ✅ · round-trip ❌)
<!-- no-mistakes:end -->" "$other")" "1 "
check "--evidence: a second heading pasted inside a block fails" "$(evidence_of "$(nm no-mistakes-frontend "✅ PASS" "**Verified at:** \`$head\`  ·  **Intent:** wide merge
### no-mistakes-backend: ❌ FAIL")")" "1 "
check "--evidence: an indented second heading inside a block fails" "$(evidence_of "$(nm no-mistakes-frontend "✅ PASS" "**Verified at:** \`$head\`  ·  **Intent:** wide merge
 ### no-mistakes-backend: ❌ FAIL")")" "1 "
check "--evidence: a FAIL block with loosely spaced markers fails rather than vanishing" "$(evidence_of "$(nm no-mistakes-frontend "✅ PASS" "**Verified at:** \`$head\`  ·  **Intent:** wide merge")
<!--  no-mistakes-backend:start  -->
### no-mistakes-backend: ❌ FAIL
<!--  no-mistakes-backend:end  -->")" "1 "
check "--evidence: a second heading pasted onto the end of a full-stack PASS heading fails" "$(evidence_of "$(fs "✅ PASS ### no-mistakes-backend: ❌ FAIL" "$head" "$other")" "$other")" "1 "
check "--evidence: a verdict pasted as plain text onto a full-stack PASS heading fails" "$(evidence_of "$(fs "✅ PASS no-mistakes-backend: ❌ FAIL" "$head" "$other")" "$other")" "1 "
check "--evidence: a PASS block that shows a failed mark fails" "$(evidence_of "$(nm no-mistakes-frontend "✅ PASS" "**Verified at:** \`$head\`  ·  **Intent:** wide merge
| sign-in | ❌ |")")" "1 "
check "--evidence: a block it cannot read fails" "$(evidence_of "$(nm no-mistakes-frontend "PASSED" "")")" "1 "
check "--evidence: a head the PR moved off fails" "$(evidence_of "$(fe "$head")" | cut -c1; printf '%s\n' "$other" > "$FAKE/head"; evidence_of "$(fe "$head")" | cut -c1; printf '%s\n' "$head" > "$FAKE/head")" "0
1"
cp "$FAKE/body.evidence" "$FAKE/body"
check "a failing read fails the facts block too" "$(echo statuses > "$FAKE/gh_fail"; python3 "$D/facts.py" 7 --dry-run >/dev/null 2>&1; echo $?; rm -f "$FAKE/gh_fail")" "1"
check "a status passes only with success; a run waiting for approval is pending; the rest of the unlisted results are red" "$(PYTHONDONTWRITEBYTECODE=1 python3 - "$D/facts.py" <<'PY'
import importlib.util, sys
spec = importlib.util.spec_from_file_location("facts", sys.argv[1]); m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
rows = [("status", "neutral"), ("status", "error"), ("status", "failure"), ("check", "stale"), ("check", "startup_failure"),
        ("check", "action_required"), ("check", "timed_out"), ("workflow", "something_new"), ("check", "completed")]
print(" ".join(m.verdict([(kind, "n", result)]) for kind, result in rows), m.verdict([]))
PY
)" "red red red red red pending red red red green"
rm -f "$FAKE/checks" "$FAKE/workflows" "$FAKE/statuses"

printf '## Summary\n\nDoes the thing.\n\n<!-- Macroscope'"'"'s pull request summary starts here -->\nmacroscope\n<!-- Macroscope'"'"'s pull request summary ends here -->\n' > "$FAKE/body"
python3 "$D/facts.py" 7 >/dev/null
body=$(cat "$FAKE/body")
check "first write goes before the bots' summaries" "$(printf '%s\n' "$body" | grep -oE 'pr-facts:start|Macroscope.s pull request summary starts' | tr '\n' '|')" "pr-facts:start|Macroscope's pull request summary starts|"
check "the author's text stays" "$(printf '%s\n' "$body" | head -3 | tr '\n' '|')" "## Summary||Does the thing.|"
echo "| bytes | 201,000 |" > perf.md
python3 "$D/facts.py" 7 >/dev/null
check "a rerun replaces the block in place" "$(grep -c 'pr-facts:start' "$FAKE/body") $(grep -c '201,000' "$FAKE/body") $(grep -c '198,603' "$FAKE/body")" "1 1 0"
check "a rerun keeps the bots' summaries" "$(grep -c '^macroscope$' "$FAKE/body")" "1"
check "the review record sits in its own markers" "$(sed -n '/pr-facts:record:start/,/pr-facts:record:end/p' "$FAKE/body" | grep -c 'Review passes')" "1"
"$D/log.sh" --pass spec "$head" clean "$FAKE/body"
facts_before=$(sed -n '/pr-facts:start/,/pr-facts:record:start/p' "$FAKE/body")
check "a record-only refresh says so" "$(python3 "$D/facts.py" 7 --record-only)" "review record refreshed on PR #7 for ${head:0:8}"
check "it keeps every fact, measured ones included" "$(sed -n '/pr-facts:start/,/pr-facts:record:start/p' "$FAKE/body")" "$facts_before"
check "so Spec stays clean" "$("$D/log.sh" --check "$head" 7 | tail -1)" "Every required pass is clean on ${head:0:8} and its PR body."
check "and the record shows it" "$(sed -n '/pr-facts:record:start/,/pr-facts:record:end/p' "$FAKE/body" | grep -c 'Every required pass is clean')" "1"
printf '## Summary\n\nDoes the thing.\n' > "$FAKE/stale"
echo 1 > "$FAKE/clobbers"
check "a record-only refresh outruns a bot that drops the block" "$(python3 "$D/facts.py" 7 --record-only)" "review record refreshed on PR #7 for ${head:0:8} after 2 writes"
check "and puts the same facts back" "$(sed -n '/pr-facts:start/,/pr-facts:record:start/p' "$FAKE/body")" "$facts_before"
sed 's/201,000/205,000/' "$FAKE/body" > "$FAKE/stale"; echo 1 > "$FAKE/swap_on_read"
python3 "$D/facts.py" 7 --record-only >/dev/null
check "a record-only refresh describes the facts it keeps, when another writer changed them meanwhile" "$(sed -n '/pr-facts:record:start/,/pr-facts:record:end/p' "$FAKE/body" | grep -c 'STALE BODY') $("$D/log.sh" --check "$head" 7 | tail -1)" "1 Not clean on ${head:0:8}: spec"
rm -f "$FAKE/swap_on_read"
cp "$FAKE/body" "$FAKE/body.kept"
blk=$(sed -n '/^<!-- pr-facts:start -->$/,/^<!-- pr-facts:end -->$/p' "$FAKE/body")
printf '## Summary\n\nDoes the thing.\n\n## Facts\n\n%s\n\n## Merge Danger\n\nTwo-way.\n' "$blk" > "$FAKE/body"
"$D/log.sh" --pass spec "$head" clean "$FAKE/body"
printf '## Summary\n\nDoes the thing.\n\n## Facts\n\n## Merge Danger\n\nTwo-way.\n' > "$FAKE/stale"
echo 1 > "$FAKE/clobbers"
python3 "$D/facts.py" 7 --record-only >/dev/null
check "a retry that moves the block gets a record of the body it left" "$(sed -n '/pr-facts:record:start/,/pr-facts:record:end/p' "$FAKE/body" | grep -E '^(Every|Not clean)')" "$("$D/log.sh" --check "$head" 7 | tail -1)"
rm -f "$FAKE/clobbers"; mv "$FAKE/body.kept" "$FAKE/body"
python3 "$D/facts.py" 7 >/dev/null
check "a full refresh reruns the measured facts, so Spec goes round again" "$("$D/log.sh" --check "$head" 7 | tail -1)" "Not clean on ${head:0:8}: spec"
check "and the record it writes says so" "$(sed -n '/pr-facts:record:start/,/pr-facts:record:end/p' "$FAKE/body" | grep -c 'STALE BODY')" "1"
printf '## Summary\n\nDoes the thing.\n' > "$FAKE/stale"
echo 1 > "$FAKE/clobbers"
check "a bot's stale rewrite is outrun" "$(python3 "$D/facts.py" 7)" "facts block written to PR #7 for ${head:0:8} after 2 writes"
check "the bot's own section survives the retry" "$(grep -c 'rewritten from an old copy' "$FAKE/body")" "1"
echo 5 > "$FAKE/clobbers"
check "a body that keeps losing the block fails" "$(python3 "$D/facts.py" 7 >/dev/null 2>&1; echo $?)" "1"
printf '## Summary\n\nDoes the thing.\n\n<!-- pr-facts:start -->\nan older block\n<!-- pr-facts:record:start -->\nEvery required pass is clean\n<!-- pr-facts:record:end -->\n<!-- pr-facts:end -->\n' > "$FAKE/stale"
rm -f "$FAKE/clobbers"; echo 4 > "$FAKE/swap_on_read"
python3 "$D/facts.py" 7 >/dev/null
check "a bot's older copy between the two writes loses to the fresh facts" "$(grep -c 'an older block' "$FAKE/body") $(grep -c '^\*\*Checks:\*\* 6 on this head' "$FAKE/body") $([ "$(cat "$FAKE/swap_on_read")" -le 0 ] && echo served)" "0 1 served"
rm -f "$FAKE/swap_on_read"
echo 4 > "$FAKE/move_head_on_read"
check "a push between the two writes stops facts.py before it records the old head" "$(python3 "$D/facts.py" 7 2>&1 >/dev/null | grep -c "head moved to ffffffff") $(cat "$FAKE/move_head_on_read")" "1 0"
rm -f "$FAKE/move_head_on_read"; echo "$head" > "$FAKE/head"
echo 2 > "$FAKE/move_head_on_patch"
check "a push during the last write fails rather than leaving the old head's facts" "$(python3 "$D/facts.py" 7 2>&1 >/dev/null | grep -c "head moved to ffffffff")" "1"
echo "$head" > "$FAKE/head"; echo 1 > "$FAKE/move_head_on_patch"
check "and so does one during a record-only write" "$(python3 "$D/facts.py" 7 --record-only 2>&1 >/dev/null | grep -c "head moved to ffffffff")" "1"
rm -f "$FAKE/move_head_on_patch"; echo "$head" > "$FAKE/head"
echo 1 > "$FAKE/edit_after_read"
check "an edit made while the block is built stops the write instead of being overwritten" "$(python3 "$D/facts.py" 7 >/dev/null 2>&1; echo $?) $(grep -c "A person's edit" "$FAKE/body")" "1 1"
rm -f "$FAKE/edit_after_read"; sed -i.bak "/A person's edit/d" "$FAKE/body" && rm -f "$FAKE/body.bak"
printf '## Summary\n\nDoes an older thing.\n' > "$FAKE/stale"
echo 1 > "$FAKE/clobbers"
check "a stale copy of the author's text is refused, not written back" "$(python3 "$D/facts.py" 7 2>&1 >/dev/null | grep -c "own text changed")" "1"
rm "$FAKE/clobbers"
printf '## Summary\n\nDoes the thing.\n\n<!-- council:start -->\n| Voice | Tier |\n<!-- council:end -->\n' > "$FAKE/body"
printf '## Summary\n\nDoes the thing.\n' > "$FAKE/stale"
echo 1 > "$FAKE/clobbers"
check "a stale copy that drops a council table is refused, not written back" "$(python3 "$D/facts.py" 7 2>&1 >/dev/null | grep -c "own text changed")" "1"
printf '## Summary\r\n\r\nDoes the thing.\r\n\r\n<!-- council:start -->\r\n| Voice | Tier |\r\n<!-- council:end -->\r\n' > "$FAKE/body"
echo 1 > "$FAKE/clobbers"
check "and so is one whose description has Windows line endings" "$(python3 "$D/facts.py" 7 2>&1 >/dev/null | grep -c "own text changed")" "1"
printf '## Summary\n\nDoes the thing.\n\n<!-- no-mistakes-frontend:start -->\nPASS at abc1234\n<!-- no-mistakes-frontend:end -->\n' > "$FAKE/body"
sed 's/PASS at abc1234/FAIL at deadbee/' "$FAKE/body" > "$FAKE/stale"
echo 1 > "$FAKE/clobbers"
check "a stale copy that swaps a /no-mistakes verdict is refused, not written back" "$(python3 "$D/facts.py" 7 2>&1 >/dev/null | grep -c "own text changed")" "1"
rm "$FAKE/clobbers"
printf '## Summary\n\nNo block yet.\n' > "$FAKE/body"
check "a record-only refresh needs a block to refresh" "$(python3 "$D/facts.py" 7 --record-only 2>&1 >/dev/null | grep -c '^facts.py: .*run facts.py <pr> first')" "1"
printf 'text\n<!-- pr-facts:end -->\n<!-- pr-facts:start -->\n' > "$FAKE/body"
check "broken markers are refused, not guessed at" "$(python3 "$D/facts.py" 7 2>&1 >/dev/null | grep -c '^facts.py: the body.s facts markers are broken')" "1"

git switch -q -c trusted origin/main
printf '%s\n' '- facts: Trusted = run: printf from-the-default-branch' > docs/agents/pr-loop.md
git commit -q -am "the default branch's declaration" && git push -q origin trusted && git update-ref -d refs/remotes/origin/trusted
git switch -q feat/x && echo trusted > "$FAKE/default"
git config remote.origin.fetch +refs/heads/feat/x:refs/remotes/origin/feat/x && git update-ref -d refs/remotes/origin/main
trusted=$(python3 "$D/facts.py" 7 --dry-run)
check "a one-branch clone fetches the base and the default branch GitHub names, and facts come from the latter, not main or the head" "$(count "$trusted" '^from-the-default-branch$') $(count "$trusted" '^chromium ')" "1 0"
git switch -q --detach HEAD~1
cp "$FAKE/body" "$FAKE/body.before"
check "a checkout away from the PR head stops before writing" "$(python3 "$D/facts.py" 7 2>&1 >/dev/null | grep -c '^facts.py: the checkout is at .*, not the PR head'; cmp -s "$FAKE/body" "$FAKE/body.before" && echo unchanged)" "1
unchanged"
dry_exit=0; python3 "$D/facts.py" 7 --dry-run >"$HOME/dry.out" 2>"$HOME/dry.err" || dry_exit=$?
check "and a dry run there prints nothing and fails for the same reason" "$(wc -c <"$HOME/dry.out" | tr -d ' ') $dry_exit $(grep -c '^facts.py: the checkout is at .*, not the PR head' "$HOME/dry.err")" "0 1 1"
git switch -q -c bare origin/main && git rm -q docs/agents/pr-loop.md && git commit -q -m "no declaration" && git push -q origin bare
git switch -q --detach HEAD~1 && echo bare > "$FAKE/default"
bare_block=$(python3 "$D/facts.py" 7 --dry-run 2>&1)
check "a repo that declares no facts gets its block with no note, wherever the checkout is" "$(count "$bare_block" '^<!-- pr-facts:start -->$') $(count "$bare_block" 'not the PR head')" "1 0"
echo trusted > "$FAKE/default"
git switch -q feat/x

exit $fail
