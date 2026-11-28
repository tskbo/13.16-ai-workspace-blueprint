# fixture.sh — a throw-away home with one space and two projects for the hook tests.
# Sourced by *-test.sh. Sets: HK (hooks folder), S (fake HOME), WS, P, P2, pass/fail, ok(), no().
unset CLAUDE_CONFIG_DIR                       # tests use their own fake HOME
T0="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ -f "$T0/../rules-lib.sh" ]; then HK="$(cd "$T0/.." && pwd)"; else HK="$(cd "$T0/../../hooks" && pwd)"; fi
S=$(cd "$(mktemp -d "${TMPDIR:-/tmp}/hooktest.XXXXXX")" && pwd -P)
trap 'rm -rf "$S"' EXIT                       # the test removes only its own temp folder
export TMPDIR="$S/tmp"; mkdir -p "$TMPDIR"
WS="$S/WS"; P="$WS/10-19-projects/12-x/12.34-alpha"; P2="$WS/10-19-projects/12-x/12.35-beta"
mkdir -p "$S/.claude/hooks" "$S/.claude/mods" "$P/code" "$P/.claude" "$P2/code" "$S/other"
cat > "$S/.claude/roles.md" <<EOF
## Spaces

| Space | Directory | Notes |
|---|---|---|
| global | $S/.claude | — |
| MySpace | $WS | — |

## Roles

| Key | Label | Where | Session | Since |
|---|---|---|---|---|
| global-master | x | $S/.claude | G-1 | 28.11.2026 |
| space-master | x | MySpace | O-1 | 28.11.2026 |
EOF
echo '| project-master | x | 12.34 | P-1 | 28.11.2026 |' > "$P/roles.md"
echo '| project-master | x | 12.35 | P-2 | 28.11.2026 |' > "$P2/roles.md"
for f in "$S/.claude/CLAUDE.md" "$S/.claude/hooks/x.sh" "$WS/AGENTS.md" "$WS/notes.md" "$P/AGENTS.md" \
         "$P/code/AGENTS.md" "$P/.claude/settings.json" "$P2/code/AGENTS.md" "$S/other/AGENTS.md"; do echo a > "$f"; done
for g in "$S/.claude" "$WS"; do git -C "$g" init -q && git -C "$g" add -A && git -C "$g" -c user.email=t@t -c user.name=t commit -qm init; done
pass=0; fail=0; n=0
ok() { pass=$((pass+1)); }
no() { fail=$((fail+1)); echo "FAIL #$n: $*"; }
