"""admin_e2e.py — M10-B. The internal moderation tool's server side, through the gateway.

Proves on hosted DEV, with real Auth sessions — every negative PAIRED with a positive (rule 74):

  * a consumer account is refused (`not_an_operator`) where an operator is served;
  * no session is refused; CORS answers only the admin origin;
  * a moderator reads the queue and a report — the narrative exactly as written, `<script>`
    and all — and READING IS AUDITED; decides once; cannot reopen. A safety lead reopens with a
    reason. A deactivated operator can do nothing;
  * the subject's account is unchanged by a review (no enforcement in M10-B).

    set -a; . ./.env; set +a
    python -I tests/hosted/admin_dev.py --operators <scratch>/operators.local.json
    python -I tests/hosted/admin_e2e.py <scratch>/operators.local.json
"""

import json
import sys

sys.path.insert(0, "tests/hosted")

import new_user_match_e2e as base  # noqa: E402

sys.stdout.reconfigure(encoding="utf-8")

FAILURES = 0
CHECKS = 0
FN = base.API + "/functions/v1/admin-moderation"
ORIGIN = "http://127.0.0.1:8787"
NARRATIVE = "He kept messaging after I said no. <script>alert(1)</script>"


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


def admin(token, body, origin=None):
    headers = {"apikey": base.ANON, "content-type": "application/json", "x-region": "ca-central-1"}
    if token:
        headers["authorization"] = "Bearer " + token
    if origin:
        headers["origin"] = origin
    return base.http("POST", FN, headers, body)


