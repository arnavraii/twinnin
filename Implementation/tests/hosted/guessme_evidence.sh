#!/usr/bin/env bash
# guessme_evidence.sh — Guess Me, the production-renderer capture (M7 · G3).
#
# The device is one participant and `partner.py` is genuinely the other, calling the
# same deployed endpoints. Nothing here simulates a counterparty: the claim being
# evidenced is that the mirror is driven by real hosted two-user state.
#
# What this harness has to get right that the earlier ones did not:
#
#   * **THE ROLE IS NOT THE HARNESS'S TO ASSUME.** The subject is assigned by the server
#     (0031) and alternates. Which of predictor and subject the device is in round one
#     is read from the ACCESSIBILITY TREE — the sentence the stage says — and every
#     capture is named for the role the stage actually stated. A harness that assumed
#     "round one is the predictor" would file a subject's frame under a predictor's
#     name the first time the server decided otherwise, and nobody would notice.
#   * **Four rounds, both chairs, both outcomes.** same / different / different / same,
#     so each role is seen with an answer that matched and one that did not.
#   * **The gesture is a real drag.** `input motionevent` holds the finger down past the
#     axis so the frame is taken MID-CARRY, then releases, and the frames are filed
#     under their evidence names only if the stage then says the choice was placed. A
#     swipe the renderer ignored must not leave a picture behind that says otherwise.
#   * **Evidence generation fails closed** (`shot`), targets are resolved by semantic
#     label, failures are counted and the script exits non-zero.
#   * **A residency refusal is retried and COUNTED, never hidden.** `partner.py` does not
#     send `x-region`, so the function guard (rule 47) may refuse it with 503
#     `region_not_pinned`. That refusal is the control working. It did nothing, so the
#     call is repeated — and the number of times it happened is printed at the end.
#   * **Nothing is deleted.** A frame that has not earned its evidence name is held
#     under an underscore-prefixed scratch name and promoted by `mv`; a refused frame
#     simply stays scratch. Files this run did not write are listed at the end, so a
#     stale capture from an earlier run cannot pass for a current one.
#
#   guessme_evidence.sh              the standard build: items 1–15
#   guessme_evidence.sh silhouette   the TWINNIN_SILHOUETTE build: item 16
#
# Synthetic accounts and fixture prompts only (rule 59). DEV only.

set -u
cd "$(dirname "$0")/../.."
set -a; . ./.env; set +a

E=hosted-evidence/m7-guessme
mkdir -p "$E"
FAILURES=0
RESIDENCY=0
DEMOTED=0
DONE=" "
touch "$E/_run-started"

ui()   { PYTHONIOENCODING=utf-8 python -I tests/hosted/device_ui.py "$@" 2>&1; }
partner(){ PYTHONIOENCODING=utf-8 python -I tests/hosted/partner.py "$@" 2>&1 | tail -1; }
motion(){ adb shell input motionevent "$1" "$2" "$3" >/dev/null 2>&1; }
setting(){ powershell -c "& adb shell settings put $1 $2 $3" >/dev/null 2>&1; }
sql()  { PYTHONIOENCODING=utf-8 python -I tests/hosted/mgmt_sql.py "$1"; }

fail() { echo "  FAILED — $*"; FAILURES=$((FAILURES+1)); }
have() { case "$DONE" in *" $1 "*) return 0;; *) return 1;; esac; }
mark() { DONE="$DONE$1 "; }

# Everything this run changes on the device or in DEV is put back, whatever happens.
restore() {
  for k in window_animation_scale transition_animation_scale animator_duration_scale; do
    setting global $k 1
  done
  setting system font_scale 1.0
  sql "update app.users set locale='en-CA' from app.profiles p
        where p.user_id = app.users.id and p.display_name <> 'Chloe'" >/dev/null
  if [ "$DEMOTED" -eq 1 ]; then
    sql "update app.prompt_sources set status='approved'
          where approved_by='m7-guessme-fixture' and status='in_review'" >/dev/null
    DEMOTED=0
  fi
}
trap restore EXIT

# A capture that cannot lie about what it shows: one tree dump, every expected label
# present, or no file.
shot() { # name  expected-label...
  local name="$1"; shift
  if ! ui assert "$@" | grep -q '^ok'; then
    echo "  REFUSED $name — not all of [$*] are on screen"
    FAILURES=$((FAILURES+1))
    return 1
  fi
  adb exec-out screencap -p > "$E/$name" 2>/dev/null
  echo "  $name"
}

