# When a PR merges

Read this when step 8 merges a PR this loop ran, the user says one merged, or a watch or live read shows it merged.

1. Use the cleanup skill to retire this run's resources, deleting its merged branches and its worktree, and `unwatch_pull_request` any watch the run left on. A reverted merge keeps its branch.
2. Close what the PRs finished: each ticket whose whole scope the merged PRs delivered and the merge did not close itself, and a parent once every child is closed and nothing on its checklist is left, ticking what the merge delivered. A ticket with work left stays open, with a comment saying what remains. A merge that was reverted, or whose wide live check ended `blocked`, did not finish its ticket: leave its tickets open and reopen each ticket it closed, with a comment linking the revert or naming the blocker, before checking a parent or settling.
3. Check production runs the merge, following the deploy check the repo documents (`docs/deploy.md` or similar): report the deployed commit and, where the merge carries migrations, whether they applied. With no documented check, say so rather than guess.
4. Inside T3, settle this thread unasked once it is settled by [HANDOFF.md](HANDOFF.md), **Settling**.

Done when the cleanup inventory is empty or names a reason for each kept resource, the finished issues are closed, the deploy state is reported, and the thread is settled or the open item that keeps it active is named.
