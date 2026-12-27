# Changelog

## 1.9.0 — 2026-12-26

**Update if you run a current Copilot CLI: the loop stops were not working.** Ports what a real project
learned after 1.8.0, and two rules it had that the bundle lacked.

- **The runners read the newer log format.** The CLI now indents action lines, names the argument on the
  same line, adds `$` for shell calls and marks file actions by type (`MD`, `{}`, `PY`, …). The old parser
  saw no action in 885 of 2,034 real runs of 60+ log lines, so the `loop` and checker stops could not
  fire; the new one sees actions in all of them and still reads the older format. `pipeline-stats.sh` had
  the same fault and reported zeros for first edit and re-reads.
- **`DETECTOR_BLIND`** in HEALTH when a log of 60 lines or more shows no tool call.
- **`REFUSED_EDIT_STOP`** (default 20, stop reason `refused_edits`): edit calls refused in a row for a
  missing `old_str`. Replayed on 1,696 runs, 20 ends the nine worst and cuts none that was recovering.
- **Agents may not write anywhere under `.github/`** (before: agents, permissions and workflows only;
  local actions also run in CI).
- **Never weaken a check to make it pass, and fix what you touch**: in the agent rules, the crew rules,
  the `AGENTS.md` block, both reviewer editions and `/feature`'s review focus.
- **Crew playbook**: every plan that changes production code gets a reviewer run (small, safe changes
  excepted); what the owner catches is logged as `OWNER CAUGHT`; new seeding and briefing habits
  (source-text guards, write-in-flight interleavings, CRLF files, unfamiliar SDKs, vacuous guard tests);
  the docs keeper stays within the byte headroom it is given.
- **`pr-scope-guard`**: a rollback must not break what the test command cannot see.
- Regression suite: 11 new checks (78 in all, all passing); 7 of them fail on 1.8.0.
- **Not fixed:** the Windows runner reads only the older log format. There was no PowerShell to test a
  port with. The project's Windows gateway and crew scripts are still not part of the bundle.

## 1.8.0 — 2026-12-07

Catches the bundle up with two months of use in a real project (about 360 plans since 1.7.1).

- **The crew, an optional second team** (`install.sh --with-crew`, macOS/Linux): scout, architect,
  builder, prover, reviewer and docs keeper, each a Copilot agent with its own write ceiling
  (`crew-*.flags`), run by `crew-run.sh`. A run's write permission is a list of paths (`--scope`); the
  runner refuses a scope outside the agent's ceiling, refuses two live runs with overlapping scopes and
  caps live writers (`MAX_PARALLEL_WRITERS`, default 2), so builders can work in parallel without
  overwriting each other. Models are set per agent in `.claude/crew.env`: build with one model family,
  check with another. `/crew <request>` is the governor's playbook; `.claude/crew.md` is the charter and
  change log. The shared pipeline is untouched: delete the crew's files and it is gone.
- **`plan-lint.py` and the Docs delta table.** Plans carry a table of the doc sentences the change adds,
  changes or removes, with exact markers. The governor runs `plan-lint.py before <plan>` after planning
  (structure, every scenario says why it fails without the change, every Old marker really is in its
  doc, every "Backed by" id exists) and `plan-lint.py after <plan>` after the docs phase (every New
  marker is in its doc, every Old marker is gone). A docs keeper's "done" is a claim; this is the check.
- **The Input-reality checklist** in the crew rules: for any feature that reads stored values or
  settings, the seed answers who writes them, in which unit, what unfinished or deleted records look
  like, what changes while a screen is open, time edges, load cost, wording and slot competition.
- **Earlier runner stops** (`run-agent.sh` and `crew-run.sh`): `DENIED_STOP` (any agent, 12 denied calls),
  `CHECKER_REPEAT_STOP` (planners and the reviewer, one non-edit command 25 times) and `CHECKER_READ_STOP`
  (the reviewer, one file read 25 times). Measured on 363 runs: healthy runs stay under 10 denials and
  20 repeats; the loops they cut were 43 denied `python3` calls and 40-50 identical `git-diff`s.
  Implementers keep `REPEAT_STOP` because they re-run one test 15-23 times legitimately.
