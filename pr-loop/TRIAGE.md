# Triage

Read this before you fix or reject a review finding, whichever pass raised it.

A finding can be true and still not be **worth fixing**. It is worth fixing when someone would really hit it, and the harm to them outweighs the code, tests and docs the fix leaves behind. A rejection that names its step below is finished work, as good as a fix.

Take the steps in order and stop at the first that settles the finding. For a missing test, suppose the code it covers breaks and triage that failure. A wrong fact, unclear wording, a misleading name or code nobody needs has no path to look for, so it starts at step 4.

1. **What reaches it?** Name the path: this person or job does this, and the code, data and settings, as they are or are planned to be, then do that. Read or run the code to find it. A reviewer's reproduction shows the code can fail, not that anything takes that path.
   - Someone sending a request by hand is a path to anything they can reach, and step 2 judges what they gain.
   - No path, such as a feature nobody plans to turn on or an input no job sends: reject.
   - You can't tell: when the harm would be **grave** (step 2), find out, and log the finding `open` if you still can't; otherwise reject.
2. **Is the harm grave?** Grave harm is worth fixing however rare the path is, however few people it reaches, and on an internal tool too:
   - it can't be undone, such as lost or corrupted data;
   - it costs someone money or exposes private data;
   - it gives someone access or an advantage they couldn't get without the bug;
   - it fails or answers wrong while looking fine, and someone acts on that answer.

   Refusing to run, or stopping with a clear error, is often the whole fix. When even the smallest fix outweighs the harm, log the finding `open` as a question for the user.
3. **Does ordinary use hit it, and leave someone stuck or misled?** Ordinary use includes honest mistakes, such as a double click or a stale tab, and a small group who hit it every time, such as people using only a keyboard. Something that clearly looks wrong on a user-facing screen counts too. The operator of an internal tool is expected to know it: an error that stops the tool and names the problem leaves nobody stuck. Yes: fix, unless the fix leaves behind more than the harm is worth; then step 4.
4. **Is there a change smaller than the problem?** In text an agent follows, accept a finding only when a capable agent following that text would do the wrong thing, and its own "stop and ask" doesn't already cover the case. Fix it by sharpening or deleting a sentence before adding one. Elsewhere, correct a wrong fact, wording whose misreading the finding names or a misleading name, or delete what isn't needed, when that adds no branch, test or section. When the operator lacks one fact the failure doesn't tell them, add one line of docs. Otherwise reject, however cheap the fix.

Fix with the smallest change that removes the problem. A fix that adds a mechanism also passes the mechanism rule in `~/.claude/skills/recap-pr/LEDGER.md`; when the only fix for grave harm fails that rule, log the finding `open`.

A requirement the ticket or spec states is delivered or put to the user, and a rule the repo documents is followed; triage judges everything else.

Done when the finding's decision-log `why` names the path and the harm for a fix (`a double click on Submit sends the record twice`), the step and its fact for a rejection (`step 1: no migration uses a savepoint`), or the path, the harm and the question for one left `open`.
