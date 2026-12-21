#!/usr/bin/env bash
# sandbox-rules.sh: the list of protected files, --check, --apply, new projects.
# The sandbox itself is a Claude Code feature and is not started here.
unset CLAUDE_CONFIG_DIR CLAUDECODE
R0="$(cd "$(dirname "$0")/.." && pwd)"
S=$(cd "$(mktemp -d "${TMPDIR:-/tmp}/sandboxtest.XXXXXX")" && pwd -P); trap 'rm -rf "$S"' EXIT
export HOME="$S"; W="$S/My Space"; SET="$S/.claude/settings.json"; SB="$S/.claude/bin/sandbox-rules.sh"
pass=0; fail=0
ok() { pass=$((pass+1)); }; no() { fail=$((fail+1)); echo "FAIL: $*"; }
np() { bash "$R0/starter/bin/new-project.sh" "$W/10-19-projects/12-x/$1" 2>&1; }
has() { jq -e --arg p "$1" '.sandbox.filesystem.denyWrite | index($p) != null' "${2:-$SET}" >/dev/null; }
set_() { jq "$1" "$SET" > "$S/t.json" && cat "$S/t.json" > "$SET"; }
bash "$R0/starter/bin/install.sh" --space MySpace --dir "$W" >/dev/null 2>&1
mkdir "$S/skip" && mv "$S/.claude/hooks/tests"/*-test.sh "$S/skip/"   # doctor would run them again: slow, tested elsewhere
np 12.34-alpha >/dev/null; git -C "$W" init -q; P="$W/10-19-projects/12-x/12.34-alpha"

# --- the printed block (the folder name has a space on purpose) ---
cp "$SET" "$S/before.json"
for os in Darwin Linux; do
  RP_OS=$os bash "$SB" > "$S/$os.json" 2>/dev/null && jq -e .sandbox.enabled "$S/$os.json" >/dev/null && ok || no "$os: no valid block printed"
done
cmp -s "$SET" "$S/before.json" && ok || no "printing the block changed the settings"
has "$W/**/AGENTS.md" "$S/Darwin.json" && has "$W/AGENTS.md" "$S/Darwin.json" && ok || no "Darwin: wildcard and root entries"
has "$W/**/.claude/hooks" "$S/Darwin.json" && has "$W/.git/info" "$S/Darwin.json" && ok || no "Darwin: Claude hooks and .git/info"
has "$P/code/AGENTS.md" "$S/Linux.json" && ok || no "Linux: exact path of code/AGENTS.md"
has "$P/roles.md" "$S/Linux.json" && ok || no "Linux: a roles.md that does not exist yet"
jq -e '[.sandbox.filesystem.denyWrite[] | select(contains("*"))] | length == 0' "$S/Linux.json" >/dev/null && ok || no "Linux: wildcards do not work there"
has "$S/.claude/roles.md" "$S/Linux.json" && has "$W/.git/hooks" "$S/Linux.json" && ok || no "Linux: registry and .git/hooks"
jq -e --arg g "$W/.git" '.sandbox.filesystem.allowWrite == [$g]' "$S/Linux.json" >/dev/null && ok || no "allowWrite: only .git of the space"

# --- nothing is switched on without the owner ---
bash "$SB" --check >/dev/null; [ $? = 3 ] && ok || no "--check: sandbox off must give 3"
CLAUDECODE=1 bash "$SB" --apply 2>&1 | grep -q 'for the owner' && ok || no "--apply inside Claude Code"
cmp -s "$SET" "$S/before.json" && ok || no "a refused --apply changed the settings"
set_ '.sandbox={enabled:true}'; cp "$SET" "$S/own.json"
bash "$SB" --check >/dev/null; [ $? = 4 ] && ok || no "--check: the owner's own sandbox must give 4"
np 12.40-own >/dev/null; cmp -s "$SET" "$S/own.json" && ok || no "a new project changed the owner's own sandbox"
bash "$S/.claude/bin/doctor.sh" 2>&1 | grep -q 'NOTE.*without the rule-file list' && ok || no "doctor: own sandbox is a note, not an error"
set_ '.sandbox={enabled:false}'; np 12.41-off >/dev/null; [ "$(jq .sandbox.enabled "$SET")" = false ] && ok || no "a new project turned the sandbox on"
set_ '.sandbox={enabled:true,filesystem:{disabled:true}}'; cp "$SET" "$S/dis.json"
bash "$SB" --check >/dev/null; [ $? = 3 ] && ok || no "--check: filesystem.disabled means off"
bash "$SB" --apply >/dev/null 2>&1; cmp -s "$SET" "$S/dis.json" && ok || no "--apply over filesystem.disabled"

# --- --apply on Linux paths, through a link and with narrow permissions ---
export RP_OS=Linux
mkdir "$S/real dir"; mv "$SET" "$S/real dir/s.json"; ln -s "$S/real dir/s.json" "$SET"; chmod 600 "$S/real dir/s.json"
jq --arg w "$W" '.sandbox={filesystem:{denyWrite:["/etc/mine","/other/repo/AGENTS.md",($w+"/gone/AGENTS.md")]}}' "$S/before.json" > "$S/t.json" && cat "$S/t.json" > "$SET"
bash "$SB" --apply >/dev/null 2>&1 && bash "$SB" --check >/dev/null && ok || no "--apply, then --check"
has /etc/mine && has /other/repo/AGENTS.md && ok || no "--apply lost the owner's own entries"
has "$W/gone/AGENTS.md" && no "--apply: a stale rule file stayed" || ok
[ -L "$SET" ] && [ "$(ls -l "$S/real dir/s.json" | cut -c1-10)" = "-rw-------" ] && [ "$(ls "$S/real dir")" = s.json ] && ok || no "--apply: link, permissions or leftovers"
[ "$(jq -S 'del(.sandbox)' "$SET")" = "$(jq -S . "$S/before.json")" ] && ok || no "--apply touched other settings"
cp "$SET" "$S/a.json"; bash "$SB" --apply >/dev/null 2>&1; cmp -s "$SET" "$S/a.json" && ok || no "a second --apply changed the file"

# --- new projects while the list is in use ---
o=$(CLAUDECODE=1 np 12.35-beta); case "$o" in *"--apply"*) ok;; *) no "new project inside Claude: no reminder";; esac
bash "$SB" --check >/dev/null; [ $? = 2 ] && ok || no "--check must see the uncovered project"
bash "$S/.claude/bin/doctor.sh" 2>&1 | grep -q 'ERROR.*not covered' && ok || no "doctor: uncovered rule files"
np 12.36-gamma >/dev/null; bash "$SB" --check >/dev/null && ok || no "new project by the owner: list not updated"

echo x > "$W/CLAUDE.local.md"
bash "$S/.claude/bin/doctor.sh" > "$S/d.txt" 2>&1; grep -q 'NOTE.*CLAUDE.local.md' "$S/d.txt" && ok || no "doctor: CLAUDE.local.md"
grep -q 'ok .*sandbox: on' "$S/d.txt" && ok || no "doctor: sandbox on"
echo '{broken' > "$SET"; bash "$SB" --apply >/dev/null 2>&1 && no "--apply accepted broken JSON" || ok
[ "$(cat "$SET")" = '{broken' ] && ok || no "broken settings were overwritten"
echo "sandbox: passed $pass, failed $fail"
[ $fail = 0 ]
