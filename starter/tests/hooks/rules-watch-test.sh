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

# Hand-over: the right to <ID>/roles.md belongs to the project-master named there before the command.
sw() { printf "python3 -c \"p='roles.md';s=open(p).read().replace('| %s |','| %s |');open(p,'w').write(s)\"" "$1" "$2"; }
r P-1 "$(sw P-1 P-9)" ok "$P"                  # the outgoing master writes its successor
r P-1 "echo >> roles.md" block "$P"            # …and has no right afterwards
r P-9 "$(sw P-9 P-8); git add roles.md; git -c user.email=t@t -c user.name=t commit -qm h" ok "$P"
r P-8 "$(sw P-8 P-7)" ok "$P"
r P-8 "git -c user.email=t@t -c user.name=t commit -qam h2" ok "$P"   # …committed by a separate command
r X   "$(sw P-7 X)" block "$P"                # a session cannot appoint itself
# someone else is named but not committed yet: the committed master cannot take the role back
r P-7 "$(sw X 'P-7 '); git -c user.email=t@t -c user.name=t commit -qam back" block "$P"
# The folder changed between pre and post (cd in the main session): same repositories are compared.
# r2 sid command expect cwd_before cwd_after
r2() { n=$((n+1)); local out
  inp "$1" "$2" "$4" | HOME="$S" bash "$W" pre
  (cd "$4" && HOME="$S" bash -c "$2") >/dev/null 2>&1
  out=$(inp "$1" "$2" "$5" | HOME="$S" bash "$W" post)
  if [ "$3" = block ]; then echo "$out" | grep -q '"block"' && ok || no "$1 [$2] cd → expected block: $out"
  else echo "$out" | grep -q '"block"' && no "$1 [$2] cd → expected ok: $out" || ok; fi; }
echo u > "$P2/CLAUDE.md"                       # someone's uncommitted rule file, untouched below
r2 X "cd $S/other; ls" ok "$WS" "$S/other"
r2 X "d=WS; cd ../\$d; ls" ok "$S/other" "$WS"
r2 X "cd $S/other; python3 -c \"open('$WS/AGENTS.md','a').write('x')\"" block "$WS" "$S/other"
# The target folder is not readable from the command text: a write there is still caught.
N="$WS/10-19-projects/12-x/12.36-gamma/code"; mkdir -p "$N"; echo a > "$N/AGENTS.md"
git -C "$N" init -q; git -C "$N" add -A; git -C "$N" -c user.email=t@t -c user.name=t commit -qm i
r2 X "cd \"$N\" && python3 -c \"open('AGENTS.md','a').write('x')\"" block "$WS" "$N"
r2 X "d=12.36-gamma/code; cd 10-19-projects/12-x/\$d; ls" ok "$WS" "$N"
r2 X "d=12.36-gamma/code; cd 10-19-projects/12-x/\$d; python3 -c \"open('AGENTS.md','a').write('x')\"" block "$WS" "$N"
r2 X "d=WS; cd ../\$d; python3 -c \"open('AGENTS.md','a').write('x')\"" block "$S/other" "$WS"
echo "rules-watch: passed $pass, failed $fail"
[ $fail = 0 ]
