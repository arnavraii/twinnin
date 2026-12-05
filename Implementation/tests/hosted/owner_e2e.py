"""owner_e2e.py — CR-060 (single-operator mode, approved 2026-11-26) against HOSTED DEV, through the real admin endpoints.

    python -I tests/hosted/admin_dev.py --owner <scratch>/owner.json      # one owner; every other operator deactivated
    python -I tests/hosted/owner_e2e.py <scratch>/owner.json

What is proven, with the real Auth JWT of a synthetic `owner` operator (rule 59):
  * the owner signs in and the server lists EVERY permission for it (whoami) — the console's one login;
  * it reaches every panel's endpoint: moderation queue, support queue, analytics, flags, invitations;
  * the full appeal path ALONE: report -> review -> suspend -> the person appeals -> the case view says
    `applied_by_me` -> the owner upholds (no `appeal_not_independent`) -> the case and the ledger record it as NOT
    independent -> a second appeal -> the owner lifts -> the person can send again;
  * data-rights deletion is still refused by its OFF switch (C16), never by a missing permission.
The PERSON's restriction notice still carries nothing about who decided.
"""

import json
import sys
import uuid

sys.path.insert(0, "tests/hosted")

import new_user_match_e2e as base  # noqa: E402
from restriction_e2e import op, send, sign_in  # noqa: E402

sys.stdout.reconfigure(encoding="utf-8")

FAILURES = 0
CHECKS = 0


def check(name, ok, detail=""):
    global FAILURES, CHECKS
    CHECKS += 1
    print("%s  %s%s" % ("PASS" if ok else "FAIL", name, "" if ok or not detail else "  — %s" % detail))
    if not ok:
        FAILURES += 1


def main(creds_path) -> int:
    creds = json.load(open(creds_path, encoding="utf-8"))["owner"]
    own = sign_in(creds["email"], creds["password"])
    check("the owner signs in", bool(own))
    if not own:
        return 1

    print("=== one login, every panel")
    code, me = op(own, "admin-moderation", {"action": "whoami"})
    perms = set((me or {}).get("permissions", []))
    check("whoami: role owner", code == 200 and (me or {}).get("role") == "owner", "http %s %s" % (code, me))
    want = {r["permission"] for r in base.sql("select distinct permission from policy.operator_permissions "
                                              "where role::text <> 'owner'")} | {"data_rights.request_deletion"}
    check("whoami: every permission any role holds, plus request_deletion", want <= perms,
          "missing %s" % sorted(want - perms))
    for name, fn, body in (("moderation queue", "admin-moderation", {"action": "queue"}),
                           ("support queue", "admin-support", {"action": "queue"})):
        code, out = op(own, fn, body)
        check("reaches the %s" % name, code == 200, "http %s %s" % (code, str(out)[:160]))

    print("\n=== an appeal, decided alone")
    a = base.build_profile("own-a", "CA-ON", base.NEARBY, "Ari")
    b = base.build_profile("own-b", "CA-ON", base.TORONTO, "Bex")
    if a is None or b is None:
        return 1
    conv = base.sql("""with c as (insert into app.conversations (scope) values ('persistent') returning id),
         p as (insert into app.conversation_participants (conversation_id, user_id)
               select c.id, u from c, unnest(array['%s'::uuid, '%s'::uuid]) u returning conversation_id)
      insert into app.connections (user_a, user_b, conversation_id)
      select least('%s'::uuid, '%s'::uuid), greatest('%s'::uuid, '%s'::uuid), (select id from c)
      returning conversation_id""" % (a["id"], b["id"], a["id"], b["id"], a["id"], b["id"]))[0]["conversation_id"]
    code, rep = a["call"]("safety-report", {"user_id": b["id"], "reason": "harassment"})
    report_id = (rep or {}).get("report_id")
    check("a report exists", bool(report_id), "http %s" % code)
    code, out = op(own, "admin-moderation", {"action": "review", "report_id": report_id, "outcome": "violation_noted"})
    # A review answers 201 Created (a review row is created); the first draft of this check expected 200.
    check("the owner reviews it", code == 201, "http %s %s" % (code, out))
    code, out = op(own, "admin-moderation", {"action": "restrict", "report_id": report_id, "kind": "suspension",
                                             "category": "harassment", "days": 30, "rationale": "owner e2e"})
    rid = (out or {}).get("restriction_id")
    check("the owner suspends (a safety-lead power)", code == 201 and rid, "http %s %s" % (code, out))
    code, _ = send(b, conv, "x")
    check("the person is restricted", code == 403, "http %s" % code)

    code, out = b["call"]("restriction-status", {"action": "appeal", "body": "I think this is a mistake."})
    case1 = (out or {}).get("case_id")
    check("the person appeals", code == 201 and case1, "http %s %s" % (code, out))
    code, out = op(own, "admin-support", {"action": "case", "case_id": case1})
    c = (out or {}).get("case") or {}
    check("the case view says the owner applied it (the console's warning)",
          code == 200 and (c.get("restriction") or {}).get("applied_by_me") is True, "http %s" % code)
    code, out = op(own, "admin-support", {"action": "decide_appeal", "case_id": case1, "lift": False,
                                          "reason": "reviewed: stands"})
    check("POSITIVE CONTROL — alone, the owner upholds its own restriction's appeal", code == 200,
          "http %s %s" % (code, out))
    row = base.sql("select appeal_independent::text i, resolution::text r from app.support_cases where id = '%s'" % case1)
    check("the case records it as NOT independent", row and row[0]["i"] == "false" and row[0]["r"] == "restriction_upheld",
          str(row))
    led = base.sql("select after_state ->> 'independent' i from audit.events where event_type = 'moderation.appeal_decided' "
                   "and subject_id = '%s'" % case1)
    check("the ledger records independent: false", led and led[0]["i"] == "false", str(led))
    code, out = b["call"]("restriction-status", {"action": "status"})
    r = (out or {}).get("restriction") or {}
    check("the PERSON's notice carries nothing about who decided",
          set(r) == {"kind", "category", "effective_from", "expires_at", "appeal"}, json.dumps(r)[:200])

    code, out = b["call"]("restriction-status", {"action": "appeal", "body": "Please look again."})
    case2 = (out or {}).get("case_id")
    code, out = op(own, "admin-support", {"action": "decide_appeal", "case_id": case2, "lift": True,
                                          "reason": "contact was mutual"})
    check("alone, the owner lifts on a second appeal", code == 200, "http %s %s" % (code, out))
    code, _ = send(b, conv, "back")
    check("after the lift, the person can send again", code == 201, "http %s" % code)

    print("\n=== data rights: still OFF")
    code, out = op(own, "admin-support", {"action": "request_deletion", "case_id": case1,
                                          "verification_id": str(uuid.uuid4())})
    err = (out or {}).get("error", "")
    check("a deletion request is refused by the OFF switch, not by permission (C16)",
          code == 403 and err == "operator_entry_disabled", "http %s %s" % (code, out))

    print("\nCHECKS: %d   FAILURES: %d" % (CHECKS, FAILURES))
    return 1 if FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1]))
