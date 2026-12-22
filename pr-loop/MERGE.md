# Merging by risk call

Read this at [SKILL.md](SKILL.md)'s step 8.

Four principles settle every case, including the ones not written here:

- **The base branch has authority.** The opt-in, the floors and the one-way doors come from the remote base branch as just fetched, so a PR cannot loosen its own gate.
- **The door decides who approves.** A one-way door is the user's; a two-way door is yours.
- **The blast radius decides how much proof.** Contained merges on the gate alone; wide also needs a browser pass before the merge and, where merging deploys, a look at production after it.
- **Unsure means stop.** When a step cannot be done or confirmed, change nothing more, and tell the user what stopped it and what production runs now.

## Opting in

A repo opts in when GitHub requires its CI check on the base branch and its `AGENTS.md` or `CLAUDE.md` holds this line, linking its **risk doc**:

```markdown
Auto-merge: on. pr-loop merges a PR itself when its risk call says merge; its floors and one-way doors are in [docs/agents/risk.md](docs/agents/risk.md).
```

Read both files with `git fetch origin +refs/heads/<base>:refs/remotes/origin/<base>`, then `git show origin/<base>:<path>`; a plain fetch leaves the ref stale in a single-branch clone. In any other repo, the user merges.

## Steps

1. **Call.** Take one `Merge-ready: yes` PR into the default branch and make its risk call on the final head (`~/.agents/skills/council/RISK.md`): **ask**, **merge contained** or **merge wide**. A PR that is stacked, or that needs a PR in another repo, is the user's to merge.
2. **Ask.** Put one question the user can answer without opening the PR: its link, what changes in plain words, a screenshot from SKILL.md step 5 when a user would see the change, what would stay changed after a revert, and how that could be undone or survived. Approval stands in for the wide proof; go on to the gate.
3. **Gate.** Right before merging, read the PR live (`gh-axi`; T3's copy can be a minute old). It merges when all of these hold:
   - the head, the opt-in and the risk doc are the ones the call used, and the base has gained no commit touching this PR's files;
   - no person is holding it: it is open, not a draft, with no changes requested, no unresolved thread and no open review-body item ([COMMENTS.md](COMMENTS.md));
   - GitHub reads `mergeStateStatus: CLEAN`, and `python3 ~/.claude/skills/recap-pr/facts.py <pr> --checks <head>` and `~/.claude/skills/recap-pr/log.sh --check <head> <pr>` both pass. Check all three yourself: your token can bypass the required check, so GitHub may not stop you;
   - no `/no-mistakes` block in the PR description reads FAIL, and for a wide merge one holds a PASS on this head with the intent `wide merge`, covering each key journey at phone and desktop width. If that PASS is missing, run it, then read the whole gate again.

   A gate that fails on something you can fix goes back through SKILL.md from step 3, and the new head gets a new call.
4. **Merge** by squash, pinned to that head: `pull_request_merge` with `expectedHeadSha` in T3, else `gh pr merge --squash --match-head-commit <sha>`. Leave GitHub's auto-merge alone, and keep `--admin` for step 5's revert only. Confirm it merged, and log it.
5. **Look**, for a wide merge where merging deploys. Once the repo's deploy check says the merge is live, walk the same journeys on production in a browser, stopping before anything that writes, sends or charges (`/no-mistakes` refuses production, so drive the browser yourself). A journey that passed before the merge and fails now means revert at once: open the revert as a PR and merge it without waiting for checks, review or a risk call (`gh pr merge --squash --admin --match-head-commit <sha>`), then look again once it is live.
6. **Report** one message: the PR, the merge commit, what a revert restores or the lasting effect, and what production runs now. A merge that step 5 covers adds `healthy`, `reverted` or `blocked: <why>`, and is reported before cleanup. Then follow [MERGED.md](MERGED.md).

Done when the PR is merged and reported, or its question or blocker is with the user.
