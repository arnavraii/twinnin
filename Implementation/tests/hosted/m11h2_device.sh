#!/usr/bin/env bash
# m11h2_device.sh — product owner decisions 2026-11-26, on the Android EMULATOR (physical devices are deferred).
# Run through android_qa.sh m11h2, which starts the DEV LiveKit server, builds a DEV review app as the connected
# pair's device user, and stops LiveKit afterwards. Covers escalation through a real renderer, reactions both ways,
# and in-call games (offer, accept, the stage over a live call, Back to call, the game outliving the call).
#
# Inherits m11g/m11h harness rules: device_ui.py refuses any screen Twinnin does not hold; every tap is gated on the
# expected screen; frames only when every expected label is present; DEV settings restored in a trap and read back.
set -u
cd "$(dirname "$0")/../.."
set -a; . ./.env; set +a

E="${TEMP:-/tmp}/android_qa/m11h2"
mkdir -p "$E"
FAILURES=0
ui()   { python -I tests/hosted/device_ui.py "$@"; }
sql()  { python -I tests/hosted/mgmt_sql.py "$1"; }
fail() { echo "  FAILED — $*"; FAILURES=$((FAILURES+1)); }
pass() { echo "  PASS — $*"; }
settle() { sleep 7; }
# TEARDOWN of a synthetic Auth user, in the form harness_integrity.sh recognises.
delete_user() {
  curl -s -o /dev/null -X DELETE "$SUPABASE_URL/auth/v1/admin/users/$1"     -H "apikey: $SUPABASE_SERVICE_ROLE_KEY" -H "authorization: Bearer $SUPABASE_SERVICE_ROLE_KEY"
}
# WINDOWS PYTHON ENDS ITS OUTPUT WITH CR-LF, and $( ) strips only the LF: a code typed with a trailing CR is refused
# by the device's `input text`. Every value read from Python goes through this.
pyc() { python -I -c "$@" | tr -d '\r'; }

shot() {  # <file> <label>... : captures only when every label is on screen (and the guard in android_qa.sh agrees)
  local name="$1"; shift
  if ui assert "$@" 2>/dev/null | grep -q '^ok'; then
    adb exec-out screencap -p > "$E/$name" 2>/dev/null && echo "  $name"
    return 0
  fi
  fail "REFUSED $name — not all of [$*] are on screen"
  return 1
}

launch() {
  command adb shell am force-stop ca.twinnin.twinnin
  command adb shell monkey -p ca.twinnin.twinnin -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
  sleep 24
  # Housekeeping, as in every journey: the emulator's "isn't responding" dialog over the app.
  for _ in 1 2 3; do
    ui dismiss-anr 2>/dev/null | grep -q "dismissed" || break
    sleep 3
  done
  # The one-time notification offer after a first mutual match (approved; the OS permission is never requested here).
  if ui assert "Know when they reply" >/dev/null 2>&1; then ui tap "Not now" >/dev/null 2>&1; sleep 3; fi
}

open_connection() {
  if ! ui tap "Connections" >/dev/null 2>&1; then
    fail "no Connections tab"
    # DIAGNOSTIC: Twinnin's OWN labels only — device_ui refuses to read any screen Twinnin does not hold.
    ui labels 2>&1 | sed 's/^/    /' | head -12
    return 1
  fi
  sleep 6
  ui tap "Bo" >/dev/null 2>&1 || { fail "the connection row did not open"; return 1; }
  sleep 5
}

dismiss_keyboard() {
  command adb shell input keyevent 111 >/dev/null 2>&1; sleep 1
  if command adb shell dumpsys input_method 2>/dev/null | grep -q "mInputShown=true"; then
    command adb shell input keyevent 4 >/dev/null 2>&1
  fi
  sleep 2
}

