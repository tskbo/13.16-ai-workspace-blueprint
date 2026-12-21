#!/usr/bin/env bash
# One-command check of the rule structure. Changes no rule files; hook tests use
# temporary folders (mktemp) and remove them; --probe starts one paid Claude session.
# Проверка порядка в правилах одной командой.
#   bash ~/.claude/bin/doctor.sh           — quick checks
#   bash ~/.claude/bin/doctor.sh --probe   — plus a probe session: are the rules loaded
H="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"; ok=0; bad=0; att=0
SID=""; CWD="$PWD"
. "$H/hooks/rules-lib.sh" 2>/dev/null || { echo "  ERROR    $H/hooks/rules-lib.sh missing"; exit 1; }
pass() { ok=$((ok+1)); echo "  ok       $1"; }
fail() { bad=$((bad+1)); echo "  ERROR    $1"; }
note() { att=$((att+1)); echo "  NOTE     $1"; }
UUID='^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'

echo "Tools"
[ -n "$JQ" ] && pass "jq: $JQ" || fail "jq not found (hooks deny rule edits without it)"
command -v git >/dev/null && pass "git" || fail "git not found"
pass "bash $BASH_VERSION"

echo "Global (~/.claude)"
if [ -f "$H/CLAUDE.md" ]; then
  n=$(wc -l < "$H/CLAUDE.md" | tr -d ' '); lim=$(grep -oE '(Limit|Лимит): [0-9]+' "$H/CLAUDE.md" | grep -oE '[0-9]+' | head -1)
  if [ -n "$lim" ]; then [ "$n" -le "$lim" ] && pass "CLAUDE.md: $n of $lim lines" || fail "CLAUDE.md: $n lines, limit $lim"; else pass "CLAUDE.md: $n lines"; fi
else fail "no CLAUDE.md"; fi
[ -f "$R" ] && pass "roles.md" || fail "no roles.md"
printf '%s' "$GM" | grep -qE "$UUID" && pass "global-master ${GM:0:8}…" || note "global-master not assigned yet (owner: bash ~/.claude/bin/take-role.sh global)"
for f in rules-paths.sh rules-lib.sh rules-guard.sh rules-watch.sh session-start.sh; do
  [ -f "$H/hooks/$f" ] && bash -n "$H/hooks/$f" 2>/dev/null && pass "hooks/$f" || fail "hooks/$f missing or syntax error"
done
pass "language: $RP_LANG · project ID pattern: $RP_ID"
if [ -n "$JQ" ] && [ -f "$H/settings.json" ]; then
  hk() { "$JQ" -r --arg e "$1" '.hooks[$e][]?.hooks[]?.command' "$H/settings.json" 2>/dev/null; }
  hk SessionStart | grep -q 'session-start.sh' && pass "settings: SessionStart → session-start.sh" || fail "settings: no SessionStart → session-start.sh"
  hk PreToolUse | grep -q 'rules-guard.sh' && pass "settings: PreToolUse → rules-guard.sh" || fail "settings: no PreToolUse → rules-guard.sh"
  hk PreToolUse | grep -q 'rules-watch.sh pre' && pass "settings: PreToolUse → rules-watch.sh pre" || fail "settings: no PreToolUse → rules-watch.sh pre"
  hk PostToolUse | grep -q 'rules-watch.sh post' && pass "settings: PostToolUse → rules-watch.sh post" || fail "settings: no PostToolUse → rules-watch.sh post"
else fail "no settings.json (or no jq to read it)"; fi
if [ -f "$H/bin/sandbox-rules.sh" ]; then
  sb=$(bash "$H/bin/sandbox-rules.sh" --check 2>&1); rc=$?
  case $rc in
    0) pass "sandbox: on, rule files $sb"
       if [ "$(uname -s)" = Linux ]; then for b in bwrap socat; do command -v $b >/dev/null || fail "sandbox: $b not found, Claude Code runs commands without the sandbox"; done; fi;;
    2) fail "sandbox: on, rule files not covered: $(echo "$sb" | wc -l | tr -d ' ') (owner: bash $H/bin/sandbox-rules.sh --apply)"; echo "$sb" | head -5 | sed 's/^/           /';;
    4) note "sandbox: on, but without the rule-file list (optional: bin/sandbox-rules.sh)";;
    3) note "sandbox: off — shell writes to rule files are detected, not prevented (optional: bin/sandbox-rules.sh)";;
    *) fail "sandbox: check failed — $(echo "$sb" | tail -1)";;
  esac
