"""fcm_suppression.py — M8-C's negatives, against the real provider.

THE OTHER HALF OF THE GATE. `fcm_device.py` proves a notification ARRIVES.
These prove the cases where it must NOT, with FCM live and a real device
listening — which is the only arrangement in which "nothing happened" means
anything. With `TWINNIN_PUSH_PROVIDER=stub`, every one of these would pass for
the wrong reason.

EACH NEGATIVE IS PAIRED WITH A POSITIVE (rule 74). A suppression test that only
ever checks for silence is satisfied by a broken pipeline, a revoked token, a
dead device or a typo in a conversation id. So every suppression here is
followed by lifting the condition and proving the SAME message path delivers.
Without that, this file would be an elaborate way of proving the push system is
switched off.

DEV only; synthetic accounts on the reserved `.invalid` TLD (rule 59). No token
value is ever printed (rule 50).
"""

import json
import os
import re
import subprocess
import sys
import time
import urllib.request
import uuid
from datetime import datetime, timedelta
from zoneinfo import ZoneInfo

sys.path.insert(0, "tests/hosted")

import chat_e2e as chat  # noqa: E402

A = os.environ.get("TWINNIN_A_SERIAL", "")
USER = os.environ.get("TWINNIN_DEVICE_USER", "")
CONV = os.environ.get("TWINNIN_DEVICE_CONVERSATION", "")
CONN = os.environ.get("TWINNIN_DEVICE_CONNECTION", "")
DISPATCH = os.environ.get("TWINNIN_DISPATCH_URL", "http://127.0.0.1:8000")
JOB_SECRET = os.environ.get("TWINNIN_JOB_SECRET", "")
PKG = "ca.twinnin.twinnin"

FAILURES = 0
CHECKS = 0


def check(name, ok, detail=""):
    global FAILURES, CHECKS
    CHECKS += 1
    print("%s  %s%s" % ("PASS" if ok else "FAIL", name,
                        "" if ok or not detail else "  — %s" % detail))
    if not ok:
        FAILURES += 1
    return ok


def adb(*args):
    out = subprocess.run(["adb", "-s", A] + list(args), capture_output=True)
    return (out.stdout + out.stderr).decode("utf-8", "replace")


def posted():
    dump = adb("shell", "dumpsys", "notification", "--noredact")
    return [b for b in dump.split("NotificationRecord(")[1:]
            if PKG in b.split("\n")[0]]


def signatures():
    """A fingerprint per posted notification, on any device.

    TWO INSTRUMENTS FAILED BEFORE THIS ONE. Counting failed because our
    notifications carry the conversation as their tag, so a second REPLACES
    the first rather than adding to the list — and because dismissing them
    from the shell does not work on every build, leaving a stale one to be
    counted. A post time failed because MIUI's `dumpsys notification` prints
    no `when=` at all: the detector read 0 every time and reported that
    nothing ever arrived, including the positive control.

    So the fingerprint is whatever the device does expose — the post time
    where there is one, the record's own identity otherwise. Both change
    when a notification is newly posted, which is the only property being
    asked about here.
    """
    found = set()
    for block in posted():
        head = block.split(chr(10))[0]
        when = re.search(r"when=(\d+)", block)
        ident = re.match(r"\s*(0x[0-9a-f]+)", head)
        found.add(
            when.group(1) if when
            else (ident.group(1) if ident else head[:60])
        )
    return found


def clear():
    """Dismisses our notifications, and VERIFIES they are gone.

    `cmd notification clear` is not available on every build, and when it does
    nothing the next check reads the PREVIOUS step's notification and reports a
    suppression failure that never happened. Three of those were chased before
    this function was made to prove its own effect.
    """
    for attempt in range(4):
        adb("shell", "cmd", "notification", "clear", PKG)
        adb("shell", "service", "call", "notification", "1")
        time.sleep(2)
        if not posted():
            return True
    print("    WARNING: could not clear notifications; counts below are unsafe")
    return False


def dispatch():
    req = urllib.request.Request(
        DISPATCH, data=b"{}", method="POST",
        headers={"content-type": "application/json", "x-job-secret": JOB_SECRET},
    )
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read().decode())


def send(text):
    import partner
    return partner.fn("chat-send", {
        "conversation_id": CONV, "body": text, "client_token": str(uuid.uuid4()),
    })


