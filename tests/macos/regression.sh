#!/usr/bin/env bash
# Regression test for the macOS gateway and runner: installs the bundle into a throwaway git repo and
# checks every guard (output summaries, exit codes, timeouts, formatter and deletion guards, prove-red,
# the runner's loop / denied / filler / no_write / refused_edits stops in both log formats, LONG_RUN, and rules injection), then installs the
# crew (--with-crew) into a second repo and checks its scopes, writer cap, rules and plan checker.
#   bash tests/macos/regression.sh          (from the bundle root; needs bash, perl, git)
# Run it after any change to install/, template/claude/scripts/ or template/github/copilot/.
set -u
B="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
S="$(mktemp -d)"
trap 'for p in $(cat "$S"/.work/runs/*/pid 2>/dev/null); do kill "$p" 2>/dev/null; done; rm -rf "$S"' EXIT
pass=0; fail=0
ok() { if [[ "$2" == "$3" ]]; then pass=$((pass+1)); echo "  ok   $1"; else fail=$((fail+1)); echo "  FAIL $1 (expected '$3', got '$2')"; fi; }
cd "$S" || exit 1
git init -q && git commit -q --allow-empty -m init
cat > cfg <<'EOF'
PROJECT_NAME="Regr"
STACK="bash"
BASE_BRANCH="main"
LINT_CMD="./lint.sh"
TEST_CMD="./runtests.sh"
PLANS_ROOT="docs/plans"
CONVENTIONS_DOC="docs/conventions.md"
PLANNER_AGENT="conductor-v2"
PLATFORM="macos"
TEST_ROOT="tests/"
GATEWAY_EXTRA="slow|2|./slow.sh; full|30|./noisy.sh|full-output; fmt|30|./ok.sh|requires-args new-files-only; del|30|./del.sh; base-setup|30|./setup.sh"
EOF
bash "$B/install/macos/install.sh" --config cfg . > /dev/null 2>&1 || { echo "install failed"; exit 1; }
printf '.work/\n.setup-done\n' >> .gitignore
mkdir -p lib tests
echo bug > lib/x.txt; echo keep > lib/a.txt
cat > runtests.sh <<'EOF'
#!/bin/bash
[[ -f .setup-done ]] || { echo "setup missing"; exit 9; }
rc=0; for t in "$@"; do bash "$t" && echo "PASS $t" || { echo "FAIL $t"; rc=1; }; done; exit $rc
EOF
printf '#!/bin/bash\nfor i in $(seq 300); do echo "info line $i"; done; echo "error: boom"; exit 1\n' > lint.sh
printf '#!/bin/bash\nfor i in $(seq 300); do echo "noise $i"; done; exit 0\n' > noisy.sh
printf '#!/bin/bash\nsleep 30\n' > slow.sh
printf '#!/bin/bash\nexit 0\n' > ok.sh
printf '#!/bin/bash\nrm -f lib/a.txt; exit 0\n' > del.sh
printf '#!/bin/bash\ntouch .setup-done\n' > setup.sh
chmod +x ./*.sh
git add -A > /dev/null && git -c user.email=a@b -c user.name=t commit -qm base
touch .setup-done
GW=.github/copilot/scripts/macos/gateway.sh
R=".claude/scripts/macos/run-agent.sh"

echo "gateway"
out=$($GW lint 2>/dev/null); code=$?
ok "long output is summarised" "$(echo "$out" | grep -c 'full output:')" "2"
ok "summary keeps the failure line" "$(echo "$out" | grep -c 'error: boom')" "2"
ok "check exit code preserved" "$code" "1"
ok "full-output prints everything" "$($GW full 2>/dev/null | wc -l | tr -d ' ')" "300"
$GW slow > /dev/null 2>&1; ok "timeout exits 124" "$?" "124"
$GW fmt lib/x.txt > /dev/null 2>&1; ok "new-files-only refuses a tracked file" "$?" "2"
$GW fmt > /dev/null 2>&1; ok "requires-args refuses no args" "$?" "2"
touch tests/zz_probe.sh; $GW delete-scratch tests/zz_probe.sh > /dev/null 2>&1; ok "delete-scratch removes a probe" "$([[ -f tests/zz_probe.sh ]] && echo present || echo gone)" "gone"
$GW delete-scratch lib/x.txt > /dev/null 2>&1; ok "delete-scratch refuses other paths" "$?" "2"
$GW del > /dev/null 2>&1; code=$?
ok "a check that deletes a tracked file fails" "$code" "3"
ok "the deleted file is restored" "$([[ -f lib/a.txt ]] && echo present || echo gone)" "present"
$GW git-show HEAD --name-only > /dev/null 2>&1; ok "git-show --name-only allowed" "$?" "0"
$GW git-diff --no-index /etc/passwd > /dev/null 2>&1; ok "git-diff outside options refused" "$?" "2"
$GW test /etc/passwd > /dev/null 2>&1; ok "absolute path refused" "$?" "2"
echo ok > lib/x.txt
printf '[[ $(cat lib/x.txt) == ok ]]\n' > tests/t_real.sh; printf '[[ -f lib/x.txt ]]\n' > tests/t_vac.sh
$GW prove-red HEAD test tests/t_real.sh > /dev/null 2>&1; ok "prove-red: a real guard is RED (exit 0)" "$?" "0"
$GW prove-red HEAD test tests/t_vac.sh > /dev/null 2>&1; ok "prove-red: a vacuous test is GREEN (exit 1)" "$?" "1"
ok "prove-red leaves no worktree" "$(git worktree list | wc -l | tr -d ' ')" "1"
ok "prove-red leaves the main tree alone" "$(cat lib/x.txt)" "ok"

echo "runner"
fp=$({ git -c core.quotepath=off diff --numstat; git -c core.quotepath=off ls-files --others --exclude-standard; } | { grep -vE '(^|[[:space:]])\.work/' || true; } | cksum | awk '{ print $1 }')
mk() { d=.work/runs/$1; mkdir -p "$d"; echo "$2" > "$d/agent"; : > "$d/model"; local e=$(( $(date +%s) - $3*60 )); echo $e > "$d/started_epoch"
       if [[ $4 == wrote ]]; then echo $((e+60)) > "$d/diff_changed_epoch"; else echo $e > "$d/diff_changed_epoch"; fi
       echo "$fp" > "$d/diff_fp"; touch "$d/started"; : > "$d/before"; printf '%s' "$5" > "$d/output.log"; sleep 120 & echo $! > "$d/pid"; }
loop=""; for i in $(seq 45); do loop+=$'● Triple check '"$i"$' (shell)\n  │ grep -n "X" lib/x.txt\n\n'; done
den=""; for i in $(seq 45); do den+=$'✗ Try '"$i"$' (shell)\n  │ node -e "'"$i"$'"\n  └ Permission to run this tool was denied due to the following rules: `shell(node)`\n\n'; done
fil=$'● Read a\n  │ lib/a.txt\n'; for i in $(seq 230); do fil+=$'Let me read the model file.\n'; done
srch=""; for i in $(seq 45); do srch+=$'/ Search (grep)\n  │ "samePattern"\n  └ 3 lines found\n\n'; done
den14=""; for i in $(seq 14); do den14+=$'✗ Try '"$i"$' (shell)\n  │ node -e "'"$i"$'"\n  └ Permission to run this tool was denied due to the following rules: `shell(node)`\n\n'; done
den9=""; for i in $(seq 9); do den9+=$'✗ Try '"$i"$' (shell)\n  │ node -e "'"$i"$'"\n  └ Permission to run this tool was denied due to the following rules: `shell(node)`\n\n'; done
rep30=""; for i in $(seq 30); do rep30+=$'● Look '"$i"$' (shell)\n  │ .github/copilot/scripts/macos/gateway.sh git-diff --stat\n\n'; done
mk den14 developer 2 wrote "$den14"; mk den9 developer 2 wrote "$den9"; mk rep30dev developer 2 wrote "$rep30"; mk rep30rev code-reviewer 2 wrote "$rep30"
mk loop developer 2 wrote "$loop"; mk den developer 2 wrote "$den"; mk fil developer 2 wrote "$fil"; mk srch developer 2 wrote "$srch"
mk nowrite developer 21 none $'● Read a\n'; mk long developer 31 wrote $'● Read a\n'; mk healthy developer 10 wrote $'● Read a\n'; mk rev code-reviewer 40 none $'● Read a\n'
st() { bash $R status "$1" 2>/dev/null; }
ok "loop stop (same command, new titles)" "$(st loop | sed -n 's/^STOP_REASON: //p')" "loop"
ok "denied stop (explicit deny rule)" "$(st den | sed -n 's/^STOP_REASON: //p')" "denied"
ok "filler stop" "$(st fil | sed -n 's/^STOP_REASON: //p')" "filler"
ok "repeated built-in search stops as a loop" "$(st srch | sed -n 's/^STOP_REASON: //p')" "loop"
ok "DENIED_STOP stops any agent after 12 denied calls" "$(st den14 | sed -n 's/^STOP_REASON: //p')" "denied"
ok "9 denied calls are tolerated" "$(st den9 | sed -n 's/^STATUS: //p')" "RUNNING"
ok "a reviewer repeating one command 30 times is stopped" "$(st rep30rev | sed -n 's/^STOP_REASON: //p')" "loop"
ok "an implementer repeating it 30 times keeps running (tests re-run legitimately)" "$(st rep30dev | sed -n 's/^STATUS: //p')" "RUNNING"
ok "no_write stop for an implementer" "$(st nowrite | sed -n 's/^STOP_REASON: //p')" "no_write"
ok "LONG_RUN warning past 30 min" "$(st long | grep -c 'LONG_RUN:')" "1"
ok "a healthy implementer keeps running" "$(st healthy | sed -n 's/^STATUS: //p')" "RUNNING"
ok "a reviewer is exempt from no_write" "$(st rev | sed -n 's/^STATUS: //p')" "RUNNING"
for r in long healthy rev den9 rep30dev; do kill "$(cat .work/runs/$r/pid)" 2> /dev/null; done
echo "runner, newer Copilot log format"
# Actions indented one space, the argument on the same line, "$" for shell calls, a file-type mark
# (MD, {}, PY, ...) on file actions, wrapped lines indented deeper, a blank line after each block.
nsh=""; for i in $(seq 45); do nsh+=$' $ Shell Attempt '"$i"$' 3 lines\xe2\x80\xa6\n   .github/copilot/scripts/macos/gateway.sh git-status\n\n'; done
nrd=""; for i in $(seq 30); do nrd+=$' PY Read lib/very/long/path/to/a/mod  L1:90 (90 lines read)\n         ule.py\n\n'; done
nden=""; for i in $(seq 14); do nden+=$' MD Create .work/n'"$i"$'.md Permission denied because no intera\xe2\x80\xa6\n   Permission denied because no interactive user response was available. Retry in an interactive\n\n'; done
ngrep=""; for i in $(seq 14); do ngrep+=$' / Search "Permission denied because no interactive" in lib'"$i"$' 2 lines found\n\n'; done
nref=""; for i in $(seq 20); do nref+=$' \xe2\x9c\x97 Editing file edit the file at /x/y.dart Invalid inputs: old_str is required\n\n'; done
nrec=""; for i in $(seq 4); do for j in $(seq 6); do nrec+=$' \xe2\x9c\x97 Editing file edit the file at /x/y.dart Invalid inputs: old_str is required\n\n'; done; nrec+=$' \xe2\x97\x8f Edit lib/y'"$i"$'.dart +1 -1\n\n'; done
blind=""; for i in $(seq 70); do blind+="some unknown line shape number $i"$'\n'; done
mk nsh developer 2 wrote "$nsh"; mk nrd code-reviewer 2 wrote "$nrd"; mk nden developer 2 wrote "$nden"
mk ngrep developer 2 wrote "$ngrep"; mk nref developer 2 wrote "$nref"; mk nrec developer 2 wrote "$nrec"; mk blind developer 2 wrote "$blind"
ok "loop stop on repeated shell calls" "$(st nsh | sed -n 's/^STOP_REASON: //p')" "loop"
ok "a reviewer re-reading one wrapped, file-marked path is stopped" "$(st nrd | sed -n 's/^STOP_REASON: //p')" "loop"
ok "denials under a file mark are counted" "$(st nden | sed -n 's/^STOP_REASON: //p')" "denied"
ok "a search for the denial wording is not a denial" "$(st ngrep | sed -n 's/^STATUS: //p')" "RUNNING"
ok "20 refused edits in a row stop the run" "$(st nref | sed -n 's/^STOP_REASON: //p')" "refused_edits"
ok "refused edits broken up by good ones do not" "$(st nrec | sed -n 's/^STATUS: //p')" "RUNNING"
ok "a log with no recognised action warns DETECTOR_BLIND" "$(st blind | grep -c 'DETECTOR_BLIND:')" "1"
ok "a log with actions does not" "$(st ngrep | grep -c 'DETECTOR_BLIND:')" "0"
for r in ngrep nrec blind; do kill "$(cat .work/runs/$r/pid)" 2> /dev/null; done
old=.work/runs/20200101-000000-developer; mkdir -p "$old"; echo developer > "$old/agent"; echo 1 > "$old/started_epoch"
{ for i in $(seq 12); do printf ' PY Read lib/a.py L1:9 (9 lines read)\n\n'; done; printf ' PY Edit lib/a.py +1\n\n'; } > "$old/output.log"
ok "pipeline-stats reads the newer format" "$(bash .claude/scripts/macos/pipeline-stats.sh --since '2020-01-01 00:00' --until '2020-01-02 00:00' | grep -c 'of 1 runs read 15+ min first) · most re-read file 12.0')" "1"
rm -rf "$old"
# Rules injection through the real worker, with a stand-in for copilot that records its prompt.
printf '#!/bin/bash\nwhile [[ $# -gt 0 ]]; do if [[ $1 == -p ]]; then printf "%%s\\n" "$2"; shift; else printf "ARG %%s\\n" "$1"; fi; shift; done\n' > stub.sh; chmod +x stub.sh
printf '\n- `./slow.sh` hangs for 30 s: never run it twice.\n' >> AGENTS.md
mkdir -p .work/t; echo "Do X." > .work/t/brief.md
out=$(COPILOT_BIN="$PWD/stub.sh" COPILOT_WRAPPER= bash $R start developer .work/t/brief.md 2>&1)
ok "start returns at once" "$(echo "$out" | sed -n 's/^STATUS: //p')" "STARTED"
bash $R wait "$(cat .work/runs/latest.txt)" > /dev/null 2>&1
o=.work/runs/$(cat .work/runs/latest.txt)/output.log
ok "rules injected for an implementer" "$(grep -c '^## Implementers' "$o")" "1"
ok "no unresolved placeholder in the prompt" "$(grep -c '{{' "$o")" "0"
ok "agents run with --no-custom-instructions" "$(grep -c '^ARG --no-custom-instructions$' "$o")" "1"
ok "reasoning effort is unset by default (model default)" "$(grep -c '^ARG --reasoning-effort$' "$o")" "0"
ok "built-in GitHub MCP server disabled" "$(grep -c '^ARG --disable-builtin-mcps$' "$o")" "1"
ok "usage written to the run folder" "$(grep -c '^ARG --usage-output-file$' "$o")" "1"
ok "AGENTS.md known hangs injected into the prompt" "$(grep -c 'slow.sh. hangs for 30 s' "$o")" "1"
COPILOT_NO_CUSTOM_INSTRUCTIONS=0 COPILOT_BIN="$PWD/stub.sh" COPILOT_WRAPPER= bash $R start developer .work/t/brief.md > /dev/null 2>&1; bash $R wait "$(cat .work/runs/latest.txt)" > /dev/null 2>&1
o=.work/runs/$(cat .work/runs/latest.txt)/output.log
ok "COPILOT_NO_CUSTOM_INSTRUCTIONS=0 turns it off" "$(grep -c '^ARG --no-custom-instructions$' "$o")" "0"
COPILOT_REASONING_EFFORT=bogus bash $R start developer .work/t/brief.md > /dev/null 2>&1; ok "an invalid reasoning effort is refused" "$?" "2"
COPILOT_REASONING_EFFORT=max COPILOT_BIN="$PWD/stub.sh" COPILOT_WRAPPER= bash $R start developer .work/t/brief.md > /dev/null 2>&1; bash $R wait "$(cat .work/runs/latest.txt)" > /dev/null 2>&1
o=.work/runs/$(cat .work/runs/latest.txt)/output.log
ok "a set reasoning effort is passed" "$(grep -A1 '^ARG --reasoning-effort$' "$o" | tail -1)" "ARG max"
echo "stats"
st_out="$(bash .claude/scripts/macos/pipeline-stats.sh --since "$(date -v-1H '+%Y-%m-%d %H:%M' 2>/dev/null || date -d '-1 hour' '+%Y-%m-%d %H:%M')" --until "$(date -v+1H '+%Y-%m-%d %H:%M' 2>/dev/null || date -d '+1 hour' '+%Y-%m-%d %H:%M')" 2>&1)"
ok "pipeline-stats reports the window's runs" "$(echo "$st_out" | grep -c '^Runs: ')" "1"
ok "pipeline-stats has no unresolved placeholder" "$(grep -c '{{' .claude/scripts/macos/pipeline-stats.sh)" "0"
ok "the /feature wrap-up names the stats command" "$(grep -c 'pipeline-stats.sh --since' .claude/commands/feature.md)" "1"
echo "crew"
S2="$(mktemp -d)"
trap 'for p in $(cat "$S"/.work/runs/*/pid "$S2"/.work/runs/*/pid 2>/dev/null); do kill "$p" 2>/dev/null; done; rm -rf "$S" "$S2"' EXIT
cd "$S2" || exit 1
git init -q && git commit -q --allow-empty -m init
sed -e '/^TEST_ROOT/d' "$S/cfg" > cfg
printf 'SOURCE_ROOT="lib/"\nTEST_ROOT="tests/"\nDOCS_ROOT="docs/arch/"\n' >> cfg
bash "$B/install/macos/install.sh" --config cfg . --with-crew > /dev/null 2>&1; ok "install --with-crew succeeds" "$?" "0"
ok "six crew agents installed" "$(ls .github/agents/crew-*.agent.md | wc -l | tr -d ' ')" "6"
ok "six crew profiles installed" "$(ls .github/copilot/permissions/crew-*.flags | wc -l | tr -d ' ')" "6"
ok "crew runner, plan checker, env, rules, charter and playbook installed" "$(ls .claude/scripts/macos/crew-run.sh .claude/scripts/macos/plan-lint.py .claude/crew.env .claude/crew.md .claude/commands/crew.md .github/copilot/crew-rules.md 2>/dev/null | wc -l | tr -d ' ')" "6"
ok "no unresolved placeholder in any crew file" "$(grep -rl '{{' .claude .github 2>/dev/null | wc -l | tr -d ' ')" "0"
ok "crew permission rules merged into settings.json" "$(grep -c 'crew-run.sh' .claude/settings.json)" "1"
ok "the two runners share one log parser" "$(diff <(sed -n '/^log_stats() {/,/^}/p' .claude/scripts/macos/run-agent.sh) <(sed -n '/^log_stats() {/,/^}/p' .claude/scripts/macos/crew-run.sh) | wc -l | tr -d ' ')" "0"
ok "agents may not write anywhere under .github" "$(grep -c -- '--deny-tool=write(.github/\*\*)' .github/copilot/permissions/common.flags)" "1"
ok "builder ceiling is the configured roots" "$(grep -c 'write(lib/\*\*)\|write(tests/\*\*)\|write(docs/arch/\*\*)' .github/copilot/permissions/crew-builder.flags)" "3"
C=".claude/scripts/macos/crew-run.sh"
bash $C check crew-builder > /dev/null 2>&1; ok "check: a builder with its default scope is valid" "$?" "0"
bash $C check crew-builder --scope "scripts/**" > /dev/null 2>&1; ok "a scope outside the builder's ceiling is refused" "$?" "2"
bash $C check crew-architect --scope "lib/**" > /dev/null 2>&1; ok "an architect cannot be given source code" "$?" "2"
bash $C start developer x.md > /dev/null 2>&1; ok "the crew runner refuses non-crew agents" "$?" "2"
printf '#!/bin/bash\nsleep 40\n' > stub2.sh; chmod +x stub2.sh
mkdir -p .work/t; echo "Do X." > .work/t/brief.md
export COPILOT_BIN="$PWD/stub2.sh" COPILOT_WRAPPER=
r1=$(bash $C start crew-builder .work/t/brief.md --scope "lib/**" 2>&1 | sed -n 's/^RUN_ID: //p')
ok "a scoped builder run starts" "$([[ -n $r1 ]] && echo yes || echo no)" "yes"
bash $C start crew-builder .work/t/brief.md --scope "lib/**" > /dev/null 2>&1; ok "a second run with an overlapping scope is refused" "$?" "2"
r2=$(bash $C start crew-prover .work/t/brief.md --scope "tests/**" 2>&1 | sed -n 's/^RUN_ID: //p')
ok "a disjoint writer starts" "$([[ -n $r2 ]] && echo yes || echo no)" "yes"
bash $C start crew-docs-keeper .work/t/brief.md --scope "docs/arch/**" > /dev/null 2>&1; ok "a third writer is refused (MAX_PARALLEL_WRITERS=2)" "$?" "2"
r3=$(bash $C start crew-scout .work/t/brief.md 2>&1 | sed -n 's/^RUN_ID: //p')
ok "a read-only scout is not counted against the writer cap" "$([[ -n $r3 ]] && echo yes || echo no)" "yes"
for r in $r1 $r2 $r3; do bash $C stop "$r" > /dev/null 2>&1; done
unset COPILOT_BIN COPILOT_WRAPPER
printf '#!/bin/bash\nwhile [[ $# -gt 0 ]]; do if [[ $1 == -p ]]; then printf "%%s\\n" "$2"; shift; fi; shift; done\n' > stub3.sh; chmod +x stub3.sh
COPILOT_BIN="$PWD/stub3.sh" COPILOT_WRAPPER= bash $C start crew-builder .work/t/brief.md --scope "lib/**" > /dev/null 2>&1; bash $C wait "$(cat .work/runs/latest.txt)" > /dev/null 2>&1
o=.work/runs/$(cat .work/runs/latest.txt)/output.log
ok "builder rules injected" "$(grep -c '^## Builders' "$o")" "1"
ok "the old_str/new_str rule reaches builders" "$(grep -c 'carries BOTH' "$o")" "1"
ok "reviewer-only rules are not sent to a builder" "$(grep -c '^## Reviewer' "$o")" "0"
mkdir -p docs/arch docs/plans/x-plan
printf '# Arch\n\nThe widget shows the total.\n' > docs/arch/a.md
cat > docs/plans/x-plan/x-plan.md <<'EOF'
# Plan
## Goal and acceptance
Show the total.
## Decision Ledger
| ID | Decision | Why |
|---|---|---|
| D-1 | show total | because |
## Scenarios
| ID | Fixture | Expected | Fails without the change because |
|---|---|---|---|
| S-1 | cart of 2 items | total 5 | the old code shows nothing |
## Phases
1. [ ] show it
## Progress
## Assumption Log
## Docs delta
| Doc | Change | Old marker | New marker | Backed by |
|---|---|---|---|---|
| `docs/arch/a.md` | MODIFIED | shows the total. | shows the total and tax. | S-1 |
EOF
python3 -I .claude/scripts/macos/plan-lint.py before docs/plans/x-plan/x-plan.md > /dev/null; ok "plan-lint before: a sound plan is clean" "$?" "0"
python3 -I .claude/scripts/macos/plan-lint.py after docs/plans/x-plan/x-plan.md > /dev/null; ok "plan-lint after: the docs phase is not done yet" "$?" "1"
printf '# Arch\n\nThe widget shows the total and tax.\n' > docs/arch/a.md
python3 -I .claude/scripts/macos/plan-lint.py after docs/plans/x-plan/x-plan.md > /dev/null; ok "plan-lint after: clean once the doc says it" "$?" "0"
sed -i.bak 's/| S-1 |$/| S-9 |/; s/| S-1 | cart of 2 items | total 5 | the old code shows nothing |/| S-1 | cart of 2 items | total 5 | x |/' docs/plans/x-plan/x-plan.md; rm -f docs/plans/x-plan/x-plan.md.bak
python3 -I .claude/scripts/macos/plan-lint.py before docs/plans/x-plan/x-plan.md > /dev/null; ok "plan-lint before: a scenario with no reason, and a stale marker, are defects" "$?" "1"
cd "$S" || exit 1
echo "passed $pass, failed $fail"
[[ $fail -eq 0 ]]
