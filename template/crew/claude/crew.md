# The crew

An optional second team, installed with `--with-crew`. The governor (Claude Code) designs, runs and
improves its own team of Copilot CLI agents, alongside the shared pipeline (`/feature` and the planner,
data-architect, developer and code-reviewer agents), which the crew never edits. Everything of the
crew's is a new file; deleting the files listed below removes it.

Question the crew answers: can a leaner, more specialised team, with two model families and safe
parallel runs, build with fewer fix rounds and fewer tokens per changed line than the shared pipeline?
Measure it with `.claude/scripts/macos/pipeline-stats.sh` and the friction log, not with opinion.

## What belongs to the crew

| Path | What |
|---|---|
| `.github/agents/crew-*.agent.md` | the six agents |
| `.github/copilot/permissions/crew-*.flags` | each agent's write ceiling (paths), on top of the shared `common.flags` (read-only use) |
| `.github/copilot/crew-rules.md` | standing rules, injected by the runner by role |
| `.claude/crew.env` | models per agent, limits, parallelism cap |
| `.claude/scripts/macos/crew-run.sh` | the crew's runner (a copy-and-change of `run-agent.sh` with write scopes) |
| `.claude/scripts/macos/plan-lint.py` | the governor's plan checker: plan structure and the Docs delta table against the real docs, before building and after the docs phase |
| `.claude/commands/crew.md` | the governor's playbook (`/crew <request>`) |
| `.claude/crew.md` | this charter and the change log |

Shared and read-only for the crew: `common.flags`, the gateway and `gateway.conf`, `with-opencode.sh`,
`with-timeout.sh`, `pipeline-stats.sh`, `pr-scope-budget.md`, the hang notes in `AGENTS.md`.

## Roster

| Agent | Writes | Why |
|---|---|---|
| crew-scout | `.work/crew/**` | read-heavy, cheap input; its output is verified by quotation |
| crew-architect | plans | expands the governor's seed into phases builders can execute without research |
| crew-builder | source, tests, docs | one phase per run, test-first; copy it per lane (data, app, a second language) when the project needs different rules |
| crew-prover | tests only | a second model family checks the builders' tests with `prove-red` or a mutation |
| crew-reviewer | review files | a second model family reviews against the plan |
| crew-docs-keeper | docs, plan evidence | cross-checks every doc claim against code and a test |

Set one model per agent in `.claude/crew.env`. Build with one family and check with another. The split
is a hypothesis: the friction log and `pipeline-stats.sh` decide whether to move an agent.

## Principles

1. The write scope is the safety mechanism for parallel work: a run's write permission is a list of
   paths, the runner refuses overlapping scopes and caps live writers (`MAX_PARALLEL_WRITERS`).
2. Small fixed prefix: every request re-sends the agent file plus rules. Agent files stay lean; project
   knowledge is pulled from the docs by pointer, not pasted.
3. A different model checks the work than wrote it.
4. Nobody grades their own tests: the prover decides whether a guard guards.
5. The governor verifies every claim itself (lint count, full suite, diff against Predicted Files,
   mutations re-applied by hand). An agent's "done" is a claim.
6. Parallelism buys time, not tokens; more agents means more fixed prefixes. Spawn extra agents only for
   disjoint work that would otherwise wait.
7. Unchanged from the shared pipeline: gateway-only shell, no allow-all, no git by agents, the owner
   decides product behaviour.
8. Docs are part of the change. The plan carries a Docs delta table (sentences added, changed, removed),
   and `plan-lint.py` checks it against the real docs before building and after the docs phase.

## Change log

Append one entry per unit: the friction entry it answers, the file changed, and the measure that will
show whether the change helped. The governor acts on `[crew]` friction (see `/crew`); never loosen a
safety rule (permissions, gateway-only shell, write scopes, git ownership) to make a run pass.
