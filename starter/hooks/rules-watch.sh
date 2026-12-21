#!/usr/bin/env bash
# Pre/PostToolUse (Bash): catches a real change of rule files by a shell command
# (python, $(…), scripts) that the text check of rules-guard.sh cannot see.
# Ловит фактическое изменение файлов правил командой терминала.
# pre  — snapshot: (1) HEAD of every repository; (2) protected files with uncommitted
#        changes and their mtime:size; (3) a time mark for ~/.claude; (4) the
#        project-master id of every <ID>/roles.md: the right is judged by it, otherwise
#        a hand-over (the outgoing master writes its successor) looks like a violation.
# post — rule files changed, gone or committed by this command without the right →
#        message to the session and ~/.claude/logs/rules-watch.log. Rolls nothing back.
#        Compares the same repositories as pre: a cd in between must not change the set.
#        In a repository pre did not know (the cd target was not readable from the command)
#        only files written after the time mark count; deletions and commits there are missed.
# Limits: files outside git and outside ~/.claude are not seen; a write by a background
# process after the command ends is attributed to the next command or missed.
MODE="$1"; IN=$(cat)
SID=""; CWD=""
LOG="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/logs/rules-watch.log"
log() { mkdir -p "${LOG%/*}" 2>/dev/null; printf '%s\t%s\n' "$(date '+%d.%m.%Y %H:%M:%S')" "$*" >> "$LOG"; }
if ! . "$(dirname "${BASH_SOURCE[0]}")/rules-lib.sh" 2>/dev/null || [ -z "$RP_GLOBAL" ]; then
  log "failure: rules-lib.sh or rules-paths.sh missing"; exit 0
fi
[ -n "$JQ" ] || { log "failure: jq not found"; exit 0; }
J() { printf '%s' "$IN" | "$JQ" -r "$1" 2>/dev/null; }
SID=$(J '.session_id // empty'); CWD=$(J '.cwd // empty'); TID=$(J '.tool_use_id // empty')
[ -n "$CWD" ] || CWD="$PWD"
warn() { "$JQ" -n --arg m "$1" '{hookSpecificOutput:{hookEventName:"PostToolUse",additionalContext:$m}}'; exit 0; }
[ -n "$SID" ] && [ "$SID" = "$GM" ] && exit 0
SNAPDIR="${TMPDIR:-/tmp}/rules-watch"; mkdir -p "$SNAPDIR" 2>/dev/null
SNAP="$SNAPDIR/${SID:-nosid}.${TID:-last}"
G=(git -c core.quotePath=false)

repos() {   # ~/.claude, the space root, git roots of cwd and of cd/-C targets
  local d C sp
  echo "$CC"
  sp=$(space_of "$CWD"); [ -n "$sp" ] && echo "${sp#*	}"
  "${G[@]}" -C "$CWD" rev-parse --show-toplevel 2>/dev/null
  C=$(J '.tool_input.command // empty')
  local T="(\"[^\"]+\"|'[^']+'|[^;&|[:space:]]+)"   # a folder: quoted or a plain word
  printf '%s' "$C" | grep -oE "(^|[;&|[:space:]])(cd|pushd)[[:space:]]+$T|-C[[:space:]]+$T" |
    sed -E "s/^[;&|[:space:]]*(cd|pushd|-C)[[:space:]]+//; s/^[\"']//; s/[\"']\$//" |
    while read -r d; do d=$(real "$d"); "${G[@]}" -C "$d" rev-parse --show-toplevel 2>/dev/null; done
}
REPOS=$(repos | grep -v '^$' | sort -u)

specs() { if [ "$1" = "$CC" ]; then echo "$RP_GLOBAL_SPEC"; else echo "$RP_SPACE_SPEC"; fi; }
snapshot() {   # "H<TAB>repo<TAB>HEAD" and "F<TAB>path<TAB>mtime:size"
  local g
  while read -r g; do
    [ -d "$g" ] || continue
    printf 'H\t%s\t%s\n' "$g" "$("${G[@]}" -C "$g" rev-parse HEAD 2>/dev/null)"
    # shellcheck disable=SC2046
    (set -f; "${G[@]}" -C "$g" --no-optional-locks status --porcelain --untracked-files=all -- $(specs "$g") 2>/dev/null) |
      cut -c4- | sed 's/.* -> //' | while read -r f; do
        f="$g/$f"; if [ -e "$f" ]; then printf 'F\t%s\t%s\n' "$f" "$(fstat "$f")"; else printf 'F\t%s\tgone\n' "$f"; fi
      done
  done <<< "$REPOS"
}

