# Risk mode

Read this when pr-loop's step 8 makes the **risk call** on a PR's final head: **ask**, and the user approves or holds it, or **merge**, contained or wide, and pr-loop merges it. Only the door decides who approves; the blast radius decides how a merge is checked and announced.

## Doors

- A **two-way door** is cheap to walk back: after a revert and a redeploy, nothing the change did stays changed.
- A **one-way door** leaves something changed after a revert and a redeploy: a destructive migration, deleted data, data shown to the wrong person, a secret sent out, money charged, emails sent, something published that others rely on. Rolling back a commit won't unsend a batch of emails, and a flagged rollout stays two-way only until the first write lands in the new format.
- The **blast radius** is what breaks if the change is wrong. **Contained:** one screen, job or command, and its users notice nothing else. **Wide:** a journey many users take, such as sign-in, checkout or the home page, or every page at once.

A PR description's Merge Danger line is the author's door call: a claim to check, and most suspect when it says two-way with a small blast radius. The diff often hides whether a change can be undone; the ticket or spec shows it.

## The repo's risk doc

Each opted-in repo keeps a **risk doc** (`docs/agents/risk.md`, linked from its opt-in line, `~/.agents/skills/pr-loop/MERGE.md`, **Opting in**) in two sections:

- **Floors:** paths whose changes always go to the user, with no council: migration folders, the risk doc itself, and the files that define the gate (the agent doc holding the opt-in line, any copy of the pr-loop or council instructions, and the CI configuration that decides pass or fail).
- **One-way doors:** the repo's categories of lasting effect, each with one example, such as `schema` (a column dropped), `outbound` (an email to users) or `consent` (what a visitor agreed to), marked "examples, not a list", and its two-way counter-examples: changes that look one-way but that a revert restores.

## Floors

Before the council, match every changed path, both sides of a rename (`git diff --no-renames --name-only <merge-base> <head>`), against the risk doc's floors. A match skips the council: the call is **ask**, its effect names the floor and the file, and its table is the heading line alone (`Risk call on <sha> · ask (floor: <path>)`).

## The question

Brief each voice ([SKILL.md](SKILL.md), **Voices**) with the ticket or spec, the diff (`git diff <merge-base> <head>`), the PR description, the hand-back block, this file's **Doors** and the risk doc's **One-way doors**. Ask:

> After a revert and a redeploy, what stays changed? Judge what the change does when it runs, wherever it sits; the description's Merge Danger line is the author's claim, not a finding. Answer with two lines. `Door:` one of `one-way: <the concrete lasting effect> (<the risk doc's category, or new>)`, `two-way: <what a revert restores>`, or `can't tell: <the question that would settle it>`. `Blast radius: contained | wide: <what breaks if it is wrong>`.

Make your own call the same way before reading theirs, and check each claim ([SKILL.md](SKILL.md), **A round**). A one-way vote counts only with a concrete lasting effect; a worry that names none, such as an edge case the review loop found, goes to the decision log as the loop's, never to the user. For each `can't tell`, investigate its question once (read the code, run it) and put what you found to that voice; one still `can't tell` counts as one-way, its effect the open question. A voice with `no answer` counts as `can't tell`, unresolved.

## The call

- **Ask** when any one counted vote, yours included, is one-way. The question names the lasting effect, the safeguard that would let it be undone or survived (a backup of the library before its format changes), and asks approve or hold.
- **Merge** otherwise, with the widest blast radius any vote named: **contained** or **wide** ([MERGE.md](../pr-loop/MERGE.md), item 4, says how each is checked and announced).

Done when the call, its effect or blast radius, and its reason are logged and in the PR's council table ([SKILL.md](SKILL.md), **Recording**), with each voice's door and blast radius.

## Learning

Every miss (a merge whose effect outlived its revert), near-miss (one caught after merging) and false hold (an ask the user approved as two-way) becomes an example in the repo's risk doc: a one-way example under its category, or a two-way counter-example. Propose it as its own PR; the risk doc is a floor, so the user approves it.
The user audits a sample of auto-merges from their report lines; what that turns up counts here too.
