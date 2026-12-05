#!/usr/bin/env python3
"""beta_invitation_e2e.py — CR-057 on hosted DEV, through the real endpoint.

    python -I tests/hosted/beta_invitation_e2e.py      (environment from Implementation/.env)

Proves, through jurisdiction-resolve -> account-provision on the deployed function, that invite-only access is
enforced by the SERVER:

  * with CA-ON made invite-only for the run (the `invitation_only` lever, which can only tighten), no token, a
    garbage token, a token for another jurisdiction, an expired token and a revoked token are ONE refusal
    (403 `invitation_invalid`) and create no account;
  * a valid token provisions the account and binds the invitation to it (positive control);
  * a retry is idempotent with or without the token, and nothing else is spent;
  * the used token is refused for a different account (replay);
  * two different accounts racing for one token: exactly one wins;
  * with the lever restored, an account provisions without a token (the restore is verified, not assumed).

SYNTHETIC ONLY: `.invalid` accounts, invitations written directly with random tokens (the issue function itself is
covered by suite 500, and no operator role is granted a permission on DEV). The lever, the invitations and the Auth
accounts are restored or removed in `finally`, and the lever is read back to prove it. Tokens are never printed.
"""

import hashlib
import json
import os
import secrets
import sys
import threading
import time
import urllib.error
import urllib.request

API = os.environ["SUPABASE_URL"].rstrip("/")
ANON = os.environ["SUPABASE_ANON_KEY"]
SERVICE = os.environ["SUPABASE_SERVICE_ROLE_KEY"]
MGMT = os.environ["SUPABASE_ACCESS_TOKEN"]
PROJECT = "xzscnstibtjcdgsygqlt"
STAMP = time.strftime("%H%M%S")
J = "CA-ON"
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


def delete_auth(uid):
    http("DELETE", API + "/auth/v1/admin/users/" + uid,
         {"apikey": SERVICE, "authorization": "Bearer " + SERVICE})


def resolve():
    return http("POST", API + "/functions/v1/jurisdiction-resolve",
                {"apikey": ANON, "x-region": "ca-central-1", "content-type": "application/json"},
                {"jurisdiction_code": J})


def resolution():
    status, res = http("POST", API + "/functions/v1/jurisdiction-resolve",
                       {"apikey": ANON, "x-region": "ca-central-1", "content-type": "application/json"},
                       {"jurisdiction_code": J})
    return res.get("resolution") if status == 200 else None


def provision(tok, res, invitation=None):
    body = {"resolution": res, "locale": "en-CA"}
    if invitation is not None:
        body["invitation"] = invitation
    return http("POST", API + "/functions/v1/account-provision",
                {"apikey": ANON, "authorization": "Bearer " + tok, "x-region": "ca-central-1",
                 "content-type": "application/json"}, body)


def h(token):
    return hashlib.sha256(token.encode()).hexdigest()


def has_account(uid):
    return bool(sql("select 1 from app.users where id = '%s'" % uid))


