"""date_safety_e2e.py — M9-C, through the deployed endpoints.

WHAT IS UNDER TEST, against the Canadian DEV project with real Auth JWTs and real Google
venue data:

  1. DATE NOTIFICATIONS — a proposal tells the other person; the SERVER's confirmation tells
     both and schedules each person's reminder in THEIR OWN stored timezone; a cancellation
     tells the other person and withdraws both reminders.
  2. THE SAFETY CHECK-IN (D-M9-03 Option B) — private to its owner; nothing before the grace
     runs out; then ONE neutral message to the trusted contact carrying only the details the
     person chose, and NEVER the other participant; a provider failure is not a
     notification; one tap after the alert sends a follow-up; the contact's details are then
     deleted.
  3. HOW DID IT GO? — closed before the date, final once given, invisible to the other
     person.

The trusted contact is reached through the DEV outbox: nothing leaves the system, and the
job returns to ITS OWN CALLER what the contact would have received, address masked.

DEV only; synthetic accounts on the reserved `.invalid` TLD (rule 59).

    set -a; . ./.env; set +a
    python -I tests/hosted/date_safety_e2e.py
"""

import json
import os
import sys
import urllib.error
import urllib.request
from datetime import datetime, timedelta, timezone

sys.path.insert(0, "tests/hosted")

import chat_e2e as chat  # noqa: E402
import new_user_match_e2e as base  # noqa: E402

sys.stdout.reconfigure(encoding="utf-8")

FAILURES = 0
CHECKS = 0
JOB = os.environ["SUPABASE_URL"].rstrip("/") + "/functions/v1/checkins-dispatch"


def check(name, ok, detail=""):
    global FAILURES, CHECKS
    CHECKS += 1
    print("%s  %s%s" % ("PASS" if ok else "FAIL", name,
                        "" if ok or not detail else "  — %s" % detail))
    if not ok:
        FAILURES += 1
    return ok


def iso(dt):
    return dt.astimezone(timezone.utc).isoformat()


def job(at):
    """Runs the REAL check-in worker with the DEV clock set to `at`."""
    req = urllib.request.Request(
        JOB, data=json.dumps({"at": iso(at)}).encode(), method="POST",
        headers={"content-type": "application/json",
                 "x-job-secret": os.environ["TWINNIN_JOB_SECRET"],
                 "Authorization": "Bearer " + os.environ["SUPABASE_ANON_KEY"]})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read().decode())


def confirm(body):
    """The trusted contact's own page call: no user session, only the one-time token."""
    req = urllib.request.Request(
        os.environ["SUPABASE_URL"].rstrip("/") + "/functions/v1/contact-confirm",
        data=json.dumps(body).encode(), method="POST",
        headers={"content-type": "application/json",
                 "Authorization": "Bearer " + os.environ["SUPABASE_ANON_KEY"]})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return r.status, json.loads(r.read().decode())
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read().decode() or "{}")


def secret(name, value):
    req = urllib.request.Request(
        "https://api.supabase.com/v1/projects/xzscnstibtjcdgsygqlt/secrets",
        data=json.dumps([{"name": name, "value": value}]).encode(), method="POST",
        headers={"Authorization": "Bearer " + os.environ["SUPABASE_ACCESS_TOKEN"],
                 "Content-Type": "application/json"})
    with urllib.request.urlopen(req) as r:
        return r.status


