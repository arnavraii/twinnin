#!/usr/bin/env python3
"""calls_off_e2e.py — R-1 (M11-G decision 4) on hosted DEV, through the deployed functions.

    python -I tests/hosted/calls_off_e2e.py      (environment from Implementation/.env)

With calls switched OFF for the run (policy.set_feature_availability, audited, named approver and reason):
  * calls-start, calls-accept and calls-token refuse with 403 `calls_unavailable` — never a 5xx;
  * connections-list says `calls_available: false`, which is what hides the client action;
  * calls-end is NOT refused by the switch (ending a call is never trapped).
With calls back ON (restored in `finally` and READ BACK, not assumed):
  * connections-list says `calls_available: true`, and calls-start is no longer refused as `calls_unavailable`
    (positive control: the refusal was the switch, not something else).

SYNTHETIC ONLY: one `.invalid` account, made eligible through the real endpoints, deleted afterwards. The gate runs
before the request body is read, so no connection or LiveKit server is needed for either half.
"""

import json
import os
import sys
import time
import urllib.error
import urllib.request
import uuid

API = os.environ["SUPABASE_URL"].rstrip("/")
ANON = os.environ["SUPABASE_ANON_KEY"]
SERVICE = os.environ["SUPABASE_SERVICE_ROLE_KEY"]
MGMT = os.environ["SUPABASE_ACCESS_TOKEN"]
PROJECT = "xzscnstibtjcdgsygqlt"
STAMP = time.strftime("%H%M%S")
FAILURES = 0
CHECKS = 0


def check(name, ok, detail=""):
    global FAILURES, CHECKS
    CHECKS += 1
    if not ok:
        FAILURES += 1
    print(("PASS  " if ok else "FAIL  ") + name + (("   " + detail) if detail and not ok else ""))
    return ok


def http(method, url, headers, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    for k, v in headers.items():
        req.add_header(k, v)
    try:
        with urllib.request.urlopen(req, timeout=90) as r:
            return r.status, json.loads(r.read().decode() or "{}")
    except urllib.error.HTTPError as e:
        payload = e.read()
        try:
            return e.code, json.loads(payload.decode())
        except Exception:
            return e.code, {"raw": payload[:200].decode(errors="replace")}


def sql(statement):
    status, out = http("POST", "https://api.supabase.com/v1/projects/%s/database/query" % PROJECT,
                       {"Authorization": "Bearer " + MGMT, "Content-Type": "application/json"},
                       {"query": statement})
    if status >= 300:
        raise RuntimeError("sql failed: %s %s" % (status, str(out)[:200]))
    return out


def new_auth_account(email):
    admin = {"apikey": SERVICE, "authorization": "Bearer " + SERVICE, "content-type": "application/json"}
    for kind in ("signup", "magiclink"):
        _, link = http("POST", API + "/auth/v1/admin/generate_link", admin,
                       {"type": kind, "email": email, "password": "synthetic-" + STAMP})
        otp = link.get("email_otp", "")
        if not otp:
            continue
        status, ver = http("POST", API + "/auth/v1/verify", {"apikey": ANON, "content-type": "application/json"},
                           {"type": "email", "email": email, "token": otp})
        if status == 200 and ver.get("access_token"):
            return ver["access_token"], (ver.get("user") or {}).get("id", "")
    return "", ""


def call(tok, name, body=None):
    return http("POST", "%s/functions/v1/%s" % (API, name),
                {"apikey": ANON, "authorization": "Bearer " + tok, "x-region": "ca-central-1",
                 "content-type": "application/json"}, body if body is not None else {})


def calls_available():
    return sql("select app.feature_available('calls') as a")[0]["a"]


def main():
    uid = None
    before = None
    try:
        before = calls_available()
        check("precondition: calls are available on DEV before the run", before is True)
        tok, uid = new_auth_account("callsoff.%s@twinnin-dev.invalid" % STAMP)
        if not check("a synthetic Auth account", bool(tok)):
            return
        status, res = http("POST", API + "/functions/v1/jurisdiction-resolve",
                           {"apikey": ANON, "x-region": "ca-central-1", "content-type": "application/json"},
                           {"jurisdiction_code": "CA-ON"})
        # CR-061: invitations were removed, so the answer no longer carries an invitation field at all.
        check("jurisdiction-resolve answers CA-ON with no invitation field (CR-061)",
              status == 200 and "invitation_required" not in res and bool(res.get("resolution")), str(res)[:160])
        status, out = call(tok, "account-provision", {"resolution": res.get("resolution"), "locale": "en-CA"})
        check("the account provisions", status == 200, "%s %s" % (status, str(out)[:120]))
        status, out = call(tok, "age-eligibility-submit",
                           {"declared_dob": "1995-06-15", "platform_signal": {"availability": "unavailable"}})
        if not check("the account is age eligible", status == 200, "%s %s" % (status, str(out)[:160])):
            return

        sql("select policy.set_feature_availability('calls', false, 'TEST calls_off_e2e', "
            "'TEST: hosted R-1 proof; restored in finally')")
        check("calls switched OFF (read back)", calls_available() is False)

        fake = str(uuid.uuid4())
        for name, body in (("calls-start", {"connection_id": fake, "medium": "voice"}),
                           ("calls-accept", {"call_id": fake}),
                           ("calls-token", {"call_id": fake})):
            status, out = call(tok, name, body)
            check("OFF: %s refuses 403 calls_unavailable (never a 5xx)" % name,
                  status == 403 and out.get("error") == "calls_unavailable", "%s %s" % (status, str(out)[:120]))
        status, out = call(tok, "connections-list")
        check("OFF: connections-list says calls_available=false (the client hides the action)",
              status == 200 and out.get("calls_available") is False, "%s %s" % (status, str(out)[:120]))
        status, out = call(tok, "calls-end", {"call_id": fake})
        check("OFF: calls-end is NOT refused by the switch (ending is never trapped)",
              out.get("error") != "calls_unavailable" and status < 500, "%s %s" % (status, str(out)[:120]))
    finally:
        if before is not None:
            sql("select policy.set_feature_availability('calls', %s, 'TEST calls_off_e2e', "
                "'TEST: restore after hosted R-1 proof')" % ("true" if before else "false"))
            check("RESTORED: calls availability is back to %s (read back)" % before, calls_available() == before)
        if uid and before is True:
            status, out = call(tok, "connections-list")
            check("ON: connections-list says calls_available=true (positive control)",
                  status == 200 and out.get("calls_available") is True, "%s %s" % (status, str(out)[:120]))
            status, out = call(tok, "calls-start", {"connection_id": str(uuid.uuid4()), "medium": "voice"})
            check("ON: calls-start is no longer refused as calls_unavailable (the refusal WAS the switch)",
                  out.get("error") != "calls_unavailable", "%s %s" % (status, str(out)[:120]))
        if uid:
            http("DELETE", API + "/auth/v1/admin/users/" + uid,
                 {"apikey": SERVICE, "authorization": "Bearer " + SERVICE})
    print("\ncalls_off_e2e: %d checks, %d failures" % (CHECKS, FAILURES))
    sys.exit(1 if FAILURES else 0)


if __name__ == "__main__":
    main()