def main():
    accounts = []
    inv_ids = []
    lever_before = None
    try:
        rows = sql("select invitation_only from policy.jurisdiction_release where jurisdiction_code = '%s'" % J)
        lever_before = rows[0]["invitation_only"]
        op = sql("select id from app.operators order by created_at limit 1")
        if not check("precondition: a DEV operator row exists to stand as issuer", bool(op)):
            return
        op = op[0]["id"]
        check("precondition: %s is not invite-only before the run" % J, lever_before is False)

        # Invitations, written directly (synthetic). Tokens stay in memory and are never printed.
        tok = {k: secrets.token_hex(32) for k in ("valid", "race", "qc", "expired", "revoked")}
        values = [
            "('%s', '%s', '%s', now(), now() + interval '1 day', 'TEST-beta_invitation_e2e', null, null, null)"
            % (h(tok["valid"]), J, op),
            "('%s', '%s', '%s', now(), now() + interval '1 day', 'TEST-beta_invitation_e2e', null, null, null)"
            % (h(tok["race"]), J, op),
            "('%s', 'CA-QC', '%s', now(), now() + interval '1 day', 'TEST-beta_invitation_e2e', null, null, null)"
            % (h(tok["qc"]), op),
            "('%s', '%s', '%s', now() - interval '2 days', now() - interval '1 day', 'TEST-beta_invitation_e2e', "
            "null, null, null)" % (h(tok["expired"]), J, op),
            "('%s', '%s', '%s', now(), now() + interval '1 day', 'TEST-beta_invitation_e2e', now(), '%s', "
            "'TEST revoked')" % (h(tok["revoked"]), J, op, op),
        ]
        out = sql("insert into app.beta_invitations (token_hash, jurisdiction_code, issued_by, issued_at, expires_at, "
                  "decision_ref, revoked_at, revoked_by, revoked_reason) values %s returning id, token_hash"
                  % ", ".join(values))
        inv_ids = [r["id"] for r in out]
        by_hash = {r["token_hash"]: r["id"] for r in out}

        sql("update policy.jurisdiction_release set invitation_only = true where jurisdiction_code = '%s'" % J)
        check("the lever makes %s invite-only (server decision)" % J,
              sql("select policy.invitation_required('%s') as r" % J)[0]["r"] is True)

        users = {}
        for label in ("a", "b", "c", "d", "e"):
            t, uid = new_auth_account("betainv.%s.%s@twinnin-dev.invalid" % (label, STAMP))
            if uid:
                accounts.append(uid)
            users[label] = (t, uid)
        if not check("five synthetic Auth accounts", all(t and u for t, u in users.values())):
            return
        status, rv = resolve()
        check("CR-059: jurisdiction-resolve tells the client an invitation is required (server's word)",
              status == 200 and rv.get("invitation_required") is True, str(rv)[:160])
        res = resolution()
        if not check("jurisdiction-resolve issues a signed resolution", bool(res)):
            return

        a_tok, a_uid = users["a"]
        refusals = {}
        for name, inv in (("no token", None), ("garbage token", "not-a-token"), ("CA-QC token", tok["qc"]),
                          ("expired token", tok["expired"]), ("revoked token", tok["revoked"])):
            status, body = provision(a_tok, res, inv)
            refusals[name] = (status, body.get("error"))
            check("%s: refused 403 invitation_invalid, no account" % name,
                  status == 403 and body.get("error") == "invitation_invalid" and not has_account(a_uid),
                  "%s %s" % (status, str(body)[:120]))
        check("all five refusals are indistinguishable (status and error)", len(set(refusals.values())) == 1,
              str(refusals))
        check("refusals spent nothing", sql("select count(*)::int as n from app.beta_invitations where id in (%s) "
                                            "and redeemed_at is not null" % ",".join("'%s'" % i for i in inv_ids))[0]["n"] == 0)

        status, body = provision(a_tok, res, tok["valid"])
        check("RECOVERY + POSITIVE CONTROL: after five refusals, the same signed-in person provisions with a valid token", status == 200 and body.get("created") is True
              and has_account(a_uid), "%s %s" % (status, str(body)[:160]))
        bound = sql("select redeemed_by from app.beta_invitations where id = '%s'" % by_hash[h(tok["valid"])])
        check("the invitation is bound to that account", bound and bound[0]["redeemed_by"] == a_uid)

        status, body = provision(a_tok, res, tok["valid"])
        check("retry with the same token: 200, created=false", status == 200 and body.get("created") is False,
              "%s %s" % (status, str(body)[:120]))
        status, body = provision(a_tok, res, None)
        check("retry with no token: 200, created=false (a redeemed account never needs it again)",
              status == 200 and body.get("created") is False, "%s %s" % (status, str(body)[:120]))

        b_tok, b_uid = users["b"]
        status, body = provision(b_tok, res, tok["valid"])
        check("REPLAY: the used token for a different account is refused identically, no account",
              (status, body.get("error")) == refusals["no token"] and not has_account(b_uid),
              "%s %s" % (status, str(body)[:120]))

        results = []

        def race(label):
            t, _ = users[label]
            results.append(provision(t, res, tok["race"])[0])
        threads = [threading.Thread(target=race, args=(x,)) for x in ("c", "d")]
        for th in threads:
            th.start()
        for th in threads:
            th.join()
        check("RACE: two accounts, one token — exactly one 200 and one 403", sorted(results) == [200, 403],
              str(results))
        n = sql("select count(*)::int as n from app.users where id in ('%s', '%s')" % (users["c"][1], users["d"][1]))
        check("...and exactly one account exists", n[0]["n"] == 1)
    finally:
        if lever_before is not None:
            sql("update policy.jurisdiction_release set invitation_only = %s where jurisdiction_code = '%s'"
                % ("true" if lever_before else "false", J))
            after = sql("select invitation_only from policy.jurisdiction_release where jurisdiction_code = '%s'" % J)
            check("RESTORED: the %s lever is back to %s (read back)" % (J, lever_before),
                  after[0]["invitation_only"] == lever_before)
            status, rv = resolve()
            check("RESTORED: jurisdiction-resolve no longer asks for an invitation",
                  status == 200 and rv.get("invitation_required") is (lever_before is True), str(rv)[:160])
        if lever_before is False and len(accounts) >= 5:
            e_tok, e_uid = users["e"]
            status, body = provision(e_tok, resolution())
            check("POSITIVE CONTROL after restore: provisions without a token", status == 200 and has_account(e_uid),
                  "%s %s" % (status, str(body)[:120]))
        for uid in accounts:
            delete_auth(uid)
        if inv_ids:
            sql("delete from app.beta_invitations where id in (%s)" % ",".join("'%s'" % i for i in inv_ids))
            left = sql("select count(*)::int as n from app.beta_invitations where decision_ref = 'TEST-beta_invitation_e2e'")
            check("CLEANUP: the synthetic invitations are removed", left[0]["n"] == 0)
    print("\nbeta_invitation_e2e: %d checks, %d failures" % (CHECKS, FAILURES))
    sys.exit(1 if FAILURES else 0)


if __name__ == "__main__":
    main()
