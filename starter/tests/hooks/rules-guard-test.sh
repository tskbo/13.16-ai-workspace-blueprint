#!/usr/bin/env bash
# Tests of rules-guard.sh: who may edit which rule file, before the tool runs.
. "$(dirname "$0")/fixture.sh"
G="$HK/rules-guard.sh"
# e sid path expect(deny|allow)            — Edit tool
e() { n=$((n+1)); local out; out=$(jq -n --arg s "$1" --arg f "$2" --arg d "$WS" '{session_id:$s,tool_name:"Edit",cwd:$d,tool_input:{file_path:$f}}' | HOME="$S" bash "$G")
  if [ "$3" = deny ]; then echo "$out" | grep -q '"deny"' && ok || no "Edit $1 $2 → expected deny"
  else echo "$out" | grep -q '"deny"' && no "Edit $1 $2 → expected allow: $out" || ok; fi; }
# b sid command expect [cwd]                — Bash tool (command is NOT executed)
b() { n=$((n+1)); local out; out=$(jq -n --arg s "$1" --arg c "$2" --arg d "${4:-$WS}" '{session_id:$s,tool_name:"Bash",cwd:$d,tool_input:{command:$c}}' | HOME="$S" bash "$G")
  if [ "$3" = deny ]; then echo "$out" | grep -q '"deny"' && ok || no "Bash $1 [$2] → expected deny"
  else echo "$out" | grep -q '"deny"' && no "Bash $1 [$2] → expected allow: $out" || ok; fi; }

# global level
e X   "$S/.claude/CLAUDE.md" deny
e G-1 "$S/.claude/CLAUDE.md" allow
e O-1 "$S/.claude/hooks/x.sh" deny
e X   "$S/.claude/notes.md" allow
e X   "$S/.claude/roles.md" deny
# space level
e X   "$WS/AGENTS.md" deny
e O-1 "$WS/AGENTS.md" deny
e G-1 "$WS/AGENTS.md" allow
e X   "$WS/GEMINI.md" deny
e X   "$WS/notes.md" allow
e X   "$WS/agents.MD" deny
# project level
e O-1 "$P/AGENTS.md" allow
e P-1 "$P/AGENTS.md" deny
e P-1 "$P/.claude/settings.json" deny
e O-1 "$P/.claude/settings.json" allow
# code level and project roles
e P-1 "$P/code/AGENTS.md" allow
e P-1 "$P/code/sub/AGENTS.md" allow
e P-1 "$P/roles.md" allow
e X   "$P/roles.md" deny
e P-2 "$P/code/AGENTS.md" deny
e P-1 "$P2/code/AGENTS.md" deny
e P-1 "$P/code/../AGENTS.md" deny
e X   "$P/code/roles.md" allow
# outside registered spaces
e X   "$S/other/AGENTS.md" allow
# a link into the space
ln -s "$WS" "$S/link"
e X   "$S/link/AGENTS.md" deny
# Bash: reading is free, explicit writing is checked
b X   "cat $WS/AGENTS.md" allow
b X   "grep -n rule AGENTS.md" allow
b X   "echo a > $WS/AGENTS.md" deny
b X   "echo a >> AGENTS.md" deny
b X   "cp /tmp/x $WS/AGENTS.md" deny
b X   "sed -i '' s/a/b/ AGENTS.md" deny
b X   "cd $WS && echo a >> AGENTS.md" deny "$S"
b X   "git -C $WS checkout -- AGENTS.md" deny "$S"
b X   "echo a > /dev/null; cat AGENTS.md" allow
b X   "echo a > notes.md; cat AGENTS.md" allow
b P-1 "echo a > code/AGENTS.md" allow "$P"
b P-1 "echo a > AGENTS.md" deny "$P"
b O-1 "echo a > $P/AGENTS.md" allow
b X   "echo a > ~/.claude/settings.json" deny
b G-1 "echo a > ~/.claude/settings.json" allow
b X   "git commit -m 'edit AGENTS.md > later'" allow
# role assignment is closed to every Claude session, the global one too
b X   "bash ~/.claude/bin/take-role.sh global" deny
b G-1 "bash ~/.claude/bin/take-role.sh global" deny
b X   "~/.claude/bin/take-role.sh space MySpace" deny
b X   "git log -- bin/take-role.sh" allow
# a custom config folder (CLAUDE_CONFIG_DIR) is guarded instead of ~/.claude
mkdir -p "$S/alt"; echo a > "$S/alt/CLAUDE.md"; sed "s|$S/.claude|$S/alt|g" "$S/.claude/roles.md" > "$S/alt/roles.md"
export CLAUDE_CONFIG_DIR="$S/alt"
e X   "$S/alt/CLAUDE.md" deny
e G-1 "$S/alt/CLAUDE.md" allow
e X   "$S/.claude/CLAUDE.md" allow
e X   "$WS/AGENTS.md" deny
unset CLAUDE_CONFIG_DIR
# no jq → deny everything (PATH with the tools but without jq)
NB="$S/nojq"; mkdir -p "$NB"
for c in bash sh cat sed grep awk tr git realpath stat dirname mkdir date head tail cut sort xargs printf env; do
  p=$(command -v "$c") && [ "${p#/}" != "$p" ] && ln -sf "$p" "$NB/$c"
done
n=$((n+1)); out=$(printf '{"session_id":"X","tool_name":"Edit","cwd":"%s","tool_input":{"file_path":"%s/notes.md"}}' "$WS" "$WS" | HOME="$S" PATH="$NB" "$NB/bash" "$G")
echo "$out" | grep -q '"deny"' && ok || no "no jq → expected deny: $out"
echo "rules-guard: passed $pass, failed $fail"
[ $fail = 0 ]
