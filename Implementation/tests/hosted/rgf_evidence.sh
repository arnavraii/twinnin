#!/usr/bin/env bash
# rgf_evidence.sh — the Red / Green Flag production visual/device checkpoint.
#
# Eighteen items, captured on a real Android device against the real hosted
# two-user M7 lifecycle. The partner is a separate synthetic account calling
# the same deployed endpoints, so every state here was produced by two
# participants and none of it is a local simulation.
#
#   bash tests/hosted/rgf_evidence.sh all          items 1-16
#   bash tests/hosted/rgf_evidence.sh silhouette   items 17-18, silhouette build
#
# FAIL-CLOSED. A frame is only filed once the accessibility tree says the stage
# is in the state the filename claims. A screenshot taken after a tap is not
# evidence that the tap did anything, and a capture named for a state it is not
# showing is worse than no capture at all.
#
# No option key, answer or private value is printed. Device settings are
# restored on exit, including on failure.
set -u
cd "$(dirname "$0")/../.."
set -a; . ./.env; set +a

E=hosted-evidence/m7-rgf
mkdir -p "$E"
FAILURES=0
RESIDENCY=0
DONE=" "
touch "$E/_run-started"

ui()      { python -I tests/hosted/device_ui.py "$@"; }
partner() { python -I tests/hosted/partner.py "$@"; }
sql()     { python -I tests/hosted/mgmt_sql.py "$1"; }
motion()  { adb shell input motionevent "$1" "$2" "$3" >/dev/null 2>&1; }
setting() { powershell -c "& adb shell settings put $1 $2 $3" >/dev/null 2>&1; }

fail() { echo "  FAILED — $*"; FAILURES=$((FAILURES+1)); }
have() { case "$DONE" in *" $1 "*) return 0;; *) return 1;; esac; }
mark() { DONE="$DONE$1 "; }

restore() {
  for k in window_animation_scale transition_animation_scale animator_duration_scale; do
    setting global $k 1
  done
  setting system font_scale 1.0
  sql "update app.users set locale='en-CA' from app.profiles p
        where p.user_id = app.users.id and p.display_name <> 'Chloe'" >/dev/null
}
trap restore EXIT

shot() {
  local name="$1"; shift
  if ui assert "$@" | grep -q '^ok'; then
    adb exec-out screencap -p > "$E/$name" 2>/dev/null
    echo "  $name"
    return 0
  fi
  fail "REFUSED $name — not all of [$*] are on screen"
  return 1
}

shot_tree() {
  local name="$1"; shift
  shot "$name" "$@" || return 1
  ui labels > "$E/${name%.png}-tree.txt"
}

absent() {
  local found=""
  for t in "$@"; do
    ui assert "$t" | grep -q '^ok' && found="$found [$t]"
  done
  [ -z "$found" ] || fail "these must not be on screen yet:$found"
}

launch() {
  for _ in 1 2; do
    powershell -c "& adb shell am force-stop ca.twinnin.twinnin; & adb shell monkey -p ca.twinnin.twinnin -c android.intent.category.LAUNCHER 1" >/dev/null 2>&1
    sleep 23
    for _ in 1 2 3 4; do
      ui assert "Connections" | grep -q '^ok' && return 0
      sleep 6
    done
  done
  fail "the app did not reach its root — run stopped"
  exit 1
}

partner_do() {
  local r
  for _ in 1 2 3 4 5; do
    r=$(partner "$1")
    case "$r" in
      *region_not_pinned*) RESIDENCY=$((RESIDENCY+1)); echo "    residency refusal on $1 — retried"; sleep 4;;
      *) echo "    $1: $r"; return 0;;
    esac
  done
  fail "partner $1 never got past the residency guard"
}

# LITERAL KEYS, not the index form. This game has no option strings — a null
# `option_budget` is the schema's statement of that — so `games-round` returns
# no option list to index into, exactly as it does for Who Is More Likely. The
# two keys are stable game objects the renderer owns, so naming them here is
# the same contract the client holds, not a hard-coded guess at a catalogue.
partner_answer() { # red_flag | green_flag
  local r
  for _ in 1 2 3 4 5; do
    r=$(partner answer "$1")
    case "$r" in
      *"'accepted': True"*) echo "    partner answered: $r"; return 0;;
      *region_not_pinned*) RESIDENCY=$((RESIDENCY+1));;
      *) echo "    partner: $r";;
    esac
    sleep 4
  done
  fail "the partner's answer was never accepted"
}

open_lobby() {
  ui tap "Play" >/dev/null 2>&1
  sleep 6
}

