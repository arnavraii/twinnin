"""support_e2e.py — M10-D. Support cases, through the gateway, with real Auth sessions.

Every negative PAIRED with a positive (rule 74):

  * help is never gated: an account that is NOT interactive opens a case like one that is;
  * a case is the person's own: someone else's is a 404; the person never sees an internal
    note or an operator's name;
  * operator permissions come from the server: support agents and safety leads handle cases;
    moderators and product leads cannot read them; a consumer is not an operator; CORS answers
    only the admin origin;
  * the lifecycle: reply-and-wait, the person's reply reopens, escalation needs a reason and
    then belongs to safety leads only, resolution;
  * diagnostics are a fixed set of states and counts — no birth date, email or token — and
    reading them, like reading a case, is audited; no case text reaches the ledger.

    set -a; . ./.env; set +a
    python -I tests/hosted/admin_dev.py --operators <scratch>/operators.local.json
    python -I tests/hosted/support_e2e.py <scratch>/operators.local.json

Setup lines printed by `build_profile` for the US-NY account FAIL by design: DEV has no age
policy in force there, which is exactly what makes it the not-interactive account this suite
needs. They are not checks of this suite (the baseline is measured below).
"""

import json
import sys
import urllib.request

sys.path.insert(0, "tests/hosted")

import new_user_match_e2e as base  # noqa: E402

sys.stdout.reconfigure(encoding="utf-8")

FAILURES = 0
CHECKS = 0
FN = base.API + "/functions/v1/admin-support"
ORIGIN = "http://127.0.0.1:8787"
MARK = "SUPPORT-E2E-%s" % base.STAMP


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


def admin(token, body):
    headers = {"apikey": base.ANON, "content-type": "application/json", "x-region": "ca-central-1"}
    if token:
        headers["authorization"] = "Bearer " + token
    return base.http("POST", FN, headers, body)


def acao(origin):
    req = urllib.request.Request(FN, method="OPTIONS", headers={"Origin": origin,
                                 "Access-Control-Request-Method": "POST"})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return r.headers.get("Access-Control-Allow-Origin")
    except Exception as e:  # noqa: BLE001
        return e.headers.get("Access-Control-Allow-Origin") if hasattr(e, "headers") else None