fi
for t in "$H"/hooks/tests/*-test.sh; do
  [ -f "$t" ] || continue
  r=$(bash "$t" 2>&1 | tail -1); echo "$r" | grep -qE 'failed 0$' && pass "$r" || fail "$r"
done
if git -C "$H" rev-parse >/dev/null 2>&1; then
  ch=$(git -C "$H" --no-optional-locks status --porcelain 2>/dev/null | wc -l | tr -d ' ')
  [ "$ch" = 0 ] && pass "git ~/.claude: clean" || note "git ~/.claude: uncommitted paths: $ch"
else note "~/.claude is not under git (rule 13 relies on history for undo)"; fi
[ -s "$H/logs/rules-watch.log" ] && note "rules-watch log: $(grep -c violation "$H/logs/rules-watch.log") violations, $(grep -c 'failure\|no snapshot' "$H/logs/rules-watch.log") failures — $H/logs/rules-watch.log"

while IFS='	' read -r name dir; do
  echo "Space $name ($dir)"
  [ -d "$dir" ] && pass "folder exists" || { fail "folder missing"; continue; }
  [ -f "$dir/AGENTS.md" ] && pass "AGENTS.md: $(wc -l < "$dir/AGENTS.md" | tr -d ' ') lines" || fail "no AGENTS.md"
  for p in GEMINI.md QWEN.md; do grep -q 'AGENTS.md' "$dir/$p" 2>/dev/null && pass "$p points to AGENTS.md" || note "$p missing or not pointing to AGENTS.md"; done
  om=$(role_sid space-master "$name")
  printf '%s' "$om" | grep -qE "$UUID" && pass "space-master ${om:0:8}…" || note "space-master not assigned (owner: bash ~/.claude/bin/take-role.sh space $name)"
  cl=$(find "$dir" -name CLAUDE.md -not -path '*/node_modules/*' -not -path '*/.git/*' 2>/dev/null)
  if [ -z "$cl" ]; then pass "no CLAUDE.md inside the space"; else note "CLAUDE.md inside the space (stops AGENTS.md loading, rule 5): $(echo "$cl" | wc -l | tr -d ' ')"; echo "$cl" | sed "s|$dir/|           |"; fi
  cl=$(find "$dir" -name CLAUDE.local.md -not -path '*/node_modules/*' -not -path '*/.git/*' 2>/dev/null)
  if [ -n "$cl" ]; then note "CLAUDE.local.md inside the space (stops AGENTS.md loading, rule 5): $(echo "$cl" | wc -l | tr -d ' ')"; echo "$cl" | sed "s|$dir/|           |"; fi
  nid=0; nr=0
  while read -r d; do
    [ -n "$d" ] || continue; nid=$((nid+1))
    r="$d/roles.md"; [ -f "$r" ] || { nr=$((nr+1)); continue; }
    if grep -vqE '^\| project-master \| [^|]+ \| [^|]+ \| [0-9a-f-]{36} \| [0-9]{2}\.[0-9]{2}\.[0-9]{4} \|$' "$r"; then fail "format ${r#$dir/}"; else pass "${r#$dir/}"; fi
  done < <(find "$dir" -maxdepth 4 -type d -not -path '*/code/*' -not -path '*/.git/*' 2>/dev/null | while read -r d; do printf '%s' "${d##*/}" | grep -qE "$RP_ID" && echo "$d"; done)
  note "projects: $nid, without roles.md (no project-master yet): $nr"
done < <(spaces)

if [ "$1" = "--probe" ]; then
  echo "Probe (claude -p, model haiku)"
  TO=""; command -v timeout >/dev/null && TO="timeout 150"; command -v gtimeout >/dev/null && TO="gtimeout 150"
  last=$(tail -1 "$H/CLAUDE.md")
  out=$(cd "$H" && $TO claude -p --model haiku "Do nothing. Reply with one line: the last line of ~/.claude/CLAUDE.md, verbatim, from memory. Do not read files." 2>&1 | tail -1)
  case "$out" in *"${last:0:40}"*) pass "CLAUDE.md is loaded in full";; *) fail "CLAUDE.md: probe answered — $out";; esac
fi
echo "Total: ok $ok, errors $bad, notes $att"
[ $bad = 0 ]
