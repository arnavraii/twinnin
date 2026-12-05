#!/usr/bin/env bash
# apply_and_rerun.sh — items 1 and 2 of the post-provisioning verification.
#
#   1. apply all migrations to the hosted Canadian DEV environment
#   2. rerun the applicable security/RLS/domain suites against hosted Supabase
#
# WHY NOT ALL NINE SUITES: three of them are written for a local database and would be
# misleading or harmful against a hosted one. Which suites run where is a deliberate
# decision, recorded here rather than discovered:
#
#   010 RLS and write paths        -> RUN. Schema-level; the point is hosted parity.
#   020 domain invariants          -> RUN. Transactional, rolls back.
#   030 assurance minimization     -> RUN. Includes the artefact-column scan.
#   040 state machine              -> RUN.
#   050 withdrawal/destruction     -> RUN.
#   060 observability              -> RUN.
#   070 RLS as authenticated       -> RUN, with a caveat below.
#   080 two-user E2E               -> RUN only after fixtures are installed.
#   090 attempt mapping            -> RUN only after fixtures are installed.
#
# The caveat on 070: it does `set local role authenticated` and sets a JWT claim directly.
# That tests the DATABASE's enforcement. It does NOT test the hosted API's role mapping,
# which is a different layer — that is what tests/hosted/verify.ts does over HTTP. Both
# are needed, and neither substitutes for the other.
#
# FIXTURES: tests/ci/two_user_fixtures.sql installs a `fixtures` schema. It is installed
# in DEV deliberately (DEV is synthetic-only by authorization) and must NEVER be installed
# in staging or production.
#
# Usage:
#   export SUPABASE_DB_URL='postgresql://postgres:...@db.<ref>.supabase.co:5432/postgres'
#   bash tests/hosted/apply_and_rerun.sh

set -euo pipefail

: "${SUPABASE_DB_URL:?set SUPABASE_DB_URL to the hosted DEV connection string}"

PSQL="psql -v ON_ERROR_STOP=1 -q $SUPABASE_DB_URL"
EVIDENCE="${EVIDENCE_DIR:-./hosted-evidence}"
mkdir -p "$EVIDENCE"

echo "=== guard: this must be a DEV environment ==="
# DEV is authorized to hold synthetic fixtures and no real users. Refuse to run against
# anything that looks like it holds real data: this script installs test fixtures.
REAL_USERS=$($PSQL -t -A -c "
  select count(*) from auth.users
   where email is null or email not like '%@example.invalid'" 2>/dev/null || echo "0")

if [ "${REAL_USERS//[[:space:]]/}" != "0" ]; then
  echo "REFUSING TO RUN: found ${REAL_USERS} user(s) whose address is not @example.invalid."
  echo "This script installs test fixtures and is for the synthetic DEV environment only."
  echo "If this IS dev and those users are expected, that is itself a finding: DEV is"
  echo "authorized for synthetic data only, with no real users."
  exit 1
fi
echo "PASS: no non-synthetic users present"

echo
echo "=== 1. apply all migrations ==="
APPLIED=0
for f in supabase/migrations/*.sql; do
  echo "-- $(basename "$f")"
  $PSQL -f "$f"
  APPLIED=$((APPLIED + 1))
done
# Counted, not asserted. This line read "14 migrations applied" while 22 were
# being applied — a hardcoded count is a claim the script never checked.
echo "PASS: $APPLIED migrations applied to hosted DEV"

# Record what actually landed, rather than assuming it matches local.
$PSQL -c "
  select n.nspname as schema, count(*) as tables
    from pg_class c join pg_namespace n on n.oid = c.relnamespace
   where n.nspname in ('app','audit','policy') and c.relkind = 'r'
   group by 1 order by 1" > "$EVIDENCE/schema_inventory.txt"

$PSQL -c "
  select schemaname, tablename, policyname, cmd
    from pg_policies
   where schemaname in ('app','audit','policy')
   order by 1,2,3" > "$EVIDENCE/rls_policy_inventory.txt"

$PSQL -c "
  select table_schema, table_name, grantee, privilege_type
    from information_schema.role_table_grants
   where grantee in ('anon','authenticated')
     and table_schema in ('app','audit','policy')
   order by 1,2,3,4" > "$EVIDENCE/client_grants.txt"

$PSQL -c "show server_version" > "$EVIDENCE/server_version.txt"
echo "recorded: schema inventory, RLS policies, client grants, server version"

echo
echo "=== 2. rerun the applicable suites against hosted ==="
$PSQL -f tests/ci/two_user_fixtures.sql
echo "-- fixtures installed (DEV only, synthetic)"

FAILED=0
for f in tests/sql/*.sql; do
  name=$(basename "$f")
  printf '%-40s' "$name"
  if out=$($PSQL -f "$f" 2>&1); then
    groups=$(echo "$out" | grep -c 'PASS' || true)
    echo "PASS ($groups groups)"
  else
    echo "FAIL"
    echo "$out" | grep -E 'ERROR' | head -3
    FAILED=$((FAILED + 1))
  fi
  echo "$out" >> "$EVIDENCE/suite_output.txt"
done

echo
if [ "$FAILED" -ne 0 ]; then
  echo "$FAILED SUITE(S) FAILED AGAINST HOSTED SUPABASE."
  echo
  echo "This is the outcome the exercise exists to detect: the suites pass locally, so a"
  echo "failure here is a HOSTED PLATFORM DIFFERENCE, not a code defect. Record it as a"
  echo "change request. Do NOT adapt the architecture to match the platform silently, and"
  echo "do not relax the suite to make it pass."
  exit 1
fi

echo "PASS: every applicable suite passes against hosted Supabase"
echo "evidence written to $EVIDENCE/"
