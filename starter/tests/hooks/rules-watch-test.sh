#!/usr/bin/env bash
# Tests of rules-watch.sh: a real change of a rule file by any command is reported after it.
. "$(dirname "$0")/fixture.sh"
W="$HK/rules-watch.sh"
inp() { jq -n --arg s "$1" --arg c "$2" --arg d "$3" --arg t "t$n" '{session_id:$s,tool_name:"Bash",cwd:$d,tool_use_id:$t,tool_input:{command:$c}}'; }
# r sid command expect(block|ok) [cwd] [between]  — runs pre, the command, [between], post
r() { n=$((n+1)); local d="${4:-$WS}" out
  inp "$1" "$2" "$d" | HOME="$S" bash "$W" pre
  (cd "$d" && HOME="$S" bash -c "$2") >/dev/null 2>&1
  [ -n "${5:-}" ] && (cd "$WS" && HOME="$S" bash -c "$5") >/dev/null 2>&1
  out=$(inp "$1" "$2" "$d" | HOME="$S" bash "$W" post)
  if [ "$3" = block ]; then echo "$out" | grep -q '"block"' && ok || no "$1 [$2] → expected block: $out"
  else echo "$out" | grep -q '"block"' && no "$1 [$2] → expected ok: $out" || ok; fi; }

r X   "python3 -c \"open('AGENTS.md','a').write('x')\"" block
r X   "python3 -c \"open('notes.md','a').write('x')\"" ok
r P-1 "python3 -c \"open('code/AGENTS.md','a').write('x')\"" ok "$P"
r X   "python3 -c \"open('code/AGENTS.md','a').write('x')\"" block "$P"
r O-1 "python3 -c \"open('$P/AGENTS.md','a').write('x')\"" ok
r X   "python3 -c \"import os; open(os.path.expanduser('~/.claude/hooks/x.sh'),'a').write('x')\"" block
r G-1 "python3 -c \"import os; open(os.path.expanduser('~/.claude/CLAUDE.md'),'a').write('x')\"" ok
r X   "f=\$(printf AGE)NTS.md; echo y >> \$f" block
# ignored by git but inside ~/.claude/mods
printf 'mods/\n' > "$S/.claude/.gitignore"; git -C "$S/.claude" add .gitignore; git -C "$S/.claude" -c user.email=t@t -c user.name=t commit -qm ign
r X   "python3 -c \"import os; open(os.path.expanduser('~/.claude/mods/m.js'),'w').write('x')\"" block
# commit everything so far (as the owner), then commit scenarios
git -C "$WS" add -A; git -C "$WS" -c user.email=t@t -c user.name=t commit -qm base
git -C "$S/.claude" add -A; git -C "$S/.claude" -c user.email=t@t -c user.name=t commit -qm base
# another session commits a rule change while X runs an unrelated command → not X's fault
r X   "ls" ok "$WS" "echo z >> AGENTS.md; git -c user.email=t@t -c user.name=t commit -qam other"
# X commits a rule change it did not make itself → its own commit of a rule file
echo w >> "$WS/AGENTS.md"
r X   "git -c user.email=t@t -c user.name=t commit -qam mine" block
# X reverts someone's uncommitted rule change
echo v >> "$WS/AGENTS.md"
r X   "git checkout -- AGENTS.md" block
echo "rules-watch: passed $pass, failed $fail"
[ $fail = 0 ]
