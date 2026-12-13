# Running a Fable pass

Read this when Fable's call says to run it (TAIL.md, **Fable**), or at a design pause (step 1).

Run it read-only, briefed with the diff since the last head it reviewed and the whole PR's, the settled decisions (`log.sh --pins`) and the spec's agreed prototype, and what to look for: judgement calls, taste, simpler shapes of the problem and the code, edge cases, an adversarial read. For a design pause, brief it on the cluster the pause names instead, asking for the lever that removes its cause (codexloop's **Design pause**), and carry its proposal to the user unapplied.

- **From Claude** it is a subagent with `model: fable`.
- **From Codex inside T3** it is a `delegate_task` to `claudeAgent` with `claude-fable-5-2`, briefed to change nothing.
- **From the Codex CLI** it is `/Users/<you>/.codex/bin/claude-read claude-fable-5-2 "<brief>" [<extra dirs to read>]` (a copy of kstack `codex/bin/`), pointing the brief at files to Read; Codex allows only that read-only wrapper outside the sandbox, as a plain command.

Record its pass on the head it read: `log.sh --pass fable <head> clean|fixed`, or `not-reviewed` when it cannot run or finish, which the hand-back's Fable line reports. A design-pause read reviews the cluster, not the head, so log it as a decision row carrying its proposal rather than a pass. A taste finding that departs from the agreed prototype is a prototype question (SKILL.md, **Review order**). Accepted changes are committed with the tail's other fixes (SKILL.md, step 6).
