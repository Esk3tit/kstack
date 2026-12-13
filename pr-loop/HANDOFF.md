# Agent handoff

Read this before delegating implementation, evaluation or verification. Put these facts in the child brief:

- The deliverable, fixed revision and owned checkout or resources. Give isolated worktrees to concurrent writers; otherwise keep edits serial in the parent.
- The affected tests and their inputs; retain E2E bug reproduction and final integration checks for changed boundaries.
- Required skills. Prompt and agent-instruction edits use `~/.agents/skills/writing-for-agents/SKILL.md`.
- One owner for shared services and database tests. Children coordinate with that owner instead of independently resetting or testing the same database.
- The return contract: changed paths, revision or patch, collected/executed checks, retained resources and unresolved findings. Account for how isolated edits reach the parent before calling them fixed.

Note each child's job identities as it starts (in T3, its task id): a completed turn can still have live jobs, and close-out accounts for them.

Inside T3, a `delegate_task` child sees only its `task`, so the brief carries everything above. It cannot watch PRs, and after PR work its last line is `PR <url>, head <sha>, checks and reviews <state>`. An `isolation:"worktree"` child starts from HEAD without uncommitted edits, runs only on this machine, and leaves its worktree for close-out; a child on a linked machine (`target.environmentId`) shares that machine's checkout.

A wt-records cloud machine's threads see this Mac's wt-records memory only through `~/.local/share/research/agent-cloud-2026-11-05/pool/pool-memory-sync.sh`: push it before launching threads there (`pool-memory-sync.sh push wt-N`), and pull it back when they finish, before pausing the machine (`pool-memory-sync.sh pull wt-N`), merging any `<name>.from-wt-N.md` note it leaves into its original and deleting the copy. A lesson every agent needs goes into the repo's docs instead, where every machine and thread reads it.
