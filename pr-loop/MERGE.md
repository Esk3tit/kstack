# Merging by risk call

Read this at SKILL.md's step 8.

## Opting in

A repo opts in with this line in its `AGENTS.md` or `CLAUDE.md`, linking its **risk doc** (`docs/agents/risk.md` by convention), whose floors and one-way doors follow `~/.agents/skills/council/RISK.md`, **The repo's risk doc**:

```markdown
Auto-merge: on. pr-loop merges a PR itself when its risk call says merge; its floors and one-way doors are in [docs/agents/risk.md](docs/agents/risk.md).
```

Read the line and the risk doc from the base branch as just fetched (`git fetch --quiet origin +refs/heads/<base>:refs/remotes/origin/<base>`, which updates the ref even in a clone that fetches only its own branch, then `git show origin/<base>:<path>`), never from the PR's checkout: the owner's latest word governs, and a PR cannot opt itself in. With no such line there, step 8 is skipped and the user merges.

## Steps

1. **Call.** Take the PRs whose step 7 blocks say `Merge-ready: yes`, or `yes, after <sibling PR> merges`, and that target the repo's default branch; a stacked PR, whose base would carry its parent branch's copy of the opt-in, is the user's to merge. A cross-repo set merges only whole: every PR in it is `Merge-ready`, in an opted-in repo, and through item 3's gate before the first merges, and one PR whose call is ask makes the set's call ask; otherwise none of it merges here. Make each final head's risk call by the council's risk mode (`~/.agents/skills/council/RISK.md`): ask, or merge contained or wide.
2. **Ask.** Put one self-contained question to the user (SKILL.md, **Hand-backs**, comes first): the PR link, what changes in a user's words, the lasting effect and its risk-doc category, the safeguard that would let it be undone or survived, and, for a change a user sees, a screenshot from step 5's evidence; the choices are approve or hold. A worker sends it to its coordinator ([HANDOFF.md](HANDOFF.md), **Workers and coordinators**); a thread the user runs asks with the harness's question tool (AskUserQuestion in Claude Code). The user's approval takes the PR through items 3 to 5 as an approved ask: it skips item 3's wide evidence and item 4's live check and revert, which serve merge calls, and item 5 reports it at once.
3. **Merge gate**, right before each merge, from a live read (`gh-axi`; T3's `pull_request_read` can be a minute stale). Every item holds:
   - read afresh (**Opting in**), the base branch still opts in, and its risk doc is the one the risk call read;
   - the PR's head is the final head item 1 called, and its base branch and merge-base are the ones the loop reviewed against;
   - every check, workflow run and status on that head finished green, deploys included: `python3 ~/.claude/skills/recap-pr/facts.py <pr> --checks <head>` exits 0 (3: one is red, named on its row; 4: one is still running). One still running is waited on to its deadline (COMMENTS.md, **Waits**), watching every pending check, deploys too (outside T3, `gh-axi pr checks <pr>` until none is pending), and then the gate is read again from its first item; a summary such as `gh-axi pr checks` or `pull_request_read` only tracks that wait, since it keeps one result per name and can hide a red run;
   - no unresolved thread or open review-body item (COMMENTS.md) remains, and `log.sh --check <head> <pr>` exits 0, so Spec read the current description;
   - the description still holds every council table logged for this PR, the risk table included; a missing one is restored, as `/pr`'s **Editing the body** says, and then the gate is read again from its first item;
   - for a wide merge call, step 5's evidence on this head runs the key journeys end to end, with screenshots at phone and desktop widths; missing, step 5 takes it before the gate is read again;
   - no person's review requests changes;
   - the PR has no conflicts, and the commits the base gained since the branch last took it in touch none of this PR's files.

   The repos are private on GitHub Free, so GitHub enforces no required checks: this gate is the only one. When an item fails, a red reviewer check or a new finding goes back to SKILL.md's step 3, a changed description to step 7, and a base that moved under the PR is merged in, making a new head that goes back through step 1. A red reviewer check goes to step 3 as a finding naming its `--checks` row; one still red when step 3 returns at the same head leaves the PR unmerged, as below. A changed risk doc makes the risk call again (item 1). Anything else (a withdrawn opt-in, an unreadable risk doc, a failed deploy, a check past its deadline, a person's change request, a base branch that changed or is not the default) leaves the PR unmerged: its `Merge` line says `your call: <the blocker>`.
4. **Merge** by squash, pinned to the called head: inside T3, `pull_request_merge` with `method:"squash"` and `expectedHeadSha`; outside T3, `gh pr merge <n> --squash --match-head-commit <sha>`. Merge now, never with `--admin` or GitHub's auto-merge, which here would merge before CI finishes. Then read the PR live and confirm it merged, taking its merge commit (`gh-axi pr view <n> --fields state,mergeCommit`: `state: MERGED` and a `mergeCommit` `oid`); a merge you cannot confirm stops the set and is reported as uncertain. Log it (`log.sh review me no "squash-merged PR <n> as <merge sha>" "risk call <merge contained | merge wide | ask, approved by the user>: <what a revert restores, or the lasting effect>" none "<merge sha>" accepted`). In a set, a gate that fails after the first merge stops the rest; report which merged.

   For a wide merge call, then check the live result, in order. In a set, wait for each merge's deploy before the next merge, and run the journeys once, after the last merge deploys, against the whole set:
   - wait until production runs the merge commit, by the deploy check MERGED.md item 3 names, to the wait's deadline (COMMENTS.md, **Waits**). With no way to tell, a failed deploy, or another commit still live at the deadline, the live check is `blocked: <what production runs>`, nothing is reverted, and the rest of a set stops;
   - run step 5's key journeys against the deployed app read-only, stopping before any write, order or charge; a part that needs one is reported unverified;
   - broken: revert at once. Open a PR reverting the merge commit, start its checks as SKILL.md's step 6 started the reverted PR's, adding each label that started a check on its final head (a timings label too, when its run measured that head), and merge it the same way once `facts.py --checks` is green on its head and lists every check the reverted PR's head ran, the slow ones run rather than skipped (one not listed yet is pending, waited on as item 3 waits). In a set, revert every merge it made, last first.
5. **After the merge,** follow [MERGED.md](MERGED.md), then report it to the coordinator, or the user when there is none. Contained: one line for the daily digest, with the PR, its merge commit and what a revert restores. Wide: at once, a message with the same, the live check's result and any revert. An approved ask: at once, the PR, its merge commit, the lasting effect or floor path, and MERGED.md's deploy state.

Done when every PR in the set is merged and reported, or its question or blocker is with the user.
