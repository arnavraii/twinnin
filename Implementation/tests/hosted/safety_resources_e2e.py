"""safety_resources_e2e.py — M9-D. Per-jurisdiction safety resources, through the gateway.

Proves on the hosted DEV project, with real Auth sessions:

  * the server decides the jurisdiction — an Ontario account gets Canada's resources, a New
    York account the United States', and neither gets the other's;
  * every row carries its version and its verification status, and none is presented as
    verified;
  * a crisis line is NOT gated on age eligibility: an account that has not established it
    still gets them (PAIRED with the eligible account, so the path is live either way);
  * a plan the caller is not in is "not found"; a malformed plan id is refused; no session is
    refused.

DEV only; synthetic accounts on the reserved `.invalid` TLD (rule 59).

    set -a; . ./.env; set +a
    python -I tests/hosted/safety_resources_e2e.py
"""

import sys
import uuid

sys.path.insert(0, "tests/hosted")

import new_user_match_e2e as base  # noqa: E402

sys.stdout.reconfigure(encoding="utf-8")

FAILURES = 0
CHECKS = 0


def check(name, ok, detail=""):
    global FAILURES, CHECKS
    CHECKS += 1
    print("%s  %s%s" % ("PASS" if ok else "FAIL", name, "" if ok or not detail else "  — %s" % detail))
    if not ok:
        FAILURES += 1


def provisioned_only(label, jurisdiction):
    """Jurisdiction + account, and deliberately NO age-eligibility step."""
    email = "safety.%s.%s@twinnin-dev.invalid" % (label, base.STAMP)
    tok, uid = base.new_auth_account(email)
    call = base.caller(tok)
    _, res = base.http("POST", base.API + "/functions/v1/jurisdiction-resolve",
                       {"apikey": base.ANON, "x-region": "ca-central-1",
                        "content-type": "application/json"},
                       {"jurisdiction_code": jurisdiction})
    status, _ = call("account-provision", {"resolution": res.get("resolution"), "locale": "en-US"})
    return call, uid, status


def keys(group):
    return [r["key"] for r in (group or {}).get("resources", [])]


def main() -> int:
    print("=== by jurisdiction, decided by the server")
    a = base.build_profile("safety-on", "CA-ON", base.NEARBY, "Ada")
    if a is None:
        return 1
    code, ca = a["call"]("safety-resources", {})
    check("POSITIVE CONTROL — an Ontario account gets resources", code == 200 and ca.get("home"),
          "http %s %s" % (code, ca))
    check("Canada's: emergency first, then crisis", keys(ca.get("home")) == ["ca-emergency", "ca-988"],
          str(keys(ca.get("home"))))
    check("labelled with the jurisdiction's own names",
          ca["home"].get("jurisdiction") == "CA-ON" and ca["home"].get("name_fr"), str(ca.get("home"))[:200])
    rows = ca["home"]["resources"]
    check("every row names its version", all(isinstance(r.get("version"), int) for r in rows))
    check("and NONE is presented as verified", all(r.get("status") == "cited_unverified" for r in rows))
    check("no French name is invented for 988 (Canada)",
          next(r for r in rows if r["key"] == "ca-988").get("name_fr") is None)
    check("a request carries no jurisdiction the server would use",
          a["call"]("safety-resources", {"jurisdiction": "US-NY"})[1].get("home", {}).get("jurisdiction") == "CA-ON")

    print()
    print("=== not gated on age eligibility")
    us_call, _uid, status = provisioned_only("ny", "US-NY")
    check("an account is provisioned WITHOUT establishing eligibility", status == 200, "http %s" % status)
    code, inert = us_call("dates-plan", {"conversation_id": str(uuid.uuid4())})
    check("PAIRED — that account is inert for date planning", code in (401, 403), "http %s" % code)
    code, us = us_call("safety-resources", {})
    check("but it STILL gets its safety resources", code == 200 and us.get("home"), "http %s %s" % (code, us))
    check("the United States': 911 and 988", keys(us.get("home")) == ["us-emergency", "us-988"],
          str(keys(us.get("home"))))

    print()
    print("=== refusals")
    code, _ = a["call"]("safety-resources", {"plan_id": str(uuid.uuid4())})
    check("a plan the caller is not in is 'not found'", code == 404, "http %s" % code)
    code, _ = a["call"]("safety-resources", {"plan_id": "not-a-uuid"})
    check("a malformed plan id is refused", code == 400, "http %s" % code)
    code, _ = base.http("POST", base.API + "/functions/v1/safety-resources",
                        {"apikey": base.ANON, "x-region": "ca-central-1",
                         "content-type": "application/json"}, {})
    check("no session is refused", code == 401, "http %s" % code)

    print()
    print("CHECKS: %d   FAILURES: %d" % (CHECKS, FAILURES))
    return 1 if FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
