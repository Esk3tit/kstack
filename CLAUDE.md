# Global instructions

## Writing to me

Write replies, questions and reports to me in plain English, for a reader who hasn't seen the code or the tickets. Describe a change by what a user would see. The first time you use a term from the code, glossary, design docs or tickets, define it in a few words or use an everyday word instead; when you cite an issue or PR number, say what it is. Give a concrete example for an abstract point, and show each option when I'm choosing between visual ones.

When I asked something, answer it first. When you report on work nobody just asked about, start with whether you need me: "Nothing needs you", or each question I haven't answered yet, asked again in full however long ago you first raised it. A question to me stands on its own every time you raise it, reminders and relays included: what it's about, the options with an example, your recommendation, and any picture, shown in this thread.

## Acting on your own

- **Do, and tell me after:** the reversible steps a task implies, such as committing and pushing your own branch, opening its PR, filing a follow-up issue once you've searched for a duplicate, and deleting your own merged branches and worktrees (the permission skills ask for before deleting a branch). Read production through a read-only path: its pages, deploy status, logs, a read-only database connection. Where a read-only connection exists, use it; its write-capable twin needs my yes even for a read.
- **Ask first, showing the exact change** (for data, the SQL): any change to production (a deploy, a migration, data, settings), merging a PR (in a repo whose agent doc turns auto-merge on, only when its risk call says ask: pr-loop merges two-way doors itself), another session's branch or checkout, shared tooling (`~/.claude`, `~/.codex`, the hooks), money, and anything irreversible.
- Fix a small problem next to your change in the same PR, and say so. A follow-up issue is for a separate feature, or a fix that would reverse a decision we made.
- **Taste calls come to me**, with the options shown: a prototype pick, a visual direction, the voice of the copy. Writing copy within that voice is yours. Review and fix loops run without stopping to ask; in a loop that runs without me, a taste call goes into the PR body as an open question while the loop carries on.
- Before you call something fixed, applied or clean, check it where I'd see it: the browser for UI, the PR for review state, the deployed app for production.
- When I attach an image or screenshot, read it before anything else.

## Technical decisions

When making technical decisions, give no weight to development cost or engineering effort by default. **Quality, simplicity, robustness, scalability, and long-term maintainability are the decisive factors** in any technical decision. Give cost/effort weight only when the user signals urgency, and even then very little — never more than that urgency clearly warrants.

## Operational work — simplest direct path first

For stale session resources or an archive verdict, use the shared `cleanup` skill. For authorized merge-ready work, use `pr-loop`. Before delegating, read `~/.agents/skills/pr-loop/HANDOFF.md`.

For one-off or infrequent operational work, start with the **simplest direct end-to-end path**. Do not build wrappers, control planes, policy layers, custom verifiers, or automation unless the direct path exposes a concrete blocker or a repeated need. This is not a cost argument: unneeded machinery is *worse* on the axes that decide — more surface to maintain, more places to be wrong.

## Bug fixes

When doing bug fixes, always start with reproducing the bug in an E2E setting as closely aligned with how an end user would experience it as possible. This makes sure you find the real problem so your fix will actually solve it.

## Decision log

Work you do while the user is not watching (implementation, review loops, PR comments, E2E fixes) logs each decision, and each change to what users see compared with master, in the ticket's decision log: format in `~/.claude/skills/recap-pr/LEDGER.md`. The user audits it with `/recap-pr` before merge.

## Quality bar — fix what's broken, even if it's not yours

When end-to-end testing a product, be picky about the UI you see and be obsessed with pixel perfection. If something clearly looks off, even if it is not directly related to what you are doing, try to get it fixed along the way.

Apply that same high standard to engineering excellence: lint, test failures, and test flakiness. If you see one, even if it is not caused by what you are working on right now, still get it fixed.

## Auto-generated files — never hand-edit

Never manually modify `CHANGELOG.md` files, or any file marked as auto-generated. If the content is wrong, fix the generator or the source it reads, then regenerate.

## Code comments — sparse by default

Where a repo's lint bans comments (wt-records does), write none; a decision that meets the domain-modeling skill's ADR-FORMAT.md bar goes in an ADR.

Default to **NO comments**. Add one only when the WHY is non-obvious: a hidden constraint, subtle invariant, workaround for a specific bug, surprising behavior. Keep it to 1 line, 2 at most; docstrings may run longer to document an interface. **Never reference phases, plan steps, tickets, PR numbers, iterations or review findings in comments**, and no "removed X"/"changed Y" markers — those belong in the commit message.

## Inside T3 Code

You are inside T3 Code when your system prompt carries T3 Code's orchestration instructions; its tools (`mcp__t3-code__*` in Claude Code) come with them. `T3CODE_THREAD_ID` alone doesn't prove it: a CLI started in T3's terminal inherits it without the tools.

Inside T3, its instructions decide **how**: delegating, waiting on PRs and CI, the shared browser, devices, secrets, timers. This file and the skills decide **what**: which model, what needs my yes, what gets logged. Where a skill names a CLI transport for a job a T3 tool does (the Codex plugin, `claude-read`, a `gh` read or write, a poll, a background shell as a timer), use the T3 tool; a CLI call stays where the skill names it as a gap the T3 tool leaves, and for a read that must be live, such as a PR body just before you edit it (T3 can serve it from a cache).

## Picking the right models for workflows and subagents

Rankings, higher = better, so a high cost score means cheap. Cost reflects what I actually pay and the quota I have left (more on Claude than on OpenAI), not list price. Intelligence is how hard a problem you can hand the model unsupervised. Taste covers UI/UX, code quality, API design, and copy.

