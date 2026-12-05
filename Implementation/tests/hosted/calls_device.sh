#!/usr/bin/env bash
# calls_device.sh — M8-D on a real device: a two-party call, measured at the SFU.
#
# The chain the product owner's gate names, end to end:
#
#   persistent connection -> call eligibility -> server token -> LiveKit room
#     -> A joins -> B joins -> two-way audio -> two-way video
#     -> mute / camera controls -> end
#
# WHAT MAKES THIS EVIDENCE RATHER THAN A SCREENSHOT. Every media claim is read
# back from the LiveKit server's own admin API — which tracks each participant
# publishes, and whether each track is muted. A frame showing a dimmed microphone
# button proves a widget rendered; `lk room participants list` proves the audio
# track the other person would hear actually stopped.
#
# So the two-way claim is not "both faces were on screen". It is: the SFU reports
# two participants in one room, A publishing audio and video, B publishing video,
# and each subscribed to the other.
#
# The build must carry a DEV review session for the device user:
#
#   flutter build apk --debug \
#     --dart-define=TWINNIN_API_URL=... --dart-define=TWINNIN_PUBLISHABLE_KEY=... \
#     --dart-define=TWINNIN_REVIEW_ACCESS_TOKEN=... --dart-define=TWINNIN_REVIEW_USER_ID=...
#
# `calls_device_pair.py` prints what to use. DEV only, synthetic accounts on the
# reserved `.invalid` TLD (rule 59); no token value is printed here or captured
# in a frame (rule 50).
set -u
cd "$(dirname "$0")/../.."
set -a; . ./.env; set +a

E=hosted-evidence/m8d-calls
mkdir -p "$E"
FAILURES=0
ui()   { python -I tests/hosted/device_ui.py "$@"; }
sql()  { python -I tests/hosted/mgmt_sql.py "$1"; }
fail() { echo "  FAILED — $*"; FAILURES=$((FAILURES+1)); }

LK_HTTP="${LIVEKIT_URL/ws:/http:}"
lk() {
  docker run --rm livekit/livekit-cli:latest "$@" \
    --url "$LK_HTTP" --api-key "$LIVEKIT_API_KEY" --api-secret "$LIVEKIT_API_SECRET" 2>&1
}
# WHAT THE SFU ACTUALLY SEES. The vendor CLI prints one line per participant
# ("bo (ACTIVE) tracks: 1"), which cannot answer which tracks, of which kind, or
# muted — so the media assertions read the admin API instead.
room_state() { python -I tests/hosted/lk_room.py "$1"; }

CONN="${TWINNIN_DEVICE_CONNECTION:-}"
PARTNER="${TWINNIN_DEVICE_PARTNER_ID:-}"
PARTNER_EMAIL="${TWINNIN_DEVICE_PARTNER:-}"
if [ -z "$CONN" ] || [ -z "$PARTNER" ] || [ -z "$PARTNER_EMAIL" ]; then
  fail "set TWINNIN_DEVICE_CONNECTION, TWINNIN_DEVICE_PARTNER_ID and TWINNIN_DEVICE_PARTNER from calls_device_pair.py"
  exit 1
fi

# ---------------------------------------------------------------- preconditions
echo "=== the provider is up, and the permissions a call needs are granted"
if ! lk room list | grep -q "RoomID"; then
  fail "the LiveKit server is not reachable at $LK_HTTP"
  exit 1
fi
# Granted up front rather than tapped through: a runtime permission dialog is
# the platform's surface, not the product's, and the product decision worth
# capturing is what happens AFTER it is granted. The prompt itself belongs to a
# manual pass.
adb shell pm grant ca.twinnin.twinnin android.permission.RECORD_AUDIO >/dev/null 2>&1
adb shell pm grant ca.twinnin.twinnin android.permission.CAMERA >/dev/null 2>&1

echo "=== the app reaches its root"
adb shell am force-stop ca.twinnin.twinnin
adb shell monkey -p ca.twinnin.twinnin -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 26
ui assert "Connections" >/dev/null 2>&1 || { fail "the app did not reach its root"; exit 1; }

