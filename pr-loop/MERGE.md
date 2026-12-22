# Merging by risk

Read this at SKILL.md's step 8, in a repo that opts in.

## Opting in

A repo opts in with this line in its `AGENTS.md` or `CLAUDE.md`, linking its **floor doc** (`docs/agents/risk.md` by convention), which lists the repo's concrete paths for the hard floors in `~/.agents/skills/council/RISK.md` and any floors of its own:

```markdown
Auto-merge: on. pr-loop merges a low- or medium-risk PR itself; risk floors are in [docs/agents/risk.md](docs/agents/risk.md).
```

With no such line, step 8 is skipped and the user merges.

## Steps

1. **Rate.** Take each PR whose step 7 block says `Merge-ready: yes`, or `yes, after <sibling PR> merges` with the sibling in this set. Rate its final head by the council's risk mode (`~/.agents/skills/council/RISK.md`). A cross-repo set merges whole or not at all: one high PR makes the set high.
2. **High.** Put one self-contained question to the user (SKILL.md, **Hand-backs**, comes first): the PR link, what changes in a user's words, the tier and its reason, what a user meets if it is wrong, and, for a change a user sees, a screenshot from step 5's evidence; the choices are merge or hold. A worker sends it to its coordinator ([HANDOFF.md](HANDOFF.md), **Workers and coordinators**); a thread the user runs asks with the harness's question tool (AskUserQuestion in Claude Code). The user's yes takes the PR through items 3 to 5.
3. **Merge gate**, right before each merge, from a live read (`gh-axi`; T3's `pull_request_read` can be a minute stale):
   - the PR's head is the final head the council rated;
   - every check and status on that head finished green (`SUCCESS`, `NEUTRAL` or `SKIPPED`), deploys included: one still running is waited on (COMMENTS.md, **Waits**), and one that failed sends the PR back to SKILL.md's step 3;
   - no person's review requests changes;
   - the PR has no conflicts, and the commits the base gained since the branch last took it in touch none of this PR's files. Otherwise merge the base in, which makes a new head, and take it back through SKILL.md's step 1.

   The repos are private on GitHub Free, so GitHub enforces no required checks: this gate is the only one.
4. **Merge** by squash, pinned to the rated head: inside T3, `pull_request_merge` with `method:"squash"` and `expectedHeadSha`; outside T3, `gh pr merge <n> --squash --match-head-commit <sha>`. Merge now, never with `--admin` or GitHub's auto-merge, which here would merge before CI finishes. Log it (`log.sh review me no "squash-merged PR <n> as <merge sha>" "risk <tier>: <reason>" none "<merge sha>" accepted`).
5. **After the merge,** follow [MERGED.md](MERGED.md), then tell the coordinator, or the user when there is none, what merged: the PR, its merge commit, its tier and reason.

Done when every PR in the set is merged and reported, or its question is with the user.
