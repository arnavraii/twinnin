"""play_date_device.py — M11-F Android QA: date planning and a multiplayer game round ON A DEVICE.

    python -I tests/hosted/play_date_device.py          (emulator attached; environment from .env)

A connected pair is built through the hosted endpoints. The DEVICE is A (Ada); the counterparty B
(Bo) acts through the deployed API as themselves — their token lives only in this process's memory.

  DATE PLANNING: B opens a plan, proposes a coffee at a FIXTURE venue (no Google search is made from
    the device or here) and votes for it -> on the device A opens Connections -> Bo -> the plan, sees
    the option and "They voted", votes -> the SERVER confirms the plan (checked in the database).
  GAME: B invites A to Would You Rather -> on the device A accepts from Play, readies; B readies ->
    the device shows the stage; A chooses and locks it in; B answers differently -> the device reveals
    -> A's answer is in the database for that session.

Every assertion is on the accessibility tree (device_ui.py). A frame is captured ONLY when Twinnin is
the foreground app (privacy guard). Emulator scope: never reported as a physical-device result.
"""

import os
import subprocess
import sys
import time
from datetime import datetime, timedelta, timezone

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
sys.path.insert(0, HERE)
import new_user_match_e2e as base  # noqa: E402

TOKENS = {}
_caller = base.caller


def _capture(tok):
    fn = _caller(tok)
    TOKENS[fn] = tok
    return fn


base.caller = _capture
import chat_e2e as chat  # noqa: E402

E = os.path.join(ROOT, "hosted-evidence", "m11f-device", "play-date")
os.makedirs(E, exist_ok=True)
FAILURES = 0
PKG = "ca.twinnin.twinnin"


def fail(msg):
    global FAILURES
    FAILURES += 1
    print("  FAILED — " + msg)


def adb(*args, capture=True):
    return subprocess.run(["adb", *args], capture_output=capture, text=True, errors="replace").stdout or ""


def ui(*args):
    return subprocess.run([sys.executable, "-I", os.path.join(HERE, "device_ui.py"), *args],
                          capture_output=True, text=True, errors="replace").stdout


def on_screen(*labels):
    return ui("assert", *labels).strip().startswith("ok")


def wait_for(*labels, seconds=30):
    end = time.time() + seconds
    while time.time() < end:
        if on_screen(*labels):
            return True
        time.sleep(2)
    return False


def in_front():
    return "%s/" % PKG in next((l for l in adb("shell", "dumpsys", "activity", "activities").splitlines()
                                if "topResumedActivity" in l), "")


def shot(name, *labels):
    if labels and not on_screen(*labels):
        fail("REFUSED %s — not on screen: %s · labels: %s" % (name, labels, ui("labels").strip()[:300]))
        return
    if not in_front():
        fail("REFUSED %s — Twinnin is not in front (privacy guard)" % name)
        return
    with open(os.path.join(E, name), "wb") as f:
        f.write(subprocess.run(["adb", "exec-out", "screencap", "-p"], capture_output=True).stdout)
    print("  " + name)


def tap(label):
    # device_ui.py prints the resolved coordinates on a tap; success is its EXIT CODE (first run read
    # the output and reported landed taps as failures).
    r = subprocess.run([sys.executable, "-I", os.path.join(HERE, "device_ui.py"), "tap", label],
                       capture_output=True, text=True, errors="replace")
    if r.returncode != 0:
        fail("could not tap %r · labels: %s" % (label, ui("labels").strip()[:300]))
        return False
    return True


def build_and_launch(email):
    out = subprocess.run([sys.executable, "-I", os.path.join(HERE, "review_token.py")], capture_output=True,
                         text=True, env=dict(os.environ, REVIEW_EMAIL=email)).stdout.split()
    if len(out) < 4:
        return False
    access, uid, refresh, expires = out[:4]
    defines = ["--dart-define=TWINNIN_API_URL=" + os.environ["SUPABASE_URL"],
               "--dart-define=TWINNIN_PUBLISHABLE_KEY=" + os.environ["SUPABASE_PUBLISHABLE_KEY"],
               "--dart-define=TWINNIN_REVIEW_ACCESS_TOKEN=" + access,
               "--dart-define=TWINNIN_REVIEW_USER_ID=" + uid,
               "--dart-define=TWINNIN_REVIEW_REFRESH_TOKEN=" + refresh,
               "--dart-define=TWINNIN_REVIEW_EXPIRES_IN=" + expires]
    flutter = "flutter.bat" if os.name == "nt" else "flutter"
    b = subprocess.run([flutter, "build", "apk", "--debug", "--target-platform", "android-x64", *defines],
                       cwd=os.path.join(ROOT, "app"), capture_output=True, text=True, errors="replace")
    if b.returncode != 0:
        return False
    adb("install", "-r", os.path.join(ROOT, "app", "build", "app", "outputs", "flutter-apk", "app-debug.apk"))
    adb("shell", "am", "force-stop", "com.google.android.calendar")
    adb("shell", "input", "keyevent", "KEYCODE_HOME")
    adb("shell", "am", "force-stop", PKG)
    adb("shell", "am", "start", "-n", PKG + "/.MainActivity")
    time.sleep(26)
    return in_front()


def answer_offer():
    """This account has a match, so the one-time notifications offer may be in front. Answer it as a
    person would ("Not now") — it is a product surface, not an obstruction to remove."""
    if on_screen("Know when they reply"):
        print("  the notifications offer is in front (account has a match) — Not now")
        tap("Not now")
        time.sleep(4)


