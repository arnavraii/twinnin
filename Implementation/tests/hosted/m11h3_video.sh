#!/usr/bin/env bash
# m11h3_video.sh — remote ENCRYPTED video during an in-call game, with TWO REAL APP CLIENTS on two Android EMULATORS
# (product owner, 2026-11-26: "Remote encrypted video rendering during in-call games, using emulator-based clients").
#
#   emulator-5554  "Ada" (the device user)        emulator-5556  "Bo" (the partner), AVD Twinnin_Peer
#
# Each emulator runs the real DEV review build signed in as its own synthetic person, so BOTH hold the per-call E2EE
# key the server issues — unlike the CLI participant of m11h2, whose frames cannot be decrypted by design. Each
# emulator publishes its emulated camera. What is shown:
#   * the SFU sees two participants, each publishing video (measured, lk_room.py);
#   * each screen renders the OTHER person's decrypted video (frames captured from both emulators and inspected —
#     the emulated camera scene is a recognisable picture, and an undecryptable stream renders no picture);
#   * an in-call game opens on both, the call's media stays up underneath it, and Back to call returns to the video.
# Physical devices remain deferred (owner's decision). DEV only, synthetic `.invalid` accounts, and the DEV LiveKit
# server is up for this run only.
set -u
cd "$(dirname "$0")/../.."
set -a; . ./.env; set +a

E="${TEMP:-/tmp}/android_qa/m11h3"
mkdir -p "$E"
FAILURES=0
A=emulator-5554
B=emulator-5556
uiA() { ANDROID_SERIAL=$A python -I tests/hosted/device_ui.py "$@"; }
uiB() { ANDROID_SERIAL=$B python -I tests/hosted/device_ui.py "$@"; }
sql() { python -I tests/hosted/mgmt_sql.py "$1"; }
fail() { echo "  FAILED — $*"; FAILURES=$((FAILURES+1)); }
pass() { echo "  PASS — $*"; }
pyc() { python -I -c "$@" | tr -d '\r'; }
# A frame is taken ONLY while Twinnin holds window focus on that emulator (device_ui refuses otherwise) — never
# another app's screen. FOUND on the first run: an ungated capture recorded the launcher after the app had died.
shotA() { if uiA labels >/dev/null 2>&1; then adb -s $A exec-out screencap -p > "$E/$1" 2>/dev/null && echo "  $1"; else fail "REFUSED $1: Twinnin is not in front on $A"; fi; }
shotB() { if uiB labels >/dev/null 2>&1; then adb -s $B exec-out screencap -p > "$E/$1" 2>/dev/null && echo "  $1"; else fail "REFUSED $1: Twinnin is not in front on $B"; fi; }
crashed() { adb -s "$1" logcat -d -b crash 2>/dev/null | grep -q "ca.twinnin.twinnin"; }
# The FULL crash buffer is kept as evidence whenever the app died (the native WebRTC abort is investigated from it).
# It holds a native backtrace and no personal data; it is never printed to the console.
keep_crash() { adb -s "$1" logcat -d -b crash > "$E/crash-$1-$(date +%H%M%S).txt" 2>/dev/null; }
check_crashes() {  # <stage>
  for s in $A $B; do
    if crashed $s; then
      keep_crash $s
      fail "the app CRASHED on $s ($1): $(adb -s $s logcat -d -b crash 2>/dev/null | grep -m1 -oE "Abort message: .*|Fatal signal [0-9]+ \([A-Z]+\)[^,]*" )"
      adb -s $s logcat -b crash -c >/dev/null 2>&1
    fi
  done
}
# TEARDOWN of a synthetic Auth user, in the form harness_integrity.sh recognises (left in place, as every device
# harness leaves them: eligibility evidence is append-only; location cells are removed below instead).
delete_user() {
  curl -s -o /dev/null -X DELETE "$SUPABASE_URL/auth/v1/admin/users/$1" -H "apikey: $SUPABASE_SERVICE_ROLE_KEY" -H "authorization: Bearer $SUPABASE_SERVICE_ROLE_KEY"
}

