#!/usr/bin/env bash
# restriction_device.sh — M11-F Android QA: restriction handling (CR-047 / SF-09) on a device.
#
#   connected pair (chat_device_pair.py) -> B reports A in their conversation -> a moderator's review
#     finds a violation -> a TEMPORARY restriction on A -> the device (as A) launches:
#       SF-09 states the restriction with its two stated routes (Appeal, Continue (read only))
#       -> Continue -> the connection is still listed, Block and Report still in reach
#       -> the thread still opens and reads, and the composer says the SENDER is restricted
#   -> FINALLY the restriction is lifted by a safety lead with a reason (runs whatever happened).
#
# Every assertion is on the accessibility tree (device_ui.py), never on a screenshot alone; the
# restriction is applied and lifted through the audited domain functions, as a DEV fixture
# operator. DEV only, synthetic `.invalid` accounts (rule 59); no token is printed (rule 50).
set -u
cd "$(dirname "$0")/../.."
set -a; . ./.env; set +a

E=hosted-evidence/m11f-device/restriction
mkdir -p "$E"
FAILURES=0
ui()   { python -I tests/hosted/device_ui.py "$@"; }
sql()  { python -I tests/hosted/mgmt_sql.py "$1"; }
# mgmt_sql.py prints JSON ROWS, never a bare value (the first run passed JSON into the next query, so
# no restriction was ever applied). val() returns the first column of the first row, or nothing.
val()  { sql "$1" | python -I -c "import json,sys
d=json.load(sys.stdin)
print(list(d[0].values())[0] if isinstance(d, list) and d and d[0] else '')"; }
fail() { echo "  FAILED — $*"; FAILURES=$((FAILURES+1)); }
# PRIVACY GUARD (2026-11-18). The first run captured ANOTHER app (the emulator's Calendar, holding
# real account names) because `monkey` did not bring Twinnin to the front. A frame is now taken only
# when Twinnin is the resumed activity; otherwise the capture is refused and counted as a failure.
in_front() { adb shell dumpsys activity activities 2>/dev/null | grep -m1 topResumedActivity | grep -q "ca.twinnin.twinnin/"; }
shot() { if in_front; then adb exec-out screencap -p > "$E/$1"; echo "  $1"; else fail "Twinnin not in front — capture $1 refused"; fi; }
MOD=$(val "select id from app.operators where role = 'moderator' and active order by created_at limit 1")
LEAD=$(val "select id from app.operators where role = 'safety_lead' and active order by created_at limit 1")

echo "=== a connected pair, built through the hosted endpoints"
PAIR=$(python -I tests/hosted/chat_device_pair.py 2>/dev/null)
CONV=$(printf '%s\n' "$PAIR" | sed -n 's/^TWINNIN_DEVICE_CONVERSATION=//p')
A_EMAIL=$(printf '%s\n' "$PAIR" | sed -n 's/^  device user : //p')
[ -n "$CONV" ] && [ -n "$A_EMAIL" ] || { echo "no pair"; exit 1; }
A=$(val "select id from auth.users where email = '$A_EMAIL'")
B=$(val "select user_id from app.conversation_participants where conversation_id = '$CONV' and user_id <> '$A'")

echo "=== B reports A; a moderator's review finds a violation; a temporary restriction on A"
REP=$(val "select report_id from app.report_user('$B', '$A', 'harassment', null, '$CONV', null, false)")
sql "select app.review_report('$MOD', '$REP', 'violation_noted', 'M11-F device QA fixture')" >/dev/null
RID=$(val "select app.apply_restriction('$MOD', '$REP', 'temporary_restriction', 'harassment', 7, 'M11-F device QA fixture')")
[ -n "$RID" ] || { echo "no restriction applied"; exit 1; }
ACTIVE=$(val "select app.restricted_for('$A', 'discovery.participate')")
[ "$ACTIVE" = "True" ] || [ "$ACTIVE" = "true" ] || { echo "the restriction is not in force for A ($ACTIVE)"; exit 1; }
echo "  restriction in force for A (verified in the database)"
lift() { sql "select app.lift_restriction('$LEAD', '$RID', 'M11-F device QA complete')" >/dev/null 2>&1
         echo "=== restriction lifted (audited)"; }
trap lift EXIT

echo "=== build and install the app as A"
read -r ACCESS UID_ REFRESH EXPIRES < <(REVIEW_EMAIL="$A_EMAIL" python -I tests/hosted/review_token.py)
[ -n "${ACCESS:-}" ] || { fail "no review session"; exit 1; }
( cd app && flutter build apk --debug --target-platform android-x64 \
    --dart-define=TWINNIN_API_URL="$SUPABASE_URL" \
    --dart-define=TWINNIN_PUBLISHABLE_KEY="$SUPABASE_PUBLISHABLE_KEY" \
    --dart-define=TWINNIN_REVIEW_ACCESS_TOKEN="$ACCESS" \
    --dart-define=TWINNIN_REVIEW_USER_ID="$UID_" \
    --dart-define=TWINNIN_REVIEW_REFRESH_TOKEN="$REFRESH" \
    --dart-define=TWINNIN_REVIEW_EXPIRES_IN="$EXPIRES" >/dev/null 2>&1 ) || { fail "build failed"; exit 1; }
adb install -r app/build/app/outputs/flutter-apk/app-debug.apk >/dev/null 2>&1 || { fail "install failed"; exit 1; }

echo "=== launch: SF-09 states the restriction and its two routes"
adb shell am force-stop ca.twinnin.twinnin
adb shell input keyevent KEYCODE_HOME
adb shell am start -n ca.twinnin.twinnin/.MainActivity >/dev/null 2>&1
sleep 26
in_front || { fail "Twinnin is not the foreground app"; exit 1; }
ui assert "Your account is restricted" "Appeal" "Continue (read only)" >/dev/null 2>&1 \
  || fail "SF-09 did not appear with both stated routes"
shot 01-sf09.png

echo "=== Continue (read only) -> the connection is still listed; Block and Report in reach"
ui tap "Continue (read only)" >/dev/null 2>&1 || fail "no Continue route"
sleep 4
ui tap "Connections" >/dev/null 2>&1 || fail "no Connections tab"
sleep 6
ui tap "Bo" >/dev/null 2>&1 || ui tap "Bo." >/dev/null 2>&1 || fail "the connection is not listed"
sleep 4
ui assert "Messages" "Block" "Report" >/dev/null 2>&1 || fail "history or a safety row is missing"
shot 02-connection.png

echo "=== the thread still reads; the composer says the SENDER is restricted"
ui tap "Messages" >/dev/null 2>&1 || fail "the thread did not open"
sleep 7
ui assert "Bo said:" >/dev/null 2>&1 || fail "history did not render"
ui assert "Your account is restricted, so you can't send messages right now. You can still read this conversation." \
  >/dev/null 2>&1 || fail "the composer did not state the sender's restriction"
shot 03-thread.png

echo
echo "FAILURES: $FAILURES"
[ "$FAILURES" -eq 0 ] || exit 1
