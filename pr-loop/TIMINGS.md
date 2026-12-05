# The timings label

Read this when the repo's `docs/agents/ci.md` names a timings label (the label that measures page speed on request) and the PR sets out to make pages faster (its spec, tickets or description say so). That `ci.md` says how to add the label, find its run's result and quote it.

**At step 6.** Add the label together with the ready label if it has never been on the PR, whether or not the ready label was already there. Its check is not one of step 6's required CI checks, so the tail starts without it, and a budget it reports over is a finding worked like any other. One run serves the PR; a rerun on a later head is the owner's call.

**At step 7, item 2.** Write the run's state into the PR description: its result, naming the branch commit it measured; or that it ended without a result, with the cause; or that it is still running, with its link.

Done when the PR description states one of those three, matching the run's state at the hand-back.