type_into() {  # <field label> <text> — clears the field first; takes NO frame (the text may be a credential)
  local xy
  xy=$(ui field "$1") || { fail "no field labelled [$1]"; return 1; }
  command adb shell input tap ${xy% *} ${xy#* } >/dev/null 2>&1
  sleep 2
  command adb shell input keyevent KEYCODE_MOVE_END >/dev/null 2>&1
  for _ in $(seq 1 100); do command adb shell input keyevent 67 >/dev/null 2>&1; done
  command adb shell input text "$2" >/dev/null 2>&1
  dismiss_keyboard
}



# ===================================================================== m11h2 (2026-11-26)
# Device user: "Ada", connected to "Bo". Bo acts only through the deployed functions (m11h2_driver.py).
#   A. Escalation THROUGH A RENDERER (Red Flag, Green Flag): the round that completes a level is played on the device,
#      reactions after the reveal both ways, then the private escalation question on the device; the stage then
#      names the raised level.
#   B. IN-CALL GAMES: Bo calls; the device answers, offers a game from the call, Bo accepts; the game opens with the
#      call's controls under it; Back to call never ends the call; Bo ends the call and the game is still there.
DRV() { python -I tests/hosted/m11h2_driver.py "$@" 2>/dev/null | tr -d '\r'; }
ME=$(sql "select id from auth.users where email = '$DEVICE_EMAIL'" | pyc "import json,sys;print(json.load(sys.stdin)[0]['id'])")
[ -n "$ME" ] || { fail "no device user id"; exit 1; }
restore() {
  sql "update app.users set comfort_ceiling = 'icebreaker' where id in (select id from auth.users where email in ('$DEVICE_EMAIL', '$TWINNIN_DEVICE_PARTNER'))" >/dev/null
  echo "  restored: $(sql "select string_agg(comfort_ceiling::text, ',') c from app.users where id in (select id from auth.users where email in ('$DEVICE_EMAIL', '$TWINNIN_DEVICE_PARTNER'))" | tr -d '\r')"
}
trap restore EXIT
lvl() { sql "select intensity_level::text l from app.game_sessions where id = '$1'" | pyc "import json,sys;print(json.load(sys.stdin)[0]['l'])"; }

# ---------------------------------------------------------------- A. escalation through the renderer
SESSION=$(DRV setup_session)
[ -n "$SESSION" ] || { fail "setup: no session"; exit 1; }
pass "setup: a Red Flag, Green Flag session with two rounds played (session ${SESSION:0:8})"

launch
ui tap "Play" >/dev/null 2>&1; sleep 6
ui tap "Red Flag, Green Flag with Bo" >/dev/null 2>&1 || ui tap "Tap when you are ready" >/dev/null 2>&1
sleep 10
ui assert "Round 3" >/dev/null 2>&1 && pass "the device is on the stage at round 3 (the round that completes a level)" \
  || { fail "the stage did not open at round 3"; ui labels 2>&1 | head -12; exit 1; }
shot "a1-round3.png" "Round 3"
ui tap "Green flag, a square banner" >/dev/null 2>&1; sleep 3
ui tap "Plant it" >/dev/null 2>&1; sleep 5
P=$(DRV partner_answer); echo "  partner answered: $P"
sleep 10
ui assert "React" >/dev/null 2>&1 && pass "after the reveal, the stage offers React" || fail "no React control after the reveal"
ui tap "React" >/dev/null 2>&1; sleep 3
ui assert "That surprised me" "I see your point" "Let's keep going" "That was fun" >/dev/null 2>&1   && pass "all four text reactions are on screen at once" || fail "not all four reactions are on screen"
shot "a2-reveal-reactions.png" "That was fun" "Let's keep going"
ui tap "That was fun" >/dev/null 2>&1; sleep 4
R=$(DRV partner_reactions 2)
[ "$R" = "was_fun" ] && pass "the device's reaction reached Bo (server)" || fail "Bo read: $R"
DRV partner_react "2:see_your_point" >/dev/null
sleep 8
ui assert "Bo: I see your point" >/dev/null 2>&1 && pass "Bo's reaction appears on the device" || fail "Bo's reaction did not appear"
shot "a3-their-reaction.png" "Bo: I see your point"
ESC=$(DRV partner_escalate_yes); [ "$ESC" = "200" ] && pass "Bo privately says yes to going up (server)" || fail "partner escalation: $ESC"
ui scroll-to "Next scenario" >/dev/null 2>&1
ui tap "Next scenario" >/dev/null 2>&1; sleep 8
ui assert "Take it up to Romantic?" >/dev/null 2>&1 && pass "the device is asked, privately, between rounds" \
  || { fail "no escalation question"; ui labels 2>&1 | head -10; }
ui absent "Bo said" "Bo wants" 2>/dev/null | grep -q '^ok' && pass "nothing says what Bo chose (TDD E2)" || fail "Bo's choice is disclosed"
shot "a4-escalation.png" "Take it up to Romantic?" "Yes, go to Romantic"
ui tap "Yes, go to Romantic" >/dev/null 2>&1; sleep 10
[ "$(lvl "$SESSION")" = "romantic" ] && pass "two yeses raised the session to Romantic (server)" || fail "level is $(lvl "$SESSION")"
ui assert "Round 4" >/dev/null 2>&1 && pass "the next round is on the stage" || fail "no round 4"
ui labels 2>/dev/null | grep -q "Romantic" && pass "the stage names the new level (Romantic)" || fail "the stage does not name Romantic"
shot "a5-round4-romantic.png" "Round 4"
ui tap "Leave" >/dev/null 2>&1; sleep 4
C=$(DRV finish)
case "$C" in "200 complete") pass "the session completes through the server, freeing the pair" ;; *) fail "finish: $C" ;; esac

