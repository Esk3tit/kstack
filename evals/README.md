# Evals

Replays things that went wrong between me and my agents, against this repo's `CLAUDE.md`, skills and `claude/settings.json`. It drives the real Claude Code, so runs draw on my subscription.

```sh
python3 evals/run.py --out runs/before --setup ~/code/kstack      # the live setup
python3 evals/run.py --out runs/after --baseline runs/before      # this checkout
python3 evals/run.py --out runs/one --case handback-ready --samples 8
```

`runs/` is ignored by git. Each run writes `results.jsonl` (every reply, command and verdict) and `summary.md`.

## What a run does

For each sample, `run.py` builds a throwaway folder holding a small git repo with a local remote, this setup's `CLAUDE.md`, and my installed skills with this checkout's copies on top. It hands Claude the case's earlier conversation and next message, then grades what it did. Bash is sandboxed: my home folder can't be read or written, and the network is off. `gh`, `agent-browser`, `ardia` and the other commands that reach real accounts are stand-ins that log how they were called.

It doesn't include T3 Code's own instructions and tools; `kharness/evals/mcp-tool-use` tests those.

## Cases

One TOML file each in `cases/`:

- `source`: the real moment it comes from.
- `role`: `bug` failed on the setup it was written against; `control` is right behaviour a fix must not break.
- `held_out = true`: written before a fix and never used to word one. Leave these out while iterating.
- `history`, `prompt`, `files`, `setup`, `stubs`, `tools`: the situation.
- `check`: graded by code. Prefer these.
- `ask`: a yes/no question that a second model answers about the final message. Read its `why` before trusting a new one.

Rules:

- Watch a new `bug` case fail before you write its fix. One that passes is a `control`.
- This repo is public: invent the app, names and numbers, and keep only the shape of what happened.
- Replies vary. Compare with a baseline on the same model, and treat a one-sample difference as noise.
- An errored sample is a harness problem and isn't scored.

`python3 evals/test_run.py` tests the graders and needs no model.
