"""kill_switch_e2e.py — M11-E / CR-055. The jurisdiction kill switch, through the gateway, with real Auth.

The SQL drill (suite 480) proves the domain rules in a rolled-back transaction. This proves what a CLIENT sees: the
`serve()` jurisdiction gate, the error codes and the protected endpoints, on the deployed functions.

US-TX is suspended because DEV has NO other US-TX account (checked before the run): the suspension touches only the
synthetic people created here. The release state is restored in `finally` and VERIFIED, as every DEV setting switched
for a test must be. Every negative is paired with a positive control taken before suspension or on the open side
(rule 74).

    set -a; . ./.env; set +a
    python -I tests/hosted/kill_switch_e2e.py
"""

import json
import sys
import uuid

sys.path.insert(0, "tests/hosted")

import new_user_match_e2e as base  # noqa: E402

sys.stdout.reconfigure(encoding="utf-8")

FAILURES = 0
CHECKS = 0
CLOSED = "US-TX"
AUSTIN = (30.2672, -97.7431)
APPROVER = "TEST kill_switch_e2e (synthetic drill)"


def check(name, ok, detail=""):
    global FAILURES, CHECKS
    CHECKS += 1
    print("%s  %s%s" % ("PASS" if ok else "FAIL", name, "" if ok or not detail else "  — %s" % detail))
    if not ok:
        FAILURES += 1


def send(person, conv, text):
    return person["call"]("chat-send", {"conversation_id": conv, "body": text, "client_token": str(uuid.uuid4())})


def resolve(code):
    return base.http("POST", base.API + "/functions/v1/jurisdiction-resolve",
                     {"apikey": base.ANON, "x-region": "ca-central-1", "content-type": "application/json"},
                     {"jurisdiction_code": code})


def state():
    return base.sql("select state::text s from policy.jurisdiction_release where jurisdiction_code = '%s'" % CLOSED)[0]["s"]


def set_state(new, reason):
    """True when the server accepted the change. A refusal is returned, not exited on (base.sql exits)."""
    status, _ = base.http(
        "POST", "https://api.supabase.com/v1/projects/%s/database/query" % base.PROJECT,
        {"Authorization": "Bearer " + base.MGMT, "Content-Type": "application/json"},
        {"query": "select policy.set_release_state('%s', '%s', '%s', %s)"
                  % (CLOSED, new, APPROVER, "null" if reason is None else "'%s'" % reason)})
    return status < 300


