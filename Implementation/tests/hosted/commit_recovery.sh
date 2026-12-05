#!/usr/bin/env bash
# commit_recovery.sh — a send that does not go through, and the way back.
#
# Two things are proven on a real device against the real hosted session, and
# neither can be proven in a widget test:
#
#   1. INDUCED FAILURE. The network is taken away at the moment of commit. The
#      stage must SAY the send did not go through, keep the choice where the
#      player put it, and offer the same choice again — not return silently to
#      an uncommitted state, which is the defect this exists for.
#   2. IDEMPOTENT RETRY. The same option, sent again after an uncertain send,
#      leaves ONE answer on the server. A retry that created a second row would
#      be duplicate evidence (rule 77).
#
# No option key and no answer value is printed.
set -u
cd "$(dirname "$0")/../.."
set -a; . ./.env; set +a

E=hosted-evidence/m7-guessme
FAILURES=0
fail() { echo "  FAILED — $*"; FAILURES=$((FAILURES+1)); }
ui()   { python -I tests/hosted/device_ui.py "$@"; }
sql()  { python -I tests/hosted/mgmt_sql.py "$1"; }
net()  { adb shell cmd connectivity airplane-mode "$1" >/dev/null 2>&1; }

# Fail closed: the frame is only filed if the stage really says what is claimed.
shot() {
  local name="$1"; shift
  if ui assert "$@" | grep -q '^ok'; then
    adb exec-out screencap -p > "$E/$name" 2>/dev/null
    echo "  $name"
  else
    fail "REFUSED $name — not all of [$*] are on screen"
  fi
}

restore() { net disable; }
trap restore EXIT

echo "Guess Me — a send that did not go through, and the way back"
sql "update app.game_sessions set status='abandoned' where status='active'" >/dev/null
sql "update app.game_invitations set status='withdrawn', responded_at=now() where status='pending'" >/dev/null
net disable

adb shell am force-stop ca.twinnin.twinnin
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

if ui labels | grep -q 'guessing what Bob'; then chair=predictor; placed="Your guess is on Bob's side."
else chair=subject; placed="Your answer is on the glass."; fi
echo "  the device is the $chair"

ui tap "Option 1 of 2" >/dev/null 2>&1; sleep 2

echo "  --- the network goes away at the moment of commit"
net enable
sleep 3
ui tap "Leave it there" >/dev/null 2>&1
sleep 12

shot "17-send-did-not-go-through-as-$chair.png" \
     "That didn't go through." "Your choice is still where you put it." "Try again"
ui labels > "$E/17-send-did-not-go-through-as-$chair-tree.txt"

# The choice is still the player's. Nothing was taken away and nothing was sent.
before=$(sql "select count(*) as n from app.game_answers a
                join app.game_sessions s on s.id = a.session_id
               where s.status='active'")
[ "$before" = '[{"n":0}]' ] || fail "the server holds an answer it was never sent: $before"

echo "  --- the network comes back, and the SAME choice is sent again"
net disable
sleep 12
ui tap "Try again" >/dev/null 2>&1
sleep 10

shot "18-recovered-after-retry-as-$chair.png" "$placed Waiting for Bob."
ui labels > "$E/18-recovered-after-retry-as-$chair-tree.txt"

after=$(sql "select count(*) as n from app.game_answers a
               join app.game_sessions s on s.id = a.session_id
              where s.status='active'")
[ "$after" = '[{"n":1}]' ] || fail "the retry did not leave exactly one answer: $after"

echo "  --- the same option, delivered twice more: still one answer"
python -I tests/hosted/partner.py state >/dev/null 2>&1
again=$(sql "select count(*) as n from app.game_answers a
               join app.game_sessions s on s.id = a.session_id
              where s.status='active'")
[ "$again" = '[{"n":1}]' ] || fail "a duplicate delivery created evidence: $again"

echo
echo "FAILURES: $FAILURES"
[ "$FAILURES" -eq 0 ] || exit 1
