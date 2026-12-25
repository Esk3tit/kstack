---
description: Loop a review from the other model family (Codex from Claude Code, Claude Opus 5.6 from Codex) and fixes on the current PR/branch until no findings remain
argument-hint: [--max-iterations N] [--until-converged|--until-clean] [--model MODEL] [--base BRANCH] [--scope auto|working-tree|branch]
---

# /codexloop

Inside T3 Code (CLAUDE.md, **Inside T3 Code**) the reviewer is a delegated child (**Inside T3 Code** below); the two CLI transports after it apply outside T3.

## Purpose
Have a reviewer from the **other model family** review the current PR or branch, then fix any **real** findings it reports. Repeat until the reviewer returns no substantive findings (or the max iteration cap is hit). The loop is the same in every harness; only the reviewer call differs.

**Scope of review:** findings **worth fixing**, as `~/.agents/skills/pr-loop/TRIAGE.md` defines them.

**Your role:** you are the human-in-the-loop reviewer of the reviewer. Triage each finding yourself, however confident it sounds, and keep the diffs clean and simple, with no extra explanatory comments.

## Reviewer — the other model family

Pick by the harness you are running in. Every reviewer returns the same JSON, `{verdict, summary, findings[]}` with `verdict` `"approve"` when `findings` is empty and `"needs-attention"` otherwise, each finding `{severity, title, body, file, line_start, line_end, recommendation}`, written to `review.json` (under `R`, or in Codex under the directory `claude-review` prints) as `{"result": <that object>}` or `{"parseError": ...}`, so the steps below are the same for every one. `R` is a fresh directory per round, so a stale review never reads as the new one and parallel loops in sibling repos never share files:
```bash
mktemp -d "/tmp/codexloop-$(basename "$(git rev-parse --show-toplevel)").XXXXXX"
```
Use the printed path as `R` for the whole round. Shell variables do not survive between shell calls in either harness: write `COMPANION`, `R`, `SCOPE`, `BASE` and `MODEL` into each command as literals, and run step 2b's `FOCUS`/`PINS`/`REJECTED` lines in the same shell as the companion call in Claude Code, or as step 1's `printf` into `focus.txt` in Codex. A round runs for at most 30 minutes, which can outlast the shell timeout: inside T3, a timer marks the limit (below); outside T3, in Claude Code, launch it from a background shell with that timeout and wait for that shell to exit; in the Codex CLI, run it in the foreground with that timeout. `$SCOPE` is this round's target, resolved per preflight: `branch` or `working-tree` (an explicit `--scope` holds for every round).

### Inside T3 Code: a delegated review

- **Reviewer:** a new `delegate_task` each round: `role:"review"`, `isolation:"shared"`, `target` the other family's model as CLAUDE.md pins it (GPT-6.3 Astra at high reasoning from Claude; `claude-opus-5-6` from Codex). There is no ready check: a target T3 rejects is `STATUS=FAIL ERROR="reviewer unavailable: <its message>"`. Rounds run one at a time.
- **Brief**, the child's whole context: the repo path and head SHA; the round's diff command (whole PR: `git diff <merge-base>` under `auto`, `git diff <merge-base> HEAD` under `--scope branch`; fixes: `git diff <last reviewed head> HEAD`; working tree: `git diff HEAD`), plus, under `auto` and working tree, the untracked files to read (`git ls-files --others --exclude-standard`); step 2b's focus text with the round's lines from **Round scope**; the JSON contract above; and "Review only; change nothing in the repo. Write your review to `<R>/review.json` as `{"result": {...}}` whose `findings` is an array, empty when you reviewed the whole scope and found none; if you could not finish the review, write `{"parseError": "<why>"}` instead."
- **Dispatch:** run this subsection's git commands from the checkout root (`git rev-parse --show-toplevel`). Before the call, save the checkout's fingerprint: `{ git rev-parse HEAD; git ls-files --stage -z; git diff HEAD --binary; git ls-files -o --exclude-standard -z | xargs -0 shasum --; } | shasum > <R>/before`. Once `delegate_task` returns, log the round's one dispatch row with the task id in its evidence (`head <sha>, <scope>, task <id>`), then, if it returned a finished task, go straight to **On completion**; otherwise set the round's limit as a one-time `schedule_task` bound to this thread, 30 minutes out, naming the task id, and end the turn.
- **Stale wakes:** a completion or a limit timer acts only for the round's latest task while that round has neither a round row nor a dropped row; otherwise it changes nothing.
- **On completion:** a task that did not complete, or a fingerprint that differs from `<R>/before`, is a failed review (`STATUS=FAIL ERROR="review failed: <reason>"`), with the files left as they are for inspection; otherwise step 2c parses `<R>`. Delete the round's timer. Step 2c's one retry logs this round dropped and dispatches the retry as the next round, with the same scope.
- **At the limit:** `task_cancel` the task: one it reports completed is handled as on completion; any other is logged dropped (**Round rows**) once its fingerprint matches `<R>/before`; a changed one fails the review as on completion.

