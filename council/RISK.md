# Risk mode

Read this when pr-loop's step 8 makes the **risk call** on a PR's final head: **merge**, and pr-loop merges it, or **ask**, and the user decides.

## Doors

- A **two-way door** is cheap to walk back: reverting the merge commit undoes the change, including everything it did while it was live.
- A **one-way door** can't be walked back: a destructive migration, deleted data, data shown to the wrong person, a secret sent out, money charged, emails sent, something published that others rely on. Rolling back a commit won't unsend a batch of emails, and a flagged rollout stays two-way only until the first write lands in the new format.
- The **blast radius** is what breaks if the change is wrong: a layout, an API's consumers, a sign-in flow.

The **door call** is one-way or two-way, from this definition and the repo's own always-one-way list. A PR description's Merge Danger line is the author's door call: a claim to check, and most suspect when it says two-way with a small blast radius. The diff often hides whether a change can be undone; the ticket or spec shows it.

## The repo's risk doc

Each opted-in repo keeps a **risk doc** (`docs/agents/risk.md`, linked from its opt-in line, `~/.agents/skills/pr-loop/MERGE.md`, **Opting in**) in two sections:

- **Floors:** paths only, where essentially every change is one-way: migration folders, and the risk call's own machinery, which a change could use to let one-way doors through unseen: the risk doc, the agent doc holding the opt-in line, and the CI workflows the merge gate trusts.
- **Always one-way:** the changes this repo always treats as one-way, each with one example, marked "examples, not a list", such as a schema change, anything that emails users, or a change to what a visitor consents to.

## Floors

Before the council, match every changed path, both sides of a rename (`git diff --no-renames --name-only <merge-base> <head>`), against the risk doc's floors. A match skips the council: the call is **ask**, its reason names the floor and the file, and its table is the heading line alone (`Risk call on <sha> · ask (floor: <path>)`).

## The question

Brief each voice ([SKILL.md](SKILL.md), **Voices**) with the ticket or spec, the diff (`git diff <merge-base> <head>`), the PR description, the hand-back block, this file's **Doors** and the risk doc's **Always one-way** section. Ask:

> Make the door call on this change, judging what it does when it runs, wherever it sits; the description's Merge Danger line is the author's claim, not a finding. Answer with three lines: `Door: one-way | two-way`, `Why: <the definition clause or the always-one-way entry it meets, and the hunk; or why a revert undoes all of it>`, and `Blast radius: <what breaks if it is wrong>`.

Make your own door call the same way before reading theirs. Check each claim ([SKILL.md](SKILL.md), **A round**): a door call that rests on a false claim counts as `no answer`.

## The call

One round, then this rule turns the door calls into the risk call:

- **Ask** when any voice, or you, calls one-way, or any voice is `no answer`. The reason names who called one-way and why, or which voices gave no answer.
- **Merge** when all three voices, and you, call two-way. The reason is the blast radius, in a few words.

Done when the call and its reason are logged and in the PR's council table ([SKILL.md](SKILL.md), **Recording**), with each voice's door, why and blast radius.
