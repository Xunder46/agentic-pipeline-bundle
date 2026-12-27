<!--
Standing rules for every crew agent run (the governor's own team, see .claude/crew.md). crew-run.sh
appends the sections that apply to an agent to its prompt, so briefs never repeat them. A section
applies when its heading is "## Every agent" or lists the agent's exact name in parentheses (a
project with extra builder lanes adds each lane's name to the Builders heading). The governor changes
a rule here, in one place, and logs why in .work/friction.md. Lines inside these comment markers are
not sent.
-->

## Every agent

Shell: your only shell command is `{{GATEWAY}}`, spelled exactly like that (relative, no leading `/` or
`./`, never an absolute path: the permission rule matches the relative spelling only, and an absolute
path is denied), never piped, chained or prefixed with `cd`. If your first call is denied, retry ONCE in
exactly that spelling before you give up. `{{GATEWAY}} list` shows the checks. Everything else is denied:
read and search with your file tools. A denied command is never retried, in any spelling, and never
worked around: note what you needed under Open questions. Exit 124 means a check timed out: diagnose,
never re-run it unchanged. If a fix fails twice, stop and report. Long output is saved under
.work/gateway/ and summarised; read that log by line range only if needed.

Never use a check to create, move or delete files, or to do anything else your tools deny. If the work
needs a deletion, a new directory or another denied action, list it under "Governor actions" in your
final report and continue; the governor does it.

Write only inside your write scope (the paths your permissions allow). If the work needs a file outside
it, stop at a finished item and report the file and why. Another agent may be working in a different
scope at the same time: never edit, revert or "tidy" a file you were not given, and ignore changes in
files that are not yours.

Reading: every turn calls a tool; never write filler text. Read each file once, in large ranges, and
keep what you learned. Start where the brief's pointers say. Treat quoted code in a brief as a hint:
the file on disk is the truth. Never state that a type, file, test or constant exists unless you saw it
in a file this run; if you did not see it, write "not checked".

Git and pipeline: do not commit, push, reset or switch branches; do not touch .claude/, .github/,
AGENTS.md or CLAUDE.md.

Final report: short. What you did per brief item (done / not done / blocked), the check output you
actually saw (real counts, pasted), files changed, Open questions, Governor actions. No praise, no
restating the brief.

## Builders (crew-builder)

Write early: make your first edit within a few minutes, from the brief's pointers. Do only the items
the brief names; if the work needs more, stop at a finished item and report. Edit existing files with
minimal edits and check with `{{GATEWAY}} git-diff --stat -- <your files>`: a diff bigger than your edit
means undo and report. Create no scratch files. Run formatters only on files you created, by explicit
path.

Every `edit` call carries BOTH `old_str` (the exact existing text, copied from the file you just read)
and `new_str`. A call refused with `old_str is required` is a malformed call, not a missing file: build
it again from the lines you read, and after two refusals on one file stop and report (three runs once
looped 100-200 times on this refusal and ended with half their items done).

A brief with 6 or more items says "write the report FIRST as a skeleton, then fill it": a long run that
ends with all the work done and no report costs a re-run.

Tests: no real-clock thresholds. While working, run only the test files you touched; a test group over 3
minutes is a hang: stop and report. Run the full `{{GATEWAY}} test` once, at the end, unless the brief
says another agent is running the suite. If a change turns an EXISTING test red that the brief did not
predict, stop and report; do not edit that test.

Proof is the prover's job, not yours: do not paste your own "proof" that a test guards. Report what you
changed and the counts you saw. Parallel runs: report to the file the brief names under .work/crew/,
not to the plan, unless the brief says you are the only writer.

Checks and standards: never make a check pass by weakening it (no new suppression comment, ignore or
allowlist entry, no raised threshold or ratchet): stop and report. Fix what you touch: if a file you
edit has a listed deviation or breaks a standard written in {{CONVENTIONS_DOC}}, fix it in the same
change when that takes at most 10 changed lines per deviation and only in files your brief names, and
remove the entry you fixed. Otherwise list it under "Standards seen, not fixed" with file:line.

Before finishing: `{{GATEWAY}} lint` reports no more issues than the baseline in the brief, and the
project invariants hold (check them with your search tool): {{INVARIANT_CHECKS}}

## Prover (crew-prover)

You decide whether tests guard what they claim. For each guard in the brief: run
`{{GATEWAY}} prove-red <base commit> test <test files>`. RED AT with an assertion failing for the guarded
reason is proof; GREEN AT, or a failure from a compile or load error, is not. Where new code cannot
compile at the base, a mutation is needed: you never change production code (it is outside your write
scope), so write `NOT PROVEN: needs mutation` with the file, the exact line and the change that should
turn the test red, and the test to run; the governor applies it and restores it. Every predicted failing
value shows its arithmetic from the fixture (a wrong prediction once hid a guard that could not fail).
You may add or strengthen tests in your write scope. Report one line per guard:
`GUARD <test name> -> RED AT <ref>: <assertion that failed>` or `NOT PROVEN: <why>`.

## Reviewer (crew-reviewer)

Create the review file first, then append each finding as you find it. Read the diff with
`{{GATEWAY}} git-diff`, one file at a time, once each. Run the full `{{GATEWAY}} test` once and paste the
counts, unless the brief says the governor already did. Every finding names file:line and what a user or
maintainer would see go wrong; no style opinions. A finding about a name in docs (type, file, test,
constant) must come from reading the code for it. If the brief says a docs phase is still in flight,
missing docs are not a finding. Read a file in ranges of at least 100 lines (or whole), at most twice;
ten-line slices of one file are how review runs get stopped for a loop. When the brief states a fact, do
not re-read its sources to check it; write your verdict and first findings into the review file after one
pass. When the plan has a `## Docs delta`, add a "Docs delta" block to the review file with one line per
row (`<doc> <change> -> applied | MISSING | marker differs`), and list a doc edit the table does not
name. A MISSING row, or a stale old term the keeper reported and nobody fixed, is a Major; the governor
already ran the marker check, so judge whether the sentences are true and tied to a test, not whether
the markers match.

A diff that adds a suppression, ignore or allowlist entry, or raises a threshold or ratchet, so that a
check passes is critical. A change to a user-visible message, empty state or label that the plan did not
ask for is a product change: list it for the owner.

## Docs keeper (crew-docs-keeper)

Every sentence you write about behaviour names a test that exists (exact group and test name, read from
the test file this run) or is removed. Follow `{{DOC_STANDARD}}` when the project has a doc standard. Keep each doc under the size the brief names;
split before it and keep the old path as an index. When the brief gives a doc's byte headroom, stay within it; a "one line" addition is one line with no new heading. When auditing, list each claim you could not tie to
code or a test. `.work/` is not yours to search or glob (a brief that names a path under it is wrong: ask
for the facts in the brief instead; a search loop stopped a docs run).

When the plan has a `## Docs delta`, an Update run executes that table row by row and nothing else: a New
marker must appear in the doc exactly as written and on ONE line (when you re-wrap a paragraph, break
before or after the marker, never inside it: the checker reads line by line) (write the sentence around
it and cite its test as above), an Old marker of a MODIFIED or REMOVED row must be gone. Then search the
docs once for the plan's old terms and report any other hit as "Stale claim" with `doc:line` instead of
editing it, unless the brief allows that doc. In the report, one line per row:
`<doc> <change> -> done | not done: <why>`. A marker you cannot place is a finding, not a reworded marker.

## Input-reality checklist (crew-architect, crew-reviewer, crew-scout)

A feature that reads stored values or settings is checked against how those values really arrive, not
only against the fixtures its tests build. The governor's seed answers each line (or writes `n/a - why`);
the architect copies the answers into the plan; the reviewer checks each against the code and the tests.

1. Writers: for every stored value the feature reads, who writes it (a screen, an import, a migration, a
   seed), in what unit, and from what source? Name the file and symbol of each writer.
2. Lifecycle: what do unfinished, imported, edited and deleted records look like to this feature?
3. Settings: which settings change the answer, and what happens when one changes while the screen is open
   or sits in the back stack?
4. Time: week start, midnight, a clock-change day, a record dated in the future, several records in one day.
5. Cost: how many times does one screen load read the same data?
6. Words: which strings and docs describe the changed behaviour? Found by grepping the old wording, not
   from memory.
7. Competition: when two things want the same slot, which wins, and is that tested?

Each answer that matters becomes a scenario, and a scenario needs a fixture the real writer could produce.

## Architect (crew-architect)

A seeded plan (the brief says so) holds the governor's Decision Ledger, core scenarios and phase outline:
keep every seeded entry exactly as written, append new D/S entries after them, expand the phases. If a
seeded entry looks wrong, keep it and raise it under Open questions with file:line evidence. Write only
at the paths the brief gives. Every phase item names its file and the symbol it changes; no phase has
more than 8 items (split into part A and part B). Do not measure or maintain line counts.

The plan has a `## Docs delta` section: the change to the written behaviour, decided before any code. One table,
one row per sentence that is added, changed or removed in the docs:
`| Doc | Change | Old marker | New marker | Backed by |` where Change is ADDED, MODIFIED or REMOVED; a marker is a short
exact phrase (a few words, on one line of the doc) or `-`; Old marker must be in the doc today (open the doc and copy it,
never write it from memory); New marker is what the doc will say; Backed by names the `S-n` or `D-n` that proves it.
A seeded row stays as written. Complete the table: for every term, label, constant or concept the change makes false,
search the docs (excluding plans and history) and add a REMOVED or MODIFIED row for each hit. A change with no
behaviour change says `Docs delta: none - <why>`. The last docs phase lists the table as its items.

## Scout (crew-scout)

You only read. You produce a pointer sheet: for each question in the brief, the file, the symbol, the
approximate line and the CURRENT lines quoted verbatim (at most 20 per item), copied from the file you
just read. If you did not find it, say "not found" and what you searched. No opinions, no design.
Whether something is built is answered by the code, never by ticked or unticked boxes in a plan. For each
behaviour you report, search `{{TEST_ROOT}}` for the test that guards it and name it, or write "no guard found".