# The same, and the accessibility tree beside it: what a screen reader is given.
shot_tree() {
  shot "$@" || return 1
  ui labels > "$E/${1%.png}-tree.txt"
}

absent() { # label...  — counted, like everything else
  ui absent "$@" | grep -q '^ok' || fail "[$*] should not be on screen"
}

launch() {
  # The first launch after an install is slower, and a tap on "Play" before the app is
  # in front lands on the launcher's "Play Store". A cold start whose first request is
  # lost leaves the app on its welcome screen, so the launch is tried twice — and a
  # run that still has no app in front STOPS: every later step would only fail for
  # the same reason, and a log of twenty failures with one cause hides the cause.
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

partner_do() { # accept | ready — retried past a residency refusal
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

partner_answer() { # index
  local r
  for _ in 1 2 3 4 5; do
    r=$(partner answer "$1")
    case "$r" in
      *"'accepted': True"*) echo "    partner answered: $r"; return 0;;
      *region_not_pinned*) RESIDENCY=$((RESIDENCY+1)); echo "    residency refusal on answer — retried";;
      *) echo "    partner: $r";;
    esac
    sleep 4
  done
  fail "the partner's answer was never accepted"
}

# Fresh session at Icebreaker (rule 15: there is no parameter that says otherwise).
new_session() {
  sql "update app.game_sessions set status='abandoned' where status='active'" >/dev/null
  sql "update app.game_invitations set status='withdrawn', responded_at=now() where status='pending'" >/dev/null
  launch
  ui tap "Play" >/dev/null 2>&1; sleep 6
  ui tap --under "BOB" "Guess Me. Invite" >/dev/null 2>&1 || fail "no Guess Me invite row under BOB"
  sleep 5
  partner_do accept
  partner_do ready
  # FOUND ON A DEVICE: a tap lands on a list POSITION, and the Play list moves when an
  # invitation row appears above it. One run accepted a Would You Rather session and
  # captured it as Guess Me evidence. The server is asked what it actually created.
  local game
  game=$(sql "select game_type from app.game_sessions where status='active'")
  case "$game" in
    *guess_me*) ;;
    *) fail "the session that was created is not Guess Me: $game — run stopped"; exit 1;;
  esac
  sleep 3
  enter_stage
}

enter_stage() {
  ui tap "Guess Me with Bob" >/dev/null 2>&1 || fail "no Guess Me row for the session"
  sleep 12
  # The stage states the role in its reading line. A stage that states none has not
  # finished opening, or is not on a fresh round — and every later step would then be
  # capturing something other than what its filename claims.
  for _ in 1 2 3 4; do
    [ "$(role)" = unknown ] || return 0
    sleep 5
  done
  ui labels > "$E/_no-role-tree.txt"
  fail "the stage never stated a role — tree in _no-role-tree.txt — run stopped"
  exit 1
}

# THE ROLE, AS THE STAGE STATES IT.
role() {
  local t; t=$(ui labels)
  case "$t" in
    *"You are guessing what Bob"*) echo predictor;;
    *"This one is about you"*)     echo subject;;
    *)                             echo unknown;;
  esac
}
role_sentence() {
  if [ "$1" = predictor ]; then echo "You are guessing what Bob would say"
  else echo "This one is about you. Bob is guessing your answer"; fi
}
placed_sentence() {
  if [ "$1" = predictor ]; then echo "Your guess is on Bob's side."
  else echo "Your answer is on the glass."; fi
}

place_by_tap() { ui tap "Option 1 of 2" >/dev/null 2>&1; sleep 2; }

# Re-entering a session lands on whatever that round was last doing. If the round
# was already played, that is its REVEAL — where the reading line is the outcome
# and not the role, so a capture taken there is of the wrong beat and the role
# reads as none at all. Take the next round first.
fresh_round() {
  if ui assert "Next question" | grep -q '^ok'; then next_round; fi
}
commit()       { ui tap "Leave it there" >/dev/null 2>&1; sleep 5; }
next_round()   { ui tap "Next question" >/dev/null 2>&1; sleep 11; }

