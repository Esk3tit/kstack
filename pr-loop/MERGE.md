# Merging by risk call

Read this at SKILL.md's step 8.

## Opting in

A repo opts in with this line in its `AGENTS.md` or `CLAUDE.md`, linking its **risk doc** (`docs/agents/risk.md` by convention), whose floors and one-way doors follow `~/.agents/skills/council/RISK.md`, **The repo's risk doc**:

```markdown
Auto-merge: on. pr-loop merges a PR itself when its risk call says merge; its floors and one-way doors are in [docs/agents/risk.md](docs/agents/risk.md).
```

Read the line and the risk doc from the base branch as just fetched (`git fetch --quiet origin +refs/heads/<base>:refs/remotes/origin/<base>`, which updates the ref even in a clone that fetches only its own branch, then `git show origin/<base>:<path>`), never from the PR's checkout: the owner's latest word governs, and a PR cannot opt itself in. With no such line there, step 8 is skipped and the user merges.

## Steps

1. **Call.** Take the PRs whose step 7 blocks say `Merge-ready: yes`, or `yes, after <sibling PR> merges`, and that target the repo's default branch; a stacked PR, whose base would carry its parent branch's copy of the opt-in, is the user's to merge. A cross-repo set merges only whole: every PR in it is `Merge-ready`, in an opted-in repo, and through item 3's gate before the first merges, or none of it merges here; its call is ask if any PR's call is ask, else merge wide if any is wide, else merge contained. Make each final head's risk call by the council's risk mode (`~/.agents/skills/council/RISK.md`): ask, or merge contained or wide.
2. **Ask.** Put one self-contained question to the user (SKILL.md, **Hand-backs**, comes first): the PR link, what changes in a user's words, the lasting effect and its risk-doc category (for a floor, the floor and the file it matched), the safeguard that would let it be undone or survived, and, for a change a user sees, a screenshot from step 5's evidence; the choices are approve or hold. For a set, the one question lists every PR in merge order with its called head, and each that the risk call sent to ask with its lasting effect, category and safeguard, and says the answer covers the whole set. A PR of the set that the risk call did not send to ask names, wherever a report asks for its lasting effect or floor path, `with <the PR that asked>`. A worker sends it to its coordinator ([HANDOFF.md](HANDOFF.md), **Workers and coordinators**); a thread the user runs asks with the harness's question tool (AskUserQuestion in Claude Code). The user's approval takes the PR, or the set, through items 3 to 5 as an approved ask: it skips the wide evidence and the live check ([WIDE.md](WIDE.md)), which serve merge calls.
3. **Merge gate**, right before each merge, from a live read (`gh-axi`; T3's `pull_request_read` can be a minute stale). Every item holds:
   - read afresh (**Opting in**), the base branch still opts in, and its risk doc is the one the risk call read;
   - the PR is open and not a draft (a person put it back to draft to hold it);
   - the PR's head is the final head item 1 called, and its base branch and merge-base are the ones the loop reviewed against;
   - every check, workflow run and status on that head finished green, deploys included: `python3 ~/.claude/skills/recap-pr/facts.py <pr> --checks <head>` exits 0 (3: one is red, named on its row; 4: one is still running). One still running is waited on to its deadline (COMMENTS.md, **Waits**), watching every pending check, deploys too (outside T3, `gh-axi pr checks <pr>` until none is pending), and then the gate is read again from its first item, where a check still running past its deadline leaves the PR unmerged; a summary such as `gh-axi pr checks` or `pull_request_read` only tracks that wait, since it keeps one result per name and can hide a red run;
   - no unresolved thread or open review-body item (COMMENTS.md) remains, and `log.sh --check <head> <pr>` exits 0, so Spec read the current description;
   - the description still holds every council table logged for this PR, the risk table included; a missing one is restored, as `/pr`'s **Editing the body** says, and then the gate is read again from its first item;
   - `python3 ~/.claude/skills/recap-pr/facts.py <pr> --evidence <head>`, which reads the PR description's `/no-mistakes` blocks, exits 0 or 5. Exit 3 names a block reading FAIL, whatever commit it tested: a step 5 finding, cleared only by a new run of the route that posted it, and a blocker while no fix is on this head. Any other exit (1: a block it cannot read) is a blocker;
   - for a wide merge call, the wide evidence holds: [WIDE.md](WIDE.md), **Evidence**, which gives a set's command the sibling head too;
   - no person's review requests changes;
   - the PR has no conflicts, and the commits the base gained since the branch last took it in touch none of this PR's files.

   The repos are private on GitHub Free, so GitHub enforces no required checks: this gate is the only one. When an item fails, a new finding, or a red reviewer check as a finding naming its `--checks` row, goes back to SKILL.md's step 3, a changed description to step 7, and a base that moved under the PR is merged in, making a new head that goes back through step 1. A reviewer check still red when step 3 returns at the same head leaves the PR unmerged, as below. A changed risk doc makes the risk call again (item 1). Any other failed item leaves the PR unmerged: its `Merge` line says `your call: <the blocker>`.
4. **Merge** by squash, pinned to the called head: inside T3, `pull_request_merge` with `method:"squash"` and `expectedHeadSha`; outside T3, `gh pr merge <n> --squash --match-head-commit <sha>`. Merge now, never with `--admin` or GitHub's auto-merge, which here would merge before CI finishes. Then read the PR live and confirm it merged, taking its merge commit (`gh-axi pr view <n> --fields state,mergeCommit`: `state: MERGED` and a `mergeCommit` `oid`); a merge you cannot confirm stops the set and is reported as uncertain. Log it (`log.sh review me no "squash-merged PR <n> as <merge sha>" "risk call <merge contained | merge wide | ask, approved by the user>: <what a revert restores, or the lasting effect>" none "<merge sha>" accepted`). In a set, a gate that fails after the first merge stops the rest; report which merged.

   For a wide merge call, then check the live result ([WIDE.md](WIDE.md), **Live check**).
5. **After the merge,** report it to the coordinator, or the user when there is none, and follow [MERGED.md](MERGED.md). Contained: after MERGED.md, one line, with the PR, its merge commit and what a revert restores. Wide: as soon as the live check ends, before MERGED.md, a message with the same, the live check's result (`healthy`, `reverted` or `blocked: …`) and what production runs now. An approved ask: as soon as MERGED.md's deploy check has read the deploy state, the PR, its merge commit, the lasting effect or floor path, and that deploy state.

Done when every PR in the set is merged and reported, or its question or blocker is with the user.
