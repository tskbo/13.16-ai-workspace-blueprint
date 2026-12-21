#!/usr/bin/env bash
# Install the starter into ~/.claude and one space. Never overwrites: an existing file
# is skipped and listed, so you can compare it by hand.
# Установка стартера в ~/.claude и одно пространство. Ничего не перезаписывает.
#   bash starter/bin/install.sh --space MySpace --dir ~/MySpace [--lang ru|en]
set -u
S="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SPACE=""; DIR=""; LANGX=en
while [ $# -gt 0 ]; do
  case "$1" in
    --space) SPACE="$2"; shift 2;;
    --dir) DIR="$2"; shift 2;;
    --lang) LANGX="$2"; shift 2;;
    *) echo "Unknown option $1"; exit 1;;
  esac
done
[ -n "$SPACE" ] && [ -n "$DIR" ] || { echo "Usage: install.sh --space <name> --dir <folder> [--lang ru|en]"; exit 1; }
printf '%s' "$SPACE" | grep -qE '^[A-Za-z0-9._-]+$' && [ "$SPACE" != global ] || { echo "Space name: letters, digits, . _ - (not \"global\")"; exit 1; }
case "$LANGX" in ru|en) ;; *) echo "--lang ru|en"; exit 1;; esac
command -v jq >/dev/null || echo "Warning: jq not found — install it, the hooks need it."
mkdir -p "$DIR" && DIR="$(cd "$DIR" && pwd -P)"
H="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"; mkdir -p "$H/hooks/tests" "$H/bin"
done_=(); skip=()
put() {   # source target [substitute]
  if [ -e "$2" ]; then skip+=("$2"); return; fi
  mkdir -p "$(dirname "$2")"
  if [ -n "${3:-}" ]; then
    sed -e "s|{{HOME}}/.claude|$H|g" -e "s|{{HOME}}|$HOME|g" -e "s|{{SPACE}}|$SPACE|g" -e "s|{{SPACE_DIR}}|$DIR|g" "$1" > "$2"
  else cp "$1" "$2"; fi
  done_+=("$2")
}
for f in rules-lib.sh rules-guard.sh rules-watch.sh session-start.sh; do put "$S/hooks/$f" "$H/hooks/$f"; done
if [ ! -e "$H/hooks/rules-paths.sh" ]; then
  sed "s/^RP_LANG=.*/RP_LANG=\"\${RP_LANG:-$LANGX}\"/" "$S/hooks/rules-paths.sh" > "$H/hooks/rules-paths.sh"; done_+=("$H/hooks/rules-paths.sh")
else skip+=("$H/hooks/rules-paths.sh"); fi
for f in "$S"/tests/hooks/*; do put "$f" "$H/hooks/tests/${f##*/}"; done
for f in doctor.sh sandbox-rules.sh take-role.sh; do put "$S/bin/$f" "$H/bin/$f"; done
put "$S/global/CLAUDE.$LANGX.md" "$H/CLAUDE.md"
put "$S/registry/roles.md.tmpl" "$H/roles.md" sub
if [ -e "$H/settings.json" ]; then skip+=("$H/settings.json")
else sed "s|~/.claude/|$H/|g" "$S/settings.example.json" > "$H/settings.json"; done_+=("$H/settings.json"); fi
put "$S/space/AGENTS.$LANGX.md" "$DIR/AGENTS.md" sub
put "$S/space/GEMINI.md.tmpl" "$DIR/GEMINI.md"
put "$S/space/QWEN.md.tmpl" "$DIR/QWEN.md"
echo "Installed:"; for f in "${done_[@]+"${done_[@]}"}"; do echo "  + $f"; done
if [ ${#skip[@]} -gt 0 ]; then
  echo "Already existed, NOT replaced (compare by hand):"; for f in "${skip[@]}"; do echo "  = $f"; done
  case " ${skip[*]} " in *"$H/settings.json"*) echo "  settings.json: add the \"hooks\" block from $S/settings.example.json yourself.";; esac
fi
echo "Next: bash ~/.claude/bin/doctor.sh"
