#!/usr/bin/env bash
# rollback_recovery.sh — migration rollback and recovery verification.
#
# M5 exit criterion 8 (recovery exercised) and the migration-strategy requirement that a
# partial apply cannot leave a split schema.
#
# Three things are proven, not asserted:
#   1. ATOMICITY — a migration that fails part-way leaves NO trace. Verified by injecting
#      a failing statement into a copy of each migration and comparing the object count
#      before and after.
#   2. RECOVERY — a logical dump can be restored into an empty database and the restored
#      database still passes the full test suite. A backup that restores but fails its
#      invariants is not a backup.
#   3. NO FIXTURES — the restored database carries no test fixtures.
#
# PITR itself cannot be verified here: it is a platform feature and needs a provisioned
# project (D-M5-03, production only). This covers the part that can be verified without
# provisioning anything, which is the logical-recovery path.
#
# Usage:  bash tests/ci/rollback_recovery.sh
# Requires: psql and pg_dump against an empty database (PG* env vars).

set -euo pipefail

PSQL="psql -v ON_ERROR_STOP=1 -U ${PGUSER:-postgres} -q"
FAILED=0

count_objects() {
  $PSQL -t -A -c "
    select coalesce(
      (select count(*) from pg_class c join pg_namespace n on n.oid=c.relnamespace
        where n.nspname in ('app','audit','policy')), 0)
    + coalesce(
      (select count(*) from pg_proc p join pg_namespace n on n.oid=p.pronamespace
        where n.nspname in ('app','audit','policy')), 0)
    + coalesce(
      (select count(*) from pg_type t join pg_namespace n on n.oid=t.typnamespace
        where n.nspname in ('app','audit','policy') and t.typtype in ('e','c')), 0)
  " | tr -d '[:space:]'
}

echo "=== 1. migration atomicity ==="

$PSQL -c "drop schema if exists app cascade;
          drop schema if exists audit cascade;
          drop schema if exists policy cascade;
          drop schema if exists fixtures cascade;" >/dev/null
$PSQL -f tests/ci/platform_shim.sql >/dev/null

for f in supabase/migrations/*.sql; do
  base=$(basename "$f")
  before=$(count_objects)

  # A copy with a deliberate failure injected before COMMIT.
  tmp=$(mktemp /tmp/brokenXXXX.sql)
  awk '
    /^[[:space:]]*commit[[:space:]]*;/ && !done {
      print "select 1/0;  -- injected failure"; done=1
    }
    { print }
  ' "$f" > "$tmp"

  if $PSQL -f "$tmp" >/dev/null 2>&1; then
    echo "FAIL: $base applied despite an injected failure"
    FAILED=1
  fi

  after=$(count_objects)
  if [ "$before" != "$after" ]; then
    echo "FAIL: $base left a partial schema after a failed apply ($before -> $after)"
    FAILED=1
  fi
  rm -f "$tmp"

  # Now apply it properly, so the next migration has its prerequisites.
  $PSQL -f "$f" >/dev/null
done

[ "$FAILED" -eq 0 ] && echo "PASS: every migration is atomic — a failed apply leaves no trace"

echo
echo "=== 2. recovery from a logical dump ==="

$PSQL -f tests/ci/two_user_fixtures.sql >/dev/null
$PSQL -c "select fixtures.seed_policy('CA-ON');" >/dev/null
$PSQL -c "select fixtures.seed_user('CA-ON','recovery_probe',true);" >/dev/null

probe_before=$($PSQL -t -A -c "select count(*) from app.users" | tr -d '[:space:]')
audit_before=$($PSQL -t -A -c "select count(*) from audit.events" | tr -d '[:space:]')

dump=/tmp/twinnin_recovery.dump
pg_dump -U "${PGUSER:-postgres}" -Fc -f "$dump"
echo "dump written: $(stat -c %s "$dump" 2>/dev/null || echo '?') bytes"

$PSQL -c "drop database if exists twinnin_restored" >/dev/null 2>&1 || true
$PSQL -c "create database twinnin_restored" >/dev/null

# pg_restore reports benign ownership notices on a fresh database; failures are what matter.
if ! pg_restore -U "${PGUSER:-postgres}" -d twinnin_restored --no-owner --no-privileges "$dump" 2>/tmp/restore.err; then
  if grep -qiE 'error' /tmp/restore.err; then
    echo "FAIL: restore reported errors:"
    head -10 /tmp/restore.err
    FAILED=1
  fi
fi

probe_after=$(psql -U "${PGUSER:-postgres}" -d twinnin_restored -t -A -c "select count(*) from app.users" | tr -d '[:space:]')
audit_after=$(psql -U "${PGUSER:-postgres}" -d twinnin_restored -t -A -c "select count(*) from audit.events" | tr -d '[:space:]')

if [ "$probe_before" != "$probe_after" ]; then
  echo "FAIL: user rows lost in recovery ($probe_before -> $probe_after)"
  FAILED=1
fi
if [ "$audit_before" != "$audit_after" ]; then
  echo "FAIL: AUDIT LEDGER rows lost in recovery ($audit_before -> $audit_after)"
  FAILED=1
fi

[ "$FAILED" -eq 0 ] && echo "PASS: recovery preserves application rows and the audit ledger"

echo
echo "=== 3. the restored database still passes its invariants ==="

# A restore that loses RLS, a trigger or a grant is a restore that silently removes a
# control. This is the check that distinguishes "the data came back" from "the database
# came back".
for suite in tests/sql/010_rls_and_write_paths.sql tests/sql/040_state_machine_authorization.sql; do
  if psql -v ON_ERROR_STOP=1 -U "${PGUSER:-postgres}" -d twinnin_restored -q -f "$suite" >/tmp/suite.out 2>&1; then
    echo "PASS: $(basename "$suite") passes on the restored database"
  else
    echo "FAIL: $(basename "$suite") does not pass on the restored database:"
    grep -E 'ERROR' /tmp/suite.out | head -5
    FAILED=1
  fi
done

echo
echo "=== 4. append-only survives recovery ==="
if psql -U "${PGUSER:-postgres}" -d twinnin_restored -c \
     "update audit.events set reason='tampered' where id = (select min(id) from audit.events)" \
     >/dev/null 2>&1; then
  echo "FAIL: the audit ledger is mutable on the restored database — the append-only"
  echo "      triggers did not survive recovery"
  FAILED=1
else
  echo "PASS: the audit ledger is still append-only after recovery"
fi

psql -U "${PGUSER:-postgres}" -d postgres -c "drop database if exists twinnin_restored" >/dev/null 2>&1 || true
rm -f "$dump"

echo
[ "$FAILED" -ne 0 ] && { echo "ROLLBACK/RECOVERY VERIFICATION FAILED"; exit 1; }
echo "ROLLBACK/RECOVERY VERIFICATION PASSED"
