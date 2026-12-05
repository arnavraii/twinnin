#!/usr/bin/env bash
# commit_timeline.sh — ONE COMMIT, END TO END, from both chairs.
#
# The question this answers is the one a screenshot cannot: when a player
# commits an answer, which boundary did the round stop at?
#
#   local action -> HTTP request -> status -> authoritative server state
#                -> client reconciliation -> rendered state
#
# The client already correlates: `api_transport` puts an `x-correlation-id` on
# every request and logs `api.completed` with the endpoint and the STATUS (rule
# 50 — never the body, which can carry an option key). So the timeline is read
# from logcat and from the server, and nothing new has to be logged to get it.
#
# No option key, no answer and no private value is printed by this script.
set -u
cd "$(dirname "$0")/../.."
set -a; . ./.env; set +a

FAILURES=0
fail() { echo "  FAILED — $*"; FAILURES=$((FAILURES+1)); }
ui()   { python -I tests/hosted/device_ui.py "$@"; }
sql()  { python -I tests/hosted/mgmt_sql.py "$1"; }
stamp(){ date +%H:%M:%S.%3N; }

reading() { ui labels | grep -E 'guessing what Bob|about you|on the glass|on Bob|Waiting for Bob|go through' | head -2 | tr '\n' '/'; }

echo "A fresh Guess Me session, then one commit watched to the end"
sql "update app.game_sessions set status='abandoned' where status='active'" >/dev/null
sql "update app.game_invitations set status='withdrawn', responded_at=now() where status='pending'" >/dev/null

adb shell am force-stop ca.twinnin.twinnin
adb logcat -c
adb shell monkey -p ca.twinnin.twinnin -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 24
ui assert "Connections" | grep -q '^ok' || { fail "the app did not reach its root"; exit 1; }

ui tap "Play" >/dev/null 2>&1; sleep 6
ui tap --under "BOB" "Guess Me. Invite" >/dev/null 2>&1 || { fail "no Guess Me invite row"; exit 1; }
sleep 5
python -I tests/hosted/partner.py accept
python -I tests/hosted/partner.py ready
game=$(sql "select game_type from app.game_sessions where status='active'")
case "$game" in *guess_me*) ;; *) fail "not a Guess Me session: $game"; exit 1;; esac
sleep 3
ui tap "Guess Me with Bob" >/dev/null 2>&1 || { fail "no Guess Me row"; exit 1; }
sleep 13

role=$(ui labels | grep -cE 'guessing what Bob' || true)
if [ "$role" -gt 0 ]; then chair=predictor; else chair=subject; fi
echo "  the device is the $chair"

echo "  $(stamp)  local action: place"
ui tap "Option 1 of 2" >/dev/null 2>&1
sleep 2
echo "  $(stamp)  rendered: $(reading)"

echo "  $(stamp)  local action: commit"
ui tap "Leave it there" >/dev/null 2>&1

# The rendered state every second, until it settles or the wait runs out.
for i in $(seq 1 12); do
  sleep 1
  echo "  $(stamp)  +${i}s rendered: $(reading)"
done

echo "  --- the client's own view of the request (logcat, status only)"
adb logcat -d 2>/dev/null | grep -oE "(info|warn) api\.(completed|failed) \{[^}]*\}" | tail -6 | sed 's/^/    /'

echo "  --- the authoritative server state"
sql "select r.round_index,
            (select count(*) from app.game_answers a
              where a.session_id=r.session_id and a.round_index=r.round_index) answers,
            (r.subject_user_id is not null) has_subject
       from app.game_rounds r
       join app.game_sessions s on s.id=r.session_id
      where s.status='active' order by 1" | sed 's/^/    /'

echo
echo "FAILURES: $FAILURES"
[ "$FAILURES" -eq 0 ] || exit 1