- **A per-role model reaches the provider.** The runner now also sets `COPILOT_MODEL`,
  `COPILOT_PROVIDER_MODEL_ID` and `COPILOT_PROVIDER_WIRE_MODEL` from the role's model; a shell profile
  that pins them to one model no longer overrides `PLANNER_MODEL` / `REVIEWER_MODEL`.
- **Agent rules**: every `edit` call carries both `old_str` and `new_str` (three runs once looped 100-200
  times on a malformed call); reviewers read in ranges of at least 100 lines and treat missing docs as
  no finding while a docs phase is in flight.
- **`/feature` lessons**: a change to a shared fixture lists every reader; never ask an agent for a
  computation the gateway cannot run; after a stopped run, look for `MUTANT` residue; before the
  reviewer runs in an uncommitted tree, `git add -N` the new files so `git-diff` shows them.
- Regression suite: 27 new checks (67 in all, all passing) for the stops and the crew's install, scopes,
  writer cap, rules injection and plan checker.
- **Not ported:** the Windows editions. The project's Windows gateway rewrite (`gateway.cmd` launcher,
  `doctor`) and crew runner were written without a PowerShell to run them on, so they stay out of the
  bundle until someone executes them. `--with-crew` refuses `PLATFORM=windows`, and the Windows runner
  does not know the new stops.

## 1.7.1 — 2026-10-09

- **`WAIT_MINUTES` defaults to 25** (was 15). Every `wait` return wakes the governing Claude session for
  a full turn, which re-sends the whole session; in a day-long session those turns dominate Claude's
  cost. The runner stops broken runs by itself (loop, denied, filler, no_write, stalled), so mid-run
  check-ins add little. Keep it under the Bash timeout in `.claude/settings.json` (60 minutes).

## 1.7.0 — 2026-10-08

- **`start` returns at once** with the RUN_ID; `wait` blocks (run it in the background). A governor
  that loses the "run in the background" rule, for example when its context is compacted, now loses
  seconds instead of freezing its session for up to `WAIT_MINUTES`.
