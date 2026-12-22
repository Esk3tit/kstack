# Merging by risk

Read this at SKILL.md's step 8.

## Opting in

A repo opts in with this line in its `AGENTS.md` or `CLAUDE.md`, linking its **risk doc** (`docs/agents/risk.md` by convention), whose floors and always-high rules follow `~/.agents/skills/council/RISK.md`, **The repo's risk doc**:

```markdown
Auto-merge: on. pr-loop merges a low- or medium-risk PR itself; risk floors and rules are in [docs/agents/risk.md](docs/agents/risk.md).
```

Read the line and the risk doc from the base branch as just fetched (`git fetch --quiet origin +refs/heads/<base>:refs/remotes/origin/<base>`, which updates the ref even in a clone that fetches only its own branch, then `git show origin/<base>:<path>`), never from the PR's checkout: the owner's latest word governs, and a PR cannot opt itself in. With no such line there, step 8 is skipped and the user merges.

## Steps

1. **Rate.** Take the PRs whose step 7 blocks say `Merge-ready: yes`, or `yes, after <sibling PR> merges`, and that target the repo's default branch; a stacked PR, whose base would carry its parent branch's copy of the opt-in, is the user's to merge. A cross-repo set merges only whole: every PR in it is `Merge-ready`, in an opted-in repo, and through item 3's gate before the first merges, and one high PR makes the set high; otherwise none of it merges here. Rate each final head by the council's risk mode (`~/.agents/skills/council/RISK.md`).
2. **High.** Put one self-contained question to the user (SKILL.md, **Hand-backs**, comes first): the PR link, what changes in a user's words, the tier and its reason, what a user meets if it is wrong, and, for a change a user sees, a screenshot from step 5's evidence; the choices are merge or hold. A worker sends it to its coordinator ([HANDOFF.md](HANDOFF.md), **Workers and coordinators**); a thread the user runs asks with the harness's question tool (AskUserQuestion in Claude Code). The user's yes takes the PR through items 3 to 5.
3. **Merge gate**, right before each merge, from a live read (`gh-axi`; T3's `pull_request_read` can be a minute stale). Every item holds:
   - read afresh (**Opting in**), the base branch still opts in, and its risk doc is the one the PR was rated against;
   - the PR's head is the final head item 1 rated, and its base branch and merge-base are the ones the loop reviewed against;
   - every check and status on that head finished green (`SUCCESS`, `NEUTRAL` or `SKIPPED`), deploys included, read in full: `gh api 'repos/<owner>/<repo>/commits/<head>/check-runs?filter=all' --paginate`, keeping the newest run per name within each check suite (a re-run replaces its own earlier attempt; a run in another suite, such as a label-triggered workflow's, counts on its own); `gh api 'repos/<owner>/<repo>/actions/runs?head_sha=<head>' --paginate`, where every workflow run counts, since one GitHub rejects before it starts a job fails with no check run; and each `statuses[]` entry of `gh api 'repos/<owner>/<repo>/commits/<head>/status?per_page=100' --paginate`, never its top-level `state`, which reads `pending` when a repo has no statuses at all. A summary such as `gh-axi pr checks` keeps one result per name and can hide a red run, so it only tracks the wait. One still running is waited on to its deadline (COMMENTS.md, **Waits**), watching every pending check, deploys too (outside T3, `gh-axi pr checks <pr>` until none is pending), and then the gate is read again from its first item;
   - no unresolved thread or open review-body item (COMMENTS.md) remains, and `log.sh --check <head> <pr>` exits 0, so Spec read the current description;
   - the description still holds every council table logged for this PR, the risk table included; a missing one is restored, as `/pr`'s **Editing the body** says, and then the gate is read again from its first item;
   - no person's review requests changes;
   - the PR has no conflicts, and the commits the base gained since the branch last took it in touch none of this PR's files.

   The repos are private on GitHub Free, so GitHub enforces no required checks: this gate is the only one. When an item fails, a red reviewer check or a new finding goes back to SKILL.md's step 3, a changed description to step 7, and a base that moved under the PR is merged in, making a new head that goes back through step 1. A red reviewer check goes to step 3 as a finding naming its run and job, since the summary step 3 reads can hide it; one still red when step 3 returns at the same head leaves the PR unmerged, as below. A changed risk doc rates the PR again (item 1). Anything else (a withdrawn opt-in, an unreadable risk doc, a failed deploy, a check past its deadline, a person's change request, a base branch that changed or is not the default) leaves the PR unmerged: its `Merge` line says `your call: <the blocker>`.
4. **Merge** by squash, pinned to the rated head: inside T3, `pull_request_merge` with `method:"squash"` and `expectedHeadSha`; outside T3, `gh pr merge <n> --squash --match-head-commit <sha>`. Merge now, never with `--admin` or GitHub's auto-merge, which here would merge before CI finishes. Then read the PR live and confirm it merged, taking its merge commit (`gh-axi pr view <n> --fields state,mergeCommit`: `state: MERGED` and a `mergeCommit` `oid`); a merge you cannot confirm stops the set and is reported as uncertain. Log it (`log.sh review me no "squash-merged PR <n> as <merge sha>" "risk <tier>: <reason>" none "<merge sha>" accepted`). In a set, a gate that fails after the first merge stops the rest; report which merged.
5. **After the merge,** follow [MERGED.md](MERGED.md), then tell the coordinator, or the user when there is none, what merged: the PR, its merge commit, its tier and reason.

Done when every PR in the set is merged and reported, or its question or blocker is with the user.
