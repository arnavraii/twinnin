"""fcm_device.py — M8-C's last hop, on a real handset, against the real provider.

WHAT WAS ALREADY PROVEN WITHOUT THIS. The schedule, the suppression, the quiet
window in the recipient's own stored timezone, the payload that structurally
cannot carry content — all of it, in SQL and on a device, with
`TWINNIN_PUSH_PROVIDER=stub`. What could not be proven was the one hop that
leaves our infrastructure: does Google accept this, and does a phone light up.

**EVIDENCE IS THE PROVIDER'S WORD, NOT OURS.** A row marked `delivered` is this
system's opinion of itself. `projects/twinnin-513703/messages/0:17...` is FCM
saying it accepted the message, and a notification read back out of
`dumpsys notification` is Android saying it posted one. Both are asked for here;
neither is inferred from a queued row.

HOW IT IS AUTHENTICATED, and why that matters more than it sounds.
**There is no service-account key.** The organization enforces
`iam.managed.disableServiceAccountKeyCreation`, and rather than ask for an
exception the sender takes a SHORT-LIVED token minted by impersonating
`twinnin-fcm-sender` — the human is the source identity, the service account is
the target, and nothing long-lived exists at either end.

**WHAT THIS RUN DOES NOT PROVE, and must never be read as proving:** that the
HOSTED dispatcher can send. It cannot, today: Supabase Edge Functions have no
Google-attested identity, so there is no keyless path from them. The sender code
is the deployed code, run locally against the hosted database and a real device.
The production runtime — keyless Cloud Run in Montréal, running AS this service
account — is approved in direction and not built. **Local execution is not
hosted execution** (rule 60), and the delta records it that way.

    set -a; . ./.env; set +a
    TWINNIN_A_SERIAL=... TWINNIN_DEVICE_USER=... TWINNIN_DEVICE_CONVERSATION=... \\
      TWINNIN_DEVICE_PARTNER=... python -I tests/hosted/fcm_device.py
"""

import json
import os
import re
import uuid
import subprocess
import sys
import time
import urllib.request

sys.path.insert(0, "tests/hosted")

import chat_e2e as chat  # noqa: E402

A = os.environ.get("TWINNIN_A_SERIAL", "")
USER = os.environ.get("TWINNIN_DEVICE_USER", "")
CONV = os.environ.get("TWINNIN_DEVICE_CONVERSATION", "")
DISPATCH = os.environ.get("TWINNIN_DISPATCH_URL", "http://127.0.0.1:8000")
JOB_SECRET = os.environ.get("TWINNIN_JOB_SECRET", "")
PKG = "ca.twinnin.twinnin"
EVIDENCE = "hosted-evidence/m8c-fcm"

FAILURES = 0
CHECKS = 0
PROVIDER_RESPONSES = []


def check(name, ok, detail=""):
    global FAILURES, CHECKS
    CHECKS += 1
    print("%s  %s%s" % ("PASS" if ok else "FAIL", name,
                        "" if ok or not detail else "  — %s" % detail))
    if not ok:
        FAILURES += 1
    return ok


def adb(*args, binary=False):
    out = subprocess.run(["adb", "-s", A] + list(args), capture_output=True)
    return out.stdout if binary else (out.stdout + out.stderr).decode("utf-8", "replace")


def home():
    """Backgrounds the app WITHOUT injecting input.

    MIUI refuses `INJECT_EVENTS` into another app on this handset, so a
    KEYCODE_HOME never lands — and `adb` reports it as a success either way.
    Starting the launcher by intent does the same job through a path the
    platform does allow, and fails visibly when it does not.
    """
    adb("shell", "am", "start", "-a", "android.intent.action.MAIN",
        "-c", "android.intent.category.HOME")
    time.sleep(3)


def twinnin_has_focus():
    """True only when Twinnin holds WINDOW FOCUS (CLAUDE.md rule 82: a device capture needs it).

    The shade does not change the top activity, so focus — not the resumed activity — is what is read.
    """
    out = adb("shell", "dumpsys", "window")
    return any(PKG in line for line in out.split("\n") if "mCurrentFocus" in line)


