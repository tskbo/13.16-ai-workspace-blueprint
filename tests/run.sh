#!/usr/bin/env bash
# Run every check of the repository: syntax of all scripts, hook tests, installer test.
cd "$(dirname "$0")/.." || exit 1
rc=0
echo "Syntax"
for f in starter/hooks/*.sh starter/bin/*.sh starter/tests/hooks/*.sh tests/*.sh; do
  bash -n "$f" || { echo "  syntax error: $f"; rc=1; }
done
[ $rc = 0 ] && echo "  ok"
for t in starter/tests/hooks/*-test.sh tests/install-test.sh tests/sandbox-test.sh; do
  echo "$(basename "$t")"; bash "$t" | sed 's/^/  /'; [ "${PIPESTATUS[0]}" = 0 ] || rc=1
done
[ $rc = 0 ] && echo "ALL PASSED" || echo "FAILURES"
exit $rc