def main():
    print("=== fixtures: a connected pair in two timezones ===")
    a = base.build_profile("ds-a", "CA-ON", base.NEARBY, "Ada")
    b = base.build_profile("ds-b", "CA-ON", base.TORONTO, "Bo")
    if a is None or b is None:
        return 1
    _session, conv = chat.connect(a, b)
    if conv is None:
        return 1
    ta, tb = a["call"], b["call"]
    base.sql("update app.users set timezone = 'America/Toronto' where id = '%s'" % a["id"])
    base.sql("update app.users set timezone = 'America/Vancouver' where id = '%s'" % b["id"])
    # Remove M8's quiet windows the profile fixtures may carry, so the arithmetic is exact.
    base.sql("delete from app.notification_preferences where user_id in ('%s','%s')" % (a["id"], b["id"]))
    b_name = base.sql("select display_name from app.profiles where user_id = '%s'" % b["id"])[0]["display_name"]

    print()
    print("=== 1. date notifications")
    # ONE COPY OF POLICY (0072): the form's values come through the gateway from the rows
    # the server enforces.
    code, st = ta("dates-checkin", {"action": "settings"})
    pol = (st or {}).get("settings") or {}
    check("the check-in form's policy is served, and is the approved set",
          code == 200 and pol.get("grace_choices") == [15, 30, 60, 120]
          and pol.get("grace_default") == 30 and pol.get("due_default_after") == 180,
          json.dumps(st))

    code, plan = ta("dates-plan", {"conversation_id": conv})
    plan_id = plan.get("plan_id")
    code, areas = ta("dates-venues", {"areas_only": True})
    downtown = next(x["area_id"] for x in areas["areas"] if "Downtown" in x["name"])
    code, cafes = ta("dates-venues", {"area_id": downtown, "category": "cafe"})
    when = (datetime.now(timezone.utc) + timedelta(days=3)).replace(
        hour=22, minute=0, second=0, microsecond=0)
    code, opt = ta("dates-option", {
        "plan_id": plan_id, "place_id": cafes["venues"][0]["id"], "area_id": downtown,
        "date_type": "coffee", "when": iso(when),
    })
    option_id = opt.get("option_id")
    check("a Google option is proposed", code == 201, "http %s %s" % (code, json.dumps(opt)))
    rows = base.sql("select recipient_id, actor_id from app.notifications where class = 'date.proposed' "
                    "and dedupe_key = 'date.proposed:%s'" % option_id)
    check("the proposal notifies the OTHER participant only",
          len(rows) == 1 and rows[0]["recipient_id"] == b["id"] and rows[0]["actor_id"] == a["id"],
          json.dumps(rows))

    ta("dates-vote", {"option_id": option_id})
    code, voted = tb("dates-vote", {"option_id": option_id})
    check("the server confirms the plan", voted.get("confirmed_option_id") == option_id, json.dumps(voted))
    rows = base.sql("select recipient_id from app.notifications where dedupe_key = 'date.confirmed:%s'" % plan_id)
    check("confirmation notifies BOTH", {r["recipient_id"] for r in rows} == {a["id"], b["id"]})
    rem = {r["recipient_id"]: r["deliver_after"] for r in base.sql(
        "select recipient_id, deliver_after from app.notifications where dedupe_key = 'date.reminder:%s'" % plan_id)}
    expected = when - timedelta(hours=2)
    check("each participant has a reminder two hours before",
          all(datetime.fromisoformat(v.replace("Z", "+00:00")) == expected for v in rem.values())
          and len(rem) == 2, json.dumps(rem))

    # QUIET HOURS IN THE RECIPIENT'S OWN ZONE: give B a window around B's local reminder time,
    # then re-schedule by cancelling and re-confirming would disturb the plan — instead check
    # the resolver directly, through B's stored zone, at the same instant.
    local_b = base.sql("select ((timestamptz '%s') at time zone 'America/Vancouver')::time as t" % iso(expected))[0]["t"]
    base.sql("insert into app.notification_preferences (user_id, quiet_start, quiet_end) values "
             "('%s', (time '%s' - interval '1 hour')::time, (time '%s' + interval '1 hour')::time)"
             % (b["id"], local_b, local_b))
    held = base.sql("select app.next_delivery_time('%s', timestamptz '%s') as t" % (b["id"], iso(expected)))[0]["t"]
    unheld = base.sql("select app.next_delivery_time('%s', timestamptz '%s') as t" % (a["id"], iso(expected)))[0]["t"]
    check("the same instant is HELD for B by B's quiet hours, and not for A",
          datetime.fromisoformat(held.replace("Z", "+00:00")) == expected + timedelta(hours=1)
          and datetime.fromisoformat(unheld.replace("Z", "+00:00")) == expected,
          "%s / %s" % (held, unheld))
    base.sql("delete from app.notification_preferences where user_id = '%s'" % b["id"])

    print()
    print("=== 2. the safety check-in")
    due = when + timedelta(hours=3)
    code, ck = ta("dates-checkin", {
        "action": "schedule", "plan_id": plan_id, "due_at": iso(due), "grace_minutes": 15,
        "sender_name": "Ada", "contact_name": "Sam", "contact_channel": "sms",
        "contact_address": "+14165550123", "contact_locale": "en-CA",
        "share_time": True, "share_venue": True,
    })
    checkin_id = ck.get("checkin_id")
    check("a check-in is scheduled", code == 201 and checkin_id, "http %s %s" % (code, json.dumps(ck)))
    check("its reminder is at the chosen time", ck.get("reminder_at", "").startswith(iso(due)[:16]),
          ck.get("reminder_at"))

    code, past = ta("dates-checkin", {
        "action": "schedule", "plan_id": plan_id, "due_at": iso(datetime.now(timezone.utc) - timedelta(minutes=5)),
        "grace_minutes": 15, "sender_name": "Ada", "contact_name": "Sam",
        "contact_channel": "sms", "contact_address": "+14165550123", "contact_locale": "en-CA"})
    check("a past time is refused by name", code == 422 and past.get("error") == "due_in_past",
          "http %s %s" % (code, json.dumps(past)))
    code, bad = tb("dates-checkin", {
        "action": "schedule", "plan_id": plan_id, "due_at": iso(due), "grace_minutes": 15,
        "sender_name": "Bo", "contact_name": "Lee", "contact_channel": "email",
        "contact_address": "not-an-email", "contact_locale": "fr-CA"})
    check("a malformed contact address is refused", code == 422 and bad.get("error") == "contact_invalid",
          "http %s %s" % (code, json.dumps(bad)))

    code, view_b = tb("dates-checkin", {"action": "view", "plan_id": plan_id})
    check("the other participant cannot see that A has a check-in",
          code == 200 and view_b.get("checkin") is None, json.dumps(view_b))
    code, poke = tb("dates-checkin", {"action": "ok", "checkin_id": checkin_id})
    check("nor resolve it — it is 'not found'", code == 404, "http %s" % code)
    code, view_a = ta("dates-checkin", {"action": "view", "plan_id": plan_id})
    hint = (view_a.get("checkin") or {}).get("contact_hint")
    check("its owner sees it, with the address MASKED", hint == "•••23", json.dumps(view_a))
    check("and the response never carries the whole address", "4165550123" not in json.dumps(view_a))

    # M9-D. NAMING IS NOT CONSENT: the first — and until they agree, the only — message a
    # contact can receive is the REQUEST, saying what Twinnin may send.
    check("the contact is PENDING until they agree",
          (view_a.get("checkin") or {}).get("contact_state") == "pending", json.dumps(view_a))
    out = job(due + timedelta(minutes=10))
    req_msgs = [m for m in out.get("outbox", []) if m.get("to") == "•••23"]
    req_text = req_msgs[0]["text"] if req_msgs else ""
    print("    the contact's request: %s" % req_text)
    check("the first message is the REQUEST, naming what may be sent",
          len(req_msgs) == 1 and req_text.startswith("Ada would like you as their trusted contact")
          and "never says who they are with" in req_text and "never contacts police" in req_text,
          json.dumps(out))
    check("and it says nothing about the date", "Toronto" not in req_text and b_name not in req_text)
    # SCOPED TO THIS SUITE'S CONTACT (M9-D, 2026-11-18 — the HARNESS was wrong, rule 58). The
    # clock-forwarded job runs over the whole shared DEV project; after the M9-D device run it
    # also claimed the device pair's check-in, whose contact HAD agreed and whose time had
    # come in the forwarded clock, so it was rightly alerted. "claimed == 0" counted that.
    check("nothing else is sent to THIS contact before the grace runs out",
          not any(m.get("to") == "•••23" and "hasn't checked in" in m.get("text", "")
                  for m in out.get("outbox", [])), json.dumps(out))
    token = req_text.rsplit("/", 1)[-1].split()[0] if req_text else ""

    # FAIL-CLOSED: the grace runs out and the contact has not agreed — nobody is told.
    out = job(due + timedelta(minutes=16))
    alerts = [m for m in out.get("outbox", []) if "hasn't checked in" in m.get("text", "")]
    row = base.sql("select state::text, notified_at, last_error_code from app.date_checkins "
                   "where id = '%s'" % checkin_id)[0]
    check("FAIL-CLOSED: past the grace, an UNCONFIRMED contact is never alerted",
          not alerts and row["state"] == "due" and row["notified_at"] is None
          and row["last_error_code"] == "contact_unconfirmed", json.dumps({"job": out, "row": row}))

    # THE CONTACT'S OWN ANSWER, through the public endpoint with the one-time token.
    code, bad_view = confirm({"action": "view", "token": "0" * 64})
    check("a wrong link is 'not found'", code == 404, "http %s" % code)
    code, page = confirm({"action": "view", "token": token})
    check("the page describes what Twinnin may send, with the name the person chose",
          code == 200 and page.get("state") == "pending"
          and page.get("description", "").startswith("Ada would like you") and "4165550123" not in json.dumps(page),
          "http %s %s" % (code, json.dumps(page)))
    code, agreed = confirm({"action": "decide", "token": token, "accept": True})
    check("the contact AGREES", code == 200 and agreed.get("state") == "confirmed",
          "http %s %s" % (code, json.dumps(agreed)))
    code, view_a = ta("dates-checkin", {"action": "view", "plan_id": plan_id})
    check("and the owner sees that they agreed",
          (view_a.get("checkin") or {}).get("contact_state") == "confirmed", json.dumps(view_a))

    # NOT DELIVERED IS NOT NOTIFIED: an unapproved provider fails every attempt.
    secret("TWINNIN_CONTACT_PROVIDER", "no_such_vendor")
    out = job(due + timedelta(minutes=16))
    secret("TWINNIN_CONTACT_PROVIDER", "dev_outbox")
    state = base.sql("select state::text, notified_at, attempts from app.date_checkins where id = '%s'" % checkin_id)[0]
    check("with no approved provider, the attempt FAILS and the check-in is NOT notified",
          out.get("failed", 0) >= 1 and state["state"] == "due" and state["notified_at"] is None,
          json.dumps({"job": out, "row": state}))

    out = job(due + timedelta(minutes=17))
    msgs = [m for m in out.get("outbox", []) if m.get("to") == "•••23"]
    text = msgs[0]["text"] if msgs else ""
    print("    the contact would receive: %s" % text)
    check("after the grace, ONE message to the trusted contact", len(msgs) == 1, json.dumps(out))
    check("it is the approved neutral sentence",
          text.startswith("Ada asked Twinnin to check in after a planned date and hasn't checked in yet."))
    check("with the time the person chose to share, zone named", "The date was planned for" in text
          and ("EST" in text or "EDT" in text or "GMT" in text))
    check("and the place, fetched fresh from Google", "The place:" in text and "Toronto" in text)
    check("and NOTHING about the other participant", b_name not in text and "Bo" not in text.split(),
          b_name)
    check("the address leaves the job masked", "4165550123" not in json.dumps(out))
    state = base.sql("select state::text from app.date_checkins where id = '%s'" % checkin_id)[0]["state"]
    check("the check-in is now NOTIFIED", state == "notified", state)

    code, okr = ta("dates-checkin", {"action": "ok", "checkin_id": checkin_id})
    check("one tap after the alert resolves it, and the contact will be told",
          code == 200 and okr.get("state") == "acknowledged" and okr.get("contact_will_be_told") is True,
          json.dumps(okr))
    out = job(due + timedelta(minutes=20))
    res = [m for m in out.get("outbox", []) if m.get("to") == "•••23"]
    check("the follow-up says they checked in, and nothing else",
          len(res) == 1 and res[0]["text"] == "Ada has checked in with Twinnin. No action is needed.",
          json.dumps(out))
    row = base.sql("select contact_name, contact_address, contact_purged_at from app.date_checkins "
                   "where id = '%s'" % checkin_id)[0]
    check("and the contact's details are then DELETED",
          row["contact_name"] is None and row["contact_address"] is None and row["contact_purged_at"],
          json.dumps(row))

    # B's own check-in, cancelled before its time: nobody is ever told.
    code, ckb = tb("dates-checkin", {
        "action": "schedule", "plan_id": plan_id, "due_at": iso(due), "grace_minutes": 15,
        "sender_name": "Bo", "contact_name": "Lee", "contact_channel": "email",
        "contact_address": "lee@example.invalid", "contact_locale": "fr-CA"})
    code, cancel = tb("dates-checkin", {"action": "cancel", "checkin_id": ckb.get("checkin_id")})
    check("a check-in cancelled before its time is cancelled", cancel.get("state") == "cancelled",
          json.dumps(cancel))
    out = job(due + timedelta(hours=2))
    # FIXED AT M9-D (the harness was wrong, rule 58): this compared against "•••@example.invalid",
    # but the mask is "l•••@example.invalid", so it could never fail. It now matches the real
    # mask and looks for an ALERT — Lee is legitimately sent a REQUEST.
    check("and its contact is never alerted",
          not any(m.get("to") == "l•••@example.invalid" and "hasn't checked in" in m.get("text", "")
                  for m in out.get("outbox", [])), json.dumps(out))

    print()
    print("=== 3. how did it go?")
    code, fb = ta("dates-feedback", {"action": "view", "plan_id": plan_id})
    check("feedback is closed before the date", fb.get("eligible") is False, json.dumps(fb))
    code, early = ta("dates-feedback", {"action": "record", "plan_id": plan_id, "intent": "again"})
    check("and refused", code == 422, "http %s" % code)
    base.sql("update app.date_plan_options set proposed_at = now() - interval '1 day' where id = '%s'" % option_id)
    code, rec = ta("dates-feedback", {"action": "record", "plan_id": plan_id, "intent": "again"})
    check("after the date it is recorded", code == 200 and rec.get("intent") == "again", json.dumps(rec))
    code, again = ta("dates-feedback", {"action": "record", "plan_id": plan_id, "intent": "not_again"})
    check("the first answer is final", again.get("intent") == "again", json.dumps(again))
    code, other = tb("dates-feedback", {"action": "view", "plan_id": plan_id})
    check("the other participant cannot see it", other.get("intent") is None, json.dumps(other))
    check("and nobody is notified about it",
          not base.sql("select 1 from app.notifications where dedupe_key like '%%feedback%%'"))

    print()
    print("=== 4. cancellation")
    base.sql("update app.date_plan_options set proposed_at = now() + interval '3 days' where id = '%s'" % option_id)
    code, _ = tb("dates-cancel", {"plan_id": plan_id})
    pend = base.sql("select count(*) as n from app.notifications where dedupe_key = 'date.reminder:%s' "
                    "and state = 'pending'" % plan_id)[0]["n"]
    check("cancelling withdraws both reminders", pend == 0, str(pend))
    told = base.sql("select recipient_id from app.notifications where dedupe_key = 'date.cancelled:%s'" % plan_id)
    check("and tells the OTHER person only", [r["recipient_id"] for r in told] == [a["id"]], json.dumps(told))

    print()
    print("CHECKS: %d   FAILURES: %d" % (CHECKS, FAILURES))
    return 1 if FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
