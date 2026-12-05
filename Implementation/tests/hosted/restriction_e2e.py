"""restriction_e2e.py — M11-A (CR-047). Account restriction, through the gateway, with real Auth.

Every negative PAIRED with a positive (rule 74):

  * enforcement follows a review; a moderator applies only a temporary restriction;
  * the restricted person: discovery, sending, calls, games and profile edits refused with
    `account_restricted`; history, connections, report, Help and their notice still answer;
  * the OTHER person (behaviour A): cannot send or call either, told only what a block tells
    them (`cannot_send` / `unavailable`); the connection stays listed;
  * the notice carries kind, category, dates and appeal state — never a rationale or operator;
  * an appeal goes to an independent safety lead: the applying lead is refused, a second lead
    decides; no rationale in the audit ledger;
  * after a lift, everything works again.

    set -a; . ./.env; set +a
    python -I tests/hosted/admin_dev.py --operators <scratch>/operators.local.json
    python -I tests/hosted/restriction_e2e.py <scratch>/operators.local.json
"""

import json
import sys
import uuid

sys.path.insert(0, "tests/hosted")

import new_user_match_e2e as base  # noqa: E402

sys.stdout.reconfigure(encoding="utf-8")

FAILURES = 0
CHECKS = 0
MARK = "RATIONALE-%s" % base.STAMP


def check(name, ok, detail=""):
    global FAILURES, CHECKS
    CHECKS += 1
    print("%s  %s%s" % ("PASS" if ok else "FAIL", name, "" if ok or not detail else "  — %s" % detail))
    if not ok:
        FAILURES += 1


def sign_in(email, password):
    status, out = base.http("POST", base.API + "/auth/v1/token?grant_type=password",
                            {"apikey": base.ANON, "content-type": "application/json"},
                            {"email": email, "password": password})
    return out.get("access_token") if status == 200 else None


def op(token, fn, body):
    return base.http("POST", base.API + "/functions/v1/" + fn,
                     {"apikey": base.ANON, "content-type": "application/json", "x-region": "ca-central-1",
                      "authorization": "Bearer " + token}, body)


def send(person, conv, text):
    return person["call"]("chat-send", {"conversation_id": conv, "body": text, "client_token": str(uuid.uuid4())})