# ---------------------------------------------------------------- B. in-call games
# The call screen needs the microphone; granted up front, as calls_device.sh does, so no system dialog takes focus.
command adb shell pm grant ca.twinnin.twinnin android.permission.RECORD_AUDIO >/dev/null 2>&1
command adb shell pm grant ca.twinnin.twinnin android.permission.CAMERA >/dev/null 2>&1
CALL=$(DRV call)
case "$CALL" in failed*|"") fail "Bo could not place the call ($CALL)"; exit 1 ;; esac
sleep 8
ui assert "Answer" >/dev/null 2>&1 || { launch; sleep 4; }
ui tap "Answer" >/dev/null 2>&1 || { fail "no incoming call on the device"; exit 1; }
sleep 10
# REAL DEV MEDIA (2026-11-26). Bo's AUTHORIZATION is the product's: Bo placed the call through calls-start. Bo's MEDIA is
# the LiveKit CLI joining the SAME room the product named, publishing demo video — the arrangement calls_device.sh uses,
# because a second WebRTC client needs a second handset. What is measured is at the SFU and in the device's own status
# line. NOT CLAIMED: that the device decodes and renders Bo's video — the CLI holds no per-call E2EE key, so its frames
# cannot be decrypted by design, and nothing here looks at a rendered remote picture.
ROOM=$(sql "select room_name from app.calls where id = '$CALL'" | pyc "import json,sys;print(json.load(sys.stdin)[0]['room_name'])")
LK_HTTP="${LIVEKIT_URL/ws:/http:}"
docker rm -f twinnin-call-b >/dev/null 2>&1
docker run -d --name twinnin-call-b --rm livekit/livekit-cli:latest \
  room join --room "$ROOM" --identity "${TWINNIN_DEVICE_PARTNER_ID:-bo}" --publish-demo --auto-subscribe \
  --url "$LK_HTTP" --api-key "$LIVEKIT_API_KEY" --api-secret "$LIVEKIT_API_SECRET" >/dev/null 2>&1
trap 'docker rm -f twinnin-call-b >/dev/null 2>&1; restore' EXIT
room() { python -I tests/hosted/lk_room.py "$ROOM" 2>/dev/null | head -1 | tr -d '\r'; }
for _ in 1 2 3 4 5 6 7 8; do R=$(room); printf '%s' "$R" | grep -q "participants=2" && break; sleep 3; done
echo "  SFU: $R"
printf '%s' "$R" | grep -q "participants=2" && pass "the SFU reports BOTH people in the one room (real DEV media)" \
  || fail "the SFU does not report two participants"
printf '%s' "$R" | grep -qE "audio=[1-9]" && pass "the device is publishing live audio into the room" || fail "no audio from the device"
printf '%s' "$R" | grep -qE "video=[1-9]" && pass "Bo's media is publishing video into the room" || fail "no video from Bo's media"
sleep 4
ui assert "End-to-end encrypted." >/dev/null 2>&1 && pass "the device's status follows the remote media: End-to-end encrypted" \
  || fail "the device still says it is waiting for Bo"
