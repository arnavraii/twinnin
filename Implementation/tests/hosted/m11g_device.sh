#!/usr/bin/env bash
# m11g_device.sh — M11-G emulator QA on DEV (decision 4 / 7; product owner 2026-11-24: emulator only during
# development, physical devices deferred). Run through android_qa.sh, which supplies the connected pair, the review
# build for the device user and the privacy-guarded capture:
#
#   bash tests/hosted/android_qa.sh m11g
#
#   1. R-1  calls OFF (policy data, switched for the run): the connection surface has Block and Report and NO call
#           rows. Calls back ON: the call rows return (positive control — the absence WAS the switch).
#   2. R-2  a sample-venue date option on the pair's conversation: the plan says "Sample venue — check the details
#           before you go".
#   (3. the CR-059 invitation screen was REMOVED with the feature by CR-061, 2026-11-27.)
#
# EVERY DEV SETTING SWITCHED HERE IS RESTORED IN THE EXIT TRAP AND READ BACK: calls availability. Results are
# EMULATOR results, never a physical-device pass.
set -u
cd "$(dirname "$0")/../.."
set -a; . ./.env; set +a

E="${TEMP:-/tmp}/android_qa/m11g"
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
# WINDOWS PYTHON ENDS ITS OUTPUT WITH 
, and $( ) strips only the 
: a code typed with a trailing 
 is refused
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

CALLS_BEFORE=$(sql "select app.feature_available('calls') as a" | pyc "import json,sys;print(json.load(sys.stdin)[0]['a'])")
restore() {
  # The reserved test number's Auth row, if THIS run created it (account_provisioning.sh recreates it on its own run).
  if [ -n "${RESERVED_CREATED_BY_RUN:-}" ]; then
    local rid; rid=$(sql "select id from auth.users where phone = '15555550100'" | pyc "import json,sys;r=json.load(sys.stdin);print(r[0]['id'] if r else '')")
    [ -n "$rid" ] && delete_user "$rid"
  fi
  sql "select policy.set_feature_availability('calls', $( [ "$CALLS_BEFORE" = True ] && echo true || echo false ), 'TEST m11g_device', 'TEST: restore after emulator QA')" >/dev/null
  local c
  c=$(sql "select app.feature_available('calls') as a" | pyc "import json,sys;print(json.load(sys.stdin)[0]['a'])")
  if [ "$c" = "$CALLS_BEFORE" ]; then
    echo "  RESTORED (read back): calls=$c"
  else
    echo "  FAILED — RESTORE NOT VERIFIED: calls=$c (was $CALLS_BEFORE)"
    FAILURES=$((FAILURES+1))
  fi
  echo "M11G DEVICE FAILURES: $FAILURES"
}
trap restore EXIT

[ "$CALLS_BEFORE" = True ] || { fail "precondition: calls must be available on DEV before the run"; exit 1; }
DEVICE_USER=$(sql "select id from auth.users where email = '$DEVICE_EMAIL'" | pyc "import json,sys;print(json.load(sys.stdin)[0]['id'])")
CONV="${TWINNIN_DEVICE_CONVERSATION:?from calls_device_pair.py}"

echo "=== 1. R-1 calls OFF: no call rows"
sql "select policy.set_feature_availability('calls', false, 'TEST m11g_device', 'TEST: emulator QA, restored on exit')" >/dev/null
launch
open_connection
# RULE 74: "no call rows" is also true on the WRONG screen, so the surface is proven first (Block and Report are
# always on it); only then does the absence of the call rows mean anything.
if shot "01-calls-off.png" "Block" "Report"; then
  if ui absent "Voice call" "Video call" 2>/dev/null | grep -q '^ok'; then pass "calls OFF: on the connection surface, no call rows"
  else fail "calls OFF: a call row is still offered"; fi
else
  fail "calls OFF: not on the connection surface, so the absence proves nothing"
fi

echo "=== 1b. calls back ON: the rows return (positive control)"
sql "select policy.set_feature_availability('calls', true, 'TEST m11g_device', 'TEST: emulator QA positive control')" >/dev/null
launch
open_connection
shot "02-calls-on.png" "Voice call" "Video call" "Block" "Report" && pass "calls ON: the call rows are offered"

echo "=== 2. R-2 a sample venue says so"
OPT=$(sql "select o.option_id from app.create_date_plan('$DEVICE_USER', '$CONV') p,
       lateral app.add_date_option('$DEVICE_USER', p.plan_id,
         (select id from app.venues where name = 'Dark Horse Espresso' limit 1), 'coffee',
         ((current_date + 4)::timestamp at time zone 'America/Toronto' + interval '15 hours')) o")
case "$OPT" in *option_id*) ;; *) fail "could not create the sample-venue option: $(printf '%s' "$OPT" | head -c 240)" ;; esac
ui assert "Plan a date" >/dev/null 2>&1 || { fail "not on the connection surface — stopping"; exit 1; }
ui tap "Plan a date" >/dev/null 2>&1 || fail "no Plan a date row"
settle
shot "03-sample-venue.png" "Dark Horse Espresso" "Sample venue" && pass "the option carries the sample-venue label"
command adb shell input keyevent 4 >/dev/null 2>&1; sleep 2

[ "$FAILURES" -eq 0 ] || exit 1