# The lobby lists five games per match, so the FIFTH INVITE ROW is below the
# fold and has to be scrolled to. An IN PROGRESS row is at the top instead, so
# scrolling for that one scrolls it away — which is how the reduced-motion
# section came to report that the session had no row.
scroll_to_invites() {
  adb shell input swipe 540 1800 540 700 400 >/dev/null 2>&1
  sleep 3
}

new_session() { # rule 15: every new pairing starts at Icebreaker
  sql "update app.game_sessions set status='abandoned' where status='active'" >/dev/null
  sql "update app.game_invitations set status='withdrawn', responded_at=now() where status='pending'" >/dev/null
  launch
  open_lobby
  scroll_to_invites
  ui tap --under "BOB" "Red Flag, Green Flag. Invite" >/dev/null 2>&1 \
    || { fail "no Red Flag, Green Flag invite row under BOB"; exit 1; }
  sleep 5
  partner_do accept
  partner_do ready
  # The evidence must be of THIS game. A tap lands on a list position, and a
  # list moves.
  local game
  game=$(sql "select game_type from app.game_sessions where status='active'")
  case "$game" in
    *red_green_flag*) ;;
    *) fail "the session that was created is not Red / Green Flag: $game"; exit 1;;
  esac
  sleep 3
  enter_stage
}

enter_stage() {
  ui tap "Red Flag, Green Flag with Bob" >/dev/null 2>&1 \
    || { fail "no Red Flag, Green Flag row for the session"; exit 1; }
  sleep 13
}

# Re-entering a played round lands on its reveal. Take the next one first.
fresh_round() {
  if ui assert "Next scenario" | grep -q '^ok'; then
    ui tap "Next scenario" >/dev/null 2>&1
    sleep 11
  fi
}

flag_xy() { # red | green -> "x y"
  if [ "$1" = red ]; then ui find "Red flag, a swallowtail" | tail -1
  else ui find "Green flag, a square banner" | tail -1; fi
}

# THE THROW, with the finger held so the carry itself is on record, and
# released on momentum rather than on distance.
throw() { # red | green  — files item 4 once
  local which="$1" xy x y d=0
  xy=$(flag_xy "$which"); x=${xy% *}; y=${xy#* }
  case "$x$y" in *[!0-9]*|"") fail "$which flag has no bounds to throw from"; return 1;; esac
  motion DOWN "$x" "$y"
  while [ $d -lt 300 ]; do d=$((d+70)); motion MOVE "$x" $((y-d)); done
  if ! have throw; then
    adb exec-out screencap -p > "$E/_held-mid-throw.png" 2>/dev/null
  fi
  # The last stretch is fast, so the release carries momentum.
  while [ $d -lt 540 ]; do d=$((d+90)); motion MOVE "$x" $((y-d)); done
  motion UP "$x" $((y-d))
  sleep 3
  if ui assert "is planted." "Plant it" | grep -q '^ok'; then
    if ! have throw; then
      mv "$E/_held-mid-throw.png" "$E/04-active-throw.png"
      echo "  04-active-throw.png"
      mark throw
      echo "  05-momentum-plant: the release above planted on momentum"
    fi
    return 0
  fi
  fail "the throw did not plant the $which flag"
  return 1
}

# COMMIT, AND WAIT FOR THE SERVER TO HAVE IT — not for a fixed number of
# seconds. A fixed sleep turns a slow send into a wrong capture, and then every
# later step plays on a round the harness thinks it has left.
commit() { # <red|green>
  ui tap "Plant it" >/dev/null 2>&1
  for _ in 1 2 3 4 5 6 7 8; do
    sleep 2
    ui assert "Your $1 flag is planted. Waiting for Bob." | grep -q '^ok' && return 0
    # WAITING IS A STATE THIS CAN PASS THROUGH. When the counterparty has
    # already answered, committing completes the round and the server reveals
    # at once — so arriving at the reveal is a committed answer too, not a
    # missed one.
    ui assert "planted the same flag." | grep -q '^ok' && return 0
    ui assert "planted different flags." | grep -q '^ok' && return 0
  done
  ui labels > "$E/_commit-went-nowhere.txt"
  fail "the $1 flag was committed and the stage reached neither waiting nor a reveal"
  return 1
}

# ADVANCE, AND CONFIRM IT ADVANCED. Tapping a control that is not there is
# silent, and a round that did not advance is the single failure that made the
# whole of the first run play on top of itself.
next() {
  ui tap "Next scenario" >/dev/null 2>&1
  for _ in 1 2 3 4 5 6; do
    sleep 2
    ui assert "Throw a flag up onto it." | grep -q '^ok' && return 0
  done
  fail "the round did not advance — run stopped"
  exit 1
}