def main(creds_path) -> int:
    creds = json.load(open(creds_path, encoding="utf-8"))
    tok = {k: sign_in(v["email"], v["password"]) for k, v in creds.items()}
    check("operators can sign in", all(tok.values()))
    agent, lead, mod, prod = tok["support_agent"], tok["safety_lead"], tok["moderator"], tok["product_lead"]

    a = base.build_profile("sup-a", "CA-ON", base.NEARBY, "Ana")
    b = base.build_profile("sup-b", "US-NY", base.TORONTO, "Ben")
    if a is None or b is None:
        return 1
    b_on = base.sql("select app.is_interactive('%s') ok" % b["id"])[0]["ok"]
    check("baseline measured: B is NOT interactive", b_on is False, str(b_on))

    print()
    print("=== help is never gated, and a case is the person's own")
    code, out = b["call"]("support-cases", {"action": "open", "category": "account_access",
                                            "body": "I can't finish signing up. %s-B" % MARK})
    case_b = (out or {}).get("case_id")
    check("an account that is NOT interactive opens a case (never gated)", code == 201 and case_b, "http %s %s" % (code, out))
    code, out = a["call"]("support-cases", {"action": "open", "category": "safety",
                                            "body": "Someone I met is frightening me. %s-A" % MARK})
    case_a = (out or {}).get("case_id")
    check("POSITIVE — an interactive person opens a safety case", code == 201 and case_a, "http %s %s" % (code, out))
    code, out = a["call"]("support-cases", {"action": "view", "case_id": case_b})
    check("someone else's case is a 404, like no case at all", code == 404, "http %s %s" % (code, out))
    code, out = a["call"]("support-cases", {"action": "list"})
    mine = {c["case_id"]: c for c in (out or {}).get("cases", [])}
    check("the person's list holds only their own case, shown as in progress",
          code == 200 and case_a in mine and case_b not in mine and mine[case_a]["status"] == "in_progress",
          "http %s %s" % (code, out))
    code, out = a["call"]("support-cases", {"action": "open", "category": "made_up", "body": "x"})
    check("a category outside the fixed set is refused", code == 400, "http %s" % code)

    print()
    print("=== who may handle")
    code, out = a["call"]("admin-support", {"action": "queue"})
    check("a CONSUMER is not an operator", code == 403 and out.get("error") == "not_an_operator", "http %s %s" % (code, out))
    code, _ = admin(None, {"action": "queue"})
    check("no session is refused", code == 401, "http %s" % code)
    for name, t in (("moderator", mod), ("product lead", prod)):
        code, out = admin(t, {"action": "queue"})
        check("a %s cannot read support cases" % name, code == 403 and out.get("error") == "operator_forbidden",
              "http %s %s" % (code, out))
    code, q = admin(agent, {"action": "queue"})
    row = next((r for r in (q or {}).get("cases", []) if r["case_id"] == case_a), None)
    check("PAIRED — a support agent reads the queue; the safety case is URGENT", code == 200 and row and row["urgent"],
          "http %s %s" % (code, row))
    check("the queue carries no message body", row is not None and not any(k in row for k in ("body", "messages")),
          json.dumps(row))
    check("CORS allows the admin origin, and no other", acao(ORIGIN) == ORIGIN
          and acao("https://evil.example") in (None, ""), "%s / %s" % (acao(ORIGIN), acao("https://evil.example")))

    print()
    print("=== diagnostics: states and counts")
    code, out = admin(agent, {"action": "diagnostics", "case_id": case_b})
    d = (out or {}).get("diagnostics") or {}
    check("POSITIVE — the agent reads diagnostics for the requester's own account", code == 200 and d, "http %s" % code)
    check("they say WHY: not interactive, eligibility state (never the evidence)",
          d.get("interactive") is False and d.get("age_eligibility") not in (None, "eligible"), json.dumps(d)[:200])
    check("the key set is fixed",
          sorted(d) == sorted(["account_created_on", "active_connections", "age_eligibility", "deletion_requested",
                               "discoverable", "entitlements", "has_location", "interactive", "jurisdiction_code",
                               "last_active_on", "locale", "notifications", "open_support_cases", "profile",
                               "timezone"]), ",".join(sorted(d)))
    blob = json.dumps(d).lower()
    check("no email, birth date, token or coordinate in them",
          "@" not in blob and "birth" not in blob and "token" not in blob and "latitude" not in blob, blob[:200])
    n = base.sql("select count(*)::int n from audit.events where event_type = 'support.diagnostics_viewed' "
                 "and subject_id = '%s' and actor_type = 'operator' and reason <> ''" % case_b)[0]["n"]
    check("reading diagnostics is AUDITED, with the case as purpose", n >= 1, str(n))
    code, out = admin(mod, {"action": "diagnostics", "case_id": case_b})
    check("a moderator cannot read diagnostics", code == 403, "http %s" % code)

    print()
    print("=== the lifecycle")
    code, out = admin(agent, {"action": "case", "case_id": case_a})
    msgs = ((out or {}).get("case") or {}).get("messages", [])
    check("the agent reads the thread as written", code == 200 and any(MARK in m["body"] for m in msgs), "http %s" % code)
    check("reading a case is AUDITED", base.sql(
        "select count(*)::int n from audit.events where event_type = 'support.case_viewed' and subject_id = '%s'"
        % case_a)[0]["n"] >= 1)
    code, _ = admin(agent, {"action": "note", "case_id": case_a, "body": "internal: %s-NOTE" % MARK})
    check("the agent adds an internal note", code == 201, "http %s" % code)
    code, _ = admin(agent, {"action": "escalate", "case_id": case_a, "reason": ""})
    check("escalation needs a reason", code == 400, "http %s" % code)
    code, _ = admin(agent, {"action": "escalate", "case_id": case_a, "reason": "threat described"})
    check("the agent escalates with a reason", code == 200, "http %s" % code)
    code, out = admin(agent, {"action": "reply", "case_id": case_a, "body": "hello"})
    check("an AGENT cannot act on an escalated case", code == 403 and out.get("error") == "operator_forbidden",
          "http %s %s" % (code, out))
    code, _ = admin(lead, {"action": "reply", "case_id": case_a, "wait": True,
                           "body": "If you are in danger now, contact emergency services. Are you safe right now?"})
    check("PAIRED — a SAFETY LEAD replies on the escalated case", code == 201, "http %s" % code)
    # CR-048: the reply enqueued ONE content-free support.reply for A; the note and the
    # escalation enqueued nothing.
    notes = base.sql("select count(*)::int n, bool_and(actor_id is null and conversation_id is null "
                     "and connection_id is null) bare from app.notifications "
                     "where recipient_id = '%s' and class = 'support.reply'" % a["id"])[0]
    check("CR-048: one support.reply for the reply — none for the note or escalation — carrying no ids",
          notes["n"] == 1 and notes["bare"] is True, json.dumps(notes))
    tpl = base.sql("select string_agg(title || ' ' || coalesce(body, ''), ' | ') t from app.notification_templates "
                   "where class = 'support.reply'")[0]["t"] or ""
    check("CR-048: the lock-screen copy names no case text, category or escalation",
          "frighten" not in tpl.lower() and "safety" not in tpl.lower() and "escalat" not in tpl.lower(), tpl)
    code, out = a["call"]("support-cases", {"action": "view", "case_id": case_a})
    check("the person sees the reply FROM SUPPORT — no internal note, no operator name",
          code == 200 and any(m["from_support"] for m in out.get("messages", []))
          and not any("NOTE" in m["body"] for m in out.get("messages", []))
          and all(set(m) == {"from_support", "body", "at"} for m in out.get("messages", [])),
          "http %s %s" % (code, json.dumps(out)[:200]))
    code, out = admin(lead, {"action": "resources", "case_id": case_a})
    res = (out or {}).get("resources", [])
    check("the case shows the requester's own jurisdiction's safety resources (cited_unverified)",
          code == 200 and res and all(r["status"] == "cited_unverified" for r in res), "http %s %s" % (code, out))
    code, _ = admin(lead, {"action": "resolve", "case_id": case_a, "resolution": "routed_to_safety_resources"})
    check("the safety lead resolves it", code == 200, "http %s" % code)
    code, out = a["call"]("support-cases", {"action": "view", "case_id": case_a})
    check("the person sees it resolved", code == 200 and out.get("status") == "resolved", json.dumps(out)[:120])
    code, _ = a["call"]("support-cases", {"action": "reply", "case_id": case_a, "body": "Thank you, one more thing"})
    code2, out = a["call"]("support-cases", {"action": "view", "case_id": case_a})
    check("the person's reply REOPENS it", code == 200 and out.get("status") == "in_progress", json.dumps(out)[:120])
    # A SAFETY LEAD, who holds the permission — so the refusal is the state machine's, not a
    # missing permission (the first draft asked an agent and accepted either).
    code, out = admin(lead, {"action": "deescalate", "case_id": case_b, "reason": "x"})
    check("an illegal edge is refused by the state machine (de-escalate a case that is not escalated)",
          code == 422 and out.get("error") == "support_transition", "http %s %s" % (code, out))

    leaked = base.sql("select count(*)::int n from audit.events where coalesce(after_state::text,'') like '%%%s%%' "
                      "or coalesce(before_state::text,'') like '%%%s%%' or coalesce(reason,'') like '%%%s%%'"
                      % (MARK, MARK, MARK))[0]["n"]
    check("no case text reached the audit ledger", leaked == 0, str(leaked))

    print()
    print("CHECKS: %d   FAILURES: %d" % (CHECKS, FAILURES))
    return 1 if FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1]))