def main(creds_path) -> int:
    creds = json.load(open(creds_path, encoding="utf-8"))
    mod = sign_in(creds["moderator"]["email"], creds["moderator"]["password"])
    lead = sign_in(creds["safety_lead"]["email"], creds["safety_lead"]["password"])
    check("operators can sign in", bool(mod and lead))

    a = base.build_profile("adm-a", "CA-ON", base.NEARBY, "Ada")
    b = base.build_profile("adm-b", "US-NY", base.TORONTO, "Bo")
    if a is None or b is None:
        return 1
    # FIXTURE CHANGED BY CR-051 (F3, approved 2026-11-18): a report needs an interaction the
    # reporter actually had with that person. adm-b is US-NY, which DEV deliberately holds NOT
    # interactive, so the pair can never meet through the product; the shared conversation is
    # created server-side as fixture data, exactly as the SQL suites do. The suite still tests
    # what it always tested — the operator side of a report.
    base.sql("with c as (insert into app.conversations (scope) values ('persistent') returning id) "
             "insert into app.conversation_participants (conversation_id, user_id) "
             "select c.id, u from c, unnest(array['%s'::uuid, '%s'::uuid]) u" % (a["id"], b["id"]))
    code, rep = a["call"]("safety-report", {"user_id": b["id"], "reason": "harassment",
                                             "narrative": NARRATIVE, "also_block": True})
    report_id = (rep or {}).get("report_id")
    check("a consumer files a report (setup)", code == 200 and report_id, "http %s %s" % (code, rep))

    print()
    print("=== who may call")
    code, who = admin(mod, {"action": "whoami"})
    check("POSITIVE — an operator is served, with role and permissions FROM THE SERVER",
          code == 200 and who.get("role") == "moderator"
          # AMENDED AT M11-A, 2026-11-18 (CR-047, approved): moderators may read restrictions
          # and apply a TEMPORARY one. Re-pinned exhaustively.
          and who.get("permissions") == ["enforcement.apply_temporary", "enforcement.read",
                                         "reports.read", "reports.review"], "http %s %s" % (code, who))
    code, out = a["call"]("admin-moderation", {"action": "whoami"})
    check("a CONSUMER account is refused as not an operator", code == 403 and out.get("error") == "not_an_operator",
          "http %s %s" % (code, out))
    code, out = admin(None, {"action": "whoami"})
    check("no session is refused", code == 401, "http %s" % code)

    print()
    print("=== the queue and the report")
    code, q = admin(mod, {"action": "queue"})
    row = next((r for r in q.get("reports", []) if r["report_id"] == report_id), None)
    check("the new report is in the queue", code == 200 and row is not None, "http %s" % code)
    check("flagged cross-border (CA → US: the stricter standard)", row and row["cross_border"] is True, json.dumps(row))
    check("the queue carries NO narrative", row and "narrative" not in row, json.dumps(row))
    code, d = admin(mod, {"action": "report", "report_id": report_id})
    rep = d.get("report", {})
    check("the operator reads the narrative EXACTLY as written (markup included, as text)",
          code == 200 and rep.get("narrative") == NARRATIVE, "http %s" % code)
    viewed = base.sql("select count(*)::int n from audit.events where event_type = 'moderation.report_viewed' "
                      "and subject_id = '%s' and actor_type = 'operator'" % report_id)[0]["n"]
    check("READING IS AUDITED, as the operator", viewed >= 1, str(viewed))
    leaked = base.sql("select count(*)::int n from audit.events where subject_id = '%s' "
                      "and (coalesce(after_state::text,'') like '%%messaging%%' or coalesce(reason,'') like '%%messaging%%')"
                      % report_id)[0]["n"]
    check("and no audit row carries the narrative", leaked == 0, str(leaked))

    # BASELINE, measured rather than assumed: the subject's interaction gate before any review.
    # (DEV has no age policy in force for US-NY, so this account is correctly NOT eligible;
    # the first draft assumed it was and read that as a change.)
    before = base.sql("select app.is_interactive('%s') ok" % b["id"])[0]["ok"]

    print()
    print("=== deciding")
    code, out = admin(mod, {"action": "review", "report_id": report_id, "outcome": "made_up"})
    check("an outcome outside the fixed set is refused", code == 400, "http %s" % code)
    code, out = admin(mod, {"action": "review", "report_id": report_id, "outcome": "violation_noted",
                            "note": "Contact after refusal."})
    check("POSITIVE — a moderator records a decision", code == 201 and out.get("review_id"), "http %s %s" % (code, out))
    code, out = admin(mod, {"action": "review", "report_id": report_id, "outcome": "no_violation"})
    check("a reviewed report is not reviewed again", code == 422 and out.get("error") == "already_reviewed",
          "http %s %s" % (code, out))
    code, out = admin(mod, {"action": "reopen", "report_id": report_id, "reason": "second look"})
    check("a MODERATOR cannot reopen", code == 403 and out.get("error") == "operator_forbidden", "http %s %s" % (code, out))
    code, out = admin(lead, {"action": "reopen", "report_id": report_id, "reason": "second look"})
    check("PAIRED — a SAFETY LEAD can", code == 200 and out.get("reopened") is True, "http %s %s" % (code, out))
    after = base.sql("select app.is_interactive('%s') ok" % b["id"])[0]["ok"]
    check("the subject's interaction gate is UNCHANGED by a review (no enforcement; rule 63)",
          after == before, "%s -> %s" % (before, after))

    print()
    print("=== CORS and deactivation")
    code, _ = base.http("OPTIONS", FN, {"origin": ORIGIN, "access-control-request-method": "POST",
                                        "access-control-request-headers": "authorization,content-type,apikey"})
    check("the admin origin's preflight is answered", code in (200, 204), "http %s" % code)
    import urllib.request
    def acao(origin):
        req = urllib.request.Request(FN, method="OPTIONS", headers={"Origin": origin,
                                     "Access-Control-Request-Method": "POST"})
        try:
            with urllib.request.urlopen(req, timeout=30) as r:
                return r.headers.get("Access-Control-Allow-Origin")
        except Exception as e:  # noqa: BLE001
            return getattr(e, "headers", {}).get("Access-Control-Allow-Origin") if hasattr(e, "headers") else None
    check("CORS allows the admin origin", acao(ORIGIN) == ORIGIN, str(acao(ORIGIN)))
    check("and no other origin", acao("https://evil.example") in (None, ""), str(acao("https://evil.example")))

    base.sql("update app.operators set active = false, deactivated_at = now() where auth_subject = '%s'"
             % creds["moderator"]["auth_subject"])
    code, out = admin(mod, {"action": "queue"})
    check("a DEACTIVATED operator, with a still-valid session, can do nothing", code == 403, "http %s %s" % (code, out))
    base.sql("update app.operators set active = true, deactivated_at = null where auth_subject = '%s'"
             % creds["moderator"]["auth_subject"])

    print()
    print("CHECKS: %d   FAILURES: %d" % (CHECKS, FAILURES))
    return 1 if FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1]))