# The cross-mirror drag, with the finger held so the carry itself is on record.
place_by_drag() {
  local xy x y d=0
  xy=$(ui find "Option 1 of 2" | tail -1); x=${xy% *}; y=${xy#* }
  case "$x$y" in *[!0-9]*|"") fail "option 1 has no bounds to drag from"; return 1;; esac
  motion DOWN "$x" "$y"
  while [ $d -lt 240 ]; do d=$((d+60)); motion MOVE "$x" $((y+d)); done
  adb exec-out screencap -p > "$E/_held-carrying.png" 2>/dev/null
  while [ $d -lt 560 ]; do d=$((d+40)); motion MOVE "$x" $((y+d)); done
  sleep 1
  adb exec-out screencap -p > "$E/_held-at-capture.png" 2>/dev/null
  motion UP "$x" $((y+d))
  sleep 2
  if ui assert "Your guess is on Bob's side." "Leave it there" | grep -q '^ok'; then
    mv "$E/_held-carrying.png"   "$E/03-prediction-gesture-carrying.png"
    mv "$E/_held-at-capture.png" "$E/03-prediction-gesture-at-capture.png"
    echo "  03-prediction-gesture-carrying.png"
    echo "  03-prediction-gesture-at-capture.png"
    mark gesture
  else
    # The drag did not place the choice, so the two frames show a gesture the renderer
    # did not accept. They stay under their scratch names and are evidence of nothing.
    fail "the drag did not place the prediction — the held frames were not filed"
    return 1
  fi
}

# One round, from whichever chair the server put the device in.
#   play <round-number> <level> <same|different> [partner-first]
FIRST_ROLE=""
LAST_ROLE=""
play() {
  local n="$1" level="$2" outcome="$3" order="${4:-device-first}" r idx
  r=$(role)
  if [ "$r" = unknown ]; then fail "round $n: the stage states no role"; return 1; fi
  echo "  round $n — the device is the $r; the partner will answer the $outcome option"
  [ -z "$FIRST_ROLE" ] && FIRST_ROLE=$r
  LAST_ROLE=$r
  if [ "$outcome" = same ]; then idx=0; else idx=1; fi

  if ! have "initial-$r"; then
    if [ "$r" = predictor ]; then
      shot_tree 01-predictor-initial.png "Round $n. $level." "$(role_sentence predictor)" "Option 1 of 2" "Option 2 of 2" && mark initial-predictor
    else
      shot_tree 02-subject-initial.png "Round $n. $level." "$(role_sentence subject)" "Option 1 of 2" "Option 2 of 2" && mark initial-subject
    fi
  fi
  if [ "$n" = 2 ]; then
    # Item 9. The chair has changed, and it is the server that changed it.
    [ "$r" != "$FIRST_ROLE" ] || fail "round 2 has the same role as round 1 ($r)"
    shot "09-reversed-role-round-2-as-$r.png" "Round 2. $level." "$(role_sentence "$r")"
  fi

  if [ "$order" = partner-first ]; then
    # THE PRIVACY FRAME. The partner has answered and the device has not. Nothing on
    # this stage may change because of it: same sentence, no waiting line, no reveal.
    partner_answer $idx; sleep 6
    absent "Waiting for Bob" "Next question" "chose" "guessed the same"
    shot "06b-partner-answered-first-nothing-shown-as-$r.png" "$(role_sentence "$r")" "Option 1 of 2" "Option 2 of 2"
  fi

  if [ "$r" = predictor ] && ! have gesture; then
    place_by_drag || place_by_tap
    shot 04-prediction-placed.png "$(placed_sentence predictor)" "Leave it there" "Take it back"
  else
    place_by_tap
    if [ "$r" = predictor ] && ! have accessible; then
      # Item 15. Placed by activating the option's own node — no drag — and about to
      # be committed through the same single answer call the drag reaches.
      shot_tree 15-accessible-no-drag.png "$(placed_sentence predictor)" ", chosen" "Leave it there" "Take it back" && mark accessible
    fi
    if [ "$r" = subject ] && ! have subject-placed; then
      shot_tree 05-subject-answer-placed.png "$(placed_sentence subject)" ", chosen" "Leave it there" "Take it back" && mark subject-placed
    fi
  fi

  commit
  if [ "$order" != partner-first ]; then
    if [ "$r" = predictor ] && ! have predictor-waiting; then
      shot_tree 04b-prediction-committed-waiting.png "Your guess is on Bob's side. Waiting for Bob." && mark predictor-waiting
    fi
    if [ "$r" = subject ] && ! have subject-waiting; then
      shot_tree 06-subject-committed-waiting.png "Your answer is on the glass. Waiting for Bob." && mark subject-waiting
    fi
    partner_answer $idx
  fi
  sleep 10
}

