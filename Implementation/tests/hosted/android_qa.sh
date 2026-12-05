#!/usr/bin/env bash
# android_qa.sh — M11-F Android device QA on the attached emulator: runs the existing device journeys
# end to end (pair setup -> device session -> build -> install -> device script) and reports each.
#
#   bash tests/hosted/android_qa.sh [restriction chat notifications calls journey play_date m11g m11h]
#
# PRIVACY GUARD (2026-11-18): a device capture once caught ANOTHER app (the emulator's Calendar, with
# real account names) because a `monkey` launch left it in front. Every child script's
# `adb exec-out screencap` now goes through the exported `adb` function below, which REFUSES the
# capture unless Twinnin is the resumed activity, and the Calendar is stopped before each journey.
# EMULATOR SCOPE: results are emulator results, never reported as a physical-device pass.
set -u
cd "$(dirname "$0")/../.."
set -a; . ./.env; set +a
OUT="$TEMP/android_qa"; mkdir -p "$OUT"

adb() {
  if [ "${1:-}" = "exec-out" ] && [ "${2:-}" = "screencap" ]; then
    if ! command adb shell dumpsys activity activities 2>/dev/null | grep -m1 topResumedActivity \
         | grep -q "ca.twinnin.twinnin/"; then
      echo "  PRIVACY GUARD: Twinnin is not in front — capture refused" >&2
      return 1
    fi
    # 2026-11-20: Twinnin was the top activity while the NOTIFICATION SHADE was pulled down over it, and a capture
    # caught the owner's notifications (deleted). The shade takes WINDOW FOCUS, so focus must be Twinnin's too.
    if ! command adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus \
         | grep -q "ca.twinnin.twinnin/"; then
      echo "  PRIVACY GUARD: Twinnin does not hold window focus (shade or dialog over it) — capture refused" >&2
      return 1
    fi
    # And close the shade before every capture, in case it is half-open without focus.
    command adb shell cmd statusbar collapse >/dev/null 2>&1
  fi
  command adb "$@"
}
export -f adb

build_as() {  # email -> builds and installs the app with a review session for that user
  read -r ACCESS UID_ REFRESH EXPIRES < <(REVIEW_EMAIL="$1" python -I tests/hosted/review_token.py)
  [ -n "${ACCESS:-}" ] || return 1
  ( cd app && flutter build apk --debug --target-platform android-x64 \
      --dart-define=TWINNIN_API_URL="$SUPABASE_URL" \
      --dart-define=TWINNIN_PUBLISHABLE_KEY="$SUPABASE_PUBLISHABLE_KEY" \
      --dart-define=TWINNIN_REVIEW_ACCESS_TOKEN="$ACCESS" \
      --dart-define=TWINNIN_REVIEW_USER_ID="$UID_" \
      --dart-define=TWINNIN_REVIEW_REFRESH_TOKEN="$REFRESH" \
      --dart-define=TWINNIN_REVIEW_EXPIRES_IN="$EXPIRES" >/dev/null 2>&1 ) || return 1
  command adb install -r app/build/app/outputs/flutter-apk/app-debug.apk >/dev/null 2>&1 || return 1
  # (The launch-time notification-permission dialog is FIXED in M11-F; nothing is pre-granted.)
}

prepare() {
  command adb shell am force-stop com.google.android.calendar >/dev/null 2>&1
  command adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
}

pair_env() {  # runs a pair script, exports its KEY=VALUE lines, sets DEVICE_EMAIL
  # Fresh per journey: a value left by the previous pair once sent a message to the WRONG pair.
  unset TWINNIN_DEVICE_CONVERSATION TWINNIN_DEVICE_CONNECTION TWINNIN_DEVICE_PARTNER \
        TWINNIN_DEVICE_PARTNER_ID TWINNIN_DEVICE_PLAN TWINNIN_DEVICE_OPTION TWINNIN_DEVICE_USER
  # tr -d '\r': Windows Python ends lines with CRLF; a trailing CR on an id broke every query.
  local out; out=$(python -I "tests/hosted/$1" 2>/dev/null | tr -d '\r') || return 1
  while IFS= read -r line; do
    case "$line" in TWINNIN_DEVICE_*=*) export "${line?}" ;; esac
  done <<< "$out"
  DEVICE_EMAIL=$(printf '%s\n' "$out" | sed -n 's/^  device user : \([^ ]*\).*/\1/p' | head -1)
  # notifications_device_send.py sends AS the counterparty from TWINNIN_DEVICE_PARTNER, which the
  # chat pair prints as "counterparty:" (first run: "the counterparty could not send").
  [ -n "${TWINNIN_DEVICE_PARTNER:-}" ] || export TWINNIN_DEVICE_PARTNER=$(printf '%s\n' "$out" \
    | sed -n 's/^  counterparty: \([^ ]*\).*/\1/p' | head -1)
  [ -n "$DEVICE_EMAIL" ]
}

