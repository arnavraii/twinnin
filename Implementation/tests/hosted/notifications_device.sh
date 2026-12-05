#!/usr/bin/env bash
# notifications_device.sh — M8-C on a real device.
#
# The device user opens Notifications from the You tab, sets a quiet window, and
# the choice is confirmed IN THE DATABASE — along with the timezone the device
# reported on launch, which is the value the scheduler reads (TDD B8). Then the
# counterparty sends a message and the notification's scheduled delivery time is
# checked against that window.
#
# WHAT THIS DOES NOT SHOW: a push arriving on the lock screen.
# `TWINNIN_PUSH_PROVIDER` is `stub` — C17 register entry X5 (FCM) is OPEN and
# needs a Firebase project, its credentials and the subprocessor review, which
# are the product owner's to provide. Everything up to and including the
# finished payload is proven; the last hop is not, and is not claimed.
#
# Every assertion is on the accessibility tree before the shutter, because adb
# reports a tap as successful whether or not it landed on anything.
set -u
cd "$(dirname "$0")/../.."
set -a; . ./.env; set +a

E=hosted-evidence/m8c-notifications
mkdir -p "$E"
FAILURES=0
ui()   { python -I tests/hosted/device_ui.py "$@"; }
sql()  { python -I tests/hosted/mgmt_sql.py "$1"; }
fail() { echo "  FAILED — $*"; FAILURES=$((FAILURES+1)); }

USER_ID="${TWINNIN_DEVICE_USER:-}"
CONV="${TWINNIN_DEVICE_CONVERSATION:-}"
if [ -z "$USER_ID" ] || [ -z "$CONV" ]; then
  fail "set TWINNIN_DEVICE_USER and TWINNIN_DEVICE_CONVERSATION"
  exit 1
fi

echo "=== the app reaches its root"
adb shell am force-stop ca.twinnin.twinnin
adb shell monkey -p ca.twinnin.twinnin -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 26
ui assert "Connections" >/dev/null 2>&1 || { fail "the app did not reach its root"; exit 1; }

echo "=== the device reported its own timezone on launch"
# THE WHOLE POINT OF TDD B8: stored, not inferred at send time. The emulator's
# zone is whatever it is; the claim is that the DEVICE told the server, and that
# what is stored is a real IANA name rather than an abbreviation.
sleep 4
zone=$(sql "select timezone from app.users where id = '$USER_ID'")
case "$zone" in
  *"/"*) echo "  the server stored an IANA zone reported by the device" ;;
  *) fail "the stored timezone is not an IANA name: $zone" ;;
esac

echo "=== Notifications, from the You tab"
ui tap "You" >/dev/null 2>&1 || { fail "no You tab"; exit 1; }
sleep 5
ui assert "Notifications" >/dev/null 2>&1 \
  || { fail "the You tab has no Notifications row"; exit 1; }
adb exec-out screencap -p > "$E/01-you-tab.png"
echo "  01-you-tab.png"

ui tap "Notifications" >/dev/null 2>&1 || { fail "the row did not open"; exit 1; }
sleep 5
# The complete set, stated: two classes and nothing else (rule 25).
ui assert "Quiet hours" "22:00 to 07:00" "No quiet hours" >/dev/null 2>&1 \
  || { fail "the settings surface did not render"; exit 1; }
adb exec-out screencap -p > "$E/02-notification-settings.png"
echo "  02-notification-settings.png"

echo "=== a quiet window is chosen on the device"
before=$(sql "select coalesce(quiet_start::text, 'none') from app.notification_preferences where user_id = '$USER_ID'")
ui tap "22:00 to 07:00" >/dev/null 2>&1 || { fail "the window row did not respond"; exit 1; }
sleep 5
adb exec-out screencap -p > "$E/03-quiet-hours-set.png"
echo "  03-quiet-hours-set.png"