# The reveal, named for what the SERVER'S two keys made it.
reveal_shot() { # prefix outcome role
  local prefix="$1" outcome="$2" r="$3"
  if [ "$outcome" = same ]; then
    if [ "$r" = predictor ]; then
      shot_tree "$prefix-accurate-reveal-as-predictor.png" "You guessed" "Bob chose the same." "Next question"
    else
      shot_tree "$prefix-accurate-reveal-as-subject.png" "You chose" "Bob guessed the same." "Next question"
    fi
  else
    absent "the same"
    if [ "$r" = predictor ]; then
      shot_tree "$prefix-inaccurate-reveal-as-predictor.png" "You guessed" "Bob chose" "Next question"
    else
      shot_tree "$prefix-inaccurate-reveal-as-subject.png" "You chose" "Bob guessed" "Next question"
    fi
  fi
}

main() {
  echo "Guess Me — production renderer evidence"
  echo

  echo "§1  a fresh session at Icebreaker — four rounds, both chairs, both outcomes"
  new_session
  shot 10-icebreaker.png "Round 1. Icebreaker." "Option 1 of 2"
  play 1 Icebreaker same;                    reveal_shot 07 same "$LAST_ROLE";      next_round
  play 2 Icebreaker different;               reveal_shot 08 different "$LAST_ROLE"; next_round
  play 3 Icebreaker different partner-first; reveal_shot 08 different "$LAST_ROLE"; next_round
  play 4 Icebreaker same;                    reveal_shot 07 same "$LAST_ROLE"
  for item in initial-predictor initial-subject gesture predictor-waiting \
              subject-placed subject-waiting accessible; do
    have "$item" || fail "'$item' was never captured"
  done

  echo
  echo "§2  higher intensity — raised by the server, never asked for by the client"
  sql "update app.game_sessions set intensity_level='flirty' where status='active'" >/dev/null
  next_round
  local r; r=$(role)
  shot "11-higher-intensity-flirty-as-$r.png" "Round 5. Flirty." "$(role_sentence "$r")"
  play 5 Flirty same; reveal_shot 11b-flirty same "$LAST_ROLE"

  echo
  echo "§3  reduced motion — the relationship without the travel"
  for k in window_animation_scale transition_animation_scale animator_duration_scale; do
    setting global $k 0
  done
  sleep 2; launch; ui tap "Play" >/dev/null 2>&1; sleep 6
  enter_stage
  fresh_round
  r=$(role)
  [ "$r" = unknown ] && fail "reduced motion: the stage states no role"
  place_by_tap
  shot "12-reduced-motion-placed-as-$r.png" "$(placed_sentence "$r")" "Leave it there"
  commit; partner_answer 1; sleep 9
  reveal_shot 12-reduced-motion different "$r"
  for k in window_animation_scale transition_animation_scale animator_duration_scale; do
    setting global $k 1
  done
  sleep 3

  echo
  echo "§4  fr-CA — both participants, so the round is constructed for fr-CA"
  sql "update app.users set locale='fr-CA' where id in (
         select user_lo from app.game_sessions where status='active'
         union select user_hi from app.game_sessions where status='active')" >/dev/null
  launch; ui tap "Play" >/dev/null 2>&1; sleep 6
  enter_stage
  fresh_round
  # Fail closed on the thing that matters: the prompt on the glass is the fr-CA
  # rendering of the round the server has open, compared as text, not eyeballed.
  ui labels > "$E/_fr-tree.txt"
  sql "select pr.prompt_text from app.game_rounds gr
         join app.game_sessions gs on gs.id = gr.session_id and gs.status = 'active'
         join app.prompt_renderings pr on pr.source_id = gr.source_id
          and pr.source_version = gr.source_version and pr.locale = 'fr-CA'
        order by gr.round_index desc limit 1" > "$E/_fr-open-round.json"
  if PYTHONIOENCODING=utf-8 python -I tests/hosted/mgmt_sql.py --text-in-tree \
        "$E/_fr-open-round.json" "$E/_fr-tree.txt"; then
    adb exec-out screencap -p > "$E/14-fr-ca.png" 2>/dev/null; echo "  14-fr-ca.png"
    mv "$E/_fr-tree.txt" "$E/14-fr-ca-tree.txt"
  else
    fail "the open round's fr-CA prompt is not what the stage shows"
  fi
  sql "update app.users set locale='en-CA' from app.profiles p
        where p.user_id = app.users.id and p.display_name <> 'Chloe'" >/dev/null

  echo
  echo "§5  180% text, with options at the authoring budget"
  # The round's source is drawn at random, so the one fixture written near the
  # 32-character option budget is made the only servable one for the moment the round
  # is constructed, and the rest are put straight back. `in_review` is not servable;
  # nothing is retired or deleted, and `restore` repeats the undo if this is cut short.
  local before
  before=$(sql "select count(*) as n from app.prompt_sources where approved_by='m7-guessme-fixture' and status='in_review'")
  if [ "$before" != '[{"n":0}]' ]; then
    fail "fixture rows are already in_review ($before) — not touching the catalogue"
  else
    DEMOTED=1
    sql "update app.prompt_sources s set status='in_review'
          where approved_by='m7-guessme-fixture' and status='approved'
            and not exists (select 1 from app.prompt_renderings r
                             where r.source_id = s.id and r.prompt_text like 'After a long week%')" >/dev/null
    new_session
    sql "update app.prompt_sources set status='approved'
          where approved_by='m7-guessme-fixture' and status='in_review'" >/dev/null
    DEMOTED=0
    setting system font_scale 1.8
    sleep 8
    r=$(role)
    shot "13-text-180-choosing-as-$r.png" "After a long week" "A quiet night in, just the two" "A big night out with everyone"
    place_by_tap
    shot "13-text-180-placed-as-$r.png" "$(placed_sentence "$r")" "Leave it there" "Take it back"
    commit; partner_answer 1; sleep 10
    reveal_shot 13-text-180 different "$r"
    setting system font_scale 1.0
    sleep 4
  fi
  local after
  after=$(sql "select count(*) as n from app.prompt_sources where approved_by='m7-guessme-fixture' and status='approved'")
  [ "$after" = '[{"n":11}]' ] || fail "the fixture set was not restored: $after"
  echo "    fixtures servable again: $after"
}