def one(statement):
    rows = base.sql(statement)
    return None if not rows else list(rows[0].values())[0]


def main():
    print("=== a connected pair, through the hosted endpoints")
    a = base.build_profile("pd-a", "CA-ON", base.NEARBY, "Ada")
    b = base.build_profile("pd-b", "CA-ON", base.TORONTO, "Bo")
    session, conv = chat.connect(a, b)
    if conv is None:
        return 1
    match_id = one("select match_id from app.game_sessions where id = '%s'" % session)
    venue = one("select id from app.venues where name = 'Dark Horse Espresso'")

    print("=== B plans: a plan, a coffee at a fixture venue, B's own vote (API, as B)")
    code, plan = b["call"]("dates-plan", {"conversation_id": conv})
    plan_id = plan.get("plan_id")
    when = (datetime.now(timezone.utc) + timedelta(days=5)).replace(hour=18, minute=0, second=0).isoformat()
    code, opt = b["call"]("dates-option", {"plan_id": plan_id, "venue_id": venue, "date_type": "coffee",
                                           "when": when})
    option_id = opt.get("option_id")
    code2, _ = b["call"]("dates-vote", {"option_id": option_id})
    if not (plan_id and option_id and code2 in (200, 201)):
        fail("B could not set up the plan: %s %s" % (code, opt))
        return 1

    print("=== build and launch as A")
    if not build_and_launch(a["email"]):
        fail("the app did not build, install or come to the front")
        return 1

    answer_offer()
    print("=== DATE PLANNING on the device")
    tap("Connections") and time.sleep(5)
    tap("Bo") and time.sleep(4)
    shot("01-connection.png", "Messages", "Block", "Report")
    tap("Plan a date") and time.sleep(6)
    if wait_for("Dark Horse", "They voted", seconds=20):
        shot("02-plan-with-option.png", "Dark Horse", "They voted")
    else:
        fail("the plan did not show B's option and vote · labels: %s" % ui("labels").strip()[:300])
    tap("Vote for this") and time.sleep(6)
    confirmed = one("select confirmed_at is not null from app.date_plans where id = '%s'" % plan_id)
    if confirmed is True:
        print("  the SERVER confirmed the plan (both votes, one option)")
    else:
        fail("the plan is not confirmed server-side after A's vote: %s" % confirmed)
    shot("03-plan-confirmed.png")
    # Back to the tabs by relaunching, not by Back presses (four presses left the app on the first run).
    adb("shell", "am", "force-stop", PKG)
    adb("shell", "am", "start", "-n", PKG + "/.MainActivity")
    time.sleep(20)
    if not in_front():
        fail("Twinnin did not come back to the front")
        return finish()
    answer_offer()

    print("=== GAME on the device")
    code, inv = b["call"]("games-invite", {"match_id": match_id, "game_type": "would_you_rather"})
    if not inv.get("invitation_id"):
        fail("B could not invite: %s %s" % (code, inv))
        return finish()
    tap("Play") and time.sleep(6)
    if not wait_for("invited you to play", seconds=20):
        fail("the invitation did not appear on Play")
        return finish()
    shot("04-invitation.png", "invited you to play")
    tap("invited you to play") and time.sleep(6)
    sess = one("select id from app.game_sessions where status = 'active' and user_lo = least('%s'::uuid, '%s'::uuid) "
               "and user_hi = greatest('%s'::uuid, '%s'::uuid) order by created_at desc limit 1"
               % (a["id"], b["id"], a["id"], b["id"]))
    if not sess:
        fail("accepting on the device created no session")
        return finish()
    if wait_for("Tap when you are ready", seconds=15):
        tap("Tap when you are ready")
    time.sleep(3)
    b["call"]("games-ready", {"session_id": sess})
    # The in-progress row reads "Both ready — continue" once both are; the stage opens when it is tapped.
    if wait_for("Both ready", seconds=30):
        tap("with Bo")
        time.sleep(5)
    if not wait_for("Lock it in", seconds=40) and not wait_for("Option 1 of 2", seconds=10):
        fail("the stage did not open after both were ready · labels: %s" % ui("labels").strip()[:300])
        return finish()
    shot("05-stage.png")
    tap("Option 1 of 2") and time.sleep(2)
    tap("Lock it in") and time.sleep(5)
    answered = one("select count(*) from app.game_answers where session_id = '%s' and user_id = '%s'"
                   % (sess, a["id"]))
    if str(answered) == "1":
        print("  A's answer reached the server")
    else:
        fail("A's answer is not in the database: %s" % answered)
    code, rnd = b["call"]("games-round", {"session_id": sess})
    keys = [o.get("option_key") for o in (rnd.get("options") or [])]
    if keys:
        b["call"]("games-answer", {"session_id": sess, "round_index": rnd.get("round_index", 0),
                                   "option_key": keys[-1]})
    if wait_for("Both answers", seconds=30) or wait_for("chose", seconds=5):
        shot("06-reveal.png")
        print("  the round revealed on the device")
    else:
        fail("the reveal did not appear · labels: %s" % ui("labels").strip()[:300])
    return finish()


def finish():
    adb("shell", "am", "force-stop", PKG)
    print("\nFAILURES: %d" % FAILURES)
    return 0 if FAILURES == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
