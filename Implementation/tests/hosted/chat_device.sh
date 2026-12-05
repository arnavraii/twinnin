#!/usr/bin/env bash
# chat_device.sh — M8-B on a real device: the persistent conversation.
#
# A connected pair is built through the hosted endpoints, the counterparty sends
# a message as themselves, and the device user opens the thread, reads it,
# replies, and the reply is confirmed IN THE DATABASE. Every assertion is on the
# accessibility tree before the shutter, because adb reports a tap as successful
# whether or not it landed on anything (the three wrong captures device_ui.py
# exists to prevent).
#
# The build must carry a DEV review session for the device user:
#
#   flutter build apk --debug \
#     --dart-define=TWINNIN_API_URL=... --dart-define=TWINNIN_PUBLISHABLE_KEY=... \
#     --dart-define=TWINNIN_REVIEW_ACCESS_TOKEN=... --dart-define=TWINNIN_REVIEW_USER_ID=...
#
# `chat_device_pair.py` prints the defines to use. DEV only, synthetic accounts
# on the reserved `.invalid` TLD (rule 59), and no token value is printed here
# or captured in a frame (rule 50).
set -u
cd "$(dirname "$0")/../.."
set -a; . ./.env; set +a

E=hosted-evidence/m8b-chat
mkdir -p "$E"
FAILURES=0
ui()   { python -I tests/hosted/device_ui.py "$@"; }
sql()  { python -I tests/hosted/mgmt_sql.py "$1"; }
fail() { echo "  FAILED — $*"; FAILURES=$((FAILURES+1)); }

CONV="${TWINNIN_DEVICE_CONVERSATION:-}"
if [ -z "$CONV" ]; then
  fail "set TWINNIN_DEVICE_CONVERSATION to the conversation chat_device_pair.py printed"
  exit 1
fi

echo "=== the app reaches its root"
adb shell am force-stop ca.twinnin.twinnin
adb shell monkey -p ca.twinnin.twinnin -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 24
ui assert "Connections" >/dev/null 2>&1 || { fail "the app did not reach its root"; exit 1; }

echo "=== the Connections tab lists the connection"
ui tap "Connections" >/dev/null 2>&1 || { fail "no Connections tab"; exit 1; }
sleep 6
adb exec-out screencap -p > "$E/01-connections.png"
echo "  01-connections.png"

echo "=== the connection surface offers Messages, and safety stays in reach"
ui tap "Bo" >/dev/null 2>&1 || ui tap "Bo." >/dev/null 2>&1 \
  || { fail "the connection row did not open"; exit 1; }
sleep 4
# Messages AND the two safety rows on one surface. Safety never moves behind a
# menu of a menu because chat arrived.
ui assert "Messages" "Block" "Report" >/dev/null 2>&1 \
  || { fail "the connection surface is missing Messages or a safety row"; exit 1; }
adb exec-out screencap -p > "$E/02-connection-with-messages.png"
echo "  02-connection-with-messages.png"

echo "=== the thread opens, and the counterparty's message is on screen"
ui tap "Messages" >/dev/null 2>&1 || { fail "the Messages row did not open"; exit 1; }
sleep 7
# Asserted on the SEMANTIC sentence, which is what a screen reader hears and
# what proves the message actually rendered rather than the screen merely
# changing.
ui assert "Bo said:" >/dev/null 2>&1 \
  || { fail "the thread did not render the incoming message"; exit 1; }
# THE COMPOSER IS FOUND AS A FIELD, NOT AS A LABEL. Flutter publishes a text
# field's accessibility label as the Android node's HINT — which is what a
# screen reader announces for an empty field — so an empty composer has no
# content-desc to assert on. Asserting it the wrong way first read as a missing
# label and sent this chase in the wrong direction; `device_ui.py field` is the
# path that exists for exactly this.
ui field "Write a message" >/dev/null 2>&1 \
  || { fail "the composer carries no accessibility label"; exit 1; }
adb exec-out screencap -p > "$E/03-thread.png"
echo "  03-thread.png"

echo "=== a reply is typed on the device"
# Tap the field by its own label, then type. `ui field` RESOLVES a field; it
# does not type into one — the same split `new_user_journey.sh` uses, and for
# the same reason: a tap that lands somewhere else reports success either way.
xy=$(ui field "Write a message") || { fail "the composer has no label"; exit 1; }
adb shell input tap ${xy% *} ${xy#* } >/dev/null 2>&1
sleep 2
# No spaces in the adb argument: `input text` splits on them. %s is the space.
adb shell input text "Tomorrow%sworks.%sSomewhere%swith%sa%spatio?" >/dev/null 2>&1
sleep 2
ui assert "Send" >/dev/null 2>&1 || { fail "the Send control vanished"; exit 1; }
sleep 2
adb exec-out screencap -p > "$E/04-composed.png"
echo "  04-composed.png"

echo "=== and sent, through the authoritative path"
before=$(sql "select count(*) from app.messages where conversation_id = '$CONV'")
ui tap "Send" >/dev/null 2>&1 || { fail "no Send control"; exit 1; }
sleep 6
adb exec-out screencap -p > "$E/05-sent.png"
echo "  05-sent.png"

# THE CLAIM IS THE DATABASE, not the screenshot. A frame showing a bubble
# proves a widget rendered; this proves the message exists on the server, which
# is the only thing the other person will ever see.
after=$(sql "select count(*) from app.messages where conversation_id = '$CONV'")
stored=$(sql "select body from app.messages where conversation_id = '$CONV' order by seq desc limit 1")
case "$stored" in
  *"Somewhere with a patio"*) echo "  the reply is stored server-side" ;;
  *) fail "the reply did not reach the database: $stored" ;;
esac
[ "$before" != "$after" ] || fail "the stored message count did not change"

echo
echo "FAILURES: $FAILURES"
[ "$FAILURES" -eq 0 ] || exit 1
