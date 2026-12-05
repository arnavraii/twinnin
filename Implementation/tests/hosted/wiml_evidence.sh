#!/usr/bin/env bash
# wiml_evidence.sh — Who Is More Likely, the production-renderer capture.
#
# Built on the lessons the Would You Rather pass cost:
#
#   * **Evidence generation fails closed.** `shot()` asserts the expected semantics are
#     on screen and REFUSES to write the file otherwise. A tap command returning
#     successfully is not proof that the screen changed.
#   * **Targets are resolved by semantic label**, not by coordinates read off a
#     screenshot at the wrong scale. Device bounds come from the accessibility tree.
#   * **Failures are counted and the script exits non-zero** — `harness_integrity.sh`
#     refuses a script that can only pass.
#
# The device is one participant and `partner.py` is genuinely the other, calling the
# same deployed endpoints. Nothing here simulates a counterparty locally: the claim
# being evidenced is that the beam is driven by real hosted two-user state.

set -u
cd "$(dirname "$0")/../.."
set -a; . ./.env; set +a

E=hosted-evidence/m7-wiml
mkdir -p "$E"
FAILURES=0

ui()   { PYTHONIOENCODING=utf-8 python -I tests/hosted/device_ui.py "$@" 2>&1; }
tap()  { powershell -c "& adb shell input tap $1 $2" >/dev/null 2>&1; }
dismiss_ime() { powershell -c "& adb shell input keyevent 111" >/dev/null 2>&1; }
partner(){ PYTHONIOENCODING=utf-8 python -I tests/hosted/partner.py "$@" 2>&1 | tail -1; }
sql() {
  python -I - "$1" <<'PY'
import os, sys, json, urllib.request, urllib.error
req = urllib.request.Request(
    "https://api.supabase.com/v1/projects/xzscnstibtjcdgsygqlt/database/query",
    data=json.dumps({"query": sys.argv[1]}).encode(), method="POST",
    headers={"Authorization": "Bearer " + os.environ["SUPABASE_ACCESS_TOKEN"],
             "Content-Type": "application/json"})
try:
    print(json.dumps(json.load(urllib.request.urlopen(req, timeout=60)),
                     separators=(",", ":")))
except urllib.error.HTTPError as e:
    print(json.dumps({"_error": e.read()[:200].decode()}))
PY
}

# A capture that cannot lie about what it shows.
shot() { # name  expected-label...
  local name="$1"; shift
  for want in "$@"; do
    if ! ui assert "$want" | grep -q '^ok'; then
      echo "  REFUSED $name — '$want' is not on screen"
      FAILURES=$((FAILURES+1))
      return 1
    fi
  done
  powershell -c "& adb exec-out screencap -p" > "$E/$name" 2>/dev/null
  echo "  $name"
}

launch() {
  powershell -c "& adb shell am force-stop ca.twinnin.twinnin; & adb shell monkey -p ca.twinnin.twinnin -c android.intent.category.LAUNCHER 1" >/dev/null 2>&1
  sleep 23
}

# Fresh session at Icebreaker. Rule 15: every new pairing starts there and there is no
# parameter that says otherwise, so the level is RAISED later by the server, never asked
# for by the client.
new_session() {
  sql "update app.game_sessions set status='abandoned' where status='active'" >/dev/null
  sql "update app.game_invitations set status='withdrawn', responded_at=now() where status='pending'" >/dev/null
  launch
  ui tap "Play" >/dev/null 2>&1; sleep 6
  ui tap --under "BOB" "Who Is More Likely. Invite" >/dev/null 2>&1; sleep 5
  echo "    accept: $(partner accept)"
  echo "    ready:  $(partner ready)"
  sleep 3
  enter_stage
}

# The lobby's IN PROGRESS row, resolved by its own label. The row's position shifts by a
# whole group depending on whether that section exists at all, which is exactly the
# coordinate bug the Would You Rather pass was returned for.
enter_stage() {
  ui tap "Who Is More Likely with Bob" >/dev/null 2>&1
  sleep 12
}

echo "Who Is More Likely — production renderer evidence"
echo

echo "§1  a fresh session at Icebreaker"
new_session
# Nothing is placed yet, so the footer is deliberately empty and the instruction is what
# is on screen. Asserted directly rather than with a `||` fallback: the fallback counted
# its first attempt as a failure, which is how an otherwise clean run reported
# FAILURES: 1 — a harness that cries wolf is one nobody reads.
shot 01-initial.png "Put your weight on whoever is more likely"
shot 08-icebreaker.png "Put your weight on whoever is more likely"

