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
mkdir -p "$D/docs" "$D/code"
put() { if [ -e "$2" ]; then echo "  = $2 (exists, not replaced)"; else sed "s|{{ID}}|$ID|g" "$1" > "$2"; echo "  + $2"; fi; }
put "$SRC/project/AGENTS.$LANGX.md" "$D/AGENTS.md"
put "$SRC/project/code/AGENTS.$LANGX.md" "$D/code/AGENTS.md"
[ -e "$D/docs/risk-register.md" ] || { printf '# Risk register %s\n\n| # | Risk | Measure | Owner | Event / deadline | Status |\n|---|---|---|---|---|---|\n' "$ID" > "$D/docs/risk-register.md"; echo "  + $D/docs/risk-register.md"; }
echo "Next: register $ID in the space indexes; assign project-master by writing"
echo "      | project-master | Мастер сессия / Project master session | $ID | <session> | $(date +%d.%m.%Y) |"
echo "      into $D/roles.md (template: $SRC/project/roles.md.tmpl)."
