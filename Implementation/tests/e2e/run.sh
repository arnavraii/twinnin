#!/usr/bin/env bash
# run.sh — the whole end-to-end proof in one command.
#
# up.sh -> seed.sh -> the Dart test driving the real client classes -> down.sh.
#
# Evidence goes to Milestones/M6/e2e-evidence/. The stack is torn down on
# success and LEFT UP on failure, because a failed integration run is worth
# inspecting and tearing it down would clean away the only copy of the state.
set -uo pipefail

cd "$(dirname "$0")/../.."          # Implementation/

RUNTIME="${E2E_RUNTIME_DIR:-${TMPDIR:-/tmp}/twinnin-e2e}"
EVIDENCE="${E2E_EVIDENCE_DIR:-../Milestones/M6/e2e-evidence}"
mkdir -p "$EVIDENCE"

bash tests/e2e/up.sh   2>&1 | tee "$EVIDENCE/01-stack.txt"   || exit 1
bash tests/e2e/seed.sh 2>&1 | tee "$EVIDENCE/02-seed.txt"    || exit 1

# shellcheck disable=SC1091
source "$RUNTIME/env.sh"
# shellcheck disable=SC1091
source "$RUNTIME/seed.sh.out"

echo "=== the ten steps ==="
(
  cd app
  # --dart-define reaches AppConfig's compile-time defaults; the environment
  # carries the seeded ids, which are per-run and not compile-time anything.
  flutter test test_e2e/matching_e2e_test.dart --reporter expanded \
    --dart-define=TWINNIN_API_URL="$TWINNIN_API_URL" \
    --dart-define=TWINNIN_PUBLISHABLE_KEY="$TWINNIN_PUBLISHABLE_KEY"
) 2>&1 | tee "$EVIDENCE/03-ten-steps.txt"
STATUS=${PIPESTATUS[0]}

# The authoritative record, read out of band rather than from the API.
docker exec -i "$E2E_PG_CONTAINER" psql -U postgres -c "
  select m.id, m.user_lo, m.user_hi, m.effective_ceiling, m.matched_at,
         (m.ended_at is null) as live
    from app.matches m" > "$EVIDENCE/04-matches.txt" 2>&1

docker exec -i "$E2E_PG_CONTAINER" psql -U postgres -c "
  select e.event_type, e.subject_type, e.subject_id, e.actor_type,
         (e.policy_id is not null) as names_policy, e.policy_version
    from audit.events e
   where e.subject_type = 'match'
   order by e.occurred_at" > "$EVIDENCE/05-audit.txt" 2>&1

if [ "$STATUS" -eq 0 ]; then
  echo "PASS: the matching path works end to end against the real stack."
  echo "      This is NOT a hosted pass (rule 60)."
  bash tests/e2e/down.sh
else
  echo "FAIL: stack LEFT UP for inspection. tests/e2e/down.sh when finished."
fi
exit "$STATUS"