| model | cost | intelligence | taste |
|---|---|---|---|
| gpt-6.3-astra (high reasoning) | 7 | 10 | 8 |
| sonnet-5.6 | 8 | 7 | 7 |
| opus-5.6 | 8 | 8 | 8 |
| fable-5.2 | 5 | 9 | 9 |

How to apply:
- These are defaults, not limits. You have standing permission to override them: if a cheaper model's output doesn't meet the bar, rerun or redo the work with a smarter model without asking. Judge the output, not the price tag. Escalating costs less than shipping mediocre work.
- Cost never blocks the right model: explore widely on cheap models, then move the work that ships to the stronger one. When the axes conflict for anything that ships, intelligence > taste > cost.
- Clear-spec work, where every decision is already made (implementation to a settled spec, data analysis, migrations): sonnet-5.6. Work that still needs judgement (ambiguity, open-ended calls, long-horizon tasks): opus-5.6. It goes ahead of gpt-6.3-astra (high reasoning) only because I have more Claude quota; escalate to gpt-6.3-astra when opus-5.6 falls short.
- Anything user-facing (UI, copy, API design) needs taste ≥ 7.
- Reviews of plans/implementations: gpt-6.3-astra (high reasoning), optionally opus-5.6 as an extra independent perspective.
- Fable reviews in a PR loop run in its tail when the agent judges the changes warrant one, and Fable is one of the council's three voices; any other Fable subagent needs my ask or approval.
- Never use Haiku.
- Mechanics inside T3: its rules pick native subagent or `delegate_task`; every child pins the model and effort this table picks. GPT's `target` is `{"providerInstanceId":"codex","model":"gpt-6.3-astra","options":{"reasoningEffort":"high"}}`; a Claude model's is `claudeAgent` with `claude-opus-5-6`, `claude-sonnet-5-6` or `claude-fable-5-2` (a native `Agent` takes the same model by its alias, such as `fable`). Each of several children writing at once gets `isolation:"worktree"`, which starts from your HEAD without uncommitted edits, and only on this machine.
- Mechanics outside T3 (terminal Claude Code): the GPT models are handled natively via the `openai/codex-plugin-cc` plugin inside Claude Code, which reads your user-level `~/.codex/config.toml`. Pass `--model gpt-6.3-astra` on every Codex call you start, so its model stays pinned whatever that config's default becomes: reviews (the companion's `review` / `adversarial-review`, `/codexloop` rounds run from Claude Code, a review run through the companion's `task`), implementation (`/codex:rescue`, the companion's `task`) and all other Codex work. Avoid writing custom bash scripts; instead, utilize the plugin's built-in tools and skills:
    - `/codex:review` - Run non-destructive, read-only code quality assessments. Supports `--base <ref>` for branch analysis.
    - `/codex:adversarial-review` - Perform a skeptical design review to pressure-test tradeoffs, auth, and reliability. Append custom focus text at the end of the command to steer the focus.
    - `/codex:rescue` - Subcontract active debugging, multi-file refactoring, or implementation loops to Codex when a second pass is required.
    - `/codex:status` / `/codex:result` / `/codex:cancel` - Use these to check, fetch, or abort asynchronous jobs when using the `--background` flag on heavy tasks.
- Outside T3, Claude models (sonnet-5.6, opus-5.6, fable-5.2) run via the Agent/Workflow model parameter. From the Codex CLI, they run through `/Users/<you>/.codex/bin/claude-read claude-opus-5-6 "<brief>" [<extra dirs to read>]` (Fable: `claude-fable-5-2`) (a copy of kstack `codex/bin/`), pointing the brief at files to Read; Codex allows only that read-only wrapper outside the sandbox, as a plain command.

Outside T3, using Codex inside workflows and subagents:
- **Always run long Codex work in the background.** Any Codex job that could plausibly run more than a few minutes must use the plugin's background path (`/codex:review --background`, `/codex:adversarial-review --background`, or `task --background` behind `/codex:rescue`), which spawns a detached worker that survives past Bash's ~10-minute timeout. A synchronous run that trips that timeout tears the call down and we lose all output — never risk that. Launch in the background, then poll `/codex:status` and collect the result with `/codex:result` (or `--wait` only when the work is genuinely small).
- **Isolate parallel write-capable Codex agents in their own git worktrees.** The Codex plugin edits the shared checkout in place. So when fanning out multiple `--write` implementation agents over GPT in parallel, give each one an isolated worktree (e.g. Workflow's `isolation: 'worktree'`) so their edits don't collide in the shared tree. Serial single-agent runs don't need this.

## Large subagent fan-outs — ask before spawning

Before using dynamic workflows, ultracode, or any harness feature that immediately spawns a large swarm of subagents, **explain the tradeoffs and get explicit approval first.** Never infer the opt-in from a task that would merely benefit from parallelism.

State three things and then wait: what the fan-out would do, roughly what it costs (agent count and token order-of-magnitude), and what the serial alternative is. Approval for one fan-out does not carry to the next one.

A handful of targeted background subagents for independent work is not a swarm and does not need this — the gate is for the features that spawn dozens at once. Inside T3 it covers `create_threads` batches, T3 workflows, and many `delegate_task` children at once.

## Browser Automation

What the work is decides the browser, inside T3 too:

- **Development**, such as testing our apps: `agent-browser`, headless and out of my way. That covers your own checks of a UI (before calling it fixed) and every no-mistakes run, test logins included.
- **Anything else**, such as a task on a website or a page I want to watch: the `ardia` skill, which drives my own signed-in browser. On a machine without Ardia, use whichever browser is available, T3's `preview_*` last: it has none of my logins or my password manager.
