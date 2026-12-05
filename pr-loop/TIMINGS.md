# The timings label

Read this at steps 6 and 7 when the repo's `docs/agents/ci.md` names a timings label and the PR sets out to make pages faster, and at step 7 when the PR has a run of that label. That `ci.md` says how to add the label, find its run's result and quote it.

**At step 6.** Add the label together with the ready label if it has never been on the PR, whether or not the ready label was already there. Its check sorts with the deploys (COMMENTS.md, **Reviewers vs. deploys**). One run serves the PR; a rerun on a later head is the user's call.

**At step 7, item 2.** Before refreshing the facts block, write the run's state into the PR description: its result, with each figure it reports over budget, naming the branch commit it measured; or that it ended without a result, with the cause; or that it is queued or still running, with its link; or that no run exists, with what you found. The user decides what an over-budget figure changes.

Done when the PR description states one of those four, as the run stood when item 2 wrote it.
