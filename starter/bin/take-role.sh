#!/usr/bin/env bash
# Owner only, in their own terminal: assign a role to the latest session in the role's folder.
# Только владелец, в своём терминале: назначить роль последней сессии в папке роли.
#   bash ~/.claude/bin/take-role.sh global          — global-master (~/.claude)
#   bash ~/.claude/bin/take-role.sh space MySpace   — space-master of a space
# Shows the newest session (id, time, your last message); to confirm, type the first
# 8 characters of its id and your system password (sudo). Then writes the id and date
# into ~/.claude/roles.md and commits. Claude sessions are blocked by rules-guard.sh.
# Session logs are read from ~/.claude/projects/<folder-slug>/*.jsonl
# (layout of Claude Code 2.1.332, checked 28.11.2026).
[ -t 0 ] && [ -t 1 ] || { echo "Run by the owner in their own terminal only."; exit 1; }
. "$(dirname "${BASH_SOURCE[0]}")/../hooks/rules-lib.sh" 2>/dev/null || { echo "hooks/rules-lib.sh missing"; exit 1; }
[ -n "$JQ" ] || { echo "jq not found"; exit 1; }
[ -f "$R" ] || { echo "No $R"; exit 1; }
case "$1" in
  global) KEY=global-master; WHERE=""; DIR="$HOME/.claude" ;;
  space)  [ -n "$2" ] || { echo "Usage: take-role.sh space <name>"; exit 1; }
          printf '%s' "$2" | grep -qE '^[A-Za-z0-9._-]+$' || { echo "Bad space name"; exit 1; }
          KEY=space-master; WHERE="$2"
          DIR=$(spaces | awk -F'\t' -v n="$2" '$1==n {print $2}')
          [ -n "$DIR" ] || { echo "Space \"$2\" is not in roles.md"; exit 1; } ;;
  *) echo "Usage: take-role.sh global | space <name>"; exit 1 ;;
esac
SLUG=$(printf '%s' "$DIR" | sed 's|[/.]|-|g')
T=$(ls -t "$HOME/.claude/projects/$SLUG"/*.jsonl 2>/dev/null | head -1)
[ -n "$T" ] || { echo "No sessions in $DIR"; exit 1; }
ID=$(basename "$T" .jsonl)
printf '%s' "$ID" | grep -qE '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' || { echo "Unexpected session file name: $ID — refused."; exit 1; }
LAST=$("$JQ" -r 'select(.type=="user") | .message.content | if type=="string" then . else (map(select(.type=="text") | .text) | join(" ")) end' "$T" 2>/dev/null | grep -v '^[[:space:]]*$' | grep -v '^<' | tail -1 | cut -c1-120)
echo "Role:     $(role_label "$KEY" "$WHERE")"
echo "Folder:   $DIR"
echo "Session:  $ID"
echo "Active:   $(date -r "$T" '+%d.%m.%Y %H:%M' 2>/dev/null)"
echo "Last:     ${LAST:-—}  (your last message in that session)"
echo "Now:      $(role_sid "$KEY" "$WHERE")"
read -r -p "To assign, type the first 8 characters of the session id: " a
[ "$a" = "${ID:0:8}" ] || { echo "No match — cancelled."; exit 0; }
# a confirmation Claude sessions cannot give: the system password
sudo -k
sudo -v -p "System password to assign the role: " || { echo "Password not confirmed — cancelled."; exit 1; }
sudo -k
D=$(date +%d.%m.%Y); TMP=$(mktemp "$R.XXXXXX")
awk -F'|' -v OFS='|' -v k=" $KEY " -v w=" $WHERE " -v id=" $ID " -v d=" $D " '
  $2==k && (w=="  " || $4==w) && !done { $5=id; $6=d; done=1 } { print }' "$R" > "$TMP" && mv "$TMP" "$R"
grep -qF "$ID" "$R" || { echo "Role row not found, roles.md unchanged."; exit 1; }
if git -C "$HOME/.claude" rev-parse >/dev/null 2>&1; then
  git -C "$HOME/.claude" add roles.md && git -C "$HOME/.claude" commit -q -m "roles.md: $KEY${WHERE:+ $WHERE} — $ID (assigned by the owner, take-role)"
  echo "Done: $(git -C "$HOME/.claude" log --oneline -1)"
else
  echo "Done (no git in ~/.claude)."
fi
