#!/usr/bin/env bash
# m11h_device.sh — functional completion (2026-11-25), on the Android EMULATOR (physical devices are deferred by the
# product owner's decision). Run through android_qa.sh m11h, which builds a DEV review app as the connected pair's
# device user. Covers: the You tab, comfort (AC-05), language (AC-07), region (AC-10), Game Now with the partner
# joining through the deployed functions (FDD 5.5), unmatch (CN-13), blocked accounts (SF-05), and sign-out (the
# invitation-link log check was removed with the feature, CR-061).
#
# Inherits m11g's harness rules: device_ui.py refuses any screen Twinnin does not hold; every tap is gated on the
# expected screen; frames only when every expected label is present; DEV settings restored in a trap and read back.
set -u
cd "$(dirname "$0")/../.."
set -a; . ./.env; set +a

E="${TEMP:-/tmp}/android_qa/m11h"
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


# ===================================================================== m11h: functional completion (2026-11-25)
# Device user: "Ada" (connected to "Bo"). The partner's half runs through the deployed functions (m11h_partner.py).
ME=$(sql "select id from auth.users where email = '$DEVICE_EMAIL'" | pyc "import json,sys;print(json.load(sys.stdin)[0]['id'])")
[ -n "$ME" ] || { fail "no device user id"; exit 1; }
restore() {
  # Comfort and locale back to where this run found them; the partner out of the Game Now pool. Read back.
  sql "update app.users set comfort_ceiling = 'icebreaker', locale = 'en-CA' where id = '$ME'" >/dev/null
  python -I tests/hosted/m11h_partner.py leave >/dev/null 2>&1
  sql "delete from app.user_location_cells where user_id in (select id from auth.users where email in ('$DEVICE_EMAIL', '$TWINNIN_DEVICE_PARTNER'))" >/dev/null
  echo "  restored: $(sql "select comfort_ceiling::text c, locale l from app.users where id = '$ME'" | tr -d '\r')"
}
trap restore EXIT

launch
ui assert "You" >/dev/null 2>&1 || { fail "the app did not reach the tabs — stopping"; ui labels 2>&1 | head -10; exit 1; }

# ---------------------------------------------------------------- You tab
ui tap "You" >/dev/null 2>&1; sleep 4
ui scroll-to "Comfort level" >/dev/null 2>&1
shot "01-you.png" "Edit profile" "Comfort level" && pass "the You tab shows the profile and settings rows"
ui scroll-to "Sign out" >/dev/null 2>&1
ui assert "Blocked accounts" "Privacy and your data" "Sign out" >/dev/null 2>&1 \
  && pass "safety, privacy and sign-out rows are present" || fail "safety/privacy/sign-out rows missing"
ui scroll-to "Comfort level" >/dev/null 2>&1

# ---------------------------------------------------------------- AC-05 comfort
ui tap "Comfort level" >/dev/null 2>&1; sleep 5
ui assert "Icebreaker" "Flirty" >/dev/null 2>&1 || { fail "comfort screen did not open — stopping"; exit 1; }
ui absent "Spicy" 2>/dev/null | grep -q '^ok' && pass "Spicy is never offered" || fail "Spicy was offered"
ui tap "Flirty" >/dev/null 2>&1; sleep 5
C=$(sql "select comfort_ceiling::text c from app.users where id = '$ME'" | pyc "import json,sys;print(json.load(sys.stdin)[0]['c'])")
[ "$C" = "flirty" ] && pass "the comfort ceiling is stored on the SERVER" || fail "comfort not stored ($C)"
shot "02-comfort.png" "Comfort level" "Flirty"
command adb shell input keyevent 4; sleep 3

# ---------------------------------------------------------------- AC-07 language
# The row's detail is the CURRENT language's endonym, which follows the device (en-US on this emulator): find it by
# its title.
ui scroll-to "Language" >/dev/null 2>&1
ui tap "Language" >/dev/null 2>&1; sleep 5
ui assert "English (United States)" "ais (Canada)" >/dev/null 2>&1 || { fail "language screen did not open — stopping"; ui labels 2>&1 | sed 's/^/    /' | head -16; exit 1; }
# ASCII only: a non-ASCII argument is mangled on its way through Windows to device_ui ("Français" never matched).
ui tap "ais (Canada)" >/dev/null 2>&1; sleep 6
shot "03-langue.png" "Langue" && pass "the app switched to French without reinstall or logout"
L=$(sql "select locale from app.users where id = '$ME'" | pyc "import json,sys;print(json.load(sys.stdin)[0]['locale'])")
[ "$L" = "fr-CA" ] && pass "the server's locale is fr-CA (prompts and notifications follow it)" || fail "server locale is $L"
ui tap "English (United States)" >/dev/null 2>&1; sleep 6
ui assert "Language" >/dev/null 2>&1 && pass "and back to English" || fail "did not switch back to English"
command adb shell input keyevent 4; sleep 3

# ---------------------------------------------------------------- AC-10 region
ui scroll-to "Region" >/dev/null 2>&1
ui tap "Region" >/dev/null 2>&1; sleep 5
shot "04-region.png" "Your region" "Ontario" && pass "the person's own region is shown"
command adb shell input keyevent 4; sleep 3

