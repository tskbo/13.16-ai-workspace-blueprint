#!/usr/bin/env bash
# PreToolUse: who may edit rule files (rules 2, 9, 11). Охрана файлов правил до команды.
# Edit/Write: exact path check. Bash: blocks only an explicit write (>, cp, mv, rm,
# sed -i, git mv/checkout/apply…) into a rule file the session has no right to.
# Other writes (python, scripts) are caught after the command by rules-watch.sh.
# If a check inside fails — deny. If the hook itself cannot run or times out, Claude Code
# blocks the action only with "onFailure": "block" in settings.json (v2.1.295 or later).
IN=$(cat)
SID=""; CWD=""
deny() {
  local m
  m="$(t "Запрет по старшинству (правила 2 и 9, ~/.claude/roles.md)" "Denied by seniority (rules 2 and 9, ~/.claude/roles.md)"): $1. $(t "Подготовь предложение текстом старшей сессии." "Send the proposal as text to the senior session.")"
  if [ -n "$JQ" ]; then
    "$JQ" -n --arg m "$m" '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",permissionDecisionReason:$m}}'
  else
    printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"rules-guard: jq not found"}}\n'
  fi
  exit 0
}
t() { if [ "${RP_LANG:-en}" = ru ]; then printf '%s' "$1"; else printf '%s' "$2"; fi; }
. "$(dirname "${BASH_SOURCE[0]}")/rules-lib.sh" 2>/dev/null || { JQ=$(command -v jq); deny "hooks/rules-lib.sh missing"; }
[ -n "$JQ" ] || deny "$(t "jq не найден, хук не может проверить запрос" "jq not found, the hook cannot check the request")"
J() { printf '%s' "$IN" | "$JQ" -r "$1" 2>/dev/null; }
SID=$(J '.session_id // empty'); TOOL=$(J '.tool_name // empty'); CWD=$(J '.cwd // empty')
[ -n "$CWD" ] || CWD="$PWD"
GM=$(role_sid global-master)

# role assignment is for the owner in their own terminal only; closed to every Claude session
if [ "$TOOL" = Bash ]; then
  C0=$(J '.tool_input.command // empty' | sed -E 's/-m[[:space:]]*"[^"]*"//g; s/-m[[:space:]]*'"'"'[^'"'"']*'"'"'//g')
  if printf '%s' "$C0" | grep -qiE '(^|[;&|(`[:space:]])((ba|z)?sh|source|\.|exec|env|nohup|time|xargs|script|expect|unbuffer)[[:space:]]+[^;&|]*take-role|(^|[;&|(`])[[:space:]]*[^[:space:];&|]*take-role(\.sh)?([[:space:]]|$|[;&|)])' && \
     ! printf '%s' "$C0" | grep -qE '^[[:space:]]*git[[:space:]]+(add|commit|diff|log|show|status)[[:space:]]'; then
    deny "$(t "bin/take-role.sh запускает только владелец в своём терминале" "bin/take-role.sh is run only by the owner in their own terminal")"
  fi
fi
[ -n "$SID" ] && [ -n "$GM" ] && [ "$SID" = "$GM" ] && exit 0

case "$TOOL" in
  Edit|Write|MultiEdit|NotebookEdit)
    r=$(check "$(J '.tool_input.file_path // .tool_input.notebook_path // empty')"); [ $? = 2 ] && deny "$r" ;;
  Bash)
    C=$(J '.tool_input.command // empty')
    # not a write: redirects to /dev/null, fd duplication, commit message text
    C=$(printf '%s' "$C" | sed -E 's/[0-9]*>>?[[:space:]]*\/dev\/null//g; s/[0-9]*>&[0-9-]//g; s/-m[[:space:]]*"[^"]*"//g; s/-m[[:space:]]*'"'"'[^'"'"']*'"'"'//g')
    # quoted text with spaces and sed expressions are not paths (except interpreter code)
    CT="$C"
    if ! printf '%s' "$C" | grep -qE '(^|[;&|[:space:]])(python[0-9.]*|node|perl|ruby|osascript|bash|sh|zsh)[[:space:]]+-[a-zA-Z]*[ce]|(^|[;&|[:space:]])(expect|script|tclsh|unbuffer)([[:space:]]|$)'; then
      CT=$(printf '%s' "$C" | sed -E "s/''|\"\"/Q/g; s/'[sy]\/[^']*'/Q/g; s/\"[sy]\/[^\"]*\"/Q/g; s/\"[^\"]*[[:space:]][^\"]*\"/Q/g; s/'[^']*[[:space:]][^']*'/Q/g")
    fi
    # base folders: targets of cd/pushd/-C, else cwd
    DIRS=""
    while read -r d; do [ -n "$d" ] && DIRS="${DIRS:+$DIRS
}$(real "$d")"; done < <(printf '%s' "$C" | grep -oE '(^|[;&|[:space:]])(cd|pushd)[[:space:]]+[^;&|[:space:]]+|-C[[:space:]]+[^;&|[:space:]]+' | awk '{print $NF}')
    [ -n "$DIRS" ] || DIRS="$CWD"
    why=""
    while read -r T; do
      [ -n "$T" ] || continue
      while read -r d; do
        r=$(check "$T" "$d"); [ $? = 2 ] && { why="$r"; break 2; }
        r=$(check "$(real_phys "$T" "$d")"); [ $? = 2 ] && { why="$r"; break 2; }
      done <<< "$DIRS"
    done < <(printf '%s' "$CT" | grep -oiE "[^] '\"<>|;&()=,:[]*$RP_TOKEN")
    [ -z "$why" ] && exit 0
    # a rule file without the right: deny only an explicit write
    W=$(printf '%s' "$C" | tr -d "\"'")
    RT=$(printf '%s' "$W" | grep -oE '>>?[[:space:]]*[^[:space:];&|]+' | sed -E 's/^>>?[[:space:]]*//')
    if [ -n "$RT" ] && ! printf '%s\n' "$RT" | grep -qiE "$RP_TOKEN|\\\$|\*|\?"; then
      W=$(printf '%s' "$W" | sed -E 's/>>?[[:space:]]*[^[:space:];&|]+//g')
    fi
    printf '%s' "$W" | grep -qE '>|(^|[;&|[:space:]])(tee|cp|mv|rm|ln|install|rsync|dd|truncate|touch|chmod|patch|unzip|tar)([[:space:]]|$)|sed[^|;&]*[[:space:]]-[a-zA-Z]*i|perl[^|;&]*[[:space:]]-[a-zA-Z]*i|git[^|;&]*[[:space:]](mv|rm|checkout|restore|apply|stash|reset|clean|am|cherry-pick|merge|pull|rebase)([[:space:]]|$)' \
      && deny "$(t "команда Bash пишет в файл правил" "the Bash command writes a rule file"): $why" ;;
esac
exit 0