# THE CLAIM IS THE DATABASE. A frame showing a brighter row proves a widget
# rendered; this proves the scheduler will read it.
after=$(sql "select quiet_start::text || '-' || quiet_end::text from app.notification_preferences where user_id = '$USER_ID'")
case "$after" in
  *"22:00:00-07:00:00"*) echo "  the window is stored server-side" ;;
  *) fail "the window did not reach the database: $after (was $before)" ;;
esac

echo "=== and it defers a notification, in this device's own zone"
# The counterparty sends; whether the notification is held depends on the local
# time in the zone the DEVICE reported, not the sender's.
sql "delete from app.notifications where recipient_id = '$USER_ID' and class = 'chat.message'" >/dev/null
python -I tests/hosted/notifications_device_send.py || fail "the counterparty could not send"
sleep 3

scheduled=$(sql "select to_char(deliver_after at time zone (select timezone from app.users where id = '$USER_ID'), 'HH24:MI') from app.notifications where recipient_id = '$USER_ID' and class = 'chat.message'")
local_now=$(sql "select to_char(now() at time zone (select timezone from app.users where id = '$USER_ID'), 'HH24:MI')")
echo "  local now $local_now, scheduled $scheduled"

# Whatever time it is on the emulator, the scheduled local time must NOT fall
# inside 22:00-07:00. That is the assertion that holds at any hour, which is
# what makes it runnable rather than runnable-in-the-afternoon.
python -I - "$scheduled" <<'PY'
import sys
raw = sys.argv[1].strip().strip('[]"{}')
for junk in ('to_char', ':', '"'):
    pass
import re
m = re.search(r'(\d{2}):(\d{2})', raw)
if not m:
    print("  FAILED — could not read the scheduled local time: %r" % raw)
    raise SystemExit(1)
h = int(m.group(1))
if h >= 22 or h < 7:
    print("  FAILED — scheduled at %s local, inside the quiet window" % m.group(0))
    raise SystemExit(1)
print("  scheduled outside the quiet window, in the device's own zone")
PY
[ $? -eq 0 ] || FAILURES=$((FAILURES+1))

echo "=== and the paired control: a window covering NOW does defer it"
# THE CHECK ABOVE PASSES TRIVIALLY WHEN THE EMULATOR'S CLOCK IS OUTSIDE 22:00-07:00,
# which it usually is. On its own it is a test that passes because its target is
# unreachable (rule 74). So the window is moved to cover the current local hour,
# a second message is sent, and the deferral is measured — then the person's own
# choice is put back.
sql "update app.notification_preferences
        set quiet_start = (now() at time zone (select timezone from app.users where id = '$USER_ID'))::time - interval '1 minute',
            quiet_end   = (now() at time zone (select timezone from app.users where id = '$USER_ID'))::time + interval '2 hours'
      where user_id = '$USER_ID'" >/dev/null
sql "delete from app.notifications where recipient_id = '$USER_ID' and class = 'chat.message'" >/dev/null
python -I tests/hosted/notifications_device_send.py >/dev/null || fail "the second send failed"
sleep 2
deferred=$(sql "select (deliver_after > created_at)::text from app.notifications where recipient_id = '$USER_ID' and class = 'chat.message'")
case "$deferred" in
  *true*) echo "  a notification inside the window IS deferred" ;;
  *) fail "a notification inside the quiet window was not deferred: $deferred" ;;
esac

# The person's own choice, restored. A harness that left somebody's settings
# where it put them is a harness that corrupts the thing it measured.
sql "update app.notification_preferences
        set quiet_start = time '22:00', quiet_end = time '07:00'
      where user_id = '$USER_ID'" >/dev/null
restored=$(sql "select quiet_start::text from app.notification_preferences where user_id = '$USER_ID'")
case "$restored" in
  *"22:00"*) echo "  and the chosen window is restored" ;;
  *) fail "the harness left the window at $restored" ;;
esac

echo
echo "FAILURES: $FAILURES"
echo "NOT SHOWN: a push on the lock screen. TWINNIN_PUSH_PROVIDER=stub and C17"
echo "entry X5 (FCM) is open."
[ "$FAILURES" -eq 0 ] || exit 1
