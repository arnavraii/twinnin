#!/usr/bin/env bash
# cards_silhouette.sh — the Chemistry Cards silhouette, for the five-renderer
# comparison.
#
# Chemistry Cards was approved before `TWINNIN_SILHOUETTE` existed, so the one
# capture the five-way comparison needs was never taken. This takes it, and
# takes it the same way as the other four: a real hosted two-user round, the
# silhouette build, no editing afterwards.
#
# Run against a build made with --dart-define=TWINNIN_SILHOUETTE=true.
set -u
cd "$(dirname "$0")/../.."
set -a; . ./.env; set +a

E=hosted-evidence/m7-cards-silhouette
mkdir -p "$E"
FAILURES=0
ui()      { python -I tests/hosted/device_ui.py "$@"; }
sql()     { python -I tests/hosted/mgmt_sql.py "$1"; }
fail()    { echo "  FAILED — $*"; FAILURES=$((FAILURES+1)); }

sql "update app.game_sessions set status='abandoned' where status='active'" >/dev/null
sql "update app.game_invitations set status='withdrawn', responded_at=now() where status='pending'" >/dev/null

adb shell am force-stop ca.twinnin.twinnin
adb shell monkey -p ca.twinnin.twinnin -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 24
ui assert "Connections" | grep -q '^ok' || { fail "the app did not reach its root"; exit 1; }

ui tap "Play" >/dev/null 2>&1; sleep 6
ui tap --under "BOB" "Chemistry Cards. Invite" >/dev/null 2>&1 \
  || { fail "no Chemistry Cards invite row under BOB"; exit 1; }
sleep 5
python -I tests/hosted/partner.py accept
python -I tests/hosted/partner.py ready
game=$(sql "select game_type from app.game_sessions where status='active'")
case "$game" in
  *chemistry_cards*) ;;
  *) fail "the session that was created is not Chemistry Cards: $game"; exit 1;;
esac
sleep 3
ui tap "Chemistry Cards with Bob" >/dev/null 2>&1 || { fail "no Chemistry Cards row"; exit 1; }
sleep 14

adb exec-out screencap -p > "$E/17-silhouette-chemistry-cards.png"
echo "  17-silhouette-chemistry-cards.png"

echo
echo "FAILURES: $FAILURES"
[ "$FAILURES" -eq 0 ] || exit 1