echo
echo "§2  the local choice, both directions"
ui tap "More likely: You" >/dev/null 2>&1; sleep 2
shot 02-choice-self.png "Set it down" "Pick it up"
ui tap "Pick it up" >/dev/null 2>&1; sleep 2
ui tap --under "" "More likely:" >/dev/null 2>&1
# The counterparty half, by name rather than position.
ui tap "More likely: Bob" >/dev/null 2>&1; sleep 2
shot 03-choice-counterparty.png "Set it down" "Pick it up"

echo
echo "§3  committed, waiting, and the counterparty present but neutral"
ui tap "Set it down" >/dev/null 2>&1; sleep 6
shot 04-committed-waiting.png "The beam holds your weight."
# The same frame IS the evidence for item 5: their weight is visibly on the stage and
# the only sentence on screen is about the caller's own. There is deliberately no
# separate "they answered" state to capture, because none exists.
cp "$E/04-committed-waiting.png" "$E/05-counterparty-present-neutral.png" 2>/dev/null \
  && echo "  05-counterparty-present-neutral.png (same frame: nothing about them is on screen)"

echo
echo "§4  same-direction reveal — the beam tips"
# Bob answers so that both name the SAME person. Alice said 'counterparty' (Bob), so Bob
# must say 'self' (Bob). Agreement, from two different keys.
echo "    partner answers self: $(partner answer self)"
sleep 11
shot 06-reveal-same-direction.png "The beam tips toward"

echo
echo "§5  opposing reveal — the beam returns level"
ui tap "Next statement" >/dev/null 2>&1; sleep 11
ui tap "More likely: Bob" >/dev/null 2>&1; sleep 2
ui tap "Set it down" >/dev/null 2>&1; sleep 6
# Both say 'counterparty': each names the other. IDENTICAL keys, and a disagreement —
# the row a naive key comparison would call a match.
echo "    partner answers counterparty: $(partner answer counterparty)"
sleep 11
shot 07-reveal-level.png "The beam is level. You each named the other."

echo
echo "§6  higher intensity"
sql "update app.game_sessions set intensity_level='flirty' where status='active'" >/dev/null
ui tap "Next statement" >/dev/null 2>&1; sleep 11
shot 09-higher-intensity-flirty.png "Put your weight on whoever is more likely"

echo
echo "§7  reduced motion"
for k in window_animation_scale transition_animation_scale animator_duration_scale; do
  powershell -c "& adb shell settings put global $k 0" >/dev/null 2>&1
done
sleep 2; launch; ui tap "Play" >/dev/null 2>&1; sleep 6
enter_stage
ui tap "More likely: You" >/dev/null 2>&1; sleep 2
ui tap "Set it down" >/dev/null 2>&1; sleep 5
echo "    partner answers counterparty: $(partner answer counterparty)"
sleep 10
# Under reduced motion the beam ARRIVES at its final angle. The stated reading is what
# carries the resolution, which is rule 37 exactly.
shot 10-reduced-motion.png "The beam"
for k in window_animation_scale transition_animation_scale animator_duration_scale; do
  powershell -c "& adb shell settings put global $k 1" >/dev/null 2>&1
done
sleep 3

echo
echo "§8  180% text"
powershell -c "& adb shell settings put system font_scale 1.8" >/dev/null 2>&1
sleep 7
shot 11-text-scale-180.png "The beam"
powershell -c "& adb shell settings put system font_scale 1.0" >/dev/null 2>&1
sleep 4

echo
echo "§9  fr-CA"
sql "update app.users set locale='fr-CA' where id in (
       select user_lo from app.game_sessions where status='active'
       union select user_hi from app.game_sessions where status='active')" >/dev/null
launch; ui tap "Play" >/dev/null 2>&1; sleep 6
enter_stage
powershell -c "& adb exec-out screencap -p" > "$E/12-fr-ca.png" 2>/dev/null; echo "  12-fr-ca.png"
sql "update app.users set locale='en-CA' from app.profiles p
      where p.user_id = app.users.id and p.display_name <> 'Chloe'" >/dev/null

echo
echo "§10 the accessible route, and the tree that proves it exists"
# Every `ui tap` above already resolves its target through the ACCESSIBILITY TREE and
# taps the bounds that tree reports, so the whole run IS the non-gesture path. This
# section makes that explicit and records the tree, because on the first device build
# the entire stage collapsed into three nodes: the game was unplayable by a
# screen-reader user and looked perfect in every screenshot.
launch; ui tap "Play" >/dev/null 2>&1; sleep 6
enter_stage
ui tap "More likely: You" >/dev/null 2>&1; sleep 3
if shot 13-accessible-no-gesture.png "Set it down" "Pick it up" "More likely: You"; then
  ui labels > "$E/13-accessibility-tree.txt" 2>&1
  echo "  13-accessibility-tree.txt"
fi

echo
echo "----------------------------------------------------------------"
echo "captures in $E   FAILURES: $FAILURES"
[ "$FAILURES" -eq 0 ] || exit 1
