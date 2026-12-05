#!/usr/bin/env python3
"""notifications_e2e.py — M8-C, hosted: the notification path end to end.

Two accounts built from nothing reach a connection, register devices, set quiet
hours in different timezones, and the whole lifecycle is exercised against the
deployed endpoints with real Auth JWTs:

    register -> rotate -> preferences -> message -> notification enqueued
      -> privacy-safe payload -> quiet-hours deferral in the RECIPIENT's zone
      -> block suppression at delivery -> deep-link authorization re-check
      -> duplicate/idempotent delivery -> logout and account-removal cleanup

WHAT THIS IS FOR. The local suite (280) proves the domain functions. It cannot
prove the hosted layers — the gateway, JWT verification, role mapping, function
placement, the job-secret boundary and HTTP status classification do not exist
locally (rule 60).

WHAT IS NOT PROVEN HERE, and is not claimed:

  * **A push does not actually arrive on a device.** `TWINNIN_PUSH_PROVIDER` is
    `stub`: C17 register entry **X5 (FCM) is OPEN**, and closing it needs a
    Firebase project, its credentials and the subprocessor review — the product
    owner's to provide, and a subprocessor is a register entry BEFORE it is a
    dependency (rule 3). Everything up to and including the finished payload is
    proven; the last hop is not, and the stub throws if it is ever reached in
    production rather than silently no-opping.

Synthetic accounts on the reserved `.invalid` TLD (rule 59), left in place.

    set -a; . ./.env; set +a
    python -I tests/hosted/notifications_e2e.py
"""

import sys
import uuid

sys.path.insert(0, "tests/hosted")

import chat_e2e as chat  # noqa: E402
import connection_safety_e2e as cse  # noqa: E402
import new_user_match_e2e as base  # noqa: E402

TORONTO = base.TORONTO
NEARBY = base.NEARBY
check = base.check
one = chat.one
sql = base.sql


def dispatch():
    """Runs the worker, as the scheduler does: by shared secret, not a session."""
    import os
    return base.http(
        "POST", "%s/functions/v1/notifications-dispatch" % base.API,
        {"apikey": base.ANON, "content-type": "application/json",
         "x-region": "ca-central-1",
         "x-job-secret": os.environ.get("TWINNIN_JOB_SECRET", "")},
        {})


