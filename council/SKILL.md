---
name: council
description: Use to settle a design question (codexloop's design pause, a repo's limit on fixes to one class of defect, or when the user says council) or to make a PR's risk call (one-way or two-way door) for pr-loop's step 8.
---

# Council

Three read-only **voices**, one model from each of three providers, answer one question in parallel and in rounds. Two modes, each in its own file:

- **Decision mode** ([DECISION.md](DECISION.md)) settles a design question, and you are its fourth voice.
- **Risk mode** ([RISK.md](RISK.md)) makes the door calls on a PR's final head and turns them into a risk call: merge, or ask the user.

## Voices

Each voice is pinned to its target below and briefed to change nothing; the owner has approved Fable as a council voice in both modes:

| voice | `delegate_task` `target` |
|---|---|
| GPT | `{"providerInstanceId":"codex","model":"gpt-6.3-astra","options":{"reasoningEffort":"high"}}` |
| Fable | `{"providerInstanceId":"claudeAgent","model":"claude-fable-5-2"}` |
| Gemini | `{"providerInstanceId":"antigravity","model":"gemini-4-neon","options":{"thought_level":"high"}}` |

- **Your own provider's voice** is your native subagent, inside T3 and out: from Claude, an `Agent` with `model: fable`, in the foreground; from Codex, a `spawn_agent` child pinned to `gpt-6.3-astra` at high reasoning with `fork_turns:"none"`, so it sees only its brief, then its wait.
- **Inside T3, the other two** are each a `delegate_task` with the target above, `role:"review"`, `isolation:"shared"` and `mode:"async"`.
- **Outside T3, the other two** run where the harness reaches them: from Claude Code, GPT through the openai-codex plugin's companion `task` without `--write`, with `--model gpt-6.3-astra` and `--background`; from the Codex CLI, Fable through `/Users/<you>/.codex/bin/claude-read claude-fable-5-2 "<brief>" <dir>`, which can only read files, so write the diff to a patch file in `<dir>` first and point the brief at it. Gemini has no transport outside T3; record it `no answer: no transport`.

A voice sees only its brief, so the brief carries the whole question: the repo path and head SHA, the diff (its command, or its patch file), the ticket, the settled decisions (`~/.claude/skills/recap-pr/log.sh --pins`), the files to read, the mode's question and answer format, and "Change nothing in the repo; answer in your final message."

## A round

1. In decision mode, write your own position first, before any voice can answer, so theirs don't anchor it.
2. Dispatch the three voices at once: the background ones first, then your native one. A round's deadline is 30 minutes from dispatch, and its wait follows `~/.agents/skills/pr-loop/COMMENTS.md`, **Waits**.
3. As each answer lands, check every fact it relies on against the code: read the file, run the command. Mark each claim `verified` or `false: <what the code shows>`. An answer whose conclusion rests on a false claim counts as `no answer: rests on <the claim>`. Edit nothing in the repo until the round ends.
4. A voice that fails before the deadline is dispatched once more if time remains. At the deadline, stop what is still running with the tool that started it (`task_cancel` for a `delegate_task`, the native tool's own stop for a native child) and record each voice without an answer as `no answer: <reason>`.

Done when every voice has answered or is `no answer`, every claim in the answers is marked, and `git status` shows no change a voice made.

## Recording

- **Decision log.** One row per council once its outcome is settled, by `~/.claude/skills/recap-pr/LEDGER.md`: `phase council`, `source council`, `asked` as LEDGER.md says (`yes` when the user or the ticket called the council), the outcome as `decision`, each voice's position, or its door and blast radius, in a few words as `why`, evidence `head <sha>, rounds <n>`, and result `accepted`, or `open` for a decision left to the user. A risk call is `accepted` whether it says merge or ask: an ask's question lives in pr-loop step 8's question and hand-back, not in the PR's open questions.
- **PR description.** Each council adds a table under a `## Council` heading between `<!-- council:start -->` and `<!-- council:end -->`, newest last, editing the body as `/pr`'s **Editing the body** says, so a bot writing back an older copy doesn't drop the table unseen; `log.sh` leaves that block out of the body hash, so adding a table never stales Spec's read. Write `no answer` for a voice that gave none; every cell comes from an answer. A council held before the PR exists goes into the body when the PR opens.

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

Risk call on 1a2b3c4 · merge, contained (all two-way)

| Voice | Door | Why | Blast radius |
| --- | --- | --- | --- |
| GPT 6.3 Astra | two-way | a revert restores the old retry timing; nothing is stored | contained: upload retries |
| Fable 5.2 | two-way | no stored data changes shape | contained: upload retries |
| Gemini 4 Neon | two-way | only in-memory retry state changes | contained: users see upload failures sooner |
| Running agent | two-way | the diff writes nothing outside the request | contained: upload retries |
<!-- council:end -->
```
