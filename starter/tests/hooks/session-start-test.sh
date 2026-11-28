#!/usr/bin/env bash
# Tests of session-start.sh: the launch line names the right place, space, project and role.
. "$(dirname "$0")/fixture.sh"
H="$HK/session-start.sh"
# s sid cwd expected-substring [lang]
s() { n=$((n+1)); local out
  out=$(jq -n --arg s "$1" --arg d "$2" '{session_id:$s,cwd:$d}' | HOME="$S" RP_LANG="${4:-en}" bash "$H")
  case "$out" in *"$3"*) ok;; *) no "sid $1 cwd $2 → expected «$3», got: $out";; esac; }
s P-1 "$P/code"  "project: 12.34-alpha · role: Project master session 12.34"
s P-1 "$P"       "role: Project master session 12.34"
s O-1 "$WS"      "space: MySpace · project: none · role: Space master session MySpace"
s O-1 "$P"       "role: Space master session MySpace"
s G-1 "$S/.claude" "space: global · project: none · role: Global master session"
s X   "$P2/code" "project: 12.35-beta · role: not assigned"
s P-1 "$P2"      "role: not assigned"
s X   "$S/other" "space: outside"
s X   "$WS"      "session: X"
s P-1 "$P/code"  "пространство: MySpace · проект: 12.34-alpha · роль: Мастер сессия 12.34" ru
echo x >> "$WS/AGENTS.md"
s X   "$WS"      "Uncommitted rule files in $WS: AGENTS.md"
n=$((n+1)); rc=0; printf 'not json' | HOME="$S" bash "$H" >/dev/null 2>&1 || rc=$?
[ $rc = 0 ] && ok || no "bad input must not block the start (rc=$rc)"
echo "session-start: passed $pass, failed $fail"
[ $fail = 0 ]