### In Claude Code: Codex, through the openai-codex plugin

Drive Codex **only through the plugin's companion runtime** (`scripts/codex-companion.mjs`), never `codex exec` / `codex exec review`. Its **`adversarial-review`** subcommand (the engine behind `/codex:adversarial-review` and the stop-time review gate) returns the JSON above and **accepts focus text**, so this command's review scope steers it. Resolve the companion once (`CLAUDE_PLUGIN_ROOT` is usually unset for a user command, so fall back to the plugin cache, newest version wins):
```bash
COMPANION="${CLAUDE_PLUGIN_ROOT:+$CLAUDE_PLUGIN_ROOT/scripts/codex-companion.mjs}"
if [ -z "$COMPANION" ] || [ ! -f "$COMPANION" ]; then
  COMPANION=$(ls -1 "$HOME"/.claude/plugins/cache/openai-codex/codex/*/scripts/codex-companion.mjs 2>/dev/null | sort -V | tail -1)
fi
[ -n "$COMPANION" ] && [ -f "$COMPANION" ] || { echo 'STATUS=FAIL ERROR="openai-codex plugin not found — install it (/plugin install codex@openai-codex) and run /codex:setup"'; exit 0; }
```
- **Ready check:** `node "$COMPANION" setup --json` must show `.ready === true` and `.auth.loggedIn === true`; otherwise `STATUS=FAIL ERROR="Codex not ready — run /codex:setup"` (do not improvise an auth flow).
- **Model:** the model `CLAUDE.md` names for Codex reviews; always pass it.
- **Review call** (the companion gathers the diff from git itself; it prints `{"result": ...}` with `--json` and exits non-zero on failure):
  ```bash
  node "$COMPANION" adversarial-review --scope "$SCOPE" ${BASE:+--base "origin/$BASE"} --model "$MODEL" --json "$FOCUS" \
    > "$R/review.json" 2>"$R/review.err"
  ```

### In the Codex CLI: Claude Opus 5.6, through `claude-review`

`claude -p` needs the network and the user's Claude login, so it must run outside the sandbox, and Codex's allow rules only match a plain command. So the Claude call lives in one script, `~/.codex/bin/claude-review` (a copy of kstack `codex/bin/`), allowed by a rule on its absolute path; it runs no git, so the review itself runs nothing from the reviewed repo unsandboxed. Codex runs every command in a fresh shell: write `R`, `BASE` and the focus text into each command as literal values, and run both steps below from the repo root (`git rev-parse --show-toplevel`), which the wrapper hands Claude.

