# The timings label

Read this at step 6 when the repo's `docs/agents/ci.md` names a timings label (the label that measures page speed on request) and the PR sets out to make pages faster (its spec, tickets or description say so), and at step 7 when the PR has a run of that label. That `ci.md` says how to add the label, find its run's result and quote it.

**At step 6.** Add the label together with the ready label if it has never been on the PR, whether or not the ready label was already there. Its check sorts with the deploys (COMMENTS.md, **Reviewers vs. deploys**): the tail starts without it, and step 7 reports its outcome to the owner. One run serves the PR; a rerun on a later head is the owner's call.

**At step 7, item 2.** Before refreshing the facts block, write the run's state into the PR description: its result, with each figure it reports over budget, naming the branch commit it measured; or that it ended without a result, with the cause; or that it is still running, with its link. The owner decides what an over-budget figure changes.

Done when the PR description states one of those three, as the run stood when item 2 wrote it.
