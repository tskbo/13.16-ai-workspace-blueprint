#!/usr/bin/env bash
# SessionStart: facts about the launch place for the first answer line (rule 10).
# Факты о месте запуска для первой строки ответа. Never blocks the start.
IN=$(cat)
SID=""; CWD=""
. "$(dirname "${BASH_SOURCE[0]}")/rules-lib.sh" 2>/dev/null || { echo "session-start: rules-lib.sh missing"; exit 0; }
if [ -n "$JQ" ]; then
  SID=$(printf '%s' "$IN" | "$JQ" -r '.session_id // empty' 2>/dev/null)
  CWD=$(printf '%s' "$IN" | "$JQ" -r '.cwd // empty' 2>/dev/null)
fi
[ -n "$CWD" ] || CWD="${CLAUDE_PROJECT_DIR:-$PWD}"
D=$(real "$CWD")
G=$(git -C "$D" rev-parse --show-toplevel 2>/dev/null || t "нет" "none")

SPACE=$(t "вне" "outside"); ROOT=""; PROJ=$(t "нет" "none"); IDDIR=""
case "$(lc "$D")/" in "$LH/.claude/"*) SPACE="global";; esac
sp=$(space_of "$D")
if [ -n "$sp" ]; then
  SPACE="${sp%%	*}"; ROOT="${sp#*	}"
  IDDIR=$(id_dir "$D" "$ROOT"); [ -n "$IDDIR" ] && PROJ="${IDDIR##*/}"
fi

ROLE=$(t "не назначена" "not assigned")
if [ -n "$SID" ]; then
  if [ "$SID" = "$GM" ]; then ROLE=$(role_label global-master)
  elif [ -n "$ROOT" ] && [ "$SID" = "$(role_sid space-master "$SPACE")" ]; then ROLE=$(role_label space-master "$SPACE")
  elif [ -n "$IDDIR" ] && [ "$SID" = "$(role_sid project-master "" "$IDDIR/roles.md")" ]; then ROLE=$(role_label project-master "${PROJ%%-*}")
  fi
fi

if [ "$RP_LANG" = ru ]; then
  echo "Место: $D · пространство: $SPACE · проект: $PROJ · роль: $ROLE · Git-корень: $G · сессия: ${SID:-нет данных}"
  echo "(факты хука session-start: повтори их первой строкой ответа и добавь «правила: загружены | нет»)"
else
  echo "Place: $D · space: $SPACE · project: $PROJ · role: $ROLE · git root: $G · session: ${SID:-unknown}"
  echo "(facts from the session-start hook: repeat them as the first line of your answer and add \"rules: loaded | not\")"
fi
[ -n "$JQ" ] || t "Внимание: jq не найден — хуки правил закрывают правку файлов правил." "Warning: jq not found — rule hooks block rule-file edits."; [ -n "$JQ" ] || echo
[ -f "$R" ] || { t "Внимание: нет ~/.claude/roles.md — реестр пространств и ролей." "Warning: no ~/.claude/roles.md (registry of spaces and roles)."; echo; }

# uncommitted rule files
if [ -n "$RP_GLOBAL_SPEC" ]; then
  # shellcheck disable=SC2086
  ch=$( (set -f; git -C "$HOME/.claude" --no-optional-locks status --porcelain -- $RP_GLOBAL_SPEC 2>/dev/null) | cut -c4- | head -5 | tr '\n' ' ')
  [ -n "$ch" ] && echo "$(t "Не закоммичены файлы правил в" "Uncommitted rule files in") ~/.claude: $ch"
  if [ -n "$ROOT" ] && [ -d "$ROOT/.git" ]; then
    # shellcheck disable=SC2086
    ch=$( (set -f; git -C "$ROOT" --no-optional-locks status --porcelain -- $RP_SPACE_SPEC 2>/dev/null) | cut -c4- | head -5 | tr '\n' ' ')
    [ -n "$ch" ] && echo "$(t "Не закоммичены файлы правил в" "Uncommitted rule files in") $ROOT: $ch"
  fi
fi
exit 0
