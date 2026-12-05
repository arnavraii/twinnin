#!/usr/bin/env bash
# Would You Rather — renderer evidence capture, hardened.
#
# Three captures in this milestone were wrong because adb reports success for a
# tap that lands anywhere, including nowhere. Two were DISPLAYED coordinates
# (the 900x2000 screenshot) used as DEVICE coordinates (the 1080x2400 screen);
# one was a tap issued before the screen existed. In every case a screenshot was
# taken and filed as evidence of a state the app was never in.
#
# So this harness does three things differently:
#   * controls are resolved by their SEMANTIC LABEL through device_ui.py, so the
#     harness acts on the same thing an accessible user acts on and no scale
#     factor is involved at all;
#   * the named device constants below are kept, and CHECKED against the
#     resolved bounds -- a drifted constant fails loudly instead of mistapping;
#   * shot() ASSERTS the expected state and refuses to write the file otherwise.
#     A refusal is the point: a missing capture is recoverable, a mislabelled one
#     is not.
#
# This harness never touches production UI to make itself easier to drive.
set -u
cd "$(dirname "$0")/../.."
set -a; . ./.env; set +a
E=hosted-evidence/m7-wyr-final
mkdir -p "$E"

# Device coordinates, 1080x2400. Each is verified against the live semantics
# tree by check_constants() before anything is captured.
PLAY_TAB_X=405;  PLAY_TAB_Y=2195
SESSION_X=540;   SESSION_Y=736
LEFT_X=270;      RIGHT_X=810;   HALF_Y=1702
CHOOSE_AGAIN_X=355; LOCK_X=721; NEXT_X=539; CTRL_Y=2212

probe(){ python -I tests/hosted/device_ui.py "$@"; }
partner(){ PYTHONIOENCODING=utf-8 python -I tests/hosted/partner.py "$@" 2>&1 | tail -1; }
sql(){ docker run --rm -i -e PGCLIENTENCODING=UTF8 postgres:15 psql -qtA "$SUPABASE_DB_URL" -c "$1" 2>&1 | tail -1; }

# Counted rather than `set -e`: a capture run reports many checks and must not
# stop at the first refusal. But it must not finish quietly either -- a harness
# that returns 0 after refusing to write an evidence file is the same silence
# that let three wrong captures be filed in the first place.
FAILURES=0
shot(){ # shot <file> <expected semantics...>
  local f="$1"; shift
  if probe assert "$@" >/dev/null; then
    powershell -c "& adb exec-out screencap -p" > "$E/$f" 2>/dev/null
    echo "  captured $f  (asserted: $*)"
  else
    echo "  REFUSED $f -- expected state not on screen: $*"
    probe labels
    FAILURES=$((FAILURES + 1))
  fi
}

# Every constant above is checked against the live bounds. The footer pair is
# checked with a choice active, because that is when those two controls exist --
# and because "Choose again" at the DISPLAYED x of 601 lands inside "Lock it in"
# at the DEVICE bounds [556,2148][892,2274], which is exactly how a run once
# committed an answer it meant to revise and filed the result as a match.
check_lobby_constants(){
  probe check $PLAY_TAB_X $PLAY_TAB_Y "Play" || FAILURES=$((FAILURES + 1))
}
check_constants(){
  probe check $LEFT_X     $HALF_Y     "Option 1 of 2" || FAILURES=$((FAILURES + 1))
  probe check $RIGHT_X    $HALF_Y     "Option 2 of 2" || FAILURES=$((FAILURES + 1))
}
check_footer_constants(){
  probe check $CHOOSE_AGAIN_X $CTRL_Y "Choose again" || FAILURES=$((FAILURES + 1))
  probe check $LOCK_X         $CTRL_Y "Lock it in"   || FAILURES=$((FAILURES + 1))
  probe check $NEXT_X         $CTRL_Y "Choose again"     && { echo "  FAIL: NEXT_X overlaps Choose again"; FAILURES=$((FAILURES + 1)); }
  probe check $NEXT_X         $CTRL_Y "Lock it in"     && { echo "  FAIL: NEXT_X overlaps Lock it in"; FAILURES=$((FAILURES + 1)); }
  return 0
}

# The partner's call can meet a platform instance booted outside ca-central-1,
# which the residency guard refuses with 503 region_not_pinned (rule 47). That is
# the control working, not a game defect -- but it leaves the round open, and a
# screenshot taken anyway shows "waiting" filed as a reveal. Retry, then let the
# assertion in shot() decide.
partner_answer(){ # partner_answer <index>
  local r
  for _ in 1 2 3 4 5; do
    r=$(partner answer "$1"); echo "  partner answer: $r"
    case "$r" in *"'revealed': True"*) return 0;; esac
    sleep 5
  done
  return 1
}

"$@"
rc=$?
if [ "$FAILURES" -gt 0 ]; then
  echo "EVIDENCE RUN FAILED — $FAILURES refused capture(s) or constant check(s)"
  exit 1
fi
exit $rc
