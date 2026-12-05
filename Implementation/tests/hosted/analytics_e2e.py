"""analytics_e2e.py — M10-C. Analytics and experiment flags, through the gateway.

Proves on hosted DEV, with real Auth sessions — every negative PAIRED with a positive (rule 74):

  * permissions come from the server: a product lead reads analytics and manages flags; a
    safety lead reads but cannot manage; a moderator reads neither; a consumer is not an
    operator; CORS answers only the admin origin;
  * the dashboard serves CLOSED days only, rolls them up from authoritative state, and never
    returns a value for a suppressed cell;
  * a flag in a protected area is refused; an ordinary one is created, audited with its reason,
    started — and an interactive consumer then sees the assigned variant through `flags-view`,
    while an account that is NOT interactive sees the control; stopping it removes it, and a
    stopped flag never restarts.

    set -a; . ./.env; set +a
    python -I tests/hosted/admin_dev.py --operators <scratch>/operators.local.json
    python -I tests/hosted/analytics_e2e.py <scratch>/operators.local.json
"""

import datetime
import json
import sys
import urllib.request

sys.path.insert(0, "tests/hosted")

import new_user_match_e2e as base  # noqa: E402

sys.stdout.reconfigure(encoding="utf-8")

FAILURES = 0
CHECKS = 0
FN = base.API + "/functions/v1/admin-analytics"
ORIGIN = "http://127.0.0.1:8787"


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


def admin(token, body, fn=FN):
    headers = {"apikey": base.ANON, "content-type": "application/json", "x-region": "ca-central-1"}
    if token:
        headers["authorization"] = "Bearer " + token
    return base.http("POST", fn, headers, body)


def acao(origin):
    req = urllib.request.Request(FN, method="OPTIONS", headers={"Origin": origin,
                                 "Access-Control-Request-Method": "POST"})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return r.headers.get("Access-Control-Allow-Origin")
    except Exception as e:  # noqa: BLE001
        return e.headers.get("Access-Control-Allow-Origin") if hasattr(e, "headers") else None


def flag_of(person, key):
    code, out = person["call"]("flags-view", {})
    return code, next((f for f in (out or {}).get("flags", []) if f["key"] == key), None)


