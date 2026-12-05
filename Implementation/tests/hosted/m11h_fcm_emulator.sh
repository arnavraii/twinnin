#!/usr/bin/env bash
# m11h_fcm_emulator.sh — REAL Firebase Cloud Messaging delivery to the DEV app on an Android EMULATOR
# (product owner, 2026-11-26: "Complete real Firebase FCM delivery testing on the Android emulator").
#
# It reruns M8-C's `fcm_device.py` (registration · FCM acceptance with FCM's own message id · arrival backgrounded ·
# title with no body and no message text · idempotent re-dispatch · tap opens and routes · foreground: no banner ·
# arrival after process death) on the current build, emulator only.
#
# HOW IT SENDS. The deployed `notifications-dispatch` code runs LOCALLY under Deno with TWINNIN_PUSH_PROVIDER=fcm and a
# SHORT-LIVED token minted by impersonating `twinnin-fcm-sender` (no key exists, none is created). The token is passed
# through the environment only — never printed, never written to disk. **This is not the hosted sender** (rule 80:
# "Production hosted sender runtime — PENDING"); the hosted DEV dispatcher stays on the stub provider throughout.
#
# ISOLATION FROM OTHER PEOPLE'S DEVICES. DEV keeps active push tokens from earlier synthetic runs, and the dispatcher
# claims the oldest DUE rows of the whole queue. Before the real sender runs, the backlog is drained by the HOSTED
# (stub) dispatcher, and the run REFUSES to start if any other row falls due inside its window — so the real sender can
# only ever pick up this run's own messages (isolation by the suite's own data, never by changing what it selects).
set -u
cd "$(dirname "$0")/../.."
set -a; . ./.env; set +a
A="${TWINNIN_A_SERIAL:-emulator-5554}"
PORT=8000  # Deno.serve() default port
SA="twinnin-fcm-sender@twinnin-513703.iam.gserviceaccount.com"
sql() { python -I tests/hosted/mgmt_sql.py "$1"; }
pyc() { python -I -c "$@" | tr -d '\r'; }

# ---------------------------------------------------------------- 1. the backlog, drained by the hosted STUB sender
hosted_dispatch() {
  curl -s -X POST "$SUPABASE_URL/functions/v1/notifications-dispatch" -H "apikey: $SUPABASE_ANON_KEY" \
    -H "content-type: application/json" -H "x-region: ca-central-1" -H "x-job-secret: $TWINNIN_JOB_SECRET" -d '{}'
}
for _ in $(seq 1 60); do
  C=$(hosted_dispatch | pyc "import json,sys;d=json.load(sys.stdin);print(d.get('claimed',0), d.get('provider',''))")
  set -- $C
  [ "${2:-}" = "fcm" ] && { echo "REFUSED: the HOSTED dispatcher reports provider fcm — expected the stub"; exit 1; }
  [ "${1:-0}" = "0" ] && break
done
DUE=$(sql "select count(*)::int n from app.notifications where state = 'pending' and deliver_after <= now() + interval '30 minutes'" \
  | pyc "import json,sys;print(json.load(sys.stdin)[0]['n'])")
[ "$DUE" = "0" ] || { echo "REFUSED: $DUE other notification(s) fall due inside this run's window"; exit 1; }
echo "backlog drained by the hosted stub sender; nothing else falls due for 30 min"

# ---------------------------------------------------------------- 2. a connected pair and a build for the device user
OUT=$(python -I tests/hosted/calls_device_pair.py 2>/dev/null | tr -d '\r')
ADA=$(printf '%s\n' "$OUT" | sed -n 's/^  device user : \([^ ]*\).*/\1/p' | head -1)
CONV=$(printf '%s\n' "$OUT" | sed -n 's/^TWINNIN_DEVICE_CONVERSATION=//p')
CONN=$(printf '%s\n' "$OUT" | sed -n 's/^TWINNIN_DEVICE_CONNECTION=//p')
BO=$(printf '%s\n' "$OUT" | sed -n 's/^TWINNIN_DEVICE_PARTNER=//p')
[ -n "$ADA" ] && [ -n "$CONV" ] && [ -n "$BO" ] || { echo "setup failed: no pair"; exit 1; }
# THE PAIR'S OWN SETUP NOTIFICATIONS ("You and Bo are connected", added since M8-C) are drained by the hosted STUB
# sender before the device has a token. FOUND on the third run: they were the extra row in the first dispatch (sent 2,
# not 1) and the notification the title/body checks read — the test's subject is the CHAT notification, and its checks
# are kept exactly as M8-C wrote them.
for _ in $(seq 1 10); do
  C=$(hosted_dispatch | pyc "import json,sys;print(json.load(sys.stdin).get('claimed',0))")
  [ "$C" = "0" ] && break
done
read -r ACCESS UID_ REFRESH EXPIRES < <(REVIEW_EMAIL="$ADA" python -I tests/hosted/review_token.py)
[ -n "${ACCESS:-}" ] || { echo "setup failed: no review session"; exit 1; }
( cd app && flutter build apk --debug --target-platform android-x64 \
    --dart-define=TWINNIN_API_URL="$SUPABASE_URL" \
    --dart-define=TWINNIN_PUBLISHABLE_KEY="$SUPABASE_PUBLISHABLE_KEY" \
    --dart-define=TWINNIN_REVIEW_ACCESS_TOKEN="$ACCESS" \
    --dart-define=TWINNIN_REVIEW_USER_ID="$UID_" \
    --dart-define=TWINNIN_REVIEW_REFRESH_TOKEN="$REFRESH" \
    --dart-define=TWINNIN_REVIEW_EXPIRES_IN="$EXPIRES" >/dev/null 2>&1 ) || { echo "setup failed: build"; exit 1; }