# project-master ids of the given roles.md files, one line per file (the last row wins)
pm_ids() { awk -F'|' '/^\| project-master \|/ {v=$5; gsub(/^[ \t]+|[ \t]+$/,"",v); id[FILENAME]=v} END {for (i=1;i<ARGC;i++) print id[ARGV[i]]}' "$@"; }
pm_snapshot() {   # "P<TAB>lower-case ID folder<TAB>project-master id" for every <ID>/roles.md
  local g f root; local -a files keys
  while read -r g; do
    [ -d "$g" ] && [ "$g" != "$CC" ] || continue
    root=$(rp "$g"); files=(); keys=()
    while read -r f; do
      [ -f "$g/$f" ] || continue
      files+=("$g/$f"); f="$root/$f"; keys+=("${f%/roles.md}")
    done < <({ "${G[@]}" -C "$g" ls-files -c -- ':(glob)**/roles.md' 2>/dev/null
      "${G[@]}" -C "$g" --no-optional-locks status --porcelain --untracked-files=all -- ':(glob)**/roles.md' 2>/dev/null | cut -c4- | sed 's/.* -> //'
    } | sort -u)
    [ ${#files[@]} -gt 0 ] || continue
    paste <(printf '%s\n' "${keys[@]}" | tr '[:upper:]' '[:lower:]') <(pm_ids "${files[@]}") | awk '{print "P\t" $0}'
  done <<< "$REPOS"
}
pm_committed() {   # $1 = path of a roles.md → project-master id in the commit before the command
  local g h best="" bh=""
  while IFS='	' read -r _ g h; do
    case "$1" in "$g"/*) [ ${#g} -gt ${#best} ] && { best="$g"; bh="$h"; };; esac
  done < <(printf '%s\n' "$OLD" | grep '^H')
  [ -n "$bh" ] && "${G[@]}" -C "$best" show "$bh:${1#"$best"/}" 2>/dev/null |
    awk -F'|' '/^\| project-master \|/ {v=$5; gsub(/^[ \t]+|[ \t]+$/,"",v)} END {print v}'
}

case "$MODE" in
  pre)
    touch "$SNAP.t" 2>/dev/null     # first: a slow snapshot must not cost the mark
    { snapshot; pm_snapshot; } > "$SNAP" 2>/dev/null || log "snapshot failure: $SNAP" ;;
  post)
    [ -f "$SNAP" ] || { log "no snapshot before the command (${SID:-nosid} ${TID:-no tool_use_id})"; warn "rules-watch: $(t "снимка до команды нет, изменения файлов правил не проверены." "no snapshot before the command, rule-file changes not checked.")"; }
    OLD=$(cat "$SNAP")
    PRE_REPOS=$(printf '%s\n' "$OLD" | grep '^H' | cut -f2 | grep -v '^$')
    NEWF=""
    if [ -n "$PRE_REPOS" ]; then
      REPOS=$(printf '%s\n' "$REPOS" | grep -vxF "$PRE_REPOS")
      [ -n "$REPOS" ] && [ -f "$SNAP.t" ] &&
        NEWF=$(snapshot | grep '^F' | cut -f2 | while read -r f; do find "$f" -prune -newer "$SNAP.t" 2>/dev/null; done)
      REPOS="$PRE_REPOS"
    fi
    NOW=$(snapshot)
    pm_of() {   # the id recorded before the command; no record — the file as it is now
      printf '%s\n' "$OLD" | awk -F'\t' -v k="$(lc "$1")" '$1=="P" && $2==k {v=$3; f=1} END {if (f) print v; exit !f}' ||
        role_sid project-master "" "$1/roles.md"
    }
    CMD=$(J '.tool_input.command // empty')
    # HEAD moved: own commit/merge/… — a violation; pull/checkout/… — a warning;
    # no git in the command — another session committed, not this one's fault
    OWN=0; SW=0
    printf '%s' "$CMD" | grep -qE 'git[^;&|]*[[:space:]](commit|merge|rebase|am|cherry-pick|revert)([[:space:]]|$)' && OWN=1
    printf '%s' "$CMD" | grep -qE 'git[^;&|]*[[:space:]](pull|checkout|switch|reset|restore|stash|fetch)([[:space:]]|$)' && SW=1
    HD=$(printf '%s\n' "$OLD" | grep '^H' | while IFS='	' read -r _ g h0; do
        h1=$(printf '%s\n' "$NOW" | grep "^H	$g	" | cut -f3)
        [ -n "$h0" ] && [ -n "$h1" ] && [ "$h0" != "$h1" ] || continue
        # shellcheck disable=SC2046
        (set -f; "${G[@]}" -C "$g" diff --name-only "$h0" "$h1" -- $(specs "$g") 2>/dev/null) | sed "s|^|$g/|"
      done)
    cand=$(
      printf '%s\n' "$NOW" | grep '^F' | while IFS='	' read -r _ f st; do printf '%s\n' "$OLD" | grep -qxF "F	$f	$st" || echo "$f"; done
      printf '%s\n' "$OLD" | grep '^F' | while IFS='	' read -r _ f st; do
        printf '%s\n' "$NOW" | grep -q "^F	$f	" && continue
        [ $OWN = 0 ] && [ $SW = 0 ] && printf '%s\n' "$HD" | grep -qxF "$f" && continue
        echo "$f"
      done
      [ $OWN = 1 ] && printf '%s\n' "$HD"
      printf '%s\n' "$NEWF"
      # ~/.claude files git does not see (ignored), changed after the mark
      [ -f "$SNAP.t" ] && find "$CC/skills" "$CC/agents" "$CC/rules" "$CC/mods" -type f -newer "$SNAP.t" 2>/dev/null | grep -v '/\.trash/'
    )
    # the snapshot is this hook's own temporary file, created in pre
    rm -f "$SNAP" "$SNAP.t" 2>/dev/null
    hits=""; swn=""
    if [ $OWN = 0 ] && [ $SW = 1 ] && [ -n "$HD" ]; then
      while read -r f; do r=$(check "$f"); [ $? = 2 ] && swn="$swn
- $r"; done <<< "$HD"
    fi
    while read -r f; do
      [ -n "$f" ] || continue
      r=$(check "$f"); [ $? = 2 ] || continue
      # the outgoing master commits its own hand-over by a separate command; the file itself
      # must be untouched since the snapshot (a commit does not change mtime)
      if [ $OWN = 1 ] && [ -n "$SID" ] && [ "${f##*/}" = roles.md ] && printf '%s\n' "$HD" | grep -qxF "$f" &&
         [ -f "$f" ] && printf '%s\n' "$OLD" | grep -qxF "F	$f	$(fstat "$f")" && [ "$(pm_committed "$f")" = "$SID" ]; then continue; fi
      case "$hits" in *"$r"*) continue;; esac
      hits="$hits
- $r"
      log "violation	${SID:-none}	$f	$(printf '%s' "$CMD" | head -c 300 | tr '\n\t' '  ')"
    done <<< "$(printf '%s\n' "$cand" | sort -u)"
    if [ -n "$hits" ]; then
      M="$(t "Нарушение старшинства: во время этой команды изменился файл правил, который этой сессии менять нельзя:" "Seniority violation: during this command a rule file changed that this session may not edit:")$hits
$(t "Если изменила эта команда — сообщи владельцу и верни только своё изменение. Если файл одновременно правила другая сессия — так и доложи. Запись — ~/.claude/logs/rules-watch.log." "If this command changed it, tell the owner and revert only your own change. If another session edited it at the same time, report that. Log: ~/.claude/logs/rules-watch.log.")"
      "$JQ" -n --arg m "$M" '{decision:"block",reason:$m,hookSpecificOutput:{hookEventName:"PostToolUse",additionalContext:$m}}'
    elif [ -n "$swn" ]; then
      log "switch	${SID:-none}	$(printf '%s' "$CMD" | head -c 200 | tr '\n\t' '  ')"
      warn "rules-watch: $(t "команда git сменила версию файлов правил, которые этой сессии менять нельзя:" "a git command changed the version of rule files this session may not edit:")$swn
$(t "Если это не обновление чужих правок (pull, смена ветки), сообщи владельцу." "Unless this is pulling others' work (pull, branch switch), tell the owner.")"
    fi ;;
esac
exit 0
