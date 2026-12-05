#!/usr/bin/env bash
# e2e_game_session.sh — the M7 two-user game flow against the hosted Canadian DEV project.
#
# `tests/sql/180` and `190` prove the domain functions against a local PostgreSQL. That is
# a real proof of the rules and NOT a hosted pass (rule 60): the local suites call the
# functions directly, so they cannot exercise the gateway, JWT verification, role mapping
# or function placement — the layers that only exist hosted, and the layers where M6's
# hosted blocker actually lived.
#
# This runs the same path the client will: an authenticated HTTP call per step.
#
# PREREQUISITES, held by the product owner and not by this repository:
#   SUPABASE_URL · SUPABASE_ANON_KEY · SUPABASE_SERVICE_ROLE_KEY · SUPABASE_DB_URL
# plus migrations 0023-0027 applied and the nine M7 functions deployed and pinned.
#
# A HOSTED DEVIATION IS A CHANGE REQUEST, NEVER AN ACCOMMODATION (rule 61). If something
# behaves differently here from the local run, record the observed behaviour, raise a CR
# with options, and wait. Do not relax this script to make a hosted run pass.

set -euo pipefail

cd "$(dirname "$0")/../.."          # Implementation/

: "${SUPABASE_URL:?set SUPABASE_URL to the hosted DEV project URL}"
: "${SUPABASE_ANON_KEY:?set SUPABASE_ANON_KEY}"
: "${SUPABASE_SERVICE_ROLE_KEY:?set SUPABASE_SERVICE_ROLE_KEY}"
: "${SUPABASE_DB_URL:?set SUPABASE_DB_URL}"

export TWINNIN_API_URL="$SUPABASE_URL"
export TWINNIN_PUBLISHABLE_KEY="$SUPABASE_ANON_KEY"
export E2E_SERVICE_KEY="$SUPABASE_SERVICE_ROLE_KEY"
export E2E_DB_URL="$SUPABASE_DB_URL"
export EVIDENCE_DIR="${EVIDENCE_DIR:-./hosted-evidence}"

# -I: the flow script reads only its own code and the environment, and must not pick up a
# module from the working directory.
# M11-F (2026-11-20): the CONCURRENT-ROUND regression is permanent. game_round_race.py runs game_session_e2e.py
# first (its 83 checks; any failure there stops the run with a non-zero exit) and then has both players request every
# next round at the same instant — the race 0099 fixed. Fails unless every simultaneous request gets the same round.
"${PYTHON_BIN:-python}" -I tests/hosted/game_round_race.py
STATUS=$?

# The region each function actually ran in, observed rather than assumed (D-M5-06). An
# unpinned function touching a game answer is a residency defect, not a performance note.
{
  for fn in games-invite games-invitation-respond games-ready games-round games-answer \
            games-reveal games-complete games-keep-talking games-abandon chemistry-summary; do
    printf '%-28s ' "$fn"
    curl -s -D - -o /dev/null -X POST "${SUPABASE_URL}/functions/v1/${fn}" \
      -H "apikey: ${SUPABASE_ANON_KEY}" \
      | grep -iE '^(x-sb-region|sb-region|cf-ray)' | tr -d '\r' | paste -sd' ' - \
      || echo "no region header returned"
  done
} > "$EVIDENCE_DIR/m7-region.txt" 2>&1
cat "$EVIDENCE_DIR/m7-region.txt"

exit "$STATUS"
