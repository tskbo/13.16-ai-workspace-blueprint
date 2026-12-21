#!/usr/bin/env bash
# Owner (or space-master): create a project folder from the templates. Never overwrites.
# Владелец (или space-master): завести папку проекта по шаблонам. Ничего не перезаписывает.
#   bash ~/.claude/bin/new-project.sh ~/MySpace/10-19-projects/13-tools/13.16-my-project [--lang ru|en]
# The starter folder is found next to this script or given by STARTER=<path to starter/>.
set -u
D="${1:-}"; LANGX=en; [ "${2:-}" = --lang ] && LANGX="${3:-en}"
[ -n "$D" ] || { echo "Usage: new-project.sh <path>/<NN.NN-name> [--lang ru|en]"; exit 1; }
SRC="${STARTER:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
[ -f "$SRC/project/AGENTS.$LANGX.md" ] || { echo "Templates not found in $SRC (set STARTER=<repo>/starter)"; exit 1; }
. "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/hooks/rules-paths.sh" 2>/dev/null || RP_ID='^[0-9]{2}\.[0-9]{2}(\.[0-9]{2})?-'
NAME="${D##*/}"; ID="${NAME%%-*}"
printf '%s' "$NAME" | grep -qE "$RP_ID" || { echo "Folder name must match the ID pattern $RP_ID (e.g. 13.16-name)"; exit 1; }
mkdir -p "$D/docs" "$D/code"; rc=0
put() { if [ -e "$2" ]; then echo "  = $2 (exists, not replaced)"; else sed "s|{{ID}}|$ID|g" "$1" > "$2" && echo "  + $2" || { echo "  ERROR $2 not written"; rc=1; }; fi; }
put "$SRC/project/AGENTS.$LANGX.md" "$D/AGENTS.md"
put "$SRC/project/code/AGENTS.$LANGX.md" "$D/code/AGENTS.md"
[ -e "$D/docs/risk-register.md" ] || { printf '# Risk register %s\n\n| # | Risk | Measure | Owner | Event / deadline | Status |\n|---|---|---|---|---|---|\n' "$ID" > "$D/docs/risk-register.md"; echo "  + $D/docs/risk-register.md"; }
[ $rc = 0 ] || { echo "Rule files were not created. With the sandbox on, run this in your own terminal, not in Claude."; exit 1; }
# sandbox in use: on Linux its list holds exact paths, so the new files have to be added
SB="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/bin/sandbox-rules.sh"
if [ -f "$SB" ]; then
  bash "$SB" --check >/dev/null 2>&1
  if [ $? = 2 ]; then
    if [ -z "${CLAUDECODE:-}" ]; then bash "$SB" --apply
    else echo "Sandbox: the new rule files are not in the list yet. The owner runs: bash $SB --apply"; fi
  fi
fi
echo "Next: register $ID in the space indexes; assign project-master by writing"
echo "      | project-master | Мастер сессия / Project master session | $ID | <session> | $(date +%d.%m.%Y) |"
echo "      into $D/roles.md (template: $SRC/project/roles.md.tmpl)."
