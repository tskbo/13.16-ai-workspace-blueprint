#!/usr/bin/env bash
# Installer test: a clean fake HOME → install → doctor passes; a second install overwrites nothing.
unset CLAUDE_CONFIG_DIR
R0="$(cd "$(dirname "$0")/.." && pwd)"
S=$(cd "$(mktemp -d "${TMPDIR:-/tmp}/installtest.XXXXXX")" && pwd -P); trap 'rm -rf "$S"' EXIT
pass=0; fail=0
ok() { pass=$((pass+1)); }; no() { fail=$((fail+1)); echo "FAIL: $*"; }
HOME="$S" bash "$R0/starter/bin/install.sh" --space MySpace --dir "$S/MySpace" --lang en > "$S/i1.txt" 2>&1 && ok || no "install failed: $(cat "$S/i1.txt")"
for f in .claude/CLAUDE.md .claude/roles.md .claude/settings.json .claude/hooks/rules-guard.sh .claude/hooks/tests/fixture.sh .claude/bin/doctor.sh MySpace/AGENTS.md MySpace/GEMINI.md; do
  [ -f "$S/$f" ] && ok || no "missing $f"
done
grep -q "| MySpace | $S/MySpace |" "$S/.claude/roles.md" && ok || no "roles.md: space row"
grep -q '{{' "$S/.claude/roles.md" "$S/MySpace/AGENTS.md" && no "placeholders left" || ok
# every rules-guard entry must block the action when the hook itself fails (missing file, timeout)
[ "$(jq '[.hooks.PreToolUse[].hooks[] | select(.command | contains("rules-guard.sh"))] | length > 0 and all(.onFailure == "block")' "$S/.claude/settings.json")" = true ] && ok || no "settings.json: rules-guard without onFailure=block"
git -C "$S/.claude" init -q && git -C "$S/.claude" add -A && git -C "$S/.claude" -c user.email=t@t -c user.name=t commit -qm i
HOME="$S" bash "$S/.claude/bin/doctor.sh" > "$S/d.txt" 2>&1 && ok || no "doctor failed: $(grep ERROR "$S/d.txt")"
echo x >> "$S/MySpace/AGENTS.md"; cp "$S/MySpace/AGENTS.md" "$S/a.bak"
HOME="$S" bash "$R0/starter/bin/install.sh" --space MySpace --dir "$S/MySpace" > "$S/i2.txt" 2>&1
cmp -s "$S/MySpace/AGENTS.md" "$S/a.bak" && ok || no "second install overwrote AGENTS.md"
grep -q 'NOT replaced' "$S/i2.txt" && ok || no "second install did not list skipped files"
HOME="$S" bash "$R0/starter/bin/new-project.sh" "$S/MySpace/10-19-projects/13-tools/13.16-demo" > /dev/null 2>&1
[ -f "$S/MySpace/10-19-projects/13-tools/13.16-demo/code/AGENTS.md" ] && ok || no "new-project: code/AGENTS.md"
HOME="$S" bash "$R0/starter/bin/new-project.sh" "$S/MySpace/bad-name" > /dev/null 2>&1 && no "new-project accepted a bad name" || ok
echo "install: passed $pass, failed $fail"
[ $fail = 0 ]