- **`COPILOT_REASONING_EFFORT` defaults to unset** (the model's default). Measured on
  deepseek-v4.1-flash, `max` raised output per request 582 -> 959 tokens (reasoning 372 -> 723) and
  doubled the uncached share of input: about twice the cost per request, with no visible quality gain.
- **Briefs quote the code to change**: for an item that changes existing logic, the brief carries the
  current lines (up to ~20). Every no-write stop so far had file-and-line pointers only, and each
  re-brief with the code written out wrote files within minutes.
- First seeded plans: planners kept every seeded entry and raised 2 seed inaccuracies as Open
  questions; seeded planner runs took 17 and 26 min against 45 min for the last unseeded one.

## 1.6.0 — 2026-10-07

- **The governor seeds each plan** (`/feature` step 2): it writes the Goal, Decision Ledger, core
  scenarios (fixture, expected outcome, why it fails without the change), phase outline and code
  pointers, about 100–150 lines, before the Copilot planner expands the rest. Every plan revision
  measured so far traced to a decision or a scenario the governor then had to find by reading code;
  the seed puts that work first. The planner keeps seeded entries as written (agent-rules.md), the
  governor checks them against `.work/<slug>/seed.md`, and the friction SUMMARY records "Seeded".
- **`pipeline-stats.sh`** (macOS/Linux): what a window of runs cost and produced. `/feature` pastes it
  into each unit's SUMMARY; `/retro` starts from it. `STATS_PATHS` in `pipeline.env` sets which code
  counts as produced.

## 1.5.0 — 2026-10-07

- **Reasoning effort is a setting** (`COPILOT_REASONING_EFFORT`, default `max`; empty = the model's
  default), passed as `--reasoning-effort` to every agent run. Reasoning is billed as output and slows
  requests; max suits a cheap, fast model. Verify the provider accepts it with one small run.
- Regression suite: 36 checks.

## 1.4.0 — 2026-10-07

- **Agents run with `--no-custom-instructions`** (setting `COPILOT_NO_CUSTOM_INSTRUCTIONS`, default 1).
  Copilot otherwise loads `AGENTS.md` (and related files such as `CLAUDE.md`) into every model request,
  although agents already get their rules from `agent-rules.md` and project facts from their agent
  file. The one section only `AGENTS.md` holds, "Known long-running or hanging commands", is injected
  into the prompt by the runner. Expected saving: the size of those files on every request (a few
  percent of each request). Set 0 to restore the old behaviour.
- Confirmed on Copilot CLI (`copilot instruction list`): agent runs were loading both `AGENTS.md` and
  `CLAUDE.md`, about 4,300 tokens on every request in the project measured (~7% of a request).
- Agents also run with `--disable-builtin-mcps` (no GitHub MCP server: agents never need GitHub
  access) and `--usage-output-file .work/runs/<RUN_ID>/usage.json` (exact usage, even for stopped runs).
- Regression suite: 33 checks.

## 1.3.1 — 2026-10-07

- `tests/macos/regression.sh`: one command that installs the bundle into a throwaway repo and checks
  every gateway and runner guard added in 1.1–1.3 (28 checks). The Windows scripts remain unexecuted.
- Measured after 1.3 (one night, 15 runs): fix rounds fell from 19% to 10% of tokens, no run briefed
  under 1.3 lasted 45 minutes, `prove-red` caught two tests that proved nothing before review, and the
  no-write stop fired once. Tokens per changed line stayed at ~27k, as in every version so far.

## 1.3.0 — 2026-10-06

Measured on a full day after 1.2: the same output as the previous day for 14% fewer tokens per PR,
briefs fully compliant, far fewer runs reading without writing. The remaining waste: fix rounds (19%
of tokens, mostly tests that proved nothing), runs of 55–61 minutes (24%), and repeated test runs.

- **`prove-red`** (gateway): runs the named check on a temporary checkout of a commit (usually HEAD)
  with the agent's test files carried over. RED AT proves the test detects the change; GREEN AT means
  it proves nothing (exit 1). An optional `base-setup` check prepares the checkout. Agents must paste
  the verdicts; the reviewer spot-checks with it; the governor treats a missing or GREEN verdict as a
  failed verify.
- **One concern per run:** a `LONG_RUN` warning past `LONG_RUN_MINUTES` (30); briefs never cover two
  phases; plans keep phases to 8 items; implementers stop at a finished item when unplanned work grows.
- **Test economy:** while working, run only the touched tests; the full suite once at the end and
  again only after a fix; another suite only if its sources changed.

## 1.2.0 — 2026-10-06

From measuring 30 runs after 1.1: reliability improved (no loops, no degenerated runs, every phase
green on first verify, chunked re-reads of spilled output 162 → 6), cost per line of change was flat,
and per-run efficiency got worse in four ways this release addresses.

- **Standing rules in one file.** `.github/copilot/agent-rules.md` (by role) is appended to every
  prompt by the runner; `/feature` no longer has a paste-in footer. After 1.1, the governor kept
  copying an outdated footer from earlier briefs (24 of 24 implementer briefs), so the new cost rules
  never reached agents.
- **No-write stop.** The runner stops an implementer that has changed no file after `NO_WRITE_STOP`
  (default 20) minutes, and HEALTH shows `FIRST_WRITE` and `TOP_READ` (most re-read file across line
  ranges). One run read for 30 minutes (plan 27×, two files 20× each) and wrote nothing.
- **Built-in searches count** in loop detection (`/ Search` lines); with shell grep denied they grew 15×.
- **Deletions through checks are reverted.** The gateway restores tracked files a check deleted and
  fails the check; agents list needed deletions as "Governor actions" and the governor makes them. An
  agent had deleted files by running a throwaway test through the gateway.
- **Code pointers.** Briefs give file + symbol (+ line) per item; plan items name file and symbol.
  The stalled phase's retry with pointers wrote files within 10 minutes.

## 1.1.1 — 2026-10-05

Restored rules found missing by a line-by-line regression check of a project's migration to the bundle
(old agent files against new, by meaning):

- Reviewer: scope triage at review (more than 6 findings → fix critical and mechanical ones, plan the
  rest, never review → fix → review); read one intent doc (the cap does not limit 4d); a
  zero-implicated 4d result means the step was skipped; the handoff's Docs section is checked; cited
  tests are looked up by exact group and test name.
- Implementers: finish or roll back the item in progress before a scope stop.
- Planners: re-invoked with scope moved out of an oversized PR, plan only that scope.
- `/feature`: the governor's own "verification is observed output" rule; start from the docs index.
- `/run-pipeline`: scope checks after each implementation agent and after the review.
- Runner (macOS): `STRAY_LOOPS` health line for orphaned busy-loop shells.
- Permissions: agents may not write `.github/workflows/**`.

## 1.1.0 — 2026-10-04

Lessons from a project running this pipeline, plus fixes from an analysis of its run
logs and friction log (see RECOMMENDATIONS.md §2 for the measurements).

**Runner**
- Loop detection keys shell calls on the command and reads on path + line range, and counts failed
  and denied calls (`✗`). The old title-based counter missed a 536-repeat loop and a 652-retry denial loop.
- New auto-stops: `denied` (REPEAT_STOP denials) and `filler` (one prose line repeated
  max(200, 5 × REPEAT_STOP) times: a degenerated model).
- HEALTH adds `DENIED`, `TOP_TEXT_REPEAT`, `TOKENS` (Copilot's totals) and `HIGH_LOAD`.

**Gateway**
- Output over 200 lines or 16 KB is summarised (first lines, failure-looking lines, last lines); the full log
  is kept in `.work/gateway/`. Option `full-output` opts a check out.
- Option `new-files-only`: refuse tracked files (for formatters while the repo is not format-clean).
- `delete-scratch <TEST_ROOT>/zz_<name>`: an agent removes its own untracked probe file.
- `git-show` accepts `--name-only` and `--name-status`.
- (follow-up) The summary also triggers above 16 KB: 196 lint notices are only ~200 lines but 37 KB.

**Plans and scope**
- One folder per plan: `<plan>.md`, `<plan>.evidence.md`, `<plan>.review.md`. The governor creates
  the folder (Copilot's create tool cannot make directories).
- New `.github/copilot/pr-scope-budget.md` and the `pr-scope-guard` skill, run at plan, phase and
  review checkpoints by `/feature`, `/plan` and `/run-pipeline`.

**Governor (`/feature`)**
- New Cost section: one concern per run, plan sections instead of whole plans, closed fix briefs,
  never asking an agent to verify what its tools cannot check.
- Plan validation by re-derivation (re-implement rules, check every fixture number, read the function
  behind framework claims, mutation checks name their seed).
- Hard rules for decision ownership, scope, and machine hygiene; planners never count lines.
- One phase per run is now the default.
- Short ordered review briefs; the reviewer creates its review file first. Test-name comparison in
  the governor's own review.
- Footer: no filler turns, no re-reads, denied commands never retried, no probe files, minimal edits
  checked by diff, no real-clock thresholds, exact-restore mutation checks, stop when an unpredicted
  existing test goes red, decisions win over step text, evidence out of the plan.
- Friction SUMMARY records model requests.

**Agents**
- Copilot preamble: gateway spelled exactly, no `cd` or chains, summarised output, never retry a
  denial, every turn calls a tool, no re-reads.
- Implementers: "Edits, Probes and Tests" section; evidence goes to the evidence file; scope stop.
- Planners: plan folder and budget; anti-patterns from real plan defects; one phase ≈ one ten-step run.
- Reviewer: writes `<plan>.review.md` (created first). The Claude edition gains `Write`, without
  which it could not create the file.
- `/retro` ranks runs by model requests.