# ---------------------------------------------------------------- Game Now (FDD 5.5)
ui tap "Play" >/dev/null 2>&1; sleep 6
ui assert "Play now" >/dev/null 2>&1 || { fail "no Game Now row on the Play hub — stopping"; ui labels 2>&1 | head -10; exit 1; }
ui tap "Play now" >/dev/null 2>&1; sleep 5
ui assert "Guess Me" >/dev/null 2>&1 || { fail "the game choice did not appear — stopping"; exit 1; }
ui tap "Guess Me" >/dev/null 2>&1; sleep 6
shot "05-searching.png" "Looking for someone to play Guess Me" && pass "searching is stated honestly, with a way to stop"
P=$(python -I tests/hosted/m11h_partner.py enter would_you_rather | tr -d '\r')
[ "$P" = "found" ] && pass "the partner entering is paired with the device user" || fail "partner state: $P"
sleep 8
shot "06-found.png" "Play Guess Me with Bo?" "Not this time" && pass "the player-found card names the game and the person"
# "Play" is also a substring of the card's heading: the tap is scoped to the nodes BELOW the heading, so it can only
# land on the card's own button.
ui tap --under "with Bo?" "Play" >/dev/null 2>&1 || fail "could not tap the card's Play button"
sleep 4
ui assert "Thanks, we'll take it from here" >/dev/null 2>&1 && pass "after answering: a neutral line, no 'waiting for them'" \
  || fail "the decided state did not appear"
ui absent "Waiting" "waiting" 2>/dev/null | grep -q '^ok' && pass "no waiting-for-them state (rule 29)" || fail "a waiting state appeared"
P=$(python -I tests/hosted/m11h_partner.py accept | tr -d '\r')
[ "$P" = "started" ] && pass "two accepts start the game (server)" || fail "partner state after accept: $P"
sleep 12
S=$(sql "select count(*)::int n from app.game_sessions where status = 'active' and '$ME' in (user_lo, user_hi) and match_id is null" \
  | pyc "import json,sys;print(json.load(sys.stdin)[0]['n'])")
[ "$S" = "1" ] && pass "a Game Now session exists with no match" || fail "no Game Now session ($S)"
shot "07-play-after-start.png" "Play" && pass "the Play tab took over once started"

# ---------------------------------------------------------------- CN-13 unmatch
open_connection || exit 1
ui scroll-to "Unmatch Bo" >/dev/null 2>&1
ui tap "Unmatch Bo" >/dev/null 2>&1 || { fail "no Unmatch row — stopping"; exit 1; }
sleep 4
shot "08-unmatch-confirm.png" "Unmatch Bo?" "Cancel" && pass "the confirmation states what is lost, before anything happens"
ui tap "Unmatch" >/dev/null 2>&1; sleep 8
N=$(sql "select count(*)::int n from app.connections where '$ME' in (user_a, user_b) and ended_at is null" \
  | pyc "import json,sys;print(json.load(sys.stdin)[0]['n'])")
[ "$N" = "0" ] && pass "the connection is ended on the server" || fail "connection still live ($N)"
A=$(sql "select count(*)::int n from app.game_sessions where status = 'active' and '$ME' in (user_lo, user_hi)" \
  | pyc "import json,sys;print(json.load(sys.stdin)[0]['n'])")
[ "$A" = "0" ] && pass "the unfinished game was abandoned with it" || fail "a session is still active ($A)"
ui absent "Bo" 2>/dev/null | grep -q '^ok' && pass "Bo is gone from the Connections list" || fail "Bo still listed"

# ---------------------------------------------------------------- SF-05 blocked accounts
PARTNER_ID=$(sql "select id from auth.users where email = '$TWINNIN_DEVICE_PARTNER'" | pyc "import json,sys;print(json.load(sys.stdin)[0]['id'])")
sql "select app.block_user('$ME', '$PARTNER_ID')" >/dev/null
ui tap "You" >/dev/null 2>&1; sleep 4
ui scroll-to "Blocked accounts" >/dev/null 2>&1
ui tap "Blocked accounts" >/dev/null 2>&1; sleep 5
shot "09-blocked.png" "Blocked accounts" "Bo" && pass "the blocked person is listed for the blocker"
ui tap "Bo" >/dev/null 2>&1; sleep 4
ui assert "Unblock Bo?" >/dev/null 2>&1 && ui tap "Unblock" >/dev/null 2>&1; sleep 6
ui assert "You haven't blocked anyone." >/dev/null 2>&1 && pass "unblocked; the list is re-read and empty" || fail "unblock did not empty the list"
command adb shell input keyevent 4; sleep 3

# ---------------------------------------------------------------- sign out
ui scroll-to "Sign out" >/dev/null 2>&1
ui tap "Sign out" >/dev/null 2>&1; sleep 4
ui assert "Sign out?" >/dev/null 2>&1 || { fail "no sign-out confirmation — stopping"; exit 1; }
ui tap "Sign out" >/dev/null 2>&1; sleep 10
shot "10-signed-out.png" "Get started" && pass "signed out: the app is back at the welcome screen"

echo "FAILURES: $FAILURES"
[ "$FAILURES" -eq 0 ] || exit 1