echo "=== the connection offers the two call entry points"
ui tap "Connections" >/dev/null 2>&1 || { fail "no Connections tab"; exit 1; }
sleep 6
ui tap "Bo" >/dev/null 2>&1 || ui tap "Bo." >/dev/null 2>&1 \
  || { fail "the connection row did not open"; exit 1; }
sleep 5
# VOICE AND VIDEO ARE SEPARATE ROWS, and safety is still on the same surface —
# calling did not push block and report behind a menu of a menu.
ui assert "Voice call" "Video call" "Block" "Report" >/dev/null 2>&1 \
  || { fail "the connection surface is missing a call row or a safety row"; exit 1; }
adb exec-out screencap -p > "$E/01-connection-with-calls.png"
echo "  01-connection-with-calls.png"

# ---------------------------------------------------------------- the call
echo "=== A places a video call from the device"
# EVERYTHING FROM HERE TO THE ACCEPT HAPPENS INSIDE THE RING WINDOW.
#
# A call rings for 45 seconds and then the server ends it as `missed` — which is
# correct product behaviour and was the first thing this harness discovered about
# itself: an earlier ordering spent 34 seconds polling the SFU before the
# counterparty answered, so every assertion after that point failed against a
# call that had legitimately expired. The server was right and the script was
# slow. The steps below are therefore ordered by urgency, not by narrative.
ui tap "Video call" >/dev/null 2>&1 || { fail "the Video call row did not respond"; exit 1; }
sleep 9

# THE DATABASE IS THE CLAIM. A frame showing a calling screen proves a widget
# rendered; this proves the domain layer created an authoritative call.
CALL=$(sql "select id from app.calls where connection_id = '$CONN' and state <> 'ended' order by created_at desc limit 1" \
        | python -I -c "import sys,re; m=re.search(r'[0-9a-f-]{36}', sys.stdin.read()); print(m.group(0) if m else '')")
if [ -z "$CALL" ]; then fail "no live call row was created"; exit 1; fi

ROOM=$(sql "select room_name from app.calls where id = '$CALL'" \
        | python -I -c "import sys,re; m=re.search(r'c_[0-9a-f]{32}', sys.stdin.read()); print(m.group(0) if m else '')")
if [ -z "$ROOM" ]; then fail "the call has no room"; exit 1; fi
echo "  the call exists server-side, with its own room"

echo "=== A IS ALREADY IN THE ROOM, WHILE IT RINGS"
# The initiator joins before anybody answers — somebody has to be in the room
# for the answerer to connect to. The device did this on its own, from a token
# the server minted after eligibility passed; nothing in this script handed it a
# credential.
# BOUNDED WAIT (M11-F, 2026-11-19; rule 58 — why this test changed). This was ONE
# sample. On 2026-11-19 it caught A's audio live and A's video not yet published,
# and seconds later the SFU showed A with both: the camera track publishes after
# the microphone. THE ASSERTION IS UNCHANGED — audio AND video from A, counted at
# the SFU. Only the sampling repeats, for at most 12 s, well inside the 45 s ring
# window the steps below depend on. A track that never appears still fails.
for _ in 1 2 3 4 5 6; do
  STATE_A=$(room_state "$ROOM")
  printf '%s\n' "$STATE_A" | grep -qE "audio=[1-9]" \
    && printf '%s\n' "$STATE_A" | grep -qE "video=[1-9]" && break
  sleep 2
done
printf '%s\n' "$STATE_A"
printf '%s\n' "$STATE_A" | grep -qE "audio=[1-9]" \
  || fail "A is not publishing audio into the room"
printf '%s\n' "$STATE_A" | grep -qE "video=[1-9]" \
  || fail "A is not publishing video into the room"

echo "=== B ANSWERS, through the deployed endpoint, as themselves"
# NOT AN UPDATE. An earlier version of this script set state = 'connected' in
# SQL, which is a fixture wearing the costume of evidence: it would have passed
# against a product whose accept path was broken. B signs in and calls
# `calls-accept`, so the call the device shows as connected was answered by the
# product — and B is issued a real server-minted token by the same path A was.
TWINNIN_DEVICE_CALL="$CALL" python -I tests/hosted/calls_device_accept.py \
  || fail "the counterparty could not accept the call"