result() { echo "$1 exit=$2 $(grep -aE 'FAILURES|PASS|FAIL' "$OUT/$1.txt" | tail -1)"; }

run_journey() {
  local name="$1"
  prepare
  case "$name" in
    restriction) bash tests/hosted/restriction_device.sh > "$OUT/$name.txt" 2>&1 ;;
    chat)
      pair_env chat_device_pair.py && build_as "$DEVICE_EMAIL" \
        && bash tests/hosted/chat_device.sh > "$OUT/$name.txt" 2>&1 ;;
    notifications)
      pair_env chat_device_pair.py && build_as "$DEVICE_EMAIL" \
        && export TWINNIN_DEVICE_USER=$(python -I tests/hosted/mgmt_sql.py \
             "select id from auth.users where email = '$DEVICE_EMAIL'" | python -I -c "import json,sys;print(json.load(sys.stdin)[0]['id'])") \
        && bash tests/hosted/notifications_device.sh > "$OUT/$name.txt" 2>&1 ;;
    calls)
      # A readiness failure is a SETUP failure, never a calling result.
      if ! bash tests/hosted/livekit_dev.sh up > "$OUT/livekit_up.txt" 2>&1; then
        echo "setup failed: DEV LiveKit not ready — $(tail -1 "$OUT/livekit_up.txt")" > "$OUT/$name.txt"
        bash tests/hosted/livekit_dev.sh down >/dev/null 2>&1
        return 1
      fi
      pair_env calls_device_pair.py && build_as "$DEVICE_EMAIL" \
        && bash tests/hosted/calls_device.sh > "$OUT/$name.txt" 2>&1
      local c=$?; bash tests/hosted/livekit_dev.sh down >/dev/null 2>&1; return $c ;;
    journey) bash tests/hosted/new_user_journey.sh > "$OUT/$name.txt" 2>&1 ;;
    play_date) python -I tests/hosted/play_date_device.py > "$OUT/$name.txt" 2>&1 ;;
    m11h)
      pair_env calls_device_pair.py && build_as "$DEVICE_EMAIL"         && DEVICE_EMAIL="$DEVICE_EMAIL" bash tests/hosted/m11h_device.sh > "$OUT/$name.txt" 2>&1 ;;
    m11h2)
      # In-call games need a call the device can join: the DEV LiveKit server, up for this journey only.
      if ! bash tests/hosted/livekit_dev.sh up > "$OUT/livekit_up.txt" 2>&1; then
        echo "setup failed: DEV LiveKit not ready — $(tail -1 "$OUT/livekit_up.txt")" > "$OUT/$name.txt"
        bash tests/hosted/livekit_dev.sh down >/dev/null 2>&1
        return 1
      fi
      pair_env calls_device_pair.py && build_as "$DEVICE_EMAIL"         && DEVICE_EMAIL="$DEVICE_EMAIL" bash tests/hosted/m11h2_device.sh > "$OUT/$name.txt" 2>&1
      local c2=$?; bash tests/hosted/livekit_dev.sh down >/dev/null 2>&1; return $c2 ;;
    m11g)
      pair_env calls_device_pair.py && build_as "$DEVICE_EMAIL"         && DEVICE_EMAIL="$DEVICE_EMAIL" bash tests/hosted/m11g_device.sh > "$OUT/$name.txt" 2>&1 ;;
    *) echo "unknown journey: $name" > "$OUT/$name.txt"; return 2 ;;
  esac
}

FAILURES=0
for j in "${@:-restriction chat notifications calls journey play_date}"; do
  for name in $j; do
    rm -f "$OUT/$name.txt"
    # TEARDOWN BY THE RUN'S OWN DATA (M11-F, 2026-11-19): the location cells of the synthetic
    # accounts this journey generated are removed afterwards, pass or fail, so leftovers never
    # saturate the next run's discovery feed. device_teardown.py states the exact scope.
    SINCE=$(python -I tests/hosted/device_teardown.py since | tr -d '\r')
    # The app's own request log for the journey (M11-F): endpoint, status, error code and
    # correlation id only — what the app already logs under rule 50 — so a failure on screen can
    # be traced to the refusal behind it. (A restriction failure on 2026-11-19 could not be.)
    command adb logcat -c >/dev/null 2>&1
    run_journey "$name"; code=$?
    command adb logcat -d -s flutter 2>/dev/null | grep -a " api\." | tr -d '\r' > "$OUT/$name.applog.txt"
    [ -n "$SINCE" ] && python -I tests/hosted/device_teardown.py clear "$SINCE" | tr -d '\r'
    [ -f "$OUT/$name.txt" ] || echo "setup failed before the device script ran" > "$OUT/$name.txt"
    result "$name" "$code"
    [ "$code" -eq 0 ] || FAILURES=$((FAILURES+1))
  done
done
command adb shell am force-stop ca.twinnin.twinnin >/dev/null 2>&1
echo "JOURNEYS FAILED: $FAILURES"
[ "$FAILURES" -eq 0 ] || exit 1