adb -s "$A" install -r app/build/app/outputs/flutter-apk/app-debug.apk >/dev/null 2>&1 || { echo "setup failed: install"; exit 1; }
# FRESH APP DATA, so the Firebase SDK mints a NEW token on this emulator. FOUND on the first run (2026-11-26): the
# other device harnesses reinstall with `install -r`, which keeps the SDK's cached token from an earlier Google Play
# services registration; FCM still ACCEPTED sends to it (four real message ids) and the emulator's GcmService
# received none of them. A provider id is not arrival (rule 80) — that run is recorded as failed, not explained away.
adb -s "$A" shell pm clear ca.twinnin.twinnin >/dev/null 2>&1
adb -s "$A" shell pm grant ca.twinnin.twinnin android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
# LAUNCHED ONCE before the checks, as the M8-C device run was: its first check reads a registration that exists
# only after the app has started with the permission granted (the launch never ASKS for it — rule 82).
# A FRESH CONNECTION from Google Play services to Google (mtalk), made by bouncing the emulator's network. FOUND on the
# second run (2026-11-26): FCM accepted every send, and the emulator's GcmService received NONE of them — its idle
# connection had been dropped silently by the emulator's NAT, with the next heartbeat up to 29 min away. Bouncing the
# network made GcmService reconnect, and the queued Twinnin message arrived at once (HIGH priority) and Android posted
# it. That is the emulator's network, not the app; a real handset's heartbeat behaves differently (recorded, untested).
adb -s "$A" shell svc wifi disable; adb -s "$A" shell svc data disable; sleep 5
adb -s "$A" shell svc wifi enable; adb -s "$A" shell svc data enable; sleep 25
adb -s "$A" shell monkey -p ca.twinnin.twinnin -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 30
echo "device user built and installed on $A"

# ---------------------------------------------------------------- 3. the REAL sender, locally, with a short-lived token
FCM_TOKEN=$(timeout 60 gcloud auth print-access-token --impersonate-service-account="$SA" 2>/dev/null)
[ -n "$FCM_TOKEN" ] || { echo "setup failed: impersonation refused — run: gcloud auth login"; exit 1; }
LOG="${TEMP:-/tmp}/m11h_fcm_dispatch.log"
TWINNIN_PUSH_PROVIDER=fcm TWINNIN_FCM_PROJECT_ID=twinnin-513703 TWINNIN_FCM_ACCESS_TOKEN="$FCM_TOKEN" \
  "$HOME/.deno/bin/deno.exe" run --allow-net --allow-env --allow-read \
  supabase/functions/notifications-dispatch/index.ts > "$LOG" 2>&1 &
DENO=$!
unset FCM_TOKEN
cleanup() {
  kill $DENO >/dev/null 2>&1
  # The device user's push token is REVOKED at the end, so no later DEV run can address this emulator by accident.
  # (The first run's teardown omitted the reason the schema requires and was refused — corrected; it never failed open.)
  [ -n "${UID_:-}" ] && sql "update app.device_tokens set revoked_at = now(), revoke_reason = 'test_teardown' where user_id = '$UID_' and revoked_at is null" >/dev/null
}
trap cleanup EXIT
for _ in $(seq 1 30); do curl -s -o /dev/null "http://127.0.0.1:$PORT" && break; sleep 1; done

# ---------------------------------------------------------------- 4. the M8-C device run, on the emulator
TWINNIN_A_SERIAL="$A" TWINNIN_DEVICE_USER="$UID_" TWINNIN_DEVICE_CONVERSATION="$CONV" PARTNER_EMAIL="$BO" \
  TWINNIN_DISPATCH_URL="http://127.0.0.1:$PORT" python -I tests/hosted/fcm_device.py
FCM_STATUS=$?   # fcm_device.py exits non-zero on ANY failed check; it is never collapsed into a pass here

# ---------------------------------------------------------------- 5. M8-C's suppression suite, same sender, same device
# Quiet hours (in the recipient's stored zone) defer and then release · a revoked device receives nothing and
# re-registration restores it · a block suppresses and a stale deep link is refused. Every negative has its positive
# control (rule 74). The block tests run (TWINNIN_RUN_BLOCK=1) because this pair is fresh and used by nothing else.
TWINNIN_A_SERIAL="$A" TWINNIN_DEVICE_USER="$UID_" TWINNIN_DEVICE_CONVERSATION="$CONV" TWINNIN_DEVICE_CONNECTION="$CONN"   PARTNER_EMAIL="$BO" TWINNIN_RUN_BLOCK=1 TWINNIN_DISPATCH_URL="http://127.0.0.1:$PORT" python -I tests/hosted/fcm_suppression.py
SUPPRESSION_FAILURES=$?
[ "$SUPPRESSION_FAILURES" -eq 0 ] || FCM_STATUS=1
echo "dispatcher log lines mentioning an error: $(grep -ciE 'error|refused' "$LOG")"
[ "$FCM_STATUS" -eq 0 ] || exit 1
