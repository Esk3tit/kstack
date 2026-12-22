# Agent handoff

Read this before delegating implementation, evaluation or verification. Put these facts in the child brief:

- The deliverable, fixed revision and owned checkout or resources. Give isolated worktrees to concurrent writers; otherwise keep edits serial in the parent.
- The affected tests and their inputs; retain E2E bug reproduction and final integration checks for changed boundaries.
- Required skills. Prompt and agent-instruction edits use `~/.agents/skills/writing-for-agents/SKILL.md`.
- One owner for shared services and database tests. Children coordinate with that owner instead of independently resetting or testing the same database.
- The return contract: changed paths, revision or patch, collected/executed checks, retained resources and unresolved findings. Account for how isolated edits reach the parent before calling them fixed.

Note each child's job identities as it starts (inside T3, its task id): a completed turn can still have live jobs, and close-out accounts for them.

Inside T3, a `delegate_task` child sees only its `task`, so the brief carries everything above. An `isolation:"worktree"` child starts from HEAD without uncommitted edits, runs only on this machine, and leaves its worktree for close-out; a child on a linked machine (`target.environmentId`) shares that machine's checkout.

A wt-records cloud machine's threads see this Mac's wt-records memory only through `~/.local/share/research/agent-cloud-2026-11-05/pool/pool-memory-sync.sh`: push it before launching threads there (`pool-memory-sync.sh push wt-N`), and pull it back when they finish, before pausing the machine (`pool-memory-sync.sh pull wt-N`), merging any `<name>.from-wt-N.md` note it leaves into its original and deleting the copy. A lesson every agent needs goes into the repo's docs instead, where every machine and thread reads it.

## Workers and coordinators

Inside T3, a **coordinator** is a thread that launches **workers** as threads of their own (`t3_thread_launch`) and relays between them and the user. The worker pushes news to the coordinator; the coordinator ends its turn and lets it arrive.

- **Launch** each worker with `delegatedFrom` set to the coordinator's thread and `notifyOnCompletion: true`. Its brief tells it to `t3_thread_send` the coordinator one self-contained message at every hand-back, every question for the user and every block: what is done or needed, the PR link and the head commit. `notifyOnCompletion` wakes the coordinator once, at the end of the first run; the worker's messages cover every later one.
- **Waiting.** The worker's messages and the completion wake are the coordinator's wake sources, so a coordinator waiting on workers ends its turn, and answers a user who asks for an update by reading the worker's thread (`t3_thread_read`). Timers (`schedule_task`), background-shell watchers and `t3_thread_wait` loops stay out of this job.
- **Questions.** A worker sends each question for the user to the coordinator, which relays it and sends back the user's own words, with the PR and head they answer.
- **PR watches.** The thread that acts on a PR (fixes it, merges it) owns its `watch_pull_request`, and unwatches before it hands back or asks. A coordinator holds no watch on a worker's PR.
- **Quiet wakes.** A wake that needs no action ends the turn without a message.

## Settling

Inside T3, a thread **settles** (`t3_thread_organize` with `action:"settle"`) once every PR it opened or linked is merged or closed, every worker it launched has settled, and no question or ticket in its scope is open. A coordinator holding several PRs or tickets settles on its whole list, never on its first merge. A worker settles itself, unasked, after its merge ([MERGED.md](MERGED.md)), and its last message to the coordinator says so; the coordinator counts it settled from that message, since a settle takes effect only when the worker's turn ends. A failed turn leaves it active, so before settling itself the coordinator reads each such worker (`t3_thread_read`) and settles one whose latest run failed with its work still done (`t3_thread_organize` with its `threadId`); a worker still running or with a queued message settles itself. A thread woken after it asked to settle, even by a wake queued before that turn ended, settles again while its list is still done; a worker whose work reopens tells the coordinator it is active again.