bash tests/hosted/livekit_dev.sh up >/dev/null 2>&1 || { echo "setup failed: DEV LiveKit not ready"; exit 1; }
SINCE=$(python -I tests/hosted/device_teardown.py since | tr -d '\r')
cleanup() {
  [ -n "$SINCE" ] && python -I tests/hosted/device_teardown.py clear "$SINCE" | tr -d '\r'
  bash tests/hosted/livekit_dev.sh down >/dev/null 2>&1
}
trap cleanup EXIT

# ---------------------------------------------------------------- the pair, and a build for each person
OUT=$(python -I tests/hosted/calls_device_pair.py 2>/dev/null | tr -d '\r')
while IFS= read -r line; do case "$line" in TWINNIN_DEVICE_*=*) export "${line?}" ;; esac; done <<< "$OUT"
ADA=$(printf '%s\n' "$OUT" | sed -n 's/^  device user : \([^ ]*\).*/\1/p' | head -1)
BO="${TWINNIN_DEVICE_PARTNER:-$(printf '%s\n' "$OUT" | sed -n 's/^  counterparty: \([^ ]*\).*/\1/p' | head -1)}"
[ -n "$ADA" ] && [ -n "$BO" ] || { echo "setup failed: no pair"; exit 1; }

build_for() {  # <email> <serial>
  read -r ACCESS UID_ REFRESH EXPIRES < <(REVIEW_EMAIL="$1" python -I tests/hosted/review_token.py)
  [ -n "${ACCESS:-}" ] || return 1
  ( cd app && flutter build apk --debug --target-platform android-x64 \
      --dart-define=TWINNIN_API_URL="$SUPABASE_URL" \
      --dart-define=TWINNIN_PUBLISHABLE_KEY="$SUPABASE_PUBLISHABLE_KEY" \
      --dart-define=TWINNIN_REVIEW_ACCESS_TOKEN="$ACCESS" \
      --dart-define=TWINNIN_REVIEW_USER_ID="$UID_" \
      --dart-define=TWINNIN_REVIEW_REFRESH_TOKEN="$REFRESH" \
      --dart-define=TWINNIN_REVIEW_EXPIRES_IN="$EXPIRES" >/dev/null 2>&1 ) || return 1
  adb -s "$2" install -r app/build/app/outputs/flutter-apk/app-debug.apk >/dev/null 2>&1
}
build_for "$ADA" $A || { echo "setup failed: build for Ada"; exit 1; }
build_for "$BO" $B || { echo "setup failed: build for Bo"; exit 1; }
for s in $A $B; do
  adb -s $s logcat -b crash -c >/dev/null 2>&1
  adb -s $s shell pm grant ca.twinnin.twinnin android.permission.RECORD_AUDIO >/dev/null 2>&1
  adb -s $s shell pm grant ca.twinnin.twinnin android.permission.CAMERA >/dev/null 2>&1
  adb -s $s shell am force-stop ca.twinnin.twinnin
  adb -s $s shell monkey -p ca.twinnin.twinnin -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
done
sleep 30
for u in uiA uiB; do
  if $u assert "Know when they reply" >/dev/null 2>&1; then $u tap "Not now" >/dev/null 2>&1; sleep 2; fi
done
pass "two real app clients are running, one per person (Ada on $A, Bo on $B)"