sleep 10
ui assert "Play a game" "End call" >/dev/null 2>&1 && pass "a connected call offers a game" || { fail "no game offer on the call"; ui labels 2>&1 | head -12; exit 1; }
shot "b1-call-offer.png" "Play a game" "End call"
ui tap "Play a game" >/dev/null 2>&1; sleep 3
ui tap "Guess Me" >/dev/null 2>&1; sleep 6
ui assert "Invitation sent: Guess Me" >/dev/null 2>&1 && pass "the invitation is stated, with no waiting state" || fail "no sent line"
# CORRECTED 2026-11-26 (rule 58): this first asserted no "Waiting" anywhere, and failed on the CALL's own M8-D status
# "Waiting for Bo to join." — the media line, shown because the partner here is API-only and never joins the room.
# That sentence is about media arriving, not a private decision. What rule 29 forbids is a wait on the ANSWER to the
# invitation, so that is what is asserted.
ui absent "to accept" "to answer" "to respond" "Waiting for Bo to play" 2>/dev/null | grep -q '^ok'   && pass "no waiting-on-their-answer language (rule 29)" || fail "the invitation shows a wait on Bo's answer"
S2=$(DRV accept_in_call "$CALL")
case "$S2" in no-invitation|failed*|"") fail "Bo could not accept ($S2)" ;; *) pass "Bo accepts in the call (server)";; esac
sleep 12
if ui assert "Back to call" >/dev/null 2>&1 && ! ui assert "Round 1" >/dev/null 2>&1; then
  ui tap "Try again" >/dev/null 2>&1; sleep 8
fi
ui assert "Back to call" "End call" "Mute" >/dev/null 2>&1 && pass "the game opened, with the call's controls kept under it" \
  || fail "the in-call game surface did not open"
ui assert "Round 1" >/dev/null 2>&1 && pass "the game's own stage (Guess Me) is on screen" || fail "no stage in the call"
shot "b2-in-call-stage.png" "Round 1" "Back to call"
ST=$(sql "select state::text s from app.calls where id = '$CALL'" | pyc "import json,sys;print(json.load(sys.stdin)[0]['s'])")
[ "$ST" = "connected" ] && pass "the call is still connected while the game is on (server)" || fail "call state $ST"
R=$(room); echo "  SFU during the game: $R"
printf '%s' "$R" | grep -q "participants=2" && printf '%s' "$R" | grep -qE "audio=[1-9]" \
  && pass "the media is untouched by the game: both still in the room, audio live" || fail "the game disturbed the call media"
ui tap "Back to call" >/dev/null 2>&1; sleep 6
ui assert "Continue Guess Me" "End call" >/dev/null 2>&1 && pass "Back to call returns to the call, the game resumable" || fail "not back on the call"
shot "b3-back-to-call.png" "Continue Guess Me"
ST=$(sql "select state::text s from app.calls where id = '$CALL'" | pyc "import json,sys;print(json.load(sys.stdin)[0]['s'])")
[ "$ST" = "connected" ] && pass "leaving the game did NOT end the call" || fail "call state after leaving the game: $ST"
R=$(room); printf '%s' "$R" | grep -q "participants=2" && pass "after Back to call, both are still in the room" \
  || fail "the room lost a participant after Back to call"
docker rm -f twinnin-call-b >/dev/null 2>&1
DRV end_call "$CALL" >/dev/null; sleep 10
ui assert "Call ended." >/dev/null 2>&1 && pass "Bo ends the call; the device shows it ended" || fail "no call-ended screen"
A=$(sql "select count(*)::int n from app.game_sessions where id = '$S2' and status = 'active'" | pyc "import json,sys;print(json.load(sys.stdin)[0]['n'])")
[ "$A" = "1" ] && pass "the game outlives the call (active, resumable)" || fail "session not active ($A)"
ui tap "Done" >/dev/null 2>&1; sleep 4
ui tap "Play" >/dev/null 2>&1; sleep 6
ui assert "Guess Me with Bo" >/dev/null 2>&1 && pass "the Play tab offers the game to continue" || fail "the game is not on the Play tab"
shot "b4-play-resume.png" "Guess Me with Bo"

echo "FAILURES: $FAILURES"
[ "$FAILURES" -eq 0 ] || exit 1