def main(creds_path) -> int:
    creds = json.load(open(creds_path, encoding="utf-8"))
    tok = {k: sign_in(v["email"], v["password"]) for k, v in creds.items()}
    check("operators can sign in", all(tok.values()))
    mod, lead, lead2, agent = tok["moderator"], tok["safety_lead"], tok["safety_lead_2"], tok["support_agent"]

    a = base.build_profile("rst-a", "CA-ON", base.NEARBY, "Ari")
    b = base.build_profile("rst-b", "CA-ON", base.TORONTO, "Bex")
    if a is None or b is None:
        return 1
    # A live connection with its persistent conversation (setup; M8-A's own path is proven by
    # connection_safety_e2e).
    conv = base.sql("""with c as (insert into app.conversations (scope) values ('persistent') returning id),
         p as (insert into app.conversation_participants (conversation_id, user_id)
               select c.id, u from c, unnest(array['%s'::uuid, '%s'::uuid]) u returning conversation_id)
      insert into app.connections (user_a, user_b, conversation_id)
      select least('%s'::uuid, '%s'::uuid), greatest('%s'::uuid, '%s'::uuid), (select id from c)
      returning conversation_id""" % (a["id"], b["id"], a["id"], b["id"], a["id"], b["id"]))[0]["conversation_id"]
    conn = base.sql("select id from app.connections where conversation_id = '%s'" % conv)[0]["id"]

    print("\n=== before")
    code, _ = send(b, conv, "hello from b")
    # chat-send answers 201 Created (the first draft expected 200; the server was right).
    check("POSITIVE CONTROL — b can send before any restriction", code == 201, "http %s" % code)
    code, _ = b["call"]("discovery-feed", method="GET")
    check("POSITIVE CONTROL — b reads a feed", code == 200, "http %s" % code)

    code, rep = a["call"]("safety-report", {"user_id": b["id"], "reason": "harassment"})
    report_id = (rep or {}).get("report_id")
    code, out = op(mod, "admin-moderation", {"action": "restrict", "report_id": report_id,
                                             "kind": "temporary_restriction", "category": "harassment",
                                             "days": 7, "rationale": MARK})
    check("no restriction before a review", code == 422 and out.get("error") == "review_required", "http %s %s" % (code, out))
    op(mod, "admin-moderation", {"action": "review", "report_id": report_id, "outcome": "violation_noted"})
    code, out = op(mod, "admin-moderation", {"action": "restrict", "report_id": report_id, "kind": "suspension",
                                             "category": "harassment", "days": 30, "rationale": MARK})
    check("a MODERATOR cannot suspend", code == 403, "http %s %s" % (code, out))
    code, out = op(mod, "admin-moderation", {"action": "restrict", "report_id": report_id,
                                             "kind": "temporary_restriction", "category": "harassment",
                                             "days": 7, "rationale": MARK})
    restriction_id = (out or {}).get("restriction_id")
    check("PAIRED — a moderator applies a 7-day temporary restriction", code == 201 and restriction_id,
          "http %s %s" % (code, out))

    print("\n=== the restricted person")
    for name, fn, body, method in (
        ("send a message", "chat-send", {"conversation_id": conv, "body": "x", "client_token": str(uuid.uuid4())}, "POST"),
        ("read the discovery feed", "discovery-feed", None, "GET"),
        ("edit the profile", "profile-upsert", {"display_name": "Bex"}, "POST"),
        ("start a call", "calls-start", {"connection_id": conn, "medium": "voice"}, "POST"),
    ):
        code, out = b["call"](fn, body, method=method) if method == "GET" else b["call"](fn, body)
        check("refused: %s — `account_restricted`" % name,
              code == 403 and out.get("error") == "account_restricted", "http %s %s" % (code, out))
    code, out = b["call"]("chat-messages", {"conversation_id": conv})
    check("history still reads (read-only)", code == 200, "http %s %s" % (code, str(out)[:120]))
    code, out = b["call"]("connections-list", method="GET")
    check("the connection is still listed for them",
          code == 200 and any(c.get("counterparty_id") == a["id"] for c in out.get("connections", [])),
          "http %s" % code)
    code, out = b["call"]("support-cases", {"action": "list"})
    check("Help & support still answers (protected)", code == 200, "http %s" % code)
    code, out = b["call"]("safety-resources", {})
    check("safety resources still answer (protected)", code == 200, "http %s" % code)
    code, out = b["call"]("restriction-status", {"action": "status"})
    r = (out or {}).get("restriction") or {}
    check("the notice: kind, category, dates, appeal state",
          code == 200 and r.get("kind") == "temporary_restriction" and r.get("category") == "harassment"
          and r.get("expires_at") and r.get("appeal") == "none", "http %s %s" % (code, out))
    check("… and NOTHING else — no rationale, operator, report or reporter",
          set(r) == {"kind", "category", "effective_from", "expires_at", "appeal"} and MARK not in json.dumps(out),
          json.dumps(out)[:200])

    print("\n=== the other person (behaviour A)")
    code, out = send(a, conv, "are you there?")
    check("the other person cannot send either — the same `cannot_send` a block gives",
          code == 403 and out.get("error") == "cannot_send", "http %s %s" % (code, out))
    code, hdr = a["call"]("chat-header", {"conversation_id": conv})
    check("their header says only `unavailable` — never `restricted`",
          code == 200 and "restrict" not in json.dumps(hdr).lower() and "unavailable" in json.dumps(hdr),
          "http %s %s" % (code, json.dumps(hdr)[:200]))
    code, out = a["call"]("calls-start", {"connection_id": conn, "medium": "voice"})
    check("nor can they call — `call_unavailable`", code == 403 and out.get("error") == "call_unavailable",
          "http %s %s" % (code, out))
    code, out = a["call"]("connections-list", method="GET")
    check("the connection stays listed for them too (history preserved)",
          code == 200 and any(c.get("counterparty_id") == b["id"] for c in out.get("connections", [])), "http %s" % code)

    print("\n=== disclosure parity (CR-050)")
    # c: a third synthetic account, connected to A, then made NOT age-eligible (setup by SQL —
    # the eligibility state machine itself is proven elsewhere).
    c = base.build_profile("rst-c", "CA-ON", base.NEARBY, "Cam")
    conv_c = base.sql("""with cv as (insert into app.conversations (scope) values ('persistent') returning id),
         p as (insert into app.conversation_participants (conversation_id, user_id)
               select cv.id, u from cv, unnest(array['%s'::uuid, '%s'::uuid]) u returning conversation_id)
      insert into app.connections (user_a, user_b, conversation_id)
      select least('%s'::uuid, '%s'::uuid), greatest('%s'::uuid, '%s'::uuid), (select id from cv)
      returning conversation_id""" % (a["id"], c["id"], a["id"], c["id"], a["id"], c["id"]))[0]["conversation_id"]
    base.sql("update app.users set age_eligibility_state = 'unknown', age_eligible_at = null where id = '%s'" % c["id"])
    code, out = a["call"]("connections-list", method="GET")
    listed = {x.get("counterparty_id") for x in (out or {}).get("connections", [])}
    check("A sees BOTH the restricted and the ineligible counterparty, listed alike",
          code == 200 and b["id"] in listed and c["id"] in listed, "http %s" % code)
    personal = ("conversation_id", "counterparty_id", "display_name", "connected_at", "origin_game_type",
                "carried_level", "connection_id",
                # The conversation's OWN history length — about the thread, not the counterparty.
                "latest_seq")
    h_b = {k: v for k, v in (a["call"]("chat-header", {"conversation_id": conv})[1] or {}).items() if k not in personal}
    h_c = {k: v for k, v in (a["call"]("chat-header", {"conversation_id": conv_c})[1] or {}).items() if k not in personal}
    check("their chat headers are IDENTICAL apart from who they are", h_b == h_c,
          "%s / %s" % (json.dumps(h_b)[:160], json.dumps(h_c)[:160]))
    code_b, out_b = send(a, conv, "hi")
    code_c, out_c = send(a, conv_c, "hi")
    check("sending to either gives the SAME refusal",
          (code_b, (out_b or {}).get("error")) == (code_c, (out_c or {}).get("error")),
          "%s %s / %s %s" % (code_b, out_b, code_c, out_c))

    print("\n=== appeal")
    code, out = b["call"]("restriction-status", {"action": "appeal", "body": "I think this is a mistake."})
    case1 = (out or {}).get("case_id")
    check("the person appeals in-app", code == 201 and case1, "http %s %s" % (code, out))
    code, out = b["call"]("restriction-status", {"action": "appeal", "body": "again"})
    check("one open appeal at a time", code == 422 and out.get("error") == "appeal_open", "http %s %s" % (code, out))
    code, out = op(agent, "admin-support", {"action": "decide_appeal", "case_id": case1, "lift": True, "reason": "x"})
    check("a support agent cannot decide an appeal", code == 403, "http %s %s" % (code, out))
    code, out = op(lead, "admin-support", {"action": "decide_appeal", "case_id": case1, "lift": True,
                                           "reason": "mutual contact"})
    check("PAIRED — a safety lead (who did not apply it) lifts it", code == 200, "http %s %s" % (code, out))
    code, _ = send(b, conv, "back")
    check("after the lift, sending works again", code == 201, "http %s" % code)

    # Independence: the lead applies one; that lead may not decide its appeal; another lead may.
    code, out = op(lead, "admin-moderation", {"action": "restrict", "report_id": report_id, "kind": "suspension",
                                              "category": "harassment", "days": 30, "rationale": MARK})
    rid2 = (out or {}).get("restriction_id")
    check("a safety lead suspends", code == 201 and rid2, "http %s %s" % (code, out))
    code, out = b["call"]("restriction-status", {"action": "appeal", "body": "Please review."})
    case2 = (out or {}).get("case_id")
    code, out = op(lead, "admin-support", {"action": "decide_appeal", "case_id": case2, "lift": True, "reason": "x"})
    check("the lead who APPLIED it cannot decide the appeal — `appeal_not_independent`",
          code == 403 and out.get("error") == "appeal_not_independent", "http %s %s" % (code, out))
    code, out = op(lead2, "admin-support", {"action": "decide_appeal", "case_id": case2, "lift": False,
                                            "reason": "upheld after review"})
    check("an independent lead UPHOLDS it", code == 200, "http %s %s" % (code, out))
    code, out = b["call"]("restriction-status", {"action": "status"})
    check("… and it stands, the appeal marked decided",
          ((out or {}).get("restriction") or {}).get("appeal") == "decided", json.dumps(out)[:160])
    code, out = op(lead2, "admin-moderation", {"action": "lift", "restriction_id": rid2, "reason": "test cleanup"})
    check("a lead lifts it (cleanup), with a reason", code == 200, "http %s %s" % (code, out))

    leaked = base.sql("select count(*)::int n from audit.events where coalesce(after_state::text,'') like '%%%s%%' "
                      "or coalesce(reason,'') like '%%%s%%'" % (MARK, MARK))[0]["n"]
    check("the internal rationale never reached the audit ledger", leaked == 0, str(leaked))

    print("\nCHECKS: %d   FAILURES: %d" % (CHECKS, FAILURES))
    return 1 if FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1]))