# Item 16. Run after installing a build made with --dart-define=TWINNIN_SILHOUETTE=true.
silhouette() {
  echo "Guess Me — the monochrome, text-removed silhouette"
  new_session
  local r; r=$(role)
  # The text is not painted in this build but the stage still states what it is, so the
  # capture is tied to Guess Me and to a role rather than to "some dark screen".
  local choosing="16-silhouette-guess-me-choosing-as-$r.png"
  shot "$choosing" "$(role_sentence "$r")" "Option 1 of 2" "Option 2 of 2" || choosing=""
  place_by_tap
  shot "16-silhouette-guess-me-placed-as-$r.png" "$(placed_sentence "$r")" "Leave it there"
  if [ -n "$choosing" ] && python -I tests/hosted/silhouette_pair.py \
        hosted-evidence/m7-wyr-final/12-silhouette.png "$E/$choosing" \
        "$E/16-silhouette-beside-would-you-rather.png"; then
    echo "  16-silhouette-beside-would-you-rather.png"
  else
    fail "the side-by-side was not produced (missing capture, or a capture that is not monochrome)"
  fi
}

case "${1:-all}" in
  all)        main;;
  silhouette) silhouette;;
  *)          echo "usage: $0 [all|silhouette]"; exit 2;;
esac

echo
echo "----------------------------------------------------------------"
echo "in $E but not written by this run (earlier runs, or scratch):"
find "$E" -type f ! -newer "$E/_run-started" ! -name '_run-started' | sed 's/^/    /'
echo "captures in $E   FAILURES: $FAILURES   residency refusals retried: $RESIDENCY"
[ "$FAILURES" -eq 0 ] || exit 1
