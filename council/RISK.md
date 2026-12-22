# Risk mode

Read this when pr-loop's step 8 rates a PR's final head before merging it. The tier decides who merges: low and medium merge on their own, high goes to the user.

## Hard floors

A change that touches any of these is **high**, whatever a voice says:

- the production database's migrations or schema;
- sign-in, permissions or secrets;
- payments or billing;
- legal text, such as the Terms or the Privacy Policy;
- a release or version bump;
- the files that decide risk or merging: this skill, the pr-loop skill, the repo's floor doc and its CI gates (workflows, required checks).

The repo's floor doc (`~/.agents/skills/pr-loop/MERGE.md`, **Opting in**) names the concrete paths for each floor, and any floors of its own. Check the whole diff against both: the paths, and the floors themselves for a hunk the paths miss, such as a migration in a new folder or a token read in a new module. A floor hit skips the council; the tier is high and its reason names the floor and the file.

## The question

Brief each voice ([SKILL.md](SKILL.md), **Voices**) with the whole change: the diff (`git diff <merge-base> <head>`), the ticket, the PR description and the hand-back block. Ask:

> Rate this change's merge risk by what a user meets if it is wrong, judging the whole change rather than which paths it touches. **Low:** a mistake shows at once and a revert undoes all of it (copy, styling, docs, tests, internal tooling). **Medium:** it changes behaviour users rely on, and a revert still undoes all of it. **High:** a mistake can lose or corrupt data, cost money, expose private data, lock someone out, or look right while being wrong; or a revert would not undo it, such as data written in a new shape. Answer with two lines: `Tier: low|medium|high` and `Reason: <one line>`.

## The tier

One round. The tier is the **median** of the three voices, with `no answer` counted as high, so a missing voice never lowers it. Its reason is the reason of a voice that gave the median tier, or, when only missing answers make the median, `no answer from <voices>`.

Done when the tier and its one-line reason are logged and in the PR's council table ([SKILL.md](SKILL.md), **Recording**).