def shot(name):
    # GATED (M11-H, 2026-11-26). The M8 version also captured the launcher ("01-backgrounded") and the notification
    # shade ("02-shade") — another app's screen, which the capture rule now forbids. Those frames are SKIPPED, never
    # taken; the delivery evidence for them is `dumpsys notification` (posted()), which is the platform's own word
    # and was always the actual check. No assertion depends on a frame, so nothing is weakened.
    if not twinnin_has_focus():
        print("    (frame %s not taken: Twinnin is not in front)" % name)
        return
    png = adb("exec-out", "screencap", "-p", binary=True)
    if png.startswith(b"\x89PNG"):
        os.makedirs(EVIDENCE, exist_ok=True)
        with open(os.path.join(EVIDENCE, name + ".png"), "wb") as f:
            f.write(png)


def posted():
    """Notifications Android says are currently posted for this app.

    READ BACK FROM THE PLATFORM, not from our own state. `--noredact` is what
    makes the text visible to the shell user; without it Android returns the
    shape of a notification and not its words, and "the title was privacy-safe"
    would be a claim about a string we never saw.
    """
    dump = adb("shell", "dumpsys", "notification", "--noredact")
    entries = []
    for block in dump.split("NotificationRecord(")[1:]:
        if PKG not in block.split("\n")[0]:
            continue
        title = _extract(block, "android.title=")
        text = _extract(block, "android.text=")
        entries.append({"title": title, "text": text})
    return entries


def _extract(block, key):
    at = block.find(key)
    if at < 0:
        return ""
    line = block[at + len(key):].split("\n")[0].strip()
    # THE FORMAT IS `android.title=String (New message from Ada)` and the
    # value lives INSIDE the parentheses. An earlier parser took everything
    # AFTER the first ')', which is the empty string for every single-paren
    # line — so the title read as '' and "the message's own words are nowhere
    # in the notification" passed by finding nothing to search. A content
    # check that passes because it read no content is the worst kind of green.
    m = re.match(r"^(?:Spannable)?String \((.*)\)$", line)
    if m:
        return m.group(1)
    return "" if line == "null" else line


def wait_for_post(previous, seconds=45):
    """Waits for a NEW notification to be posted, rather than guessing.

    Push latency is not a constant, and a `sleep(6)` that usually works turns
    into a failing check that says "posted=0" when the notification arrives on
    the seventh second — and then into a SECOND failure further down, when the
    late arrival makes the next count wrong. Both of those happened before this
    existed.
    """
    deadline = time.time() + seconds
    while time.time() < deadline:
        now = posted()
        if len(now) > previous:
            return now
        time.sleep(2)
    return posted()


