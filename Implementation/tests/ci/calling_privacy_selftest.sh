#!/usr/bin/env bash
# calling_privacy_selftest.sh — proves calling_privacy.sh still FAILS on real violations.
#
# The gate was narrowed on 2026-11-20 (M11-E verdict) so the M11-B privacy register may name the call processor.
# A narrowed gate that no longer catches anything would read as evidence while proving nothing (rule 74). So the
# gate is run against a COPY of the tree: once clean (it must pass — positive control), then once per injected
# violation (it must fail). The repository itself is never modified.
set -uo pipefail
cd "$(dirname "$0")/../.."
GATE="$(pwd)/tests/ci/calling_privacy.sh"
FAILED=0

fresh() {
  T=$(mktemp -d)
  mkdir -p "$T/supabase" "$T/app"
  cp -r supabase/functions supabase/migrations "$T/supabase/"
  cp -r app/lib "$T/app/"
  echo "$T"
}
run_gate() { CALLING_PRIVACY_ROOT="$1" bash "$GATE" >/dev/null 2>&1; }

T=$(fresh)
if run_gate "$T"; then echo "PASS  positive control: the clean copy passes"; else
  echo "FAIL  positive control: the clean copy does not pass"; FAILED=1; fi
rm -rf "$T"

expect_fail() {
  local name="$1"; shift
  local T; T=$(fresh)
  ( cd "$T" && eval "$@" )
  if run_gate "$T"; then echo "FAIL  not caught: $name"; FAILED=1; else echo "PASS  caught: $name"; fi
  rm -rf "$T"
}

expect_fail "the provider in SQL CODE (an identifier in a calling-domain function)" \
  "printf '%s\n' 'create or replace function app.call_join_grant_x() returns text language sql as \$\$ select livekit_room from app.calls \$\$;' > supabase/migrations/9999_x.sql"
expect_fail "the provider in an UNLISTED string literal inside a calling function" \
  "printf '%s\n' 'create or replace function app.call_eligibility_x() returns text language sql as \$\$ select '\''livekit'\''::text \$\$;' > supabase/migrations/9999_x.sql"
expect_fail "a LISTED register literal copied into a different migration" \
  "printf '%s\n' 'select '\''LiveKit: provider-side call records per X11 terms'\'';' > supabase/migrations/9999_x.sql"
expect_fail "a stale allowance (the register literal removed from 0091)" \
  "sed -i 's/LiveKit: provider-side call records per X11 terms/provider-side call records per X11 terms/' supabase/migrations/0091_deletion_lifecycle_and_retention.sql"
expect_fail "the provider named in an Edge Function" \
  "printf '%s\n' 'const vendor = \"livekit\";' >> supabase/functions/calls-start/index.ts"
expect_fail "an egress (recording) API called" \
  "printf '%s\n' 'const e = new EgressClient();' >> supabase/functions/_shared/calls.ts"
expect_fail "a transcription API called from the client" \
  "printf '%s\n' 'final t = startTranscription();' >> app/lib/main.dart"
expect_fail "the grant stops denying recording" \
  "sed -i 's/roomRecord: false/roomRecord: true/' supabase/functions/_shared/livekit.ts"
expect_fail "a token minted outside the grant helper" \
  "printf '%s\n' 'mintJoinToken(x);' >> supabase/functions/calls-start/index.ts"
expect_fail "a provider credential in the Flutter client" \
  "printf '%s\n' 'const k = \"LIVEKIT_API_SECRET\";' >> app/lib/main.dart"
# 2026-12-11 (CR-085/CR-086): the ONE allowance — device-camera recording in the two verification capture files —
# must not open anything else.
expect_fail "recording reached from a CALL file (the allowance is for the verification capture only)"   "printf '%s
' 'await room.stopRecording();' >> app/lib/main.dart"
expect_fail "recording reached from an Edge Function"   "printf '%s
' 'await stopRecording();' >> supabase/functions/calls-start/index.ts"
expect_fail "an egress API inside the verification capture file (the allowance never covers egress)"   "printf '%s
' 'final e = EgressClient();' >> app/lib/features/verification/capture_backend.dart"
expect_fail "transcription inside the verification capture screen"   "printf '%s
' 'final t = startTranscription();' >> app/lib/features/verification/guided_capture_screen.dart"

[ "$FAILED" -eq 0 ] && { echo "PASS: calling_privacy.sh catches every injected violation"; exit 0; }
echo "FAIL: calling_privacy.sh self-test"; exit 1
