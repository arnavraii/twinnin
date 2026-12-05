#!/usr/bin/env bash
# session_resume.sh — a journey that outlives its token, on a real device.
#
# The requirement: token expiry must not dump a user to sign-in or cost them
# onboarding progress, discovery context or an active game. Extending the DEV
# token's life was explicitly ruled out as the answer, so this does the
# opposite — it makes the token EXPIRE FAST and then keeps playing.
#
# `jwt_exp` on the DEV project is lowered to 60 seconds for the duration and
# restored on exit, including on failure. Nothing else about the project is
# touched, and no production setting exists to touch.
#
#   bash tests/hosted/session_resume.sh
#
# Rule 50: no token value is printed here, and none is captured in a frame.
set -u
cd "$(dirname "$0")/../.."
set -a; . ./.env; set +a

E=hosted-evidence/m8-prereq
mkdir -p "$E"
FAILURES=0
NORMAL_EXP=3600
SHORT_EXP=60

ui()   { python -I tests/hosted/device_ui.py "$@"; }
sql()  { python -I tests/hosted/mgmt_sql.py "$1"; }
fail() { echo "  FAILED — $*"; FAILURES=$((FAILURES+1)); }

jwt_exp() {
  python -I - "$1" <<'PY'
import json, os, sys, urllib.request
req = urllib.request.Request(
    "https://api.supabase.com/v1/projects/xzscnstibtjcdgsygqlt/config/auth",
    data=json.dumps({"jwt_exp": int(sys.argv[1])}).encode(),
    method="PATCH",
    headers={"Authorization": "Bearer " + os.environ["SUPABASE_ACCESS_TOKEN"],
             "Content-Type": "application/json"})
with urllib.request.urlopen(req, timeout=60) as r:
    print("    jwt_exp =", json.load(r).get("jwt_exp"))
PY
}

restore() { jwt_exp "$NORMAL_EXP"; }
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

echo "Session resume — a journey that outlives its token"
echo "  shortening the DEV access-token lifetime so expiry happens in-journey"
jwt_exp "$SHORT_EXP"

# THE ACCOUNT HAS TO BE A FINISHED PROFILE BEFORE THIS CAN TEST RESUMING.
#
# Since 0036 an incomplete profile is routed to the profile-building flow, not
# to the root shell, so the app never shows a tab bar and this script reported
# "the app did not reach its root". `profile_media_e2e.py` ends by removing the
# photo it uploaded, which is correct for that test and leaves this one with an
# incomplete account. The precondition is established rather than assumed.
REVIEW_USER="${REVIEW_EMAIL:-alice.m7@twinnin-dev.invalid}"
sql "select app.set_profile_interests(
       (select u.id from app.users u join auth.users a on a.id=u.id
         where a.email='$REVIEW_USER'),
       array['hiking','cooking','wine'])" >/dev/null
sql "do \$\$
     declare v_user uuid; v_media uuid;
     begin
       select u.id into v_user from app.users u
         join auth.users a on a.id = u.id where a.email = '$REVIEW_USER';
       if not exists (select 1 from app.profile_media m
                       where m.user_id = v_user and m.state = 'approved') then
         select id into v_media from app.claim_media_slot(
           v_user, v_user::text || '/resume-fixture.jpg', 'image/jpeg', 1000);
         perform app.confirm_media_upload(v_user, v_media);
         perform app.review_media(v_media, true, 'resume-fixture');
       end if;
       perform app.set_user_location(v_user, 43.6532, -79.3832);
     end
     \$\$;" >/dev/null

sql "update app.game_sessions set status='abandoned' where status='active'" >/dev/null
sql "update app.game_invitations set status='withdrawn', responded_at=now() where status='pending'" >/dev/null

adb shell am force-stop ca.twinnin.twinnin
adb shell monkey -p ca.twinnin.twinnin -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 24
ui assert "Connections" | grep -q '^ok' || { fail "the app did not reach its root"; exit 1; }
shot "01-signed-in.png" "Discover" "Play" "Connections"

echo "  --- a game is started, then left running across expiry"
ui tap "Play" >/dev/null 2>&1; sleep 6
adb shell input swipe 540 1800 540 700 400 >/dev/null 2>&1; sleep 3
ui tap --under "BOB" "Would You Rather. Invite" >/dev/null 2>&1 || fail "no invite row"
sleep 5
python -I tests/hosted/partner.py accept
python -I tests/hosted/partner.py ready
sleep 3
ui tap "Would You Rather with Bob" >/dev/null 2>&1 || fail "no in-progress row"
sleep 13
shot "02-game-open-before-expiry.png" "Round 1"

echo "  --- waiting past the token's lifetime with the app in the FOREGROUND"
sleep 80

# THE TEST. If expiry dumped the session, this is the welcome screen.
#
# Asked as `absent`, not as a negated `assert`: the probe prints its own FAIL
# line to stderr when a lookup misses, so an inverted `assert` wrote three
# `FAIL assert: ['Get started']` lines into a run whose total was 0 failures.
# Evidence a reviewer has to be told how to read is not evidence.
if ! ui absent "Get started" | grep -q '^ok'; then
  fail "expiry dropped the app to sign-in"
  adb exec-out screencap -p > "$E/_dropped-to-signin.png"
else
  shot "03-game-survived-expiry.png" "Round 1"
fi

echo "  --- and the game still answers to the server after expiry"
# THE REAL PROOF. Surviving on screen is not enough: the next authenticated
# call has to succeed with a token the client refreshed for itself.
# A diptych is selected by TAPPING A SIDE, not by an option label — the
# option text is the prompt's, so there is no stable name to tap.
adb shell input tap 270 1200 >/dev/null 2>&1
sleep 3
ui tap "Lock it in" >/dev/null 2>&1
sleep 10
answers=$(sql "select count(*) as n from app.game_answers a
                 join app.game_sessions s on s.id = a.session_id
                where s.status='active'")
case "$answers" in
  *'"n":0'*) fail "no answer reached the server after the token expired: $answers";;
  *) echo "    an answer reached the server AFTER expiry: $answers";;
esac
shot "04-answered-after-expiry.png" "Waiting for Bob"

echo "  --- background, then foreground, across another expiry"
adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
sleep 75
adb shell monkey -p ca.twinnin.twinnin -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 12
if ! ui absent "Get started" | grep -q '^ok'; then
  fail "returning from the background dropped the app to sign-in"
  adb exec-out screencap -p > "$E/_background-dropped.png"
else
  shot "05-foreground-after-expiry.png" "Round 1"
fi

echo "  --- process death, then relaunch, across another expiry"
adb shell am force-stop ca.twinnin.twinnin
sleep 70
adb shell monkey -p ca.twinnin.twinnin -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 22
if ! ui absent "Get started" | grep -q '^ok'; then
  fail "a relaunch after expiry dropped the app to sign-in"
  adb exec-out screencap -p > "$E/_relaunch-dropped.png"
else
  shot "06-relaunch-after-expiry.png" "Discover" "Play" "Connections"
fi

sql "update app.game_sessions set status='abandoned' where status='active'" >/dev/null

echo
echo "FAILURES: $FAILURES"
[ "$FAILURES" -eq 0 ] || exit 1