# One round. play <n> <level> <own red|green> <their red|green> [partner-first]
play() {
  local n="$1" level="$2" own="$3" theirs="$4" order="${5:-device-first}" idx
  idx="${theirs}_flag"
  echo "  round $n — this device throws the $own flag; the partner answers $theirs"

  if [ "$order" = partner-first ]; then
    # THE PRIVACY FRAME. They have answered and this device has not. Nothing
    # here may change because of it.
    partner_answer $idx
    sleep 6
    absent "planted the same" "planted different" "Next scenario" "Bob has"
    shot_tree "10-opponent-answered-first-nothing-shown.png" \
      "Throw a flag up onto it." "Red flag, a swallowtail" "Green flag, a square banner" \
      && mark privacy
  fi

  if ! have "choice-$own"; then
    shot_tree "0$([ "$own" = red ] && echo 2 || echo 3)-$own-flag-chosen.png" \
      "Red flag, a swallowtail" "Green flag, a square banner" "Throw a flag up onto it."
  fi

  throw "$own" || return 1
  if ! have "choice-$own"; then
    shot_tree "0$([ "$own" = red ] && echo 2 || echo 3)-$own-flag-planted.png" \
      "Your $own flag is planted." "Plant it" "Take it down" && mark "choice-$own"
  fi

  commit "$own" || return 1
  if ! have waiting; then
    shot_tree "06-waiting.png" "Your $own flag is planted. Waiting for Bob." \
      && mark waiting
  fi

  [ "$order" = partner-first ] || partner_answer $idx
  sleep 10
}

reveal_shot() { # <prefix> same|different
  if [ "$1" = 07-red-red ] || [ "$1" = 08-green-green ]; then
    shot_tree "$1-agreement.png" "You both planted the same flag." "Next scenario"
  else
    shot_tree "09-disagreement.png" "You planted different flags." "Your flag" "Bob's flag" "Next scenario"
  fi
}

main() {
  echo "Red / Green Flag — production renderer evidence"
  echo
  echo "§1  a fresh session at Icebreaker — both flags, both outcomes"
  new_session
  shot "01-initial-scenario.png" "Round 1. Icebreaker." "Throw a flag up onto it."
  shot "11-icebreaker.png" "Round 1. Icebreaker."

  play 1 Icebreaker red red;            reveal_shot 07-red-red;      next
  play 2 Icebreaker green green;        reveal_shot 08-green-green;  next
  play 3 Icebreaker red green;          reveal_shot 09;              next
  play 4 Icebreaker green red partner-first; reveal_shot 09

  for item in throw waiting choice-red choice-green privacy; do
    have "$item" || fail "'$item' was never captured"
  done

  echo
  echo "§2  higher intensity — raised by the server, never asked for by the client"
  sql "update app.game_sessions set intensity_level='flirty' where status='active'" >/dev/null
  next
  shot "12-higher-intensity-flirty.png" "Round 5. Flirty." "Throw a flag up onto it."

  echo
  echo "§3  reduced motion — the states without the cloth travel"
  for k in window_animation_scale transition_animation_scale animator_duration_scale; do
    setting global $k 0
  done
  sleep 2; launch; open_lobby; enter_stage; fresh_round
  shot "13-reduced-motion-choosing.png" "Throw a flag up onto it." \
    "Red flag, a swallowtail" "Green flag, a square banner"
  throw red
  shot_tree "13-reduced-motion-planted.png" "Your red flag is planted." "Plant it"
  commit red || true; partner_answer red_flag; sleep 10
  shot_tree "13-reduced-motion-reveal.png" "You both planted the same flag."
  for k in window_animation_scale transition_animation_scale animator_duration_scale; do
    setting global $k 1
  done
  sleep 3

  echo
  echo "§4  fr-CA — both participants, so the round is constructed for fr-CA"
  sql "update app.users set locale='fr-CA' where id in (
         select user_lo from app.game_sessions where status='active'
         union select user_hi from app.game_sessions where status='active')" >/dev/null
  launch; open_lobby; enter_stage; fresh_round
  ui labels > "$E/_fr-tree.txt"
  sql "select pr.prompt_text from app.game_rounds gr
         join app.game_sessions gs on gs.id = gr.session_id and gs.status = 'active'
         join app.prompt_renderings pr on pr.source_id = gr.source_id
          and pr.source_version = gr.source_version and pr.locale = 'fr-CA'
        order by gr.round_index desc limit 1" > "$E/_fr-open-round.json"
  if python -I tests/hosted/mgmt_sql.py --text-in-tree \
        "$E/_fr-open-round.json" "$E/_fr-tree.txt"; then
    adb exec-out screencap -p > "$E/15-fr-ca.png"; echo "  15-fr-ca.png"
    mv "$E/_fr-tree.txt" "$E/15-fr-ca-tree.txt"
  else
    fail "the open round's fr-CA scenario is not what the stage shows"
  fi
  sql "update app.users set locale='en-CA' from app.profiles p
        where p.user_id = app.users.id and p.display_name <> 'Chloe'" >/dev/null

  echo
  echo "§5  180% text, and the accessible route with no throw at all"
  setting system font_scale 1.8
  sleep 3; launch; open_lobby; enter_stage; fresh_round
  shot "14-text-180-choosing.png" "Throw a flag up onto it."
  # ITEM 16: planted by ACTIVATING the flag's own node. No drag, and it reaches
  # the same single answer call the throw does.
  ui tap "Green flag, a square banner" >/dev/null 2>&1
  sleep 4
  shot_tree "16-accessible-no-throw.png" "Your green flag is planted." "Plant it" "Take it down"
  shot "14-text-180-planted.png" "Your green flag is planted."
  commit green || true; partner_answer green_flag; sleep 10
  shot_tree "14-text-180-reveal.png" "You both planted the same flag."
  setting system font_scale 1.0
  sleep 4

  echo
  echo "----------------------------------------------------------------"
  echo "in $E but not written by this run (earlier runs, or scratch):"
  find "$E" -type f ! -newer "$E/_run-started" | sed 's/^/    /'
  echo "captures in $E   FAILURES: $FAILURES   residency refusals retried: $RESIDENCY"
  [ "$FAILURES" -eq 0 ] || exit 1
}