- **Ready check:** `/Users/<you>/.codex/bin/claude-read claude-opus-5-6 "reply ok"` answers; otherwise `STATUS=FAIL ERROR="claude unavailable: <its error>"`.
- **Model:** `claude-opus-5-6`.
- **Review call.**
  1. In the sandbox, write the diff and the focus text. The default diff is the working tree against the merge-base, so committed fixes and any uncommitted work stay in review together; an explicit `--scope` narrows it. A failed `git diff` fails the round; the focus file spares the pins any shell quoting:
     ```bash
     MB=$(git merge-base "origin/$BASE" HEAD)
     git diff "$MB" > "$R/diff.patch"      # default (auto); --scope branch: git diff "$MB" HEAD; --scope working-tree: git diff HEAD
     git ls-files --others --exclude-standard --full-name :/ | sed 's/^/New file, not in the diff; read it: /' >> "$R/diff.patch"   # skip for --scope branch
     printf '%s' "$FOCUS" > "$R/focus.txt"
     ```
  2. Review it, as a plain command (no pipe, redirect or variable assignment, so the rule matches) with `$HOME` written out:
     ```bash
     /Users/<you>/.codex/bin/claude-review /tmp/codexloop-<repo>.XXXXXX claude-opus-5-6
     ```
  It prints the directory holding `review.json` (under `~/.cache`, out of the sandbox's reach); step 2c parses that directory instead of `R`. It reports every failure, including its stderr, as `parseError`.

## Contract
**Inputs:**
- `--max-iterations N` — safety cap on loop count (default: 5)
- `--until-converged` — no iteration cap; each round reviews the whole PR or only the fixes since the last round, and the loop ends as **Round scope** (below) says. Commits stay local until the loop converges, then step 4 pushes that head once, because bots and CI run on every push and bots bill per run. `/pr-loop` runs this mode first and last on a branch.
- `--until-clean` — every `--until-converged` rule below, except that the first settled round ends the loop and records no pass. It is for the fixes that land in between: each is read as it lands, and the whole PR is confirmed once, at the end.
- `--model MODEL` — reviewer model (default: the one its Reviewer section names)
- `--base BRANCH` — base branch to diff against (default: auto-detect `master` or `main`)
- `--scope auto|working-tree|branch` — review target (default: `auto`: branch when it has commits beyond base, else working-tree)

**Outputs:** `STATUS=<CLEAN|MAX_ITERATIONS|PAUSED|FAIL> ITERATIONS=<N> FINDINGS_REMAINING=<N> [ERROR="..."]`

## Round scope (`--until-converged` and `--until-clean`; round rows in every mode)

The loop ends on two **settled** rounds in a row, the second over the whole PR: each fix to a serious finding gets a look aimed at it, and unchanged code is not re-read after every one-line fix. A round is settled when it is clean or minor. A round is **clean** when it commits nothing: zero findings, or every finding rejected or left `open` for the user (a flip-flop is one more rejected finding, surfaced to the user). A round is **minor** when it commits fixes and every finding it accepted is `medium` or `low`, by the higher of the reviewer's severity and your own triage; one accepted `high` or `critical` finding, a summary that says `WHOLE_PR`, or a council's change committed as the round's fix makes it a fixing round. Minor fixes are committed and pass step 2d's verification, and no round starts for them alone: the next round due for another reason covers them. Under `--until-converged` a settled round never exits by itself; the rules below pick the next round or declare convergence. Without `--until-converged` or `--until-clean`, a minor round exits `STATUS=CLEAN` once its fixes are committed. (A `--scope working-tree` run reviews the working tree every round and converges on two settled rounds in a row.)

A branch-scope round reviews one of two scopes:

- **Whole PR:** the branch against its merge-base with `origin/<base>`. Its focus text also says what the change is for (its ticket, or a summary of the branch), so the reviewer can tell when the code doesn't do it.
- **Fixes:** only the commits since the last reviewed head. In Claude Code, the review call passes `--base <last reviewed head>` in place of `origin/<base>`; in Codex, the round's diff is `git diff <last reviewed head> HEAD`. The focus text adds, for each finding those commits fix, `Fixed since the last round: <title> (<file>:<line>), <the fix in one line>.`, then: `Check that each fix resolves its finding and breaks nothing the change reaches; read whole files, callers and tests, and report a defect wherever the change reaches. If the change needs the whole PR reviewed again, put WHOLE_PR in your summary.`

**Round rows.** In every mode, a round logs two decision-log rows, each with `phase codexloop`, `source me`, `asked yes`, a `why` naming what the round is for (the first round, fixes to review, a whole-PR pass), `prod_delta none` and result `accepted`: a dispatch row as it starts, and a round row once it is finished (its findings triaged, any accepted fix committed). The dispatch row's decision is `round <n> dispatched on <branch>`, its evidence `head <sha>, <whole-PR, fixes or working-tree>`. The round row's decision is `round <n> (<whole-PR, fixes or working-tree>) on <branch>: <k> findings, <a> accepted, <clean, minor or fixed>` (plus `, reviewer asks whole-PR next` when its summary said `WHOLE_PR`), its evidence `head <sha the review ran on, before this round's fixes>, merge-base <sha>`, plus `, minor fixes <sha of their commit>` on a minor round. A round that ends without a review (the reviewer failed, or its run was lost) logs `round <n> dropped on <branch>` in place of a round row, with the reason as `why`.

- `~/.claude/skills/recap-pr/log.sh --rounds` prints the branch's last two round rows, oldest first, then `next round <n>`: the last round row holds the **last reviewed head**, and survives a compacted context. Rounds are numbered per branch across every run, so a new round takes that `<n>`. It reads only this repo's and this branch's rows, since sibling repos and branches sharing a ticket can share one log; a round row without a branch counts for nothing.
- It exits 1, naming the round, while a dispatched round has neither a round row nor a dropped row: that round is still pending or untriaged. Wait for its review until the round limit in **Reviewer**; then triage it and log its round row, or cancel its job when it is still known (`/codex:cancel` in Claude Code, `task_cancel` inside T3) and log it dropped. A round whose job this turn cannot reach is logged dropped at once.
- A run starts with a whole-PR round unless the branch already has a round row; then it picks up from that row.

Take the next round's scope from the first rule that applies:

1. The branch took in base changes since the last reviewed head (`git merge-base origin/<base> HEAD` differs from the logged one, or `git merge-base --is-ancestor <last reviewed head> HEAD` fails) → whole PR, since a fixes diff would carry the base's changes.
2. HEAD has commits since the last reviewed head, other than the minor-fixes commit the last round row names → fixes, unless the last round row says `reviewer asks whole-PR next` or `git diff <last reviewed head> HEAD` is empty (an empty commit, or a fix and its revert), which take a whole-PR round instead.
3. The last round row is settled at this head: `clean` here, or `minor` with its fixes commit here. Under `--until-clean`, exit `STATUS=CLEAN`. Otherwise, when that row is a whole-PR round and the round row before it is settled at the head that round reviewed, the loop has converged: record the pass (`~/.claude/skills/recap-pr/log.sh --pass codexloop <head> clean`) and exit `STATUS=CLEAN` (on a re-run, `ITERATIONS=0`, and step 4 pushes only what the remote lacks). Otherwise → whole PR.

### Design pause

Five rounds that committed fixes, clustered in one area, say the design is edge-case-prone: the next move is a design that removes the cause, which the council chooses, and the user hears only what the council leaves to them. A repo's limit on fixes to one class of defect, when it trips, goes the same way as a cluster worth fixing, in every mode; tripped inside a round (step 2d), its change is that round's fix, committed in step 2e and logged before the pause row. A **pause row** is a decision-log row whose decision starts `design pause`, with a round row's other fields.

1. Read the branch's last pause row. While its result is `open`, only a reply the user gave after it lets the run go on: carry out and commit any change the reply asks for, unless a commit made after the open row already holds it, and only then log the reply as a pause row with source `you`, decision `design pause answered on <branch>: <the answer>` and result `accepted`, so **Round scope's** rules review the change. With no reply, exit `STATUS=PAUSED`.
2. Count the branch's round rows that say `fixed` or `minor`, from its last `accepted` pause row, or else from its first round row. With fewer than five, the round starts.
3. At five or more, lay those rounds' accepted findings side by side. They cluster when most are edge cases of the same state, flow or component. The pause row's decision is `design pause after round <n> on <branch>: <the area>`.
   - **No cluster:** log the row with result `accepted`, and the round starts.
   - **A cluster that isn't worth fixing** when you triage it as one finding (`~/.agents/skills/pr-loop/TRIAGE.md`), such as cases of a feature nobody plans to turn on: log the row with result `accepted` and the step and fact that settled it, and the round starts. Its later findings are rejected the same way while that fact holds.
   - **A cluster worth fixing:** propose a design that removes its cause, such as a simpler design without the state the cases come from, and put it to the council's decision mode (`~/.agents/skills/council/DECISION.md`). Left to the user, log the row `open`, exit `STATUS=PAUSED` and bring them the council's question and table; otherwise commit the design or the stopgap it named, log the row `accepted` with the design or the follow-up issue, and pick the round again by the rules above.

Done when the round has started or the run has exited `PAUSED`.

## Instructions

1. **Preflight — validate environment and inputs:**
   - Pick the reviewer for this harness and run its ready check, if it has one.
   - Determine base branch: explicit `--base` arg wins; otherwise auto-detect via `git symbolic-ref refs/remotes/origin/HEAD` (falls back to `master` then `main`). Confirm it exists.
   - Parse optional `--max-iterations` (default 5), `--model` (default: the reviewer's), and `--scope` (default `auto`).
   - Determine the review target:
     - On a PR branch with an open PR → branch scope against `origin/<baseRefName>` (from `gh pr view --json baseRefName`).
     - Branch has commits beyond base → branch scope against `origin/<base>`.
     - Only uncommitted working-tree changes → working-tree scope. Resolve the target again each round, staying in working-tree scope while uncommitted changes remain; move to branch scope once the tree is clean.
   - Report the reviewer, model, and review target to the user before starting the loop.

2. **Loop: review → fix → repeat.**
   For each iteration (1..max-iterations):

   **a. Refresh the base ref:**
   ```bash
   git fetch origin <base> --quiet
   ```

   Confirm `~/.claude/skills/recap-pr/log.sh --rounds` exits 0 (on exit 1, settle the round it names, **Round rows**) and take this round's number from its `next round`. First, in every mode, run the **Design pause** check's step 1 (Round scope), which may exit `PAUSED`. Then, under `--until-converged`, pick this iteration's round scope, which may end the loop, and run the check's steps 2 and 3 when it picks a round. Then log the round's dispatch row (**Round rows**); inside T3, log it once `delegate_task` returns the task id (**Inside T3 Code**).

   **b. Run the review call** from the Reviewer section with this focus text, plus, under `--until-converged`, the round's scope and focus lines from **Round scope**:
   ```bash
   FOCUS="Review for defects worth fixing, by the triage rules below, which the author applies to your findings. In each finding, name the path that reaches it (step 1), who or what takes it, and the harm. Report a grave harm whose path you could not confirm, saying so. $(cat ~/.agents/skills/pr-loop/TRIAGE.md)"
   PINS=$(~/.claude/skills/recap-pr/log.sh --pins)  # the user's settled decisions; /pr-loop puts RECAP_PIN_KEYS='<keys>' in front
   [ -n "$PINS" ] && FOCUS="$FOCUS Settled decisions (do not re-open; report only defects within them): $PINS"
   REJECTED=$(~/.claude/skills/recap-pr/log.sh --rejected)  # earlier rounds' rejected findings, by ID
   [ -n "$REJECTED" ] && FOCUS="$FOCUS Rejected in earlier rounds (settled; reopen one only with new evidence, giving its ID and the evidence): $REJECTED"
   ```
   In Claude Code, if the companion exits non-zero **and** the JSON is missing/empty (or `$R/review.err` shows an auth/network failure), treat the reviewer as failed — `STATUS=FAIL ERROR="review failed: <reason>"`, never CLEAN. In Codex, `claude-review` reports those failures as `parseError`, handled in 2c.

   **c. Parse the structured findings** (extract compactly with node so raw JSON stays out of context):
   ```bash
   node -e '
   const o=[];
   try{(()=>{
   const j=JSON.parse(require("fs").readFileSync(process.argv[1]+"/review.json","utf8"));
   const r=j&&j.result;
   if(j&&j.parseError&&!r){o.push("PARSE_ERROR: "+j.parseError);return;}
   if(!r||!Array.isArray(r.findings)){o.push("PARSE_ERROR: no findings array: "+String((r&&r.summary)||"no result"));return;}
   const f=r.findings;
   if(!f.length&&r.verdict!=="approve"){o.push("PARSE_ERROR: nothing reviewed: "+String(r.summary||"no result"));return;}
   const rank={critical:0,high:1,medium:2,low:3};
   o.push("VERDICT: "+(r.verdict||"n/a"),"COUNT: "+f.length,"SUMMARY: "+String(r.summary||"").replace(/\s+/g," "));
   f.sort((a,b)=>(rank[a.severity]??3)-(rank[b.severity]??3)).forEach(x=>{
     o.push(`- [${x.severity}] ${x.title} (${x.file}:${x.line_start||"?"})`);
     if(x.body)o.push("  "+String(x.body).replace(/\s+/g," "));
     if(x.recommendation)o.push("  rec: "+String(x.recommendation).replace(/\s+/g," "));
   });
   })();}catch(e){o.length=0;o.push("PARSE_ERROR: unreadable review: "+String(e&&e.message).split("\n")[0]);}
   console.log(o.join("\n"));' "<the round's R path>"
   ```
   - **CLEAN detection:** `COUNT: 0` (empty `findings`) → print `STATUS=CLEAN ITERATIONS=<n>` and exit the loop. Under `--until-converged`: a clean round (Round scope); log its round row before the next iteration.
   - **PARSE_ERROR:** the review is missing or unparseable, has no `findings` array, or its empty list comes without an `approve`, so the reviewer read nothing. Retry it once, in a fresh `R`; if it still fails, `STATUS=FAIL ERROR="<the PARSE_ERROR line>"`.
   - Otherwise list the findings to the user (severity, `file:line`, issue) and proceed to 2d.

   **d. Triage, then fix:**
   - **Triage every finding** by `~/.agents/skills/pr-loop/TRIAGE.md`: fix what it finds worth fixing, log `open` what it leaves to the user, and reject the rest at the step that settled it.
   - **Watch for flip-flopping across iterations.** If the reviewer now suggests reverting or contradicting a change it (or a prior iteration) requested, STOP. Do not apply it. Treat flip-flop as a signal the loop has converged — exit with `STATUS=CLEAN` and surface the contradiction to the user. Under `--until-converged`: reject it as one more finding and surface it (Round scope). Cross-check each new finding against every round's `codexloop` rows on this branch in the decision log.
   - **Log every finding**, accepted or rejected, as one decision-log row (`phase codexloop`, `source codex` or `claude`, `asked no`; format in LEDGER.md) whose decision starts `F<round>.<k> on <branch>: <title>`: its ID names the round that first raised it and its place in that round's list. A finding that repeats an earlier one keeps that one's ID; one that repeats a rejected ID without new evidence is rejected again under it, and one with new evidence is judged afresh under it. The user audits these rows with `/recap-pr` before merge.
   - For findings you accept, read the referenced file and apply the **smallest correct fix** (prefer Edit over Write), wording a fix to text an agent follows by `~/.agents/skills/writing-for-agents/SKILL.md` from the finding's substance rather than the reviewer's phrasing. Do NOT blindly apply the reviewer's `recommendation` — verify against the actual code and reject if wrong or out of scope.
   - **Optional escalation (from Claude):** for a genuinely hard finding that needs deep multi-file debugging (not a smallest-fix), you may subcontract that one fix to Codex on CLAUDE.md's implementation model, then review its diff before staging. Inside T3, for the thread's own repo, it is a `delegate_task` with `isolation:"worktree"`, which starts from HEAD without this iteration's uncommitted edits, so give it a finding those edits don't touch and apply its commit with `git cherry-pick --no-commit`; outside T3 it is the plugin's rescue primitive, `node "$COMPANION" task --write --model "<model>" "<tight fix prompt>"` (equivalent to `/codex:rescue`). Default remains: you apply the fix.
   - **Keep it clean.** Do not leave explanatory comments about the fix, the finding, or the iteration. No "// addressed in codexloop" markers, no narrating-what-the-code-does comments. Only add a comment if a genuinely non-obvious invariant requires it.
   - Run fast verification after fixes using repo-appropriate commands (e.g., `make lint`, `pnpm run lint`, `npm run lint`, and relevant `pytest`/`vitest`/`playwright` if test files changed).

   **e. Commit fixes:**
   - Stage only files you changed (never `git add -A`).
   - Conventional commit whose subject says what the fix changed, in the repo's own scope (`fix(api): keep the newest retry token instead of the first`), one commit per iteration.
   - If every finding this iteration was rejected or left `open` for the user, exit with `STATUS=CLEAN` instead of committing — the loop has converged. Under `--until-converged`: a clean round (Round scope).
   - Keep commits local until the loop exits CLEAN (step 4). Under `--until-converged` on a draft PR opened so CI can judge the change, also push a commit whose next step needs CI's answer; review bots can bill for that push too.
   - Then log the round row (**Round rows**) before the next iteration.

3. **Exit conditions:** an exit after a round's dispatch row first logs that round's row, or its dropped row (**Round rows**).
   - `STATUS=CLEAN` — the reviewer returned zero findings, every remaining finding was rejected or left `open` for the user, or the round was minor and its fixes are committed. Under `--until-converged`: Round scope rule 3's convergence.
   - `STATUS=MAX_ITERATIONS` — hit cap with real findings remaining; print remaining findings for human review and DO NOT push.
   - `STATUS=PAUSED` — the **Design pause** check, or a repo's fix limit the council left to the user, stopped the run; DO NOT push.
   - `STATUS=FAIL ERROR="..."` — reviewer error (non-zero exit with no review output / auth failure / unparseable review), lint/test failure, or merge conflict; DO NOT push.

4. **Post-loop push (only on `STATUS=CLEAN`):**
   - Confirm current branch is not `master`/`main` (abort push if it is).
   - Confirm commits exist beyond the base: `git log origin/<base>..HEAD --oneline` is non-empty.
   - Wait out any final-pass review still running on the PR, until it lands or its deadline passes (in `~/.agents/skills/pr-loop/`, TAIL.md's **The final pass** and COMMENTS.md's **Waits**): a push cancels it. Inside T3 this wait runs to the latest of those deadlines even when the reviews land sooner, since a pass holds no PR watch: a one-time `schedule_task` at that time, whose wake resumes this push.
   - Push the current branch with upstream tracking: `git push -u origin HEAD`.
   - Never force-push. If the remote has diverged, STOP and surface the conflict to the user instead.
   - If an open PR exists for this branch, print its URL (`gh pr view --json url -q .url`).

5. **Final summary:**
   - Print each of this branch's findings still `open`: its question, and the harm if nothing is done.
   - Print iteration count, total findings addressed (by severity), files touched, push status, and current git status.
   - If pushed: print the remote URL and any associated PR URL.

## Constraints
- **The reviewer is always the other model family** — inside T3 a delegated child on that family's model; outside T3, Codex through the plugin companion from Claude Code, Claude Opus 5.6 through `claude-review` from the Codex CLI. Never review your own family's work.
- **Findings come as structured JSON** — parse `result.findings` (severity/title/body/file/line_start/recommendation); an approved review with an empty array = CLEAN. Never scrape prose and never treat a parse failure as CLEAN.
- **Detect flip-flops** — if the reviewer contradicts a prior iteration's change (suggesting to revert or invert it), STOP and exit CLEAN (under `--until-converged`, reject it as one more finding; Round scope). The decision log's `codexloop` rows are the history to cross-check.
- **No explanatory comments** — keep diffs clean. No "// per review" or narrative comments. Comments only for non-obvious invariants.
- **Push only on CLEAN exit** (plus step 2e's draft PR push) — never push mid-loop otherwise, never push on MAX_ITERATIONS or FAIL, never push to `master`/`main`, never force-push.
- **Never skip hooks** (no `--no-verify`).
- **Hard cap** iterations via `--max-iterations` to prevent infinite loops on flaky findings, unless `--until-converged` was passed; its Round scope convergence ends the loop instead.
- **Do not rewrite/amend existing commits** — always create new commits per iteration.
- **Fail closed** on a reviewer failure (non-zero exit with empty review output, auth/network error, or unparseable review) rather than guessing — never treat a failed run as CLEAN.
- Idempotent re-entry: if re-run after a clean pass, loop exits immediately with `STATUS=CLEAN ITERATIONS=0` (no push needed; already up to date). Under `--until-converged`, Round scope's rules decide instead.