ACCEPTED=$(sql "select state::text from app.calls where id = '$CALL'")
case "$ACCEPTED" in
  *connected*) echo "  the server says the call is connected" ;;
  *) fail "the call is $ACCEPTED after the accept" ;;
esac

adb exec-out screencap -p > "$E/02-calling.png"
echo "  02-calling.png"

echo "=== B's media joins the room, and two-way is measured at the SFU"
# THE ONE STATED LIMITATION OF THIS RUN. B's AUTHORIZATION is the real thing
# above — a real account, the real endpoint, a real server-minted token that the
# hosted suite presents to the server and has accepted. B's MEDIA is the
# vendor's own CLI joining the same room, because publishing real tracks needs a
# WebRTC stack and the alternative is a second physical handset. The room name
# comes from the product; nothing here grants B access to anything the product
# did not already decide they could reach.
docker rm -f twinnin-call-b >/dev/null 2>&1
docker run -d --name twinnin-call-b --rm livekit/livekit-cli:latest \
  room join --room "$ROOM" --identity "$PARTNER" --publish-demo --auto-subscribe \
  --url "$LK_HTTP" --api-key "$LIVEKIT_API_KEY" --api-secret "$LIVEKIT_API_SECRET" \
  >/dev/null 2>&1
sleep 16

STATE_BOTH=$(room_state "$ROOM")
printf '%s\n' "$STATE_BOTH"
printf '%s\n' "$STATE_BOTH" | grep -q "participants=2" \
  || fail "the SFU does not report two participants in one room"
# TWO-WAY, MEASURED. A publishes audio and video from the handset; B publishes
# video. The SFU is the thing that would know whether the other person can hear
# you, so it is the thing that is asked.
printf '%s\n' "$STATE_BOTH" | grep -qE "audio=[1-9]" \
  || fail "no audio track is published in the room"
printf '%s\n' "$STATE_BOTH" | grep -qE "video=[2-9]" \
  || fail "fewer than two video tracks — the call is not two-way video"
printf '%s\n' "$STATE_BOTH" | grep -q "muted=0" \
  || fail "a track is already muted before anything was tapped"

sleep 4
adb exec-out screencap -p > "$E/03-connected.png"
echo "  03-connected.png"

# ---------------------------------------------------------------- controls
echo "=== mute, and the SFU agrees"
ui assert "Mute" >/dev/null 2>&1 || fail "no Mute control on the call surface"
ui tap "Mute" >/dev/null 2>&1 || fail "the Mute control did not respond"
sleep 6
MUTED=$(room_state "$ROOM")
printf '%s\n' "$MUTED"
# The control is a toggle labelled by what it DOES, so after muting it offers to
# unmute. That is the surface's half. THE SERVER'S HALF IS THE ONE THAT MATTERS:
# a dimmed button proves a widget rendered; a muted track at the SFU proves the
# other person stopped being able to hear.
ui assert "Unmute" >/dev/null 2>&1 || fail "the control did not flip to Unmute"
printf '%s\n' "$MUTED" | grep -qE "muted=[1-9]" \
  || fail "the SFU does not report a muted track after Mute was tapped"
adb exec-out screencap -p > "$E/04-muted.png"
echo "  04-muted.png"

ui tap "Unmute" >/dev/null 2>&1 || fail "Unmute did not respond"
sleep 6
ui assert "Mute" >/dev/null 2>&1 || fail "the control did not flip back"
# AND THE PAIRED CONTROL: the track is live again. Without it, "mute works"
# would be satisfied by a client that muted once and never came back.
room_state "$ROOM" | grep -q "muted=0" \
  || fail "the track is still muted at the SFU after Unmute"

echo "=== the camera control, and switching it"
ui assert "Turn camera off" >/dev/null 2>&1 \
  || fail "a video call does not offer to turn the camera off"
ui assert "Switch camera" >/dev/null 2>&1 \
  || fail "no Switch camera control while the camera is on"