def main() -> int:
    # CORRECTED 2026-11-20 (rule 58). The first version counted EVERY account in US-TX, so the drill refused to run a
    # second time: its own synthetic account from the previous run is still there (hosted DEV accounts are never
    # deleted). The property that matters is unchanged — the suspension touches NOBODY ELSE — so the count excludes
    # only this drill's own `.invalid` accounts, and the run also requires that none of them holds a live call,
    # an active game or a pending invitation that the suspension would close.
    others = base.sql("select count(*)::int n from app.users u join auth.users a on a.id = u.id "
                      "where u.jurisdiction_code = '%s' and a.email not like 'newmatch.ks-a.%%@twinnin-dev.invalid'"
                      % CLOSED)[0]["n"]
    check("precondition: no other DEV account lives in %s (the drill touches nobody else)" % CLOSED, others == 0,
          str(others))
    inflight = base.sql(
        "with tx as (select id from app.users where jurisdiction_code = '%s') select "
        "(select count(*) from app.calls c where c.state <> 'ended' and (c.initiator_id in (select id from tx) "
        "   or c.recipient_id in (select id from tx)))"
        " + (select count(*) from app.game_sessions s where s.status = 'active' and (s.user_lo in (select id from tx) "
        "   or s.user_hi in (select id from tx)))"
        " + (select count(*) from app.game_invitations i where i.status = 'pending' and (i.inviter_id in "
        "   (select id from tx) or i.invitee_id in (select id from tx))) as n" % CLOSED)[0]["n"]
    check("precondition: nothing in flight in %s that a suspension would close" % CLOSED, int(inflight) == 0,
          str(inflight))
    others += int(inflight)
    if others:
        return 1
    original = state()

    a = base.build_profile("ks-a", CLOSED, AUSTIN, "Tex")     # will be in the suspended jurisdiction
    b = base.build_profile("ks-b", "CA-ON", base.TORONTO, "Ona")  # stays open
    if a is None or b is None:
        return 1
    conv = base.sql("""with c as (insert into app.conversations (scope) values ('persistent') returning id),
         p as (insert into app.conversation_participants (conversation_id, user_id)
               select c.id, u from c, unnest(array['%s'::uuid, '%s'::uuid]) u returning conversation_id)
      insert into app.connections (user_a, user_b, conversation_id)
      select least('%s'::uuid, '%s'::uuid), greatest('%s'::uuid, '%s'::uuid), (select id from c)
      returning conversation_id""" % (a["id"], b["id"], a["id"], b["id"], a["id"], b["id"]))[0]["conversation_id"]
    conn = base.sql("select id from app.connections where conversation_id = '%s'" % conv)[0]["id"]

    print("\n=== before (positive controls)")
    code, _ = send(a, conv, "hello from texas")
    check("POSITIVE — A (US-TX) sends before suspension", code == 201, "http %s" % code)
    code, _ = send(b, conv, "hello from ontario")
    check("POSITIVE — B (CA-ON) sends before suspension", code == 201, "http %s" % code)
    code, _ = a["call"]("discovery-feed", method="GET")
    check("POSITIVE — A reads a feed", code == 200, "http %s" % code)
    code, out = resolve(CLOSED)
    check("POSITIVE — registration in %s resolves before suspension" % CLOSED,
          code == 200 and bool((out or {}).get("resolution")), "http %s %s" % (code, str(out)[:120]))

    try:
        check("%s is suspended" % CLOSED, set_state("suspended", "hosted kill-switch drill") and state() == "suspended")

        print("\n=== registration")
        code, out = resolve(CLOSED)
        check("a NEW registration in %s gets no resolution (`registration_available: false`)" % CLOSED,
              code == 200 and out.get("registration_available") is False and not out.get("resolution"),
              "http %s %s" % (code, str(out)[:120]))
        code, out = resolve("CA-ON")
        check("POSITIVE — registration in the open jurisdiction still resolves",
              code == 200 and bool(out.get("resolution")), "http %s" % code)

        print("\n=== the person in the suspended jurisdiction — `jurisdiction_unavailable`, never `account_restricted`")
        for name, fn, body, method in (
            ("send a message", "chat-send", {"conversation_id": conv, "body": "x", "client_token": str(uuid.uuid4())}, "POST"),
            ("read the discovery feed", "discovery-feed", None, "GET"),
            ("edit the profile", "profile-upsert", {"display_name": "Tex"}, "POST"),
            ("start a call", "calls-start", {"connection_id": conn, "medium": "voice"}, "POST"),
            ("open a date plan", "dates-plan", {"conversation_id": conv}, "POST"),
        ):
            code, out = a["call"](fn, body, method=method) if method == "GET" else a["call"](fn, body)
            check("refused: %s — 403 `jurisdiction_unavailable`" % name,
                  code == 403 and (out or {}).get("error") == "jurisdiction_unavailable", "http %s %s" % (code, out))
        print("\n=== protected capabilities stay available")
        code, out = a["call"]("chat-messages", {"conversation_id": conv})
        check("history still reads", code == 200 and len((out or {}).get("messages", [])) == 2,
              "http %s %s" % (code, str(out)[:120]))
        code, out = a["call"]("connections-list", method="GET")
        check("the connection is still listed",
              code == 200 and any(c.get("counterparty_id") == b["id"] for c in out.get("connections", [])),
              "http %s" % code)
        code, _ = a["call"]("support-cases", {"action": "list"})
        check("Help & support answers", code == 200, "http %s" % code)
        code, _ = a["call"]("support-cases", {"action": "open", "category": "data_rights", "body": "drill: my data"})
        check("a data-rights request opens", code in (200, 201), "http %s" % code)
        code, _ = a["call"]("safety-resources", {})
        check("safety resources answer", code == 200, "http %s" % code)
        code, out = a["call"]("restriction-status", {"action": "status"})
        check("there is NO account restriction to show (no SF-09; nothing to appeal)",
              code == 200 and not (out or {}).get("restriction"), "http %s %s" % (code, out))
        code, out = a["call"]("safety-report", {"user_id": b["id"], "reason": "other", "conversation_id": conv})
        check("REPORT works", code in (200, 201), "http %s %s" % (code, out))

        print("\n=== the unaffected counterparty — neutral, names nothing")
        code, out = send(b, conv, "are you there?")
        check("B cannot send — the same `cannot_send` a block or a restriction gives",
              code == 403 and out.get("error") == "cannot_send", "http %s %s" % (code, out))
        code, hdr = b["call"]("chat-header", {"conversation_id": conv})
        text = json.dumps(hdr).lower()
        check("B's header says `unavailable` and nothing about jurisdiction, suspension or restriction",
              code == 200 and "unavailable" in text
              and not any(w in text for w in ("jurisdiction", "suspend", "restrict", "us-tx", "texas", "region")),
              "http %s %s" % (code, text[:200]))
        code, out = b["call"]("calls-start", {"connection_id": conn, "medium": "voice"})
        check("B cannot call — `call_unavailable`", code == 403 and out.get("error") == "call_unavailable",
              "http %s %s" % (code, out))
        code, out = b["call"]("connections-list", method="GET")
        check("the connection stays listed for B (history preserved)",
              code == 200 and any(c.get("counterparty_id") == a["id"] for c in out.get("connections", [])),
              "http %s" % code)
        code, out = b["call"]("chat-messages", {"conversation_id": conv})
        check("B still reads the history", code == 200 and len((out or {}).get("messages", [])) == 2, "http %s" % code)
        code, _ = b["call"]("discovery-feed", method="GET")
        check("POSITIVE — B's own feed still answers (B is not affected)", code == 200, "http %s" % code)

        print("\n=== reopening")
        refused = not set_state(original, None)
        check("reopening WITHOUT a stated reason is refused", refused and state() == "suspended", state())
        check("reopening WITH a reason is accepted",
              set_state(original, "TEST kill_switch_e2e: synthetic legal reopening") and state() == original, state())
        code, _ = send(a, conv, "back")
        check("after reopening, A sends again", code == 201, "http %s" % code)
        code, _ = send(b, conv, "welcome back")
        check("after reopening, B sends again", code == 201, "http %s" % code)
        code, out = resolve(CLOSED)
        check("after reopening, registration resolves again", code == 200 and bool(out.get("resolution")),
              "http %s" % code)
    finally:
        if state() != original:
            set_state(original, "TEST kill_switch_e2e: restore in finally")
        check("DEV restored: %s is back to `%s` (verified independently)" % (CLOSED, original), state() == original,
              state())

    print("\nCHECKS: %d   FAILURES: %d" % (CHECKS, FAILURES))
    return 1 if FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