# ---------------------------------------------------------------- a video call between the two apps
uiA tap "Connections" >/dev/null 2>&1; sleep 6
uiA tap "Bo" >/dev/null 2>&1 || uiA tap "Bo." >/dev/null 2>&1; sleep 5
uiA scroll-to "Video call" >/dev/null 2>&1
uiA tap "Video call" >/dev/null 2>&1 || { fail "Ada has no Video call control"; exit 1; }
sleep 12
uiB assert "Answer" >/dev/null 2>&1 || { fail "Bo's app is not ringing"; exit 1; }
pass "Bo's app rings"
uiB tap "Answer" >/dev/null 2>&1; sleep 25
check_crashes "call start"
CALL=$(sql "select id from app.calls where state = 'connected' and (initiator_id = (select id from auth.users where email = '$ADA')) order by created_at desc limit 1" | pyc "import json,sys;r=json.load(sys.stdin);print(r[0]['id'] if r else '')")
[ -n "$CALL" ] && pass "the server says the call is connected" || { fail "no connected call"; exit 1; }
ROOM=$(sql "select room_name from app.calls where id = '$CALL'" | pyc "import json,sys;print(json.load(sys.stdin)[0]['room_name'])")
room() { python -I tests/hosted/lk_room.py "$ROOM" 2>/dev/null | head -1 | tr -d '\r'; }
for _ in 1 2 3 4 5 6 7 8 9 10; do R=$(room); printf '%s' "$R" | grep -qE "participants=2.*video=2" && break; sleep 3; done
echo "  SFU: $R"
printf '%s' "$R" | grep -q "participants=2" && pass "the SFU has both apps in one room" || fail "not two participants"
printf '%s' "$R" | grep -qE "video=2" && pass "both apps publish video (measured at the SFU)" || fail "not two video tracks"
uiA assert "End-to-end encrypted." >/dev/null 2>&1 && pass "Ada's app: End-to-end encrypted" || fail "Ada's status is not encrypted-connected"
uiB assert "End-to-end encrypted." >/dev/null 2>&1 && pass "Bo's app: End-to-end encrypted" || fail "Bo's status is not encrypted-connected"
sleep 5
shotA "v1-ada-sees-bo.png"; shotB "v1-bo-sees-ada.png"

# ---------------------------------------------------------------- an in-call game over the encrypted video call
uiA assert "Play a game" >/dev/null 2>&1 && pass "the video call offers a game" || fail "no game offer on the video call"
uiA tap "Play a game" >/dev/null 2>&1; sleep 3
uiA tap "Guess Me" >/dev/null 2>&1; sleep 10
uiB assert "Ada wants to play Guess Me" >/dev/null 2>&1 && pass "Bo's app shows Ada's invitation in the call" || fail "no invitation on Bo's call"
uiB tap "Play" >/dev/null 2>&1; sleep 15
for u in uiA uiB; do
  if $u assert "Back to call" >/dev/null 2>&1 && ! $u assert "Round 1" >/dev/null 2>&1; then $u tap "Try again" >/dev/null 2>&1; sleep 8; fi
done
uiA assert "Round 1" "Back to call" >/dev/null 2>&1 && pass "Ada's app: the game is on, the call's controls under it" || fail "Ada's game did not open"
uiB assert "Round 1" "Back to call" >/dev/null 2>&1 && pass "Bo's app: the same game is on" || fail "Bo's game did not open"
shotA "v2-ada-game.png"; shotB "v2-bo-game.png"
check_crashes "game open"
R=$(room); echo "  SFU during the game: $R"
printf '%s' "$R" | grep -qE "participants=2.*video=2" && pass "the video call stays up under the game (both still publishing video)" \
  || fail "the game disturbed the call media"
uiA tap "Back to call" >/dev/null 2>&1; uiB tap "Back to call" >/dev/null 2>&1; sleep 8
uiA assert "Continue Guess Me" >/dev/null 2>&1 && pass "Ada is back on the video call, the game resumable" || fail "Ada not back on the call"
shotA "v3-ada-back-to-video.png"; shotB "v3-bo-back-to-video.png"
R=$(room); printf '%s' "$R" | grep -qE "participants=2.*video=2" && pass "after Back to call: both still in the room with video" || fail "media lost after Back to call"

# ---------------------------------------------------------------- end
check_crashes "back to call"
uiA tap "End call" >/dev/null 2>&1; sleep 8
check_crashes "end call"
ST=$(sql "select state::text s from app.calls where id = '$CALL'" | pyc "import json,sys;print(json.load(sys.stdin)[0]['s'])")
[ "$ST" = "ended" ] && pass "Ada ends the call (server)" || fail "call state $ST"
A_S=$(sql "select count(*)::int n from app.game_sessions where call_id = '$CALL' and status = 'active'" | pyc "import json,sys;print(json.load(sys.stdin)[0]['n'])")
[ "$A_S" = "1" ] && pass "the game outlives the call" || fail "in-call session not active ($A_S)"
for s in $A $B; do adb -s $s shell am force-stop ca.twinnin.twinnin >/dev/null 2>&1; done

echo "FAILURES: $FAILURES"
[ "$FAILURES" -eq 0 ] || exit 1
