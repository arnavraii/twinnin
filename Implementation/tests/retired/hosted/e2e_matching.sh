#!/usr/bin/env bash
# e2e_matching.sh — the same ten steps, against the hosted Canadian DEV project.
#
# `tests/e2e/` proves the authoritative path against a locally assembled stack.
# That is a real proof of the path and NOT a hosted pass (rule 60): the hosted
# platform adds function placement and region pinning, its own gateway, its own
# role mapping, Storage and Realtime — none of which exist locally.
#
# This script is the hosted half. It is deliberately a transcription exercise:
# nothing here decides anything, and the test it runs is the SAME test file, so
# a hosted deviation shows up as a diff in behaviour rather than a diff in what
# was checked.
#
# PREREQUISITES — held by the product owner, not by this repository:
#
#   SUPABASE_URL                 https://<ref>.supabase.co
#   SUPABASE_ANON_KEY            the publishable key
#   SUPABASE_SERVICE_ROLE_KEY    tier 1 secret; function secrets / CI store only
#   SUPABASE_DB_URL              postgresql://postgres:...@db.<ref>.supabase.co:5432/postgres
#
# It also requires the four M6 functions to be deployed and PINNED to
# ca-central-1, and migrations 0019-0022 to be applied. Both are steps 1 and 2
# of M5-Hosted-Verification-Plan.md, not of this script.
#
# If anything here behaves differently from the local run, that is a HOSTED
# DEVIATION: stop, record the observed behaviour, raise a change request, and do
# not adapt the architecture or relax the test to make it pass (rule 61).

set -euo pipefail

cd "$(dirname "$0")/../.."          # Implementation/

: "${SUPABASE_URL:?set SUPABASE_URL to the hosted DEV project URL}"
: "${SUPABASE_ANON_KEY:?set SUPABASE_ANON_KEY}"
: "${SUPABASE_SERVICE_ROLE_KEY:?set SUPABASE_SERVICE_ROLE_KEY}"
: "${SUPABASE_DB_URL:?set SUPABASE_DB_URL}"

EVIDENCE="${EVIDENCE_DIR:-./hosted-evidence}"
RUNTIME="${E2E_RUNTIME_DIR:-${TMPDIR:-/tmp}/twinnin-e2e}"
mkdir -p "$EVIDENCE" "$RUNTIME"

# ---------------------------------------------------------------- dev guard
# This script seeds synthetic users. DEV is authorized for synthetic data only,
# so anything that does not look like DEV is refused rather than warned about.
case "$SUPABASE_URL" in
  *prod*|*production*|*live*)
    echo "REFUSING: $SUPABASE_URL does not look like the DEV project."
    echo "Production provisioning is prohibited (rule 3)."
    exit 1 ;;
esac

REAL=$(docker run --rm -i postgres:15 psql "$SUPABASE_DB_URL" -tAc "
  select count(*) from auth.users
   where email is null or email not like '%.invalid'" | tr -d '[:space:]')
if [ "$REAL" != "0" ]; then
  echo "REFUSING TO RUN: found ${REAL} user(s) whose address is not on .invalid."
  echo "This script seeds fixtures and is for the synthetic DEV project only."
  exit 1
fi
echo "PASS: no non-synthetic users present"

# ---------------------------------------------------------------- seed
# The local seeder, pointed at hosted. It talks to the auth admin API and to the
# database, both of which it reaches by URL, so nothing in it is local-only.
cat > "$RUNTIME/env.sh" <<ENVEOF
export TWINNIN_API_URL='${SUPABASE_URL}'
export TWINNIN_PUBLISHABLE_KEY='${SUPABASE_ANON_KEY}'
export E2E_SERVICE_KEY='${SUPABASE_SERVICE_ROLE_KEY}'
export E2E_DB_URL='${SUPABASE_DB_URL}'
ENVEOF

E2E_HOSTED=1 bash tests/e2e/seed.sh 2>&1 | tee "$EVIDENCE/e2e-01-seed.txt"

# shellcheck disable=SC1091
source "$RUNTIME/env.sh"
# shellcheck disable=SC1091
source "$RUNTIME/seed.sh.out"

# ---------------------------------------------------------------- the ten steps
(
  cd app
  flutter test test_e2e/matching_e2e_test.dart --reporter expanded \
    --dart-define=TWINNIN_API_URL="$TWINNIN_API_URL" \
    --dart-define=TWINNIN_PUBLISHABLE_KEY="$TWINNIN_PUBLISHABLE_KEY"
) 2>&1 | tee "$EVIDENCE/e2e-02-ten-steps.txt"
STATUS=${PIPESTATUS[0]}

# ---------------------------------------------------------------- record, don't assume
docker run --rm -i postgres:15 psql "$SUPABASE_DB_URL" -c "
  select m.id, m.user_lo, m.user_hi, m.effective_ceiling, m.matched_at,
         (m.ended_at is null) as live
    from app.matches m" > "$EVIDENCE/e2e-03-matches.txt" 2>&1

docker run --rm -i postgres:15 psql "$SUPABASE_DB_URL" -c "
  select e.event_type, e.subject_type, e.subject_id, e.actor_type,
         (e.policy_id is not null) as names_policy, e.policy_version
    from audit.events e where e.subject_type = 'match'
   order by e.occurred_at" > "$EVIDENCE/e2e-04-audit.txt" 2>&1

# The region each function actually ran in, observed rather than assumed
# (D-M5-06 / CR-026). An unpinned function is a residency defect.
for fn in discovery-feed discovery-decide matches-list preferences-update; do
  printf '%-24s ' "$fn"
  curl -s -D - -o /dev/null -X POST "${SUPABASE_URL}/functions/v1/${fn}" \
    -H "apikey: ${SUPABASE_ANON_KEY}" \
    | grep -iE '^(x-sb-region|cf-ray|sb-region)' || echo "no region header returned"
done > "$EVIDENCE/e2e-05-region.txt" 2>&1
cat "$EVIDENCE/e2e-05-region.txt"

if [ "$STATUS" -eq 0 ]; then
  echo "PASS: the matching path works end to end against hosted Canadian DEV."
else
  echo "FAIL. If the local run passes and this does not, it is a HOSTED"
  echo "DEVIATION. Record it and raise a CR; do not relax the test (rule 61)."
fi
exit "$STATUS"