def main():
    print("M8-C hosted — device tokens, quiet hours and suppression")
    print("  run id %s" % base.STAMP)

    print("\n=== two people, a connection")
    a = base.build_profile("na", "CA-ON", NEARBY, "Ada")
    b = base.build_profile("nb", "CA-ON", TORONTO, "Bo")
    if a is None or b is None:
        print("\n%d checks   FAILURES: %d" % (base.CHECKS, max(base.FAILURES, 1)))
        return 1

    _, conv = chat.connect(a, b)
    if conv is None:
        print("\n%d checks   FAILURES: %d" % (base.CHECKS, max(base.FAILURES, 1)))
        return 1

    # A connection notifies BOTH participants — the one Keep Talking result that
    # is not private (rule 75).
    n = one("select count(*)::text from app.notifications "
            " where class = 'connection.created' "
            "   and recipient_id in ('%s','%s');" % (a["id"], b["id"]))
    check("the connection notified BOTH participants", n == "2", str(n))

    print("\n=== device tokens")
    tok_a = "tok-%s-a" % base.STAMP
    status, reg = a["call"]("notifications-register",
                            {"token": tok_a, "platform": "android"})
    check("POSITIVE CONTROL — a device registers",
          200 <= status < 300 and reg.get("device_id"),
          "%s %s" % (status, str(reg)[:200]))

    # Re-registration is a HEARTBEAT, not a new device: the client re-registers
    # on every launch, and a row per launch would fan every notification out to
    # a growing pile of dead rows.
    status, again = a["call"]("notifications-register",
                              {"token": tok_a, "platform": "android"})
    check("re-registering the same token is idempotent",
          200 <= status < 300 and again.get("device_id") == reg.get("device_id"),
          "%s %s" % (status, str(again)[:200]))
    live = one("select count(*)::text from app.device_tokens "
               " where user_id = '%s' and revoked_at is null;" % a["id"])
    check("and the account has exactly one live device", live == "1", str(live))

    # ROTATION. The provider re-issues a token; the old one is revoked by the
    # client and the new one registered.
    tok_a2 = "tok-%s-a2" % base.STAMP
    a["call"]("notifications-register",
              {"revoke": True, "token": tok_a, "reason": "rotated"})
    a["call"]("notifications-register", {"token": tok_a2, "platform": "android"})
    rotated = one("select revoke_reason from app.device_tokens "
                  " where token = '%s';" % tok_a)
    check("a rotated token is revoked with its reason", rotated == "rotated", str(rotated))
    live = one("select count(*)::text from app.device_tokens "
               " where user_id = '%s' and revoked_at is null;" % a["id"])
    check("and exactly one live device remains", live == "1", str(live))

    # NO CROSS-USER REUSE. The same physical device signs in as somebody else.
    status, _ = b["call"]("notifications-register",
                          {"token": tok_a2, "platform": "android"})
    owners = one("select count(*)::text from app.device_tokens "
                 " where token = '%s' and revoked_at is null;" % tok_a2)
    check("a token has exactly ONE live owner after a hand-over",
          200 <= status < 300 and owners == "1", "%s %s" % (status, owners))
    moved = one("select user_id::text from app.device_tokens "
                " where token = '%s' and revoked_at is null;" % tok_a2)
    check("and it belongs to whoever registered it last",
          moved == b["id"], str(moved))

    # A's device is gone, so re-register one for the rest of the run.
    tok_a3 = "tok-%s-a3" % base.STAMP
    a["call"]("notifications-register", {"token": tok_a3, "platform": "android"})

    # Malformed input is refused rather than stored as a device nothing reaches.
    status, _ = a["call"]("notifications-register", {"platform": "android"})
    check("a registration with no token is refused", status == 400, str(status))
    status, _ = a["call"]("notifications-register",
                          {"token": "x", "platform": "pager"})
    check("an unknown platform is refused", status == 400, str(status))

    # Unauthenticated, for completeness.
    status, _ = base.http(
        "POST", "%s/functions/v1/notifications-register" % base.API,
        {"apikey": base.ANON, "content-type": "application/json",
         "x-region": "ca-central-1"},
        {"token": "anon", "platform": "android"})
    check("an unauthenticated registration is refused",
          status in (401, 403), str(status))

    print("\n=== preferences, in the recipient's own timezone")
    status, prefs = a["call"]("notifications-preferences",
                              {"timezone": "America/Vancouver"})
    check("POSITIVE CONTROL — a timezone is stored",
          status == 200 and prefs.get("timezone") == "America/Vancouver",
          "%s %s" % (status, str(prefs)[:200]))

    status, prefs = b["call"]("notifications-preferences",
                              {"timezone": "America/St_Johns",
                               "quiet_start": "22:00", "quiet_end": "07:00"})
    check("a quiet window is stored as a pair",
          status == 200 and prefs.get("quiet_start", "").startswith("22:00")
          and prefs.get("quiet_end", "").startswith("07:00"),
          "%s %s" % (status, str(prefs)[:200]))

    # A LAUNCH MUST NOT WIPE A PREFERENCE. Reporting only a timezone leaves the
    # window alone — the failure this guards is a window silently lost on a
    # routine launch.
    status, prefs = b["call"]("notifications-preferences",
                              {"timezone": "America/Halifax"})
    check("reporting only a timezone LEAVES THE QUIET WINDOW ALONE",
          status == 200 and prefs.get("quiet_start", "").startswith("22:00"),
          "%s %s" % (status, str(prefs)[:200]))

    status, _ = b["call"]("notifications-preferences", {"quiet_start": "22:00"})
    check("half a quiet window is refused", status == 400, str(status))
    status, _ = b["call"]("notifications-preferences", {"timezone": "Not/AZone"})
    check("an unknown timezone is refused", status == 400, str(status))
    status, _ = b["call"]("notifications-preferences", {"quiet_start": "25:00",
                                                        "quiet_end": "07:00"})
    check("an impossible time is refused", status == 400, str(status))

    print("\n=== a message notifies the other participant, privately")
    # THE QUIET WINDOW IS CLEARED FIRST, and this is a FIX rather than a
    # convenience (2026-11-15).
    #
    # The section above leaves B with 22:00-07:00 in America/Halifax. This
    # section is about the PAYLOAD, and it claims the notification immediately —
    # which only works when the local hour in Halifax is outside that window. So
    # the suite passed in the afternoon and failed at night, which is the worst
    # kind of failing test: it had nothing to do with the code and everything to
    # do with when it ran. Found at 01:30 Halifax time, where `deliver_after`
    # was correctly in the future and the claim correctly returned nothing — the
    # product was right and the harness was asking the wrong question.
    #
    # Quiet hours are NOT being skipped. The very next section sets its own
    # window and proves deferral, with its own paired control. Each section now
    # owns the state it depends on, which is why this is not a weakened test.
    sql("update app.notification_preferences set quiet_start = null, quiet_end = null "
        "where user_id = '%s';" % b["id"])
    sql("delete from app.notifications where class = 'chat.message';")
    status, sent = a["call"]("chat-send",
                             {"conversation_id": conv,
                              "body": "Meet me at the corner at eight.",
                              "client_token": str(uuid.uuid4())})
    check("the message is sent", 200 <= status < 300, str(status))

    row = one("select class::text || '|' || recipient_id::text "
              " from app.notifications where class = 'chat.message';")
    check("exactly one notification, for the OTHER participant",
          row == "chat.message|" + b["id"], str(row))

    # THE PAYLOAD. Built at dispatch from a reviewed template plus a display
    # name — and the message body is nowhere in it.
    #
    # CLAIMED UNTIL REACHED (M9-C, 2026-11-18 — the HARNESS was wrong, rule 58). One claim of
    # 50 assumed this was the only due notification in a shared DEV project. After the date
    # suites ran, their own due notifications came first in `deliver_after` order and filled
    # the batch, so this check saw None — the product was right and the harness was asking
    # the wrong question. It now keeps claiming until its own row appears or nothing due is
    # left; the claimed rows are other suites' finished test rows, which the dispatcher
    # would take anyway. The assertions below are unchanged.
    payload = None
    for _ in range(20):
        payload = one("select coalesce(title,'') || '~' || coalesce(body,'') "
                      " from app.claim_notifications(200) "
                      " where class = 'chat.message';")
        if payload is not None or one(
                "select count(*)::text from app.notifications "
                " where state = 'pending' and deliver_after <= now();") == "0":
            break
    check("the payload is the approved sentence with the sender's name",
          payload is not None and payload.startswith("New message from Ada"),
          str(payload))
    check("AND THE MESSAGE BODY IS NOT IN IT",
          payload is not None and "corner" not in payload and "eight" not in payload,
          str(payload))

    # Belt and braces against the whole table: no column anywhere holds content.
    leaked = one("select count(*)::text from information_schema.columns "
                 " where table_schema = 'app' and table_name = 'notifications' "
                 "   and column_name in ('title','body','preview','payload','message');")
    check("app.notifications has NO content column at all", leaked == "0", str(leaked))

    print("\n=== quiet hours defer in the RECIPIENT's zone")
    # The sender has no quiet hours; the recipient is asleep. Scheduling from
    # the sender's zone would put this in the recipient's night about half the
    # time, which is the bug that is invisible until somebody is woken.
    sql("delete from app.notifications where class = 'chat.message';")
    sql("update app.users set timezone = 'America/St_Johns' where id = '%s';" % b["id"])
    sql("update app.notification_preferences set quiet_start = '00:00', "
        "       quiet_end = '23:59' where user_id = '%s';" % b["id"])
    a["call"]("chat-send", {"conversation_id": conv, "body": "Night owl.",
                            "client_token": str(uuid.uuid4())})
    deferred = one("select (deliver_after > created_at)::text from app.notifications "
                   " where class = 'chat.message' and recipient_id = '%s';" % b["id"])
    check("a notification inside the recipient's quiet window is DEFERRED",
          deferred == "true", str(deferred))
    # And the dispatcher does not take it early.
    status, out = dispatch()
    check("the dispatcher is reachable by job secret",
          status == 200, "%s %s" % (status, str(out)[:200]))
    still = one("select state::text from app.notifications "
                " where class = 'chat.message' and recipient_id = '%s';" % b["id"])
    check("and a deferred notification is NOT dispatched early",
          still == "pending", str(still))

    # The paired control: with the window cleared it goes immediately.
    sql("update app.notification_preferences set quiet_start = null, "
        "       quiet_end = null where user_id = '%s';" % b["id"])
    sql("delete from app.notifications where class = 'chat.message';")
    a["call"]("chat-send", {"conversation_id": conv, "body": "Morning.",
                            "client_token": str(uuid.uuid4())})
    immediate = one("select (deliver_after <= created_at)::text from app.notifications "
                    " where class = 'chat.message' and recipient_id = '%s';" % b["id"])
    check("PAIRED CONTROL — with no quiet window it is scheduled immediately",
          immediate == "true", str(immediate))

    print("\n=== the dispatcher")
    status, out = dispatch()
    check("the dispatcher runs and reports counts",
          status == 200 and isinstance(out.get("claimed"), int),
          "%s %s" % (status, str(out)[:200]))
    check("and it names the provider it used",
          out.get("provider") == "stub", str(out.get("provider")))

    # IDEMPOTENT DELIVERY. A second run must not re-send what the first sent.
    status, again = dispatch()
    check("a second dispatch claims nothing already delivered",
          status == 200 and again.get("claimed") == 0,
          "%s %s" % (status, str(again)[:200]))

    # Unauthenticated and wrong-secret are both refused.
    # AMENDED AT M11-F, 2026-11-18 (F5, approved "fix now"): every scheduled job now refuses in
    # ONE shape — the opaque `200 {"error": "unavailable"}` M5 approved for jobs-maintenance —
    # where this dispatcher alone answered 401. The semantics are unchanged: no secret, no
    # fan-out. A run returns its results; a refusal returns only that one key.
    def refused(status, out):
        return status == 200 and out == {"error": "unavailable"}

    status, out = base.http(
        "POST", "%s/functions/v1/notifications-dispatch" % base.API,
        {"apikey": base.ANON, "content-type": "application/json",
         "x-region": "ca-central-1"}, {})
    check("the dispatcher refuses a call with no job secret",
          refused(status, out), "%s %s" % (status, out))
    status, out = base.http(
        "POST", "%s/functions/v1/notifications-dispatch" % base.API,
        {"apikey": base.ANON, "content-type": "application/json",
         "x-region": "ca-central-1", "x-job-secret": "wrong"}, {})
    check("and one with the wrong secret", refused(status, out), "%s %s" % (status, out))

    # A USER'S SESSION CANNOT DRIVE THE FAN-OUT. There is no user whose session
    # could authorize sending to other people's devices.
    status, out = a["call"]("notifications-dispatch", {})
    check("an authenticated USER cannot run the dispatcher",
          refused(status, out), "%s %s" % (status, out))

    print("\n=== a block suppresses, at delivery time")
    sql("delete from app.notifications where class = 'chat.message';")
    # Scheduled while everything is fine...
    a["call"]("chat-send", {"conversation_id": conv, "body": "Before.",
                            "client_token": str(uuid.uuid4())})
    pending = one("select state::text from app.notifications "
                  " where class = 'chat.message' and recipient_id = '%s';" % b["id"])
    check("PAIRED CONTROL — it is pending before the block",
          pending == "pending", str(pending))

    # ...and the block happens before it is claimed. A real window: quiet hours
    # can hold a notification for hours.
    status, blocked = a["call"]("safety-block", {"user_id": b["id"]})
    check("the block is accepted", status == 200, str(status))

    dispatch()
    after = one("select state::text from app.notifications "
                " where class = 'chat.message' and recipient_id = '%s';" % b["id"])
    check("a notification for a blocked pair is SUPPRESSED at delivery, not sent",
          after == "suppressed", str(after))
    # Suppressed, not deleted: the record that it was scheduled and withheld is
    # worth more than a tidy table.
    kept = one("select count(*)::text from app.notifications "
               " where class = 'chat.message' and recipient_id = '%s';" % b["id"])
    check("and it is kept as a record rather than deleted", kept == "1", str(kept))

    # NOTHING NEW IS ENQUEUED for a blocked pair, in either direction, and
    # neither of them is told anything about the block.
    before_n = one("select count(*)::text from app.notifications;")
    sql("select app.enqueue_notification('%s'::uuid, 'chat.message', 'probe-1', "
        "       '%s'::uuid, null, null);" % (b["id"], a["id"]))
    sql("select app.enqueue_notification('%s'::uuid, 'chat.message', 'probe-2', "
        "       '%s'::uuid, null, null);" % (a["id"], b["id"]))
    after_n = one("select count(*)::text from app.notifications;")
    check("a blocked pair is never enqueued, in either direction",
          before_n == after_n, "%s -> %s" % (before_n, after_n))

    # AND THERE IS NO CLASS THAT COULD ANNOUNCE A BLOCK OR A DECLINE.
    #
    # AMENDED AT M8-D, 2026-11-15 (rule 58). This failed when 0052 added
    # `call.incoming`, which is the assertion doing its job: a new notification
    # class must not pass unnoticed. It is re-pinned to the new complete set
    # rather than loosened — the list is still EXHAUSTIVE, so a fourth class
    # fails here too. `call.incoming` is authorized by the product owner's M8-D
    # instruction that the domain may create a call-notification intent; there
    # is still no class for a block, a report, a Keep Talking decline, a MISSED
    # call or an engagement prompt.
    #
    # AMENDED AT M9-C, 2026-11-18, on the same terms: 0070 added the five approved date
    # classes and this failed, as it should. Re-pinned exhaustively. Still no class for a
    # block, a decline, a streak, a booking status, a trusted contact or feedback.
    #
    # AMENDED AT M10-D, 2026-11-18 (CR-048, approved narrowly): 0082 added `support.reply`, a
    # content-free notice. Re-pinned exhaustively; still no class for a note, an escalation,
    # a resolution or a moderation outcome.
    classes = one("select string_agg(e::text, ',' order by e::text) "
                  " from unnest(enum_range(null::app.notification_class)) e;")
    check("only the authorized classes exist — none for a block, a decline or a streak",
          classes == "call.incoming,chat.message,checkin.due,connection.created,"
                     "date.cancelled,date.confirmed,date.proposed,date.reminder,support.reply",
          str(classes))

    print("\n=== the archive: a blocker may still read the history")
    status, arch = a["call"]("conversations-archive", method="GET")
    rows = arch.get("conversations") or []
    check("the blocker sees the ended conversation in a SEPARATE list",
          status == 200 and len(rows) == 1 and rows[0]["conversation_id"] == conv,
          "%s %s" % (status, str(arch)[:300]))
    check("and it carries no end reason — a block looks like any other ending",
          rows and "end_reason" not in rows[0] and "blocked" not in str(rows[0]).lower(),
          str(rows)[:300])

    status, msgs = a["call"]("chat-messages", {"conversation_id": conv})
    check("the blocker can READ the history",
          status == 200 and len(msgs.get("messages") or []) > 0,
          "%s %s" % (status, str(msgs)[:200]))

    # SYMMETRIC. Serving one side and not the other would make the read path
    # itself a disclosure of which of them acted.
    status_b, msgs_b = b["call"]("chat-messages", {"conversation_id": conv})
    check("and so can the blocked counterparty — the read path discloses nothing",
          status_b == 200
          and len(msgs_b.get("messages") or []) == len(msgs.get("messages") or []),
          "%s %s" % (status_b, str(msgs_b)[:200]))

    # But NEITHER can send, which is what "no interaction resurrection" means.
    for who, label in ((a, "blocker"), (b, "blocked")):
        status, _ = who["call"]("chat-send",
                                {"conversation_id": conv, "body": "after",
                                 "client_token": str(uuid.uuid4())})
        check("the %s still cannot send" % label, status in (403, 404), str(status))

    print("\n=== the deep link re-checks authorization")
    # A notification carries opaque ids and grants nothing. An unrelated account
    # holding them gets the same 404 as one holding nothing.
    c = base.build_profile("nc", "CA-ON", TORONTO, "Cy")
    if c is None:
        print("\n%d checks   FAILURES: %d" % (base.CHECKS, max(base.FAILURES, 1)))
        return 1
    status, _ = c["call"]("chat-header", {"conversation_id": conv})
    check("a stranger holding the deep-link id is refused",
          status == 404, str(status))
    status, _ = c["call"]("chat-messages", {"conversation_id": conv})
    check("and cannot read the conversation it points at", status == 404, str(status))

    print("\n=== logout and account removal")
    status, out = a["call"]("notifications-register", {"revoke": True})
    check("sign-out revokes EVERY device on the account",
          200 <= status < 300 and out.get("revoked", 0) >= 1,
          "%s %s" % (status, str(out)[:200]))
    live = one("select count(*)::text from app.device_tokens "
               " where user_id = '%s' and revoked_at is null;" % a["id"])
    check("and none is left live", live == "0", str(live))

    # ACCOUNT REMOVAL is asserted as the MECHANISM, not as an end-to-end delete.
    #
    # A raw `delete from app.users` is refused on this project, and refused
    # correctly: the audit ledger and the age-eligibility evidence are
    # append-only (rule 44), so deleting an account is a domain operation that
    # erases what policy permits and retains what it requires. That operation is
    # M10's, and it does not exist yet — so the claim here is the narrower true
    # one: every notification table is wired to go WITH the account, and nothing
    # would be left addressing a device belonging to a deleted user.
    c["call"]("notifications-register",
              {"token": "tok-%s-c" % base.STAMP, "platform": "android"})
    had = one("select count(*)::text from app.device_tokens "
              " where user_id = '%s';" % c["id"])
    check("PAIRED CONTROL — the account has a device to be cleaned up",
          had == "1", str(had))

    cascades = one("""
      select string_agg(c.conname || '=' || c.confdeltype::text, ',' order by c.conname)
        from pg_constraint c
       where c.contype = 'f'
         and c.conrelid in ('app.device_tokens'::regclass,
                            'app.notifications'::regclass,
                            'app.notification_preferences'::regclass)
         and confrelid = 'app.users'::regclass;
    """)
    # 'c' is ON DELETE CASCADE. Every user reference on these three tables must
    # carry it, or a deleted account leaves a live token addressing a device.
    # Checked ENTRY BY ENTRY. The first version searched the whole string for a
    # letter and matched one inside a constraint NAME — a check that was wrong
    # about data it had read correctly.
    entries = (cascades or "").split(",")
    check("every user reference on the notification tables is ON DELETE CASCADE",
          len(entries) >= 4 and all(e.endswith("=c") for e in entries if e),
          str(cascades))

    # And the deletion path itself is NOT claimed to exist.
    deletion_fn = one("select to_regproc('app.delete_account')::text;")
    check("account deletion is M10 and is correctly absent, not half-built",
          deletion_fn is None, str(deletion_fn))

    print("\n=== the platform configuration is unchanged")
    for fn in ("notifications-register", "notifications-preferences",
               "conversations-archive"):
        status, out = a["call"](fn, {})
        refused_on_region = (status == 503 and isinstance(out, dict)
                             and out.get("error") == "region_not_pinned")
        check("%s runs in ca-central-1" % fn, not refused_on_region,
              "%s %s" % (status, str(out)[:160]))

    status, cfg = base.http(
        "GET", "https://api.supabase.com/v1/projects/%s/postgrest" % base.PROJECT,
        {"Authorization": "Bearer " + base.MGMT})
    check("db_schema is still public,graphql_public (rule 73)",
          status == 200 and cfg.get("db_schema") == "public,graphql_public",
          "%s %s" % (status, str(cfg.get("db_schema"))))
    for table in ("notifications", "device_tokens"):
        status, _ = base.http(
            "GET", "%s/rest/v1/%s?select=id" % (base.API, table),
            {"apikey": base.ANON, "accept-profile": "app"})
        check("a direct REST read of app.%s is refused" % table,
              status >= 400, str(status))

    print("\n%d checks   FAILURES: %d" % (base.CHECKS, base.FAILURES))
    print("\nNOT PROVEN HERE: a push arriving on a device. TWINNIN_PUSH_PROVIDER")
    print("is `stub` — C17 register entry X5 (FCM) is OPEN and needs a Firebase")
    print("project, its credentials and the subprocessor review.")
    print("Accounts left in place, all on the reserved .invalid TLD (rule 59).")
    return 1 if base.FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