def ui_tap(label):
    """Taps a labelled control where the platform allows injection."""
    if "ERROR" in adb("shell", "uiautomator", "dump", "/sdcard/ui.xml"):
        return False
    xml = adb("shell", "cat", "/sdcard/ui.xml")
    best = None
    for m in re.finditer(
        r'content-desc="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml
    ):
        if label.lower() in m.group(1).lower():
            x1, y1, x2, y2 = (int(g) for g in m.groups()[1:])
            area = (x2 - x1) * (y2 - y1)
            if best is None or area < best[0]:
                best = (area, (x1 + x2) // 2, (y1 + y2) // 2)
    if best is None:
        return False
    return "Exception" not in adb("shell", "input", "tap", str(best[1]), str(best[2]))


def tap_notification():
    """Taps our notification in the shade. False if the platform refuses."""
    dump = adb("shell", "uiautomator", "dump", "/sdcard/ui.xml")
    if "ERROR" in dump:
        return False
    xml = adb("shell", "cat", "/sdcard/ui.xml")
    import re as _re
    for m in _re.finditer(
        r'text="(New message from[^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',
        xml,
    ):
        x1, y1, x2, y2 = (int(g) for g in m.groups()[1:])
        out = adb("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))
        return "Exception" not in out
    return False


def clear_notifications():
    adb("shell", "service", "call", "notification", "1")
    adb("shell", "cmd", "notification", "clear", PKG)
    time.sleep(1)


def logcat_mark():
    adb("logcat", "-c")


def traces():
    return [
        line.split("twinnin.push", 1)[1].strip()
        for line in adb("logcat", "-d", "-s", "flutter:V").split("\n")
        if "twinnin.push" in line
    ]


def dispatch():
    """Runs the REAL dispatcher and returns what it, and FCM, actually said."""
    req = urllib.request.Request(
        DISPATCH, data=b"{}", method="POST",
        headers={"content-type": "application/json", "x-job-secret": JOB_SECRET},
    )
    with urllib.request.urlopen(req, timeout=60) as r:
        body = json.loads(r.read().decode())
    for name in body.get("accepted", []):
        PROVIDER_RESPONSES.append(name)
    return body


def send_as_partner(text):
    """Bo sends Ada a message, through the product's own endpoint."""
    import partner
    code, body = partner.fn("chat-send", {
        "conversation_id": CONV,
        "body": text,
        # A UUID, because the endpoint requires one: an idempotency token
        # identifies one message, and `chat-send` refuses anything else with a
        # 400. A first run passed a readable string and spent its whole length
        # proving delivery of somebody else's older queued notification.
        "client_token": str(uuid.uuid4()),
    })
    return code, body


def one(sql):
    return chat.one(sql)


def main():
    if not (A and USER and CONV and JOB_SECRET):
        print("set TWINNIN_A_SERIAL, TWINNIN_DEVICE_USER, "
              "TWINNIN_DEVICE_CONVERSATION and TWINNIN_JOB_SECRET")
        return 2

    print("=== 1. the device registered its push token")
    # THE TOKEN IS NEVER PRINTED. It is the one value here worth stealing: it
    # addresses a specific handset at Google (rule 50).
    devices = one(
        "select count(*)::text from app.device_tokens "
        "where user_id = '%s' and revoked_at is null;" % USER
    )
    check("a device is registered for this account", devices == "1", devices)
    platform = one(
        "select platform::text from app.device_tokens where user_id = '%s' "
        "and revoked_at is null limit 1;" % USER
    )
    check("it is registered as an Android device", platform == "android", platform)
    # RE-REGISTERED INSIDE THIS RUN, rather than trusting a log line from
    # whenever the app last happened to do it. The database row proves a device
    # exists; this proves the CLIENT still performs the registration, which is
    # the part that silently rots when a token rotates.
    logcat_mark()
    adb("shell", "am", "force-stop", PKG)
    adb("shell", "am", "start", "-n", PKG + "/.MainActivity")
    time.sleep(20)
    ui_tap("You")
    time.sleep(4)
    ui_tap("Notifications")
    time.sleep(12)
    check("the client registers its token on this run", any(
        t.startswith("registered") for t in traces()
    ), "no registration trace in logcat")

    print()
    print("=== 2. FCM accepts a real message, and says so")
    clear_notifications()
    home()
    time.sleep(2)
    marker = "chemistry-is-a-secret-%d" % int(time.time())
    code, _ = send_as_partner(marker)
    # 201 Created. An earlier run asserted 200 and reported the product as
    # broken while the message had in fact been accepted and delivered.
    check("the counterparty's message was accepted", code == 201, "http %s" % code)
    time.sleep(3)
    result = dispatch()
    print("    dispatcher: %s" % json.dumps(result))
    check("the dispatcher used the FCM provider", result.get("provider") == "fcm",
          result.get("provider"))
    check("one notification was sent", result.get("sent") == 1, json.dumps(result))
    accepted = result.get("accepted") or []
    check("FCM returned a message id of its own — the provider's word, not ours",
          bool(accepted) and accepted[0].startswith("projects/"),
          json.dumps(accepted))

    print()
    print("=== 3. it arrives on the handset while the app is BACKGROUNDED")
    entries = wait_for_post(0)
    check("Android posted a notification for this app", len(entries) >= 1,
          "posted=%d" % len(entries))
    shot("01-backgrounded")

    print()
    print("=== 4. and it says what it is allowed to say, and nothing more")
    titles = [e["title"] for e in entries]
    texts = [e["text"] for e in entries]
    print("    title: %r" % (titles[:1],))
    check("the title is the approved sentence",
          any(t.startswith("New message from ") for t in titles), repr(titles))
    # THE WHOLE POINT. The message said something intimate; the lock screen must
    # not. Searched across every field, not only the one we expected to use.
    check("the message's own words are NOWHERE in the notification",
          not any(marker in (t or "") for t in titles + texts),
          "the body leaked into the notification")
    check("no body text accompanies a chat notification",
          all(not (t or "").strip() for t in texts), repr(texts))

    print()
    print("=== 5. idempotence: a second dispatch sends nothing")
    # A message is claimed once. Without this, a dispatcher that ran twice —
    # which a cron eventually will — would notify twice for one message.
    before_second = len(posted())
    again = dispatch()
    check("the second dispatch claims nothing", again.get("claimed") == 0,
          json.dumps(again))
    time.sleep(8)
    check("and posts nothing new", len(posted()) == before_second,
          "%d -> %d" % (before_second, len(posted())))

    print()
    print("=== 6. the deep link opens, and is AUTHORIZED when it does")
    logcat_mark()
    # Opened and tapped through the platform's own shade, so the route under
    # test is the real one: Android hands the intent to the app, the app reads
    # it, and the app decides. Where injection is refused by the device vendor,
    # the tap is a person's and the delta says so rather than implying it was
    # automated.
    adb("shell", "cmd", "statusbar", "expand-notifications")
    time.sleep(3)
    shot("02-shade")
    tapped = tap_notification()
    if not tapped:
        print("    TAP THE NOTIFICATION ON THE HANDSET NOW")
    opened = False
    deadline = time.time() + (45 if tapped else 120)
    while time.time() < deadline:
        if any(t.startswith("opened") for t in traces()):
            opened = True
            break
        time.sleep(3)
    check("the app received the tap and routed it", opened, "no open trace")
    if opened:
        shot("02-opened")
        focus = adb("shell", "dumpsys", "window")
        check("and the app is in the foreground", PKG in focus)

    print()
    print("=== 7. a message while the app is OPEN posts no banner — and arrives")
    # Counted rather than posted, deliberately: the person is looking at the
    # app. Without the trace, "no banner" and "nothing arrived" are the same
    # observation.
    adb("shell", "am", "start", "-n", PKG + "/.MainActivity")
    time.sleep(18)
    clear_notifications()
    logcat_mark()
    before = len(posted())
    send_as_partner("foreground-%d" % int(time.time()))
    time.sleep(3)
    dispatch()
    time.sleep(10)
    check("the message reached the running app", any(
        t.startswith("foreground") for t in traces()
    ), "no foreground trace")
    check("and nothing was posted over the app the person is using",
          len(posted()) == before, "posted=%d" % len(posted()))

    print()
    print("=== 8. and after the process is KILLED, it still arrives")
    # The strongest of the delivery proofs: nothing of ours is running.
    # `am kill`, NOT `am force-stop`, and the difference is the whole test.
    #
    # A force-stopped app is in Android's "stopped" state and receives NO
    # broadcasts at all until a human launches it again — on every Android, not
    # just this OEM. An earlier run force-stopped the app and then concluded
    # from `GCM: broadcast intent callback: result=CANCELLED` that the handset
    # vendor was blocking push. It was not; the test had put the app in a state
    # where that is correct platform behaviour.
    #
    # `am kill` ends the process the way memory pressure would, which is the
    # condition this check actually claims to reproduce.
    # BACKGROUNDED FIRST, and the death is then ASSERTED rather than assumed.
    #
    # `am kill` refuses to kill a foreground process. The previous check leaves
    # the app in the foreground, so the kill silently did nothing, the message
    # arrived at a running app that deliberately posts no banner, and this check
    # failed — reporting a delivery problem that was really a state problem. An
    # unverified precondition turns a strong proof into a coin toss.
    home()
    adb("shell", "am", "kill", PKG)
    time.sleep(4)
    check("the app's process is actually gone before we test cold delivery",
          not adb("shell", "pidof", PKG).strip(),
          "still running: %s" % adb("shell", "pidof", PKG).strip())
    clear_notifications()
    send_as_partner("restart-%d" % int(time.time()))
    time.sleep(3)
    result = dispatch()
    check("the dispatcher sent it", result.get("sent") == 1, json.dumps(result))
    after_kill = wait_for_post(0)
    check("Android posted it with the app not running", len(after_kill) >= 1,
          "posted=%d" % len(after_kill))
    shot("03-after-process-death")

    print()
    print("CHECKS: %d   FAILURES: %d" % (CHECKS, FAILURES))
    print("PROVIDER RESPONSES RECORDED: %d" % len(PROVIDER_RESPONSES))
    for name in PROVIDER_RESPONSES:
        print("  %s" % name)
    return 1 if FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
