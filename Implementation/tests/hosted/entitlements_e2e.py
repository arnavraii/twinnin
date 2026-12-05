"""entitlements_e2e.py — M10-A. Entitlement foundations, through the gateway.

Proves on the hosted DEV project, with real Auth sessions:

  * POSITIVE CONTROL: the endpoint is live and answers `[]` today — the catalogue is empty;
  * with a TEST-ONLY entitlement granted through the server function (and removed afterwards),
    its owner sees the key and end date and NOTHING about the source or provider — and the
    other person sees nothing;
  * the resolver keeps every protected capability allowed whatever is granted;
  * no session is refused; the domain schema is not reachable over the Data API.

DEV only; synthetic accounts on the reserved `.invalid` TLD (rule 59). The test entitlement is
created and deleted inside this run — the shipped catalogue stays empty.

    set -a; . ./.env; set +a
    python -I tests/hosted/entitlements_e2e.py
"""

import json
import sys

sys.path.insert(0, "tests/hosted")

import new_user_match_e2e as base  # noqa: E402

sys.stdout.reconfigure(encoding="utf-8")

FAILURES = 0
CHECKS = 0
KEY = "zz_e2e_test_tier"


def check(name, ok, detail=""):
    global FAILURES, CHECKS
    CHECKS += 1
    print("%s  %s%s" % ("PASS" if ok else "FAIL", name, "" if ok or not detail else "  — %s" % detail))
    if not ok:
        FAILURES += 1


def main() -> int:
    a = base.build_profile("ent-a", "CA-ON", base.NEARBY, "Ada")
    b = base.build_profile("ent-b", "CA-ON", base.TORONTO, "Bo")
    if a is None or b is None:
        return 1

    print("=== today")
    code, out = a["call"]("entitlements-view", {})
    check("POSITIVE CONTROL — the endpoint is live and answers", code == 200, "http %s %s" % (code, out))
    check("and the answer is empty: nothing is sold yet", out.get("entitlements") == [], json.dumps(out))
    shipped = base.sql("select count(*)::int n from policy.entitlements")[0]["n"]
    check("the shipped catalogue is EMPTY", shipped == 0, str(shipped))

    print()
    print("=== a test-only grant, through the server function")
    try:
        base.sql("insert into policy.entitlements (key, description) values ('%s', 'hosted e2e only')" % KEY)
        base.sql("select app.grant_entitlement('%s', '%s', 'promotion', 'service', null, null, now(), "
                 "now() + interval '1 day')" % (a["id"], KEY))
        code, out = a["call"]("entitlements-view", {})
        ents = out.get("entitlements", [])
        check("its owner sees the key and its end", code == 200 and len(ents) == 1
              and ents[0]["key"] == KEY and ents[0]["ends_at"], json.dumps(out))
        check("and NOTHING about source or provider",
              all(set(e) == {"key", "ends_at"} for e in ents), json.dumps(out))
        code, other = b["call"]("entitlements-view", {})
        check("the other person sees nothing", other.get("entitlements") == [], json.dumps(other))
        allowed = base.sql("select bool_and(allowed and reason = 'never_gated') ok from policy.capabilities c "
                           "cross join lateral app.capability_allowed('%s', c.key) where c.never_gated" % a["id"])
        check("every protected capability is still allowed, as never_gated", allowed[0]["ok"] is True,
              json.dumps(allowed))
        audited = base.sql("select count(*)::int n from audit.events where event_type = 'entitlement.changed' "
                           "and after_state->>'user_id' = '%s'" % a["id"])
        check("the grant is in the audit ledger", audited and audited[0].get("n", 0) >= 1, json.dumps(audited))
    finally:
        base.sql("delete from app.entitlement_grants where entitlement_key = '%s'" % KEY)
        base.sql("delete from policy.entitlements where key = '%s'" % KEY)
    left = base.sql("select count(*)::int n from policy.entitlements")[0]["n"]
    check("the test entitlement is removed — the catalogue is empty again", left == 0, str(left))

    print()
    print("=== refusals")
    code, _ = base.http("POST", base.API + "/functions/v1/entitlements-view",
                        {"apikey": base.ANON, "x-region": "ca-central-1",
                         "content-type": "application/json"}, {})
    check("no session is refused", code == 401, "http %s" % code)
    code, _ = base.http("GET", base.API + "/rest/v1/entitlement_grants?select=*",
                        # Anon key here; authorization.sh proves the same with a real user JWT
                        # and paired positive controls (rule 74).
                        {"apikey": base.ANON, "authorization": "Bearer " + base.ANON,
                         "accept-profile": "app"})
    check("grants are not reachable over the Data API (the schema is not published)", code in (400, 404, 406),
          "http %s" % code)

    print()
    print("CHECKS: %d   FAILURES: %d" % (CHECKS, FAILURES))
    return 1 if FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