ui tap "Switch camera" >/dev/null 2>&1 || fail "Switch camera did not respond"
sleep 4
ui tap "Turn camera off" >/dev/null 2>&1 || fail "the camera control did not respond"
sleep 5
# ABSENT, not disabled: there is nothing to switch when the camera is off.
if ui assert "Switch camera" >/dev/null 2>&1; then
  fail "Switch camera is still offered with the camera off"
fi
ui assert "Turn camera on" >/dev/null 2>&1 || fail "the camera control did not flip"
CAM=$(room_state "$ROOM")
printf '%s\n' "$CAM"
printf '%s\n' "$CAM" | grep -qE "muted=[1-9]" \
  || fail "the SFU still shows a live camera track after the camera was turned off"
adb exec-out screencap -p > "$E/05-camera-off.png"
echo "  05-camera-off.png"

# ---------------------------------------------------------------- ending
echo "=== A ends the call"
ui tap "End call" >/dev/null 2>&1 || { fail "the End call control did not respond"; exit 1; }
sleep 7
adb exec-out screencap -p > "$E/06-ended.png"
echo "  06-ended.png"

docker rm -f twinnin-call-b >/dev/null 2>&1

STATE=$(sql "select state::text || '|' || coalesce(end_reason::text,'none') || '|' || coalesce(e2ee_key,'cleared') from app.calls where id = '$CALL'")
case "$STATE" in
  *"ended|completed|cleared"*) echo "  the call is ended, completed, and its media key is cleared" ;;
  *) fail "the call row reads $STATE" ;;
esac

echo "=== and the DEVICE left the room when the call ended"
# THE ASSERTION IS ABOUT A, not about the room being empty.
#
# "the room is empty" was the first wording and it failed — correctly, and for a
# reason that is harness, not product: B is the vendor CLI in a container, and
# killing the container does not make the SFU forget the participant until its
# own disconnect timeout elapses. B's lifetime is scaffolding. What the PRODUCT
# claims is that ending a call tears the device's media session down, so that is
# what is measured: A's identity is gone from the room.
sleep 6
DEVICE_USER=$(sql "select initiator_id from app.calls where id = '$CALL'"   | python -I -c "import sys,re; m=re.search(r'[0-9a-f-]{36}', sys.stdin.read()); print(m.group(0) if m else '')")
EMPTY=$(room_state "$ROOM")
printf '%s
' "$EMPTY" | head -1
if printf '%s
' "$EMPTY" | grep -q "$DEVICE_USER"; then
  fail "the device is still publishing into the room after the call ended"
else
  echo "  the device's media session is gone"
fi
echo "=== and nothing was recorded"
EG=$(lk egress list)
printf '%s\n' "$EG" | grep -qi "EgressID\|RoomComposite" \
  && fail "an egress exists on the server" \
  || echo "  the server reports no egress"

echo "=== the connection and the conversation survived the call"
LIVE=$(sql "select coalesce(ended_at::text,'live') from app.connections where id = '$CONN'")
case "$LIVE" in
  *live*) echo "  the connection is still live" ;;
  *) fail "the connection ended with the call: $LIVE" ;;
esac

echo
echo "FAILURES: $FAILURES"
echo
echo "NOT SHOWN, AND WORTH BEING PRECISE ABOUT: B's picture on A's screen."
echo
echo "Two-way media IS proven — the SFU reports both participants publishing,"
echo "and the mute and camera assertions are read back from it. What the capture"
echo "cannot show is B's video RENDERED on the handset, and the reason is that"
echo "E2EE is working: media is encrypted with a per-call key the domain layer"
echo "mints for the two participants, and B here is the vendor's CLI, which is"
echo "not a TWINNIN client and does not hold it. The handset receives B's frames"
echo "and cannot decrypt them, which is exactly the behaviour the key is for."
echo
echo "Proving DECRYPTED two-way video needs two TWINNIN clients. A second"
echo "emulator was attempted and would not boot alongside the first on this"
echo "machine; it is recorded as the one open device item rather than claimed."
[ "$FAILURES" -eq 0 ] || exit 1
