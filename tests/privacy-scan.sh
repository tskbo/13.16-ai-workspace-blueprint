#!/usr/bin/env bash
# Privacy scan of the working tree AND the whole git history (every commit, author, committer).
# Generic patterns live here; personal words (names, mail, project names) live OUTSIDE the
# repository in a file given by PRIVACY_PATTERNS (one extended regex per line).
#   PRIVACY_PATTERNS=/path/outside/repo/patterns.txt bash tests/privacy-scan.sh
cd "$(dirname "$0")/.." || exit 1
GEN='/Users/[A-Za-z]|/home/[a-z]|[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}|gh[pousr]_[A-Za-z0-9]{20,}|sk-[A-Za-z0-9_-]{20,}|AKIA[0-9A-Z]{16}|-----BEGIN [A-Z ]*PRIVATE KEY'
MAIL='[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'
OKMAIL='users\.noreply\.github\.com|noreply@anthropic\.com|t@t$|t@t[^A-Za-z]'
rc=0; hit() { rc=1; echo "  HIT  $*"; }
self='tests/privacy-scan.sh'
echo "1. Working tree (tracked + untracked, not ignored)"
FILES=$(git ls-files -co --exclude-standard | grep -v "^$self$")
n=$(printf '%s\n' "$FILES" | grep -c .); echo "  files: $n"
while read -r f; do [ -f "$f" ] && grep -nIE "$GEN" "$f" /dev/null | sed 's/^/  /' | grep . && rc=1; done <<< "$FILES"
while read -r f; do [ -f "$f" ] && grep -noIE "$MAIL" "$f" /dev/null | grep -vE "$OKMAIL" | sed 's/^/  mail /' | grep . && rc=1; done <<< "$FILES"
if [ -n "${PRIVACY_PATTERNS:-}" ] && [ -f "$PRIVACY_PATTERNS" ]; then
  np=$(grep -c . "$PRIVACY_PATTERNS"); echo "  personal patterns: $np (from outside the repo)"
  while read -r f; do [ -f "$f" ] && grep -niIE -f "$PRIVACY_PATTERNS" "$f" /dev/null | sed 's/^/  personal /' | grep . && rc=1; done <<< "$FILES"
else echo "  personal patterns: NOT GIVEN (set PRIVACY_PATTERNS) — scan incomplete"; rc=2; fi
if git rev-parse --verify -q HEAD >/dev/null; then
  echo "2. History: $(git rev-list --all | wc -l | tr -d ' ') commits, all refs"
  git log --all --format='%ae%n%ce' | sort -u | while read -r m; do printf '%s' "$m" | grep -qE "$OKMAIL" || echo "  HIT  author/committer: $m"; done | grep . && rc=1
  echo "  authors/committers: $(git log --all --format='%an <%ae> / %cn <%ce>' | sort -u | tr '\n' ';')"
  H=$(git log --all -p --format='%H%n%an%n%cn%n%B' -- . ":(exclude)$self")
  printf '%s\n' "$H" | grep -nE "$GEN" | sed 's/^/  history /' | grep . && rc=1
  printf '%s\n' "$H" | grep -noE "$MAIL" | grep -vE "$OKMAIL" | sed 's/^/  history mail /' | grep . && rc=1
  if [ -n "${PRIVACY_PATTERNS:-}" ] && [ -f "$PRIVACY_PATTERNS" ]; then
    printf '%s\n' "$H" | grep -niE -f "$PRIVACY_PATTERNS" | sed 's/^/  history personal /' | grep . && rc=1
  fi
else echo "2. History: no commits yet"; fi
case $rc in 0) echo "RESULT: clean";; 2) echo "RESULT: no hits, but personal patterns were not given";; *) echo "RESULT: HITS FOUND";; esac
exit $rc
