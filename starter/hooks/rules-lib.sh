# rules-lib.sh — shared code of the hooks: tools, registry, real path, right to edit.
# Общая часть хуков: инструменты, реестр, настоящий путь, право правки.
# Needs: SID, CWD (may be empty). Sets: R, JQ, GM, LH and the functions below.
RL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CC="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"   # Claude Code config folder
R="$CC/roles.md"
RP_GLOBAL=""
. "$RL_DIR/rules-paths.sh" 2>/dev/null

# --- tools (macOS and Linux) ---
JQ=$(command -v jq 2>/dev/null)
rp() { realpath "$1" 2>/dev/null || (cd "$1" 2>/dev/null && pwd -P) || printf '%s' "$1"; }
if stat --version >/dev/null 2>&1; then fstat() { stat -c '%y:%s' "$1"; }   # GNU
else fstat() { stat -f '%Fm:%z' "$1"; }                                   # BSD / macOS
fi
t() { if [ "$RP_LANG" = ru ]; then printf '%s' "$1"; else printf '%s' "$2"; fi; }   # t "ru" "en"
lc() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }
trim() { sed -E 's/^[[:space:]]+|[[:space:]]+$//g'; }

# --- registry (~/.claude/roles.md) ---
# spaces: "name<TAB>dir" for every row of the «Spaces» table except the global one
spaces() {
  [ -f "$R" ] || return 0
  sed -n '/^## Spaces/,/^## Roles/p' "$R" | grep '^| ' | while IFS='|' read -r _ name dir _; do
    name=$(printf '%s' "$name" | trim); dir=$(printf '%s' "$dir" | trim)
    case "$dir" in /*) ;; *) continue;; esac
    [ "$name" = global ] && continue
    printf '%s\t%s\n' "$name" "$dir"
  done
}
# role_sid key [where] [file] -> session id of the row  | key | label | where | session | since |
role_sid() {
  local f="${3:-$R}"
  [ -f "$f" ] || return 0
  if [ -n "$2" ]; then grep -E "^\| $1 \|[^|]*\| $2 \|" "$f"; else grep -E "^\| $1 \|" "$f"; fi |
    tail -1 | awk -F'|' '{print $5}' | trim
}
role_label() {
  case "$1" in
    global-master)  t "Глобальная Мастер сессия" "Global master session";;
    space-master)   t "Основная Мастер сессия $2" "Space master session $2";;
    project-master) t "Мастер сессия $2" "Project master session $2";;
  esac
}
GM=$(role_sid global-master)
RH=$(rp "$HOME"); LH=$(lc "$RH"); LCC=$(lc "$(rp "$CC")")

# --- paths ---
real() {   # $1 path, $2 base folder for a relative path; resolves .., ~ and links of the existing part
  local P="$1" p out="" cur rest="" base
  P="${P/#\~/$HOME}"; case "$P" in /*) ;; *) P="${2:-$CWD}/$P";; esac
  local -a PARTS ST=(); IFS='/' read -r -a PARTS <<< "$P"
  for p in "${PARTS[@]}"; do
    case "$p" in ''|.) ;; ..) [ ${#ST[@]} -gt 0 ] && unset "ST[$((${#ST[@]}-1))]" && ST=("${ST[@]}");; *) ST+=("$p");; esac
  done
  for p in "${ST[@]}"; do out="$out/$p"; done; [ -n "$out" ] || out=/
  cur="$out"
  while [ ! -e "$cur" ] && [ "$cur" != "/" ]; do rest="/${cur##*/}$rest"; cur="${cur%/*}"; [ -n "$cur" ] || cur=/; done
  base=$(rp "$cur"); [ "$base" = "/" ] && base=""
  printf '%s\n' "$base$rest"
}
real_phys() {   # as the shell sees it: links resolved before ".."
  local P="$1" i j n pre rest="" p
  P="${P/#\~/$HOME}"; case "$P" in /*) ;; *) P="${2:-$CWD}/$P";; esac
  local -a PARTS; IFS='/' read -r -a PARTS <<< "$P"; n=${#PARTS[@]}
  for ((i=n; i>0; i--)); do
    pre=""; for ((j=0; j<i; j++)); do [ -n "${PARTS[$j]}" ] && pre="$pre/${PARTS[$j]}"; done; [ -n "$pre" ] || pre=/
    if [ -d "$pre" ]; then
      for p in "${PARTS[@]:$i}"; do rest="$rest/$p"; done
      real "$(cd -P "$pre" 2>/dev/null && pwd -P)$rest"; return
    fi
  done
  real "$P"
}
space_of() {   # path -> "name<TAB>root" of the deepest space containing it
  local L best="" bn="" name dir r
  L=$(lc "$(real "$1")")
  while IFS='	' read -r name dir; do
    r=$(rp "$dir")
    case "$L/" in "$(lc "$r")"/*) [ ${#r} -gt ${#best} ] && { best="$r"; bn="$name"; };; esac
  done < <(spaces)
  [ -n "$best" ] && printf '%s\t%s\n' "$bn" "$best"
}
id_dir() {   # $1 path, $2 space root -> deepest folder matching RP_ID (or empty)
  local rel acc="$2" seg out=""
  rel="${1#$2/}"; [ "$rel" = "$1" ] && return 0
  local -a SEGS; IFS='/' read -r -a SEGS <<< "$rel"
  for seg in "${SEGS[@]}"; do
    acc="$acc/$seg"; printf '%s' "$seg" | grep -qE "$RP_ID" && [ -d "$acc" ] && out="$acc"
  done
  printf '%s' "$out"
}

# project-master session id of an ID folder. rules-watch.sh redefines it: after a command the
# right is judged by the id that stood in the file before the command (hand-over).
pm_of() { role_sid project-master "" "$1/roles.md"; }

# check path [base] -> 1: not a rule file; 0: rule file, this session may edit; 2: may not (reason on stdout)
check() {
  local P L base sp SPACE ROOT LROOT IDDIR="" rel acc seg lvl OM PM isrule=0
  [ -n "$RP_GLOBAL" ] || { t "нет hooks/rules-paths.sh, правка правил закрыта" "hooks/rules-paths.sh missing, rule edits closed"; echo; return 2; }
  P=$(real "$1" "$2"); L=$(lc "$P"); base="${L##*/}"
  case "$L" in "$LCC/"*)
    printf '%s' "${L#$LCC/}" | grep -qE "$RP_GLOBAL" && { echo "$P — $(t "правит только" "only") $(role_label global-master)"; return 2; }
    return 1;;
  esac
  printf '%s' "$base" | grep -qE "$RP_NAME|$RP_ROLES" && isrule=1
  printf '%s' "$L" | grep -qE "$RP_LOCAL" && isrule=1
  [ $isrule = 1 ] || return 1
  [ -f "$R" ] || { echo "$P — $(t "нет ~/.claude/roles.md, правка правил закрыта" "no ~/.claude/roles.md, rule edits closed")"; return 2; }
  sp=$(space_of "$P"); [ -n "$sp" ] || return 1          # outside registered spaces: not ours
  SPACE="${sp%%	*}"; ROOT="${sp#*	}"; LROOT=$(lc "$ROOT")
  rel="${L#$LROOT/}"; acc="$ROOT"
  if [ "$rel" != "$base" ]; then
    local -a SEGS OS; IFS='/' read -r -a SEGS <<< "${rel%/*}"; IFS='/' read -r -a OS <<< "${P#$ROOT/}"
    local k=0
    for seg in "${SEGS[@]}"; do
      acc="$acc/${OS[$k]}"; k=$((k+1))
      printf '%s' "$seg" | grep -qE "$RP_ID" && IDDIR="$acc"
    done
  fi
  if [ "$base" = roles.md ]; then
    [ -n "$IDDIR" ] && [ "$(lc "$P")" = "$(lc "$IDDIR/roles.md")" ] || return 1
    lvl=2
  elif [ -z "$IDDIR" ]; then lvl=0
  elif printf '%s' "$L" | grep -qE "$RP_LOCAL"; then lvl=1
  else case "$L" in "$(lc "$IDDIR")/code/"*) lvl=2;; *) lvl=1;; esac
  fi
  OM=$(role_sid space-master "$SPACE")
  [ $lvl -ge 1 ] && [ -n "$SID" ] && [ "$SID" = "$OM" ] && return 0
  if [ $lvl -ge 2 ]; then
    PM=$(pm_of "$IDDIR")
    [ -n "$SID" ] && [ -n "$PM" ] && [ "$SID" = "$PM" ] && return 0
  fi
  case $lvl in
    0) echo "$P — $(t "правит только" "only") $(role_label global-master)";;
    1) echo "$P — $(t "правит" "edited by") $(role_label global-master) $(t "или" "or") $(role_label space-master "$SPACE")";;
    2) echo "$P — $(t "правит" "edited by") $(role_label global-master), $(role_label space-master "$SPACE") $(t "или" "or") $(role_label project-master "${IDDIR##*/}")";;
  esac
  return 2
}