def sql(statement):
    return chat.one(statement)


def arrives(label, expect, seconds=40):
    """Sends, dispatches, and reports whether a notification lands."""
    before = signatures()
    code, _ = send("%s-%d" % (label, int(time.time())))
    if code != 201:
        # Returns the same SHAPE as the success path. An earlier version
        # returned a bare False here and the next line unpacked it, so a send
        # failure crashed the run instead of reporting one failed check and
        # carrying on.
        check("the counterparty could send (%s)" % label, False, "http %s" % code)
        return False, {}
    time.sleep(2)
    result = dispatch()
    deadline = time.time() + seconds
    landed = False
    while time.time() < deadline:
        if signatures() - before:
            landed = True
            break
        time.sleep(3)
    print("    dispatcher: claimed=%s sent=%s undeliverable=%s | posted=%s"
          % (result.get("claimed"), result.get("sent"),
             result.get("undeliverable"), landed))
    return check(
        "%s: a notification %s" % (label, "arrives" if expect else "does NOT arrive"),
        landed == expect, "landed=%s" % landed,
    ), result


def main():
    if not (A and USER and CONV and CONN and JOB_SECRET):
        print("set TWINNIN_A_SERIAL, TWINNIN_DEVICE_USER, "
              "TWINNIN_DEVICE_CONVERSATION, TWINNIN_DEVICE_CONNECTION, "
              "TWINNIN_JOB_SECRET")
        return 2

    # Backgrounded throughout: a foreground app deliberately posts no banner,
    # which would make every suppression below pass for the wrong reason.
    adb("shell", "am", "start", "-a", "android.intent.action.MAIN",
        "-c", "android.intent.category.HOME")
    time.sleep(3)

    print("=== 9. THE POSITIVE CONTROL, before any suppression is applied")
    # Everything after this is "nothing arrived". This is the one that proves
    # the pipeline can deliver at all right now, on this device, with this
    # account — without it, the rest is unfalsifiable.
    # A NULL MEANS "LEAVE IT ALONE", by design — a device reporting its
    # timezone on launch must not wipe a window somebody set. Clearing has its
    # own function, and an earlier version of this file "lifted" quiet hours by
    # passing nulls, which changed nothing and made the next three checks
    # inexplicable.
    sql("select app.clear_quiet_hours('%s'::uuid);" % USER)
    arrives("baseline", True)

    print()
    print("=== 10. QUIET HOURS, in the recipient's own stored timezone")
    zone = sql("select timezone from app.users where id = '%s';" % USER)
    check("the server holds an IANA zone for this user", "/" in (zone or ""), zone)
    # A WINDOW THAT IS QUIET *THERE*, NOT HERE. Computed from the stored zone,
    # so the test would fail if the server resolved quiet hours in UTC or in the
    # server's own locale — which is the defect the stored-timezone design
    # exists to prevent (TDD B8).
    local = datetime.now(ZoneInfo(zone))
    start = (local - timedelta(minutes=30)).strftime("%H:%M")
    end = (local + timedelta(hours=2)).strftime("%H:%M")
    print("    it is %s in %s; quiet window %s-%s" %
          (local.strftime("%H:%M"), zone, start, end))
    sql("select quiet_start::text from "
        "app.set_notification_preferences('%s'::uuid, null, '%s'::time, "
        "'%s'::time, true);" % (USER, start, end))
    _, suppressed = arrives("quiet hours", False)
    check("and the server did not merely fail to send it",
          suppressed.get("sent") == 0 and suppressed.get("failed") == 0,
          json.dumps(suppressed))

    print()
    print("=== 11. ...and the same message path delivers once the window ends")
    # QUIET HOURS DEFER, THEY DO NOT DROP. The notification created during the
    # window carries a `deliver_after` set to the END of that window, and
    # clearing the preference does not rewrite rows already queued behind it —
    # which is correct, and is why this step releases the queued row by moving
    # its own deadline rather than expecting the lift to be retroactive.
    # A NULL MEANS "LEAVE IT ALONE", by design — a device reporting its
    # timezone on launch must not wipe a window somebody set. Clearing has its
    # own function, and an earlier version of this file "lifted" quiet hours by
    # passing nulls, which changed nothing and made the next three checks
    # inexplicable.
    sql("select app.clear_quiet_hours('%s'::uuid);" % USER)
    sql("update app.notifications set deliver_after = now() "
        "where recipient_id = '%s' and state = 'pending';" % USER)
    arrives("quiet hours lifted", True)

    print()
    print("=== 12. A REVOKED DEVICE receives nothing")
    sql("update app.device_tokens set revoked_at = now(), "
        "revoke_reason = 'signed_out' where user_id = '%s' and revoked_at is null;"
        % USER)
    _, gone = arrives("revoked device", False)
    check("the dispatcher reports it as undeliverable, not failed",
          gone.get("undeliverable") == 1 and gone.get("failed") == 0,
          json.dumps(gone))

    print()
    print("=== 13. ...and re-registering restores delivery")
    adb("shell", "am", "force-stop", PKG)
    adb("shell", "am", "start", "-n", PKG + "/.MainActivity")
    time.sleep(22)
    # WHERE INJECTION IS REFUSED the taps are a person's, and the harness waits
    # on the SERVER's view of what they did rather than on a stopwatch. Saying
    # so matters: a run that quietly asked a human to do half of it, and
    # reported the result as automated, would be lying about its own method.
    if not (_ui("You") and (time.sleep(4) or _ui("Notifications"))):
        print("    THIS DEVICE REFUSES INJECTED TAPS.")
        print("    On the handset: You -> Notifications, to re-register.")
    deadline = time.time() + 180
    while time.time() < deadline:
        if sql("select count(*)::text from app.device_tokens where user_id = '%s' "
               "and revoked_at is null;" % USER) == "1":
            break
        time.sleep(4)
    time.sleep(6)
    adb("shell", "am", "start", "-a", "android.intent.action.MAIN",
        "-c", "android.intent.category.HOME")
    time.sleep(3)
    live = sql("select count(*)::text from app.device_tokens where user_id = '%s' "
               "and revoked_at is null;" % USER)
    check("the device registered again", live == "1", live)
    arrives("after re-registration", True)

    if os.environ.get("TWINNIN_RUN_BLOCK") != "1":
        print()
        print("=== 14-15. the block tests are SKIPPED unless TWINNIN_RUN_BLOCK=1")
        print("    A block is PERMANENT — there is no unblock in this product, by")
        print("    design — so running it leaves the pair unable to exchange another")
        print("    message. Two runs were lost discovering that the previous run's")
        print("    block had made the next one's positive control impossible. The")
        print("    destructive test is therefore opt-in and runs last, once.")
        print()
        print("CHECKS: %d   FAILURES: %d" % (CHECKS, FAILURES))
        return 1 if FAILURES else 0

    print()
    print("=== 14. A BLOCK suppresses notifications, and the block is LAST")
    # Last on purpose: it ends the connection, so every test above would be
    # untestable afterwards. The counterparty blocks, which is the direction
    # that leaves this device able to attempt a send at all.
    blocker = sql("select case when user_a = '%s' then user_b else user_a end "
                  "from app.connections where id = '%s';" % (USER, CONN))
    sql("select blocked::text from app.block_user('%s'::uuid, '%s'::uuid);"
        % (blocker, USER))
    before_block = signatures()
    code, _ = send("blocked-%d" % int(time.time()))
    check("the blocked pair cannot even exchange a message", code != 201,
          "http %s" % code)
    result = dispatch()
    time.sleep(12)
    check("and nothing NEW is posted to the device",
          not (signatures() - before_block),
          "a notification arrived for a blocked pair")
    check("with nothing claimed to send", result.get("claimed") == 0,
          json.dumps(result))

    print()
    print("=== 15. A STALE DEEP LINK refuses at the server")
    # The notification ids grant nothing: opening the target re-asks. After a
    # block, the conversation this account was notified about is no longer
    # readable — which is what makes a notification safe to send at all.
    import partner
    code, _ = partner.fn("chat-history", {"conversation_id": CONV})
    check("the conversation the push pointed at is now refused",
          code in (401, 403, 404), "http %s" % code)

    print()
    print("CHECKS: %d   FAILURES: %d" % (CHECKS, FAILURES))
    return 1 if FAILURES else 0


def _ui(label):
    import re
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
    return "Exception" not in adb("shell", "input", "tap",
                                  str(best[1]), str(best[2]))


if __name__ == "__main__":
    raise SystemExit(main())
