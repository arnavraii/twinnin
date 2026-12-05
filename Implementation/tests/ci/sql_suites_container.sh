#!/usr/bin/env bash
# sql_suites_container.sh — every SQL suite, on a clean database, in a container.
#
# The suites prove the schema, the policies and the domain functions by calling
# them directly. That is NOT a hosted pass (rule 60) — it never crosses the
# gateway — and it is not a substitute for `tests/hosted/`. It is the proof that
# the rules themselves hold, run from a known-empty database so that nothing
# passes because of state left behind by an earlier run.
#
# It lives in the repository rather than a scratch directory because a temp
# folder can be cleaned between two halves of the same review.
#
#   bash tests/ci/sql_suites_container.sh [suite-glob]
set -uo pipefail
cd "$(dirname "$0")/../.."

FAILURES=0
C=twinnin-sql-suites
ERR=$(mktemp)
docker rm -f "$C" >/dev/null 2>&1
docker run -d --name "$C" -e POSTGRES_PASSWORD=postgres postgres:15 >/dev/null || {
  echo "FAIL: the suite container would not start"; exit 1; }
# Runs without -e on purpose: every suite must be attempted, so a failure in one
# cannot hide the result of the rest. Failure is accounted for by counting.
for _ in $(seq 1 60); do
  docker exec "$C" pg_isready -U postgres >/dev/null 2>&1 && break
  sleep 1
done
sleep 2

p() { docker exec -i "$C" psql -v ON_ERROR_STOP=1 -U postgres -q "$@"; }

p < tests/ci/platform_shim.sql >/dev/null || { echo "SHIM FAILED"; FAILURES=1; exit 1; }
n=0
for f in supabase/migrations/*.sql; do
  if ! p < "$f" >/dev/null 2>"$ERR"; then
    echo "MIGRATION FAILED: $f"; cat "$ERR"; FAILURES=1
    docker rm -f "$C" >/dev/null 2>&1; exit 1
  fi
  n=$((n+1))
done
p < tests/ci/two_user_fixtures.sql >/dev/null || { echo "FIXTURES FAILED"; FAILURES=1; }
echo "$n migrations applied"

passes_total=0
for s in tests/sql/${1:-*}.sql; do
  out=$(p < "$s" 2>&1); rc=$?
  passes=$(printf '%s\n' "$out" | grep -c 'PASS:')
  passes_total=$((passes_total + passes))
  if [ $rc -ne 0 ]; then
    FAILURES=$((FAILURES+1)); echo "FAIL  $s"
    printf '%s\n' "$out" | grep -v '^NOTICE:  PASS' | tail -8
  else
    echo "ok    $s  ($passes PASS)"
  fi
done

docker rm -f "$C" >/dev/null 2>&1
echo "suite failures: $FAILURES   assertions: $passes_total"
[ "$FAILURES" -eq 0 ] || exit 1
exit 0
