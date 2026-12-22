---
name: council
description: Council of three models from three providers, read-only, in parallel. Use to settle a design question (codexloop's design pause, a repo's limit on fixes to one class of defect, or when the user says council) or to rate a PR's merge risk for pr-loop's step 8.
---

# Council

Three read-only **voices**, one model from each of three providers, answer one question in parallel and in rounds. Two modes, each in its own file:

- **Decision mode** ([DECISION.md](DECISION.md)) settles a design question, and you are its fourth voice.
- **Risk mode** ([RISK.md](RISK.md)) rates a PR's final head low, medium or high.

## Voices

Each voice is pinned as CLAUDE.md, **Picking the right models**, pins it:

| voice | inside T3: `delegate_task` `target` |
|---|---|
| GPT | `{"providerInstanceId":"codex","model":"gpt-6.3-astra","options":{"reasoningEffort":"high"}}` |
| Fable | `{"providerInstanceId":"claudeAgent","model":"claude-fable-5-2"}` |
| Gemini | `{"providerInstanceId":"antigravity","model":"gemini-4-neon","options":{"thought_level":"high"}}` |

Inside T3 each is a `delegate_task` with `role:"review"` and `isolation:"shared"`. Outside T3 a voice runs where the harness reaches it: in Claude Code, GPT through the openai-codex plugin's companion `task` without `--write`, with `--model gpt-6.3-astra` and `--background`, and Fable as an `Agent` subagent with `model: fable`; in the Codex CLI, GPT as a `spawn_agent` child pinned to `gpt-6.3-astra` at high reasoning, and Fable through `/Users/<you>/.codex/bin/claude-read claude-fable-5-2 "<brief>"`. Gemini has no transport outside T3; record it `no answer: no transport`.

A voice sees only its brief, so the brief carries the whole question: the repo path and head SHA, the diff command, the ticket, the settled decisions (`~/.claude/skills/recap-pr/log.sh --pins`), the files to read, the mode's question and answer format, and "Change nothing in the repo; answer in your final message."

## A round

1. Dispatch the three voices at once (inside T3, three `delegate_task` calls in one turn, `mode:"async"`). A round's deadline is 30 minutes, and its wait follows `~/.agents/skills/pr-loop/COMMENTS.md`, **Waits**.
2. In decision mode, write your own position while they run, before reading theirs, so theirs don't anchor it.
3. As each answer lands, check every fact it relies on against the code: read the file, run the command. Mark each claim `verified` or `false: <what the code shows>`. Edit nothing in the repo until the round ends.
4. A voice that fails or passes the deadline (`task_cancel` it inside T3) is dispatched once more within the round; failing again, it is `no answer: <reason>`.

Done when every voice has answered or is `no answer`, and every claim in the answers is marked.

## Recording

- **Decision log.** One row per council once its outcome is settled, by `~/.claude/skills/recap-pr/LEDGER.md`: `phase council`, `source council`, `asked yes` when the user called the council and `no` otherwise, the outcome as `decision`, each voice's position or tier in a few words as `why`, evidence `head <sha>, rounds <n>`, and result `accepted`, or `open` for one left to the user.
- **PR description.** Each council adds a table under a `## Council` heading between `<!-- council:start -->` and `<!-- council:end -->`, newest last; `log.sh` leaves that block out of the body hash, so adding a table never stales Spec's read. Write `no answer` for a voice that gave none; every cell comes from an answer. A council held before the PR exists goes into the body when the PR opens.

```markdown
<!-- council:start -->
## Council

Design pause on the upload queue · 2 rounds · consensus

| Voice | Round 1 | Round 2 |
| --- | --- | --- |
| GPT 6.3 Astra | drop the retry state; one queue | agrees |
| Fable 5.2 | keep retries, cap at 3 | one queue, no retries |
| Gemini 4 Neon | one queue | agrees |
| Running agent | one queue | agrees |

Risk on 1a2b3c4 · tier medium (median)

| Voice | Tier | Reason |
| --- | --- | --- |
| GPT 6.3 Astra | medium | changes when uploads retry; a revert restores it |
| Fable 5.2 | low | no stored data changes shape |
| Gemini 4 Neon | medium | users see failures sooner |
<!-- council:end -->
```
