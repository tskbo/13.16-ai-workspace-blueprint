#!/usr/bin/env bash
# Owner: optional OS-level protection. Builds the "sandbox" block for ~/.claude/settings.json
# that forbids Claude's shell commands to write rule files. Edit and Write are not limited
# by the sandbox: they stay under rules-guard.sh, so a master session still edits its rules.
# Владелец: необязательная защита на уровне системы — запрет командам терминала Claude
# писать в файлы правил. Edit и Write песочница не ограничивает: их проверяет rules-guard.sh.
#   bash ~/.claude/bin/sandbox-rules.sh           — print the block, change nothing
#   bash ~/.claude/bin/sandbox-rules.sh --check   — is every rule file covered by settings.json
#                                                   exit 0 yes, 2 partly, 3 sandbox off, 4 on without this list
#   bash ~/.claude/bin/sandbox-rules.sh --apply   — turn the sandbox on, merge into settings.json
# Run --apply again after a new project: on Linux the list holds exact paths only.
set -u
H="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"; SID=""; CWD="$PWD"; SET="$H/settings.json"
. "$H/hooks/rules-lib.sh" 2>/dev/null || { echo "sandbox-rules: $H/hooks/rules-lib.sh missing"; exit 1; }
[ -n "$JQ" ] || { echo "sandbox-rules: jq not found"; exit 1; }
[ -n "${RP_FILES:-}" ] || { echo "sandbox-rules: RP_FILES is not set in $H/hooks/rules-paths.sh — copy the line from the starter"; exit 1; }
OS="${RP_OS:-$(uname -s)}"       # RP_OS is for the tests

deny_list() {
  local c f name dir d g
  c=$(rp "$H")
  # shellcheck disable=SC2086
  if [ "$OS" = Darwin ]; then (set -f; for f in $RP_GLOBAL_SPEC; do printf '%s\n' "$c/$f"; done)
  else (cd "$c" && for f in $RP_GLOBAL_SPEC; do [ -e "$f" ] && printf '%s\n' "$c/$f"; done); fi
  while IFS='	' read -r name dir; do
    [ -d "$dir" ] || continue
    d=$(rp "$dir")
    if [ "$OS" = Darwin ]; then          # wildcards work on macOS: new files are covered too
      for f in $RP_FILES '.claude/settings*.json' .claude/hooks; do printf '%s\n' "$d/$f" "$d/**/$f"; done
    else                                 # Linux: exact paths of what exists now
      for f in $RP_FILES; do find "$d" \( -name node_modules -o -name .git \) -prune -o \( -type f -o -type l \) -iname "$f" -print 2>/dev/null; done
      find "$d" \( -name node_modules -o -name .git \) -prune -o \( -path '*/.claude/settings*.json' -o -path '*/.claude/hooks' \) -print 2>/dev/null
      # a missing roles.md is closed too: writing it would make the session project-master
      find "$d" -maxdepth 4 -type d -not -path '*/code/*' -not -path '*/.git/*' 2>/dev/null | while read -r f; do
        printf '%s' "${f##*/}" | grep -qE "$RP_ID" && printf '%s\n' "$f/roles.md"; done
    fi
    # .git of the space is opened for commits below; what can run code from it stays shut
    if [ -d "$d/.git" ]; then
      printf '%s\n' "$d/.git/hooks" "$d/.git/config"
      for g in info modules config.worktree; do { [ "$OS" = Darwin ] || [ -e "$d/.git/$g" ]; } && printf '%s\n' "$d/.git/$g"; done
    fi
  done < <(spaces)
}
allow_list() { spaces | while IFS='	' read -r _ dir; do dir=$(rp "$dir"); [ -d "$dir/.git" ] && printf '%s\n' "$dir/.git"; done; }
arr() { "$JQ" -R . | "$JQ" -s 'map(select(. != "")) | unique'; }
DENY=$(deny_list | arr); ALLOW=$(allow_list | arr)

case "${1:-}" in
  "") "$JQ" -n --argjson d "$DENY" --argjson a "$ALLOW" '{sandbox:{enabled:true,filesystem:{allowWrite:$a,denyWrite:$d}}}' ;;
  --check)
    [ "$("$JQ" -r '.sandbox.enabled == true and .sandbox.filesystem.disabled != true' "$SET" 2>/dev/null)" = true ] || { echo "off"; exit 3; }
    miss=$("$JQ" -r --argjson d "$DENY" '$d - (.sandbox.filesystem.denyWrite // []) | .[]' "$SET") || exit 1
    [ -z "$miss" ] && { echo "covered: $("$JQ" -n --argjson d "$DENY" '$d|length')"; exit 0; }
    printf '%s\n' "$miss"
    [ "$(printf '%s\n' "$miss" | wc -l | tr -d ' ')" = "$("$JQ" -n --argjson d "$DENY" '$d|length')" ] && exit 4
    exit 2 ;;
  --apply)
    [ -z "${CLAUDECODE:-}" ] || { echo "sandbox-rules: --apply is for the owner, in the owner's own terminal"; exit 1; }
    [ -f "$SET" ] || { echo "sandbox-rules: no $SET"; exit 1; }
    [ "$("$JQ" -r '.sandbox.filesystem.disabled // false' "$SET" 2>/dev/null)" != true ] ||
      { echo "sandbox-rules: sandbox.filesystem.disabled is true in $SET — remove it first; nothing changed"; exit 1; }
    # rule files of the registered spaces listed earlier and gone now are dropped; the rest stays
    old='/('$(printf '%s' "$RP_FILES" | sed 's/\./\\./g; s/ /|/g')')$'
    roots=$(spaces | while IFS='	' read -r _ dir; do printf '%s/\n' "$(rp "$dir")"; done | arr)
    new=$("$JQ" --argjson d "$DENY" --argjson a "$ALLOW" --arg old "$old" --argjson r "$roots" '
      .sandbox.enabled = true
      | .sandbox.filesystem.allowWrite = (((.sandbox.filesystem.allowWrite // []) + $a) | unique)
      | .sandbox.filesystem.denyWrite = (((.sandbox.filesystem.denyWrite // [])
          | map(select((. as $p | ($p | test($old; "i")) and any($r[]; . as $x | $p | startswith($x))) | not))) + $d | unique)' "$SET") &&
      [ -n "$new" ] || { echo "sandbox-rules: $SET could not be read or has an unexpected shape; nothing changed"; exit 1; }
    f=$(rp "$SET"); tmp="$f.new.$$"      # write aside, then swap: a failure must not leave it empty
    cp -p "$f" "$tmp" && printf '%s\n' "$new" > "$tmp" && mv "$tmp" "$f" || { echo "sandbox-rules: could not write $f; nothing changed"; exit 1; }
    echo "sandbox: on, protected entries: $("$JQ" -n --argjson d "$DENY" '$d|length') — $SET" ;;
  *) echo "Usage: sandbox-rules.sh [--check | --apply]"; exit 1 ;;
esac
