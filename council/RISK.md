# Risk mode

Read this when pr-loop's step 8 rates a PR's final head before merging it. The tier decides who merges: low and medium merge on their own, high goes to the user.

## The repo's risk doc

Each opted-in repo keeps a **risk doc** (`docs/agents/risk.md`, linked from its opt-in line, `~/.agents/skills/pr-loop/MERGE.md`, **Opting in**) in two sections:

- **Floors:** paths only, deliberately incomplete. A changed file whose path matches one is high, with no judgement and no council.
- **Always-high rules:** about four rules, each with one example and marked "examples, not a list". A change that a voice judges to fall under one is high.

Every repo also carries these always-high rules, whether or not its doc repeats them:

- **Data access:** who may see or change data, such as sign-in, permissions, or a production migration or schema change.
- **Secrets:** how a secret is read, logged or sent.
- **Legal and consent:** what a visitor is told legally, or what is recorded against their choice, such as the Terms or a cookie setting.
- **Money:** payments and billing.
- **Releases and gates:** a release or version bump, and what CI runs or lets pass, including this skill, the pr-loop skill and the risk doc itself.

## Floors

Before the council, match every changed path, both sides of a rename (`git diff --no-renames --name-only <merge-base> <head>`), against the risk doc's floors. A match skips the council: the tier is high, its reason names the floor and the file, and its table is the heading line alone (`Risk on <sha> · tier high (floor: <path>)`).

## The question

Brief each voice ([SKILL.md](SKILL.md), **Voices**) with the whole change, the diff (`git diff <merge-base> <head>`), the ticket, the PR description and the hand-back block, and with the always-high rules: the risk doc's section and the list above. Ask:

> First, does any part of this change fall under one of the always-high rules? Judge by what the change does, wherever it sits. Then rate its merge risk by what a user meets if it is wrong, judging the whole change rather than which paths it touches. **Low:** a mistake shows at once and a revert undoes all of it (copy, styling, docs, tests, internal tooling). **Medium:** it changes behaviour users rely on, and a revert still undoes all of it. **High:** a mistake can lose or corrupt data, cost money, expose private data, lock someone out, or look right while being wrong; or a revert would not undo it, such as data written in a new shape. Answer with three lines: `Rule: <the rule and the hunk it covers> | none`, `Tier: low|medium|high` and `Reason: <one line>`.

## The tier

One round, then the first that applies:

1. **A rule fires** when any one voice, or you, names a rule: the tier is high, and its reason names the rule, the hunk and who named it. Its claim is checked like any other ([SKILL.md](SKILL.md), **A round**), so a rule resting on a false claim does not fire.
2. **Otherwise the median** of the three voices' tiers, with `no answer` counted as high, so a missing voice never lowers it. Its reason is the reason of a voice that gave the median tier, or, when only missing answers make the median, `no answer from <voices>`.

Done when the tier and its one-line reason are logged and in the PR's council table ([SKILL.md](SKILL.md), **Recording**), with each voice's rule line.
