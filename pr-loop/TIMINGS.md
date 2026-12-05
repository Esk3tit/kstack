# The timings label

Read this at step 6 when the repo's `docs/agents/ci.md` names a timings label (the label that measures page speed on request) and the PR sets out to make pages faster (its spec, tickets or description say so). That `ci.md` says how to add the label, find its run's result and quote it.

Add the label at the same point as the ready label if it has never been on the PR, whether or not the ready label was already there. Then wait for the run it started, and quote that run's result in the PR description, naming the branch commit it measured; or say there that the run ended without a result, with the cause, or was still running at its wait's deadline (COMMENTS.md, **Waits**, counted from the run's start), with its link. One run serves the PR; a rerun on a later head is the owner's call. Its check is not one of step 6's required CI checks: a budget it reports over is a finding worked like any other, and a run still going doesn't hold the tail.

Done when the PR description quotes that run's result and the branch commit it measured, or says that the run ended without a result, with the cause, or was still running at its wait's deadline, with its link.
