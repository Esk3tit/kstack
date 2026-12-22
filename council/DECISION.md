# Decision mode

Read this for a design question: codexloop's **Design pause**, a repo rule that stops a review loop on one class of defect (Storyroom's limit of three fixes to one class), or the user asking for a council.

## The question

Run it in rounds as [SKILL.md](SKILL.md)'s **A round** says, briefing each voice (**Voices**) with the defect class or cluster: its findings, how each was reproduced, the fixes so far and their commits, the code it lives in, and the ticket's scope. Ask:

> Propose the simplest design that removes this whole class of defects, rather than the next case. Judge each case by one test: would a real user hit it in normal use? (`~/.agents/skills/pr-loop/TRIAGE.md` steps 1–3 say what counts.) Answer with: **Design**, one paragraph; **Removes**, the cases it removes; **Leaves**, the cases it leaves and why no real user hits them; **Fits the ticket**, yes or no, and what grows past it; **Taste**, yes when the choice turns on a visual direction, the voice of the copy or a prototype pick; **Facts**, each `file:line` or command result the design relies on.

From the second round on, the brief also carries every position from the last round, named by voice, with each claim's `verified` or `false` mark, and asks each voice to converge or to hold with the fact that should change the others' minds.

## Consensus

**Consensus** is every answering voice, you included, backing one design in substance: the same root cause and the same lever, with details settled by the simpler. It needs at least two of the three voices answering, and a voice that is `no answer` for a false claim gets the next round, with the mark, before consensus is called. Rounds run until consensus or the end of round 3, the cap.

## Outcome

Take the first that applies:

1. **The user decides** when the choice is a taste call, when what this PR would take (the design, or for one past the ticket only its stopgap) is a one-way door ([RISK.md](RISK.md), **Doors**) or would change a path that is a floor ([RISK.md](RISK.md), **Floors**, with the floors read from the base branch's risk doc and matched against the paths the design or stopgap would change), or when round 3 ends without consensus. Log the council `open` and put one self-contained question to the user: the defect class in a user's words, each position side by side (the PR's council table), a picture of each option when the choice is visual, and your recommendation first.
2. **A follow-up issue** takes a consensus design that grows the PR past its ticket. Search for a duplicate, then file it with the design, the cases and the council's table. This PR takes the stopgap the council named, or none. A later finding the issue's design already covers is rejected, citing the issue; one with new evidence, a grave harm, or a requirement of the ticket is triaged as usual. Log the council `accepted`.
3. **Apply** a consensus design that fits the ticket: carry it out as the next fixes and keep going. Log the council `accepted`.

Done when the outcome is logged, the council's table is in the PR body (or held for it, [SKILL.md](SKILL.md), **Recording**), and the design is committed, the issue filed, or the question with the user.