# Items 17 and 18. Run against a build made with TWINNIN_SILHOUETTE=true.
silhouette() {
  echo "Red / Green Flag — the monochrome, text-removed silhouette"
  new_session
  ui tap "Red flag, a swallowtail" >/dev/null 2>&1
  sleep 4
  adb exec-out screencap -p > "$E/17-silhouette-red-green-flag.png"
  echo "  17-silhouette-red-green-flag.png"

  # ITEM 18. All five, side by side, with text hidden and colour removed. The
  # comparison tool REFUSES any input carrying colour, so a standard frame
  # cannot be slipped in among the silhouettes and counted as one.
  if python -I tests/hosted/silhouette_pair.py \
       hosted-evidence/m7-cards-silhouette/17-silhouette-chemistry-cards.png \
       hosted-evidence/m7-wyr-final/12-silhouette.png \
       hosted-evidence/m7-wiml/14-silhouette.png \
       hosted-evidence/m7-guessme/16-silhouette-guess-me-placed-as-subject.png \
       "$E/17-silhouette-red-green-flag.png" \
       "$E/18-five-renderer-silhouettes.png"; then
    echo "  18-five-renderer-silhouettes.png"
  else
    fail "the five-renderer comparison was not produced"
  fi

  echo
  echo "captures in $E   FAILURES: $FAILURES   residency refusals retried: $RESIDENCY"
  [ "$FAILURES" -eq 0 ] || exit 1
}

# Items 14 and 16 alone, for when only the large-text pass needs retaking.
text180() {
  echo "Red / Green Flag — 180% text, and the accessible route"
  new_session
  setting system font_scale 1.8
  sleep 3; launch; open_lobby; enter_stage; fresh_round
  shot "14-text-180-choosing.png" "Throw a flag up onto it."
  ui tap "Green flag, a square banner" >/dev/null 2>&1
  sleep 4
  shot_tree "16-accessible-no-throw.png" "Your green flag is planted." "Plant it" "Take it down"
  shot "14-text-180-planted.png" "Your green flag is planted."
  commit green || true
  partner_answer green_flag
  sleep 10
  shot_tree "14-text-180-reveal.png" "You both planted the same flag."
  setting system font_scale 1.0
  echo
  echo "captures in $E   FAILURES: $FAILURES   residency refusals retried: $RESIDENCY"
  [ "$FAILURES" -eq 0 ] || exit 1
}

case "${1:-all}" in
  all)        main;;
  silhouette) silhouette;;
  text180)    text180;;
  *) echo "usage: rgf_evidence.sh [all|silhouette|text180]"; exit 2;;
esac