def main(creds_path) -> int:
    creds = json.load(open(creds_path, encoding="utf-8"))
    mod = sign_in(creds["moderator"]["email"], creds["moderator"]["password"])
    lead = sign_in(creds["safety_lead"]["email"], creds["safety_lead"]["password"])
    prod = sign_in(creds["product_lead"]["email"], creds["product_lead"]["password"])
    check("operators can sign in", bool(mod and lead and prod))

    # An interactive CA-ON consumer, and a US-NY one that DEV correctly holds NOT interactive
    # (no age policy in force there — measured below, never assumed).
    a = base.build_profile("ana-a", "CA-ON", base.NEARBY, "Ari")
    b = base.build_profile("ana-b", "US-NY", base.TORONTO, "Bea")
    if a is None or b is None:
        return 1
    a_on = base.sql("select app.is_interactive('%s') ok" % a["id"])[0]["ok"]
    b_on = base.sql("select app.is_interactive('%s') ok" % b["id"])[0]["ok"]
    check("baseline measured: A interactive, B not", a_on is True and b_on is False, "%s/%s" % (a_on, b_on))

    print()
    print("=== who may call")
    code, who = admin(prod, {"action": "whoami"}, base.API + "/functions/v1/admin-moderation")
    check("POSITIVE — a product lead's permissions come from the server",
          code == 200 and who.get("role") == "product_lead"
          and who.get("permissions") == ["analytics.read", "flags.manage", "flags.read"], "http %s %s" % (code, who))
    code, out = a["call"]("admin-analytics", {"action": "flags"})
    check("a CONSUMER is not an operator", code == 403 and out.get("error") == "not_an_operator", "http %s %s" % (code, out))
    code, _ = admin(None, {"action": "flags"})
    check("no session is refused", code == 401, "http %s" % code)
    check("CORS allows the admin origin", acao(ORIGIN) == ORIGIN, str(acao(ORIGIN)))
    check("and no other origin", acao("https://evil.example") in (None, ""), str(acao("https://evil.example")))

    print()
    print("=== the dashboard")
    today = datetime.datetime.now(datetime.timezone.utc).date()
    # 0079: closed ISO WEEKS only. The last closed week ends on the most recent Sunday before
    # today; four of them start 27 days earlier, on a Monday.
    last_sunday = today - datetime.timedelta(days=today.isoweekday() % 7 or 7)
    first_monday = last_sunday - datetime.timedelta(days=27)
    rng = {"action": "dashboard", "from": str(first_monday), "to": str(last_sunday)}
    code, out = admin(mod, rng)
    check("a MODERATOR cannot read analytics (least privilege)", code == 403 and out.get("error") == "operator_forbidden",
          "http %s %s" % (code, out))
    code, dash = admin(prod, rng)
    rows = (dash or {}).get("rows", [])
    check("PAIRED — a product lead reads four closed weeks", code == 200 and isinstance(rows, list), "http %s" % code)
    code, _ = admin(lead, rng)
    check("a safety lead reads analytics too", code == 200, "http %s" % code)
    check("no suppressed row carries a value", all(r["value"] is None for r in rows if r["suppressed"]),
          json.dumps([r for r in rows if r["suppressed"] and r["value"] is not None])[:200])
    check("counts are JSON numbers (a bigint arrives as a string; the first run caught it)",
          all(isinstance(r["value"], int) for r in rows if not r["suppressed"]),
          json.dumps([r for r in rows if not r["suppressed"]][:2]))
    check("every unsuppressed value is at or above the minimum cell count",
          all(isinstance(r["value"], int) and r["value"] >= 5 for r in rows if not r["suppressed"]))
    check("every row is ONE week cell of one metric and one segment — no totals, and no row names a person",
          all(set(r) == {"week_start", "metric", "kind", "jurisdiction_code", "locale", "value", "suppressed"}
              and r["week_start"] for r in rows), json.dumps(rows[:1]))
    check("a week cell is a plain DATE (YYYY-MM-DD) on a Monday (the first run got a timestamp)",
          all(len(r["week_start"]) == 10
              and datetime.date.fromisoformat(r["week_start"]).isoweekday() == 1 for r in rows),
          json.dumps(rows[:1]))
    one = {"action": "dashboard", "from": str(last_sunday - datetime.timedelta(days=6)), "to": str(last_sunday)}
    code1, d1 = admin(prod, one)
    week = str(last_sunday - datetime.timedelta(days=6))
    key = lambda r: (r["metric"], r["jurisdiction_code"], r["locale"])  # noqa: E731
    same = sorted(d1.get("rows", []), key=key) == sorted([r for r in rows if r["week_start"] == week], key=key)
    check("OVERLAPPING requests return IDENTICAL cells — subtracting them recovers nothing",
          code1 == 200 and same, "http %s" % code1)
    code, out = admin(prod, {"action": "dashboard", "from": str(first_monday + datetime.timedelta(days=1)),
                             "to": str(last_sunday)})
    check("a range that does not start on a Monday is refused (no day-level slicing)",
          code == 422 and out.get("error") == "range_invalid", "http %s %s" % (code, out))
    rolled = base.sql("select count(*)::int n from app.metric_rollups where day between '%s' and '%s'"
                      % (rng["from"], rng["to"]))[0]["n"]
    check("the dashboard rolled up every closed day in range from authoritative state", rolled == 28, str(rolled))
    this_monday = today - datetime.timedelta(days=today.isoweekday() - 1)
    code, out = admin(prod, {"action": "dashboard", "from": str(this_monday),
                             "to": str(this_monday + datetime.timedelta(days=6))})
    check("the current, unfinished week is refused — a partial week is not a number",
          code == 422 and out.get("error") == "range_invalid", "http %s %s" % (code, out))

    print()
    print("=== flags")
    key = "discover.e2e_%s" % base.STAMP
    body = {"action": "flag_create", "key": key, "description": "E2E copy test",
            "variants": ["control", "treat"], "weights": [0, 100], "reason": "hosted e2e"}
    code, out = admin(prod, dict(body, key="safety.e2e_%s" % base.STAMP))
    check("a flag in a PROTECTED area is refused", code == 422 and out.get("error") == "flag_protected",
          "http %s %s" % (code, out))
    code, out = admin(lead, body)
    check("a SAFETY LEAD cannot create a flag", code == 403 and out.get("error") == "operator_forbidden",
          "http %s %s" % (code, out))
    code, out = admin(prod, dict(body, reason=""))
    check("creating a flag needs a reason", code == 400 and out.get("error") == "reason_required", "http %s %s" % (code, out))
    code, out = admin(prod, body)
    check("POSITIVE — a product lead creates an ordinary flag (draft v1)", code == 201 and out.get("version") == 1,
          "http %s %s" % (code, out))
    code, f = flag_of(a, key)
    check("a DRAFT is invisible to consumers", code == 200 and f is None, "http %s %s" % (code, f))
    code, out = admin(prod, {"action": "flag_start", "key": key, "version": 1, "reason": "go"})
    check("the product lead starts it", code == 200, "http %s %s" % (code, out))

    code, f = flag_of(a, key)
    check("an INTERACTIVE consumer is served the assigned variant, with its version (rule 45)",
          code == 200 and f == {"key": key, "variant": "treat", "version": 1}, "http %s %s" % (code, f))
    code, f = flag_of(b, key)
    check("an account that is NOT interactive (rule 63) gets the CONTROL",
          code == 200 and f is not None and f["variant"] == "control", "http %s %s" % (code, f))
    code, out = a["call"]("flags-view", {})
    check("flags-view returns only key, variant, version — never weights, scope or reason",
          code == 200 and all(set(x) == {"key", "variant", "version"} for x in out.get("flags", [])), json.dumps(out)[:200])

    code, pop = admin(prod, {"action": "flag_population", "key": key, "version": 1})
    pops = {p["variant"]: p for p in (pop or {}).get("population", [])}
    check("population: every variant reported; counts are multiples of 5 or ALL suppressed (0079)",
          code == 200 and set(pops) == {"control", "treat"}
          and (all(p["suppressed"] and p["people"] is None for p in pops.values())
               or all(not p["suppressed"] and p["people"] % 5 == 0 for p in pops.values())),
          "http %s %s" % (code, pop))

    audits = base.sql("select count(*)::int n, bool_and(coalesce(reason,'') <> '' and actor_type = 'operator') ok "
                      "from audit.events where event_type = 'flag.changed' and subject_id = '%s@1'" % key)[0]
    check("create and start are AUDITED, as the operator, with the reason", audits["n"] == 2 and audits["ok"], json.dumps(audits))

    code, out = admin(prod, {"action": "flag_stop", "key": key, "version": 1, "reason": "done"})
    check("the product lead stops it", code == 200, "http %s %s" % (code, out))
    code, f = flag_of(a, key)
    check("a stopped flag disappears from consumers", code == 200 and f is None, "http %s %s" % (code, f))
    code, out = admin(prod, {"action": "flag_start", "key": key, "version": 1, "reason": "again"})
    check("a stopped flag never restarts", code == 422 and out.get("error") == "flag_transition", "http %s %s" % (code, out))

    print()
    print("CHECKS: %d   FAILURES: %d" % (CHECKS, FAILURES))
    return 1 if FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1]))
