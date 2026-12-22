# Risk mode

Read this to make the **risk call** on a PR's final head, for `~/.agents/skills/pr-loop/MERGE.md`: **ask**, **merge contained** or **merge wide**.

One question decides it: **after a revert and a redeploy, what stays changed?**

- Nothing: a **two-way door**.
- Something: a **one-way door**. Data deleted or shown to the wrong person, a secret sent out, money charged, an email sent, a format others now rely on.

Judge what the change does when it runs, from the ticket and the diff. Where the file sits and what the PR description claims are not evidence.

The **blast radius** is who notices if the change is wrong: **contained** to one screen, job or command, or **wide** across a journey many users take. It never changes who approves.

## The repo's risk doc

`docs/agents/risk.md` in each opted-in repo holds two sections:

- **Floors:** paths that always go to the user, such as migrations, CI configuration and the files that define this gate.
- **One-way doors:** the lasting effects this repo can cause, each with an example, and changes that look one-way but are not. They are examples, not a list.

## Making the call

1. **Floors first.** Match `git diff --no-renames --name-only <merge-base> <head>` against the floors; without `--no-renames`, moving a file hides its old path. The risk doc and the file holding the opt-in line are floors even when unlisted. A match is **ask**, with no council.
2. **Vote.** Give each voice ([SKILL.md](SKILL.md), **Voices**) the ticket, the diff, the PR description, the risk doc and the text above. Each answers with a door, naming what stays changed or what a revert restores, and a blast radius. Vote yourself before reading theirs, and check their claims against the code.
3. **Count.** A one-way vote counts when it names a concrete lasting effect. A worry that names none is a review finding: triage it (`~/.agents/skills/pr-loop/TRIAGE.md`), and if it needs a fix, fix it and call the new head. Look into a "can't tell" once; if it stays open, or a voice gives no answer, count it as one-way and say it is unsettled rather than a known effect.
4. **Call.** Any counted one-way vote is **ask**. Otherwise **merge**, at the widest blast radius anyone named.

Done when the call and each vote are recorded ([SKILL.md](SKILL.md), **Recording**).
