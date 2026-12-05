"""security_probe_e2e.py — M11-F automated security probes against hosted DEV.

    python -I tests/hosted/security_probe_e2e.py      (environment from Implementation/.env)

The automated half of the M11-F security plan (`Milestones/M11/M11F-Security-Plan.md`). It is
NOT a penetration test and never reported as one: it re-runs, against the deployed platform,
the boundaries the architecture claims, with three synthetic `.invalid` users — A and B
connected, C unrelated (the attacker).

Two kinds of output, kept apart on purpose:
  * PASS / FAIL — a control the architecture REQUIRES. Every negative is paired with a positive
    control on the same endpoint, so a refusal cannot pass because the target was unreachable
    (rule 74).
  * FINDING     — an observation with numbers (burst throttling, timing, response shape). A
    finding is reported, never converted into a pass, and never silently dropped.

Nothing here prints a token, a key, a signed URL or a message body (rule 50).
"""

# Rule 58 (2026-12-05, CR-070): DEV now publishes a synthetic account's CLEAR upload on confirmation. This suite tests
# the HUMAN-REVIEW path, so its uploads ask for review (`hold_for_review`), exactly as a PhotoGuard-flagged photo does.
# What it asserts is unchanged. Publication itself is covered by photo_publication_e2e.py.


import base64
import hashlib
import json
import os
import statistics
import sys
import time
import urllib.error
import urllib.request
import uuid

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import new_user_match_e2e as base  # noqa: E402

# build_profile keeps its token inside a closure; record it as it is minted, so the probes
# that need the raw bearer (revocation, Storage) can use it without changing the helper.
TOKENS = {}
_caller = base.caller


def _capture(tok):
    fn = _caller(tok)
    TOKENS[fn] = tok
    return fn


base.caller = _capture

import chat_e2e as chat  # noqa: E402

check = base.check
FINDINGS = []


def finding(area, text):
    FINDINGS.append((area, text))
    print("FINDING  [%s] %s" % (area, text))


def raw_call(name, headers, body=b"{}", method="POST", retry=True):
    req = urllib.request.Request("%s/functions/v1/%s" % (base.API, name), data=body,
                                 method=method)
    for k, v in headers.items():
        req.add_header(k, v)
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return r.status, r.read()[:2000]
    except urllib.error.HTTPError as e:
        return e.code, e.read()[:2000]
    except (TimeoutError, urllib.error.URLError):
        # One retry for a transport hiccup. A second timeout returns 0, which no refusal
        # check accepts — an unanswered request is never a refusal.
        return raw_call(name, headers, body, method, False) if retry else (0, b"")


def b64(obj):
    return base64.urlsafe_b64encode(json.dumps(obj).encode()).rstrip(b"=").decode()


def forged(sub, alg):
    head = b64({"alg": alg, "typ": "JWT"})
    now = int(time.time())
    claims = b64({"sub": sub, "role": "authenticated", "aud": "authenticated",
                  "iat": now, "exp": now + 3600, "email": "forged@twinnin.invalid"})
    if alg == "none":
        return "%s.%s." % (head, claims)
    import hmac
    sig = hmac.new(b"super-secret-jwt-token-with-at-least-32-characters-long",
                   ("%s.%s" % (head, claims)).encode(), hashlib.sha256).digest()
    return "%s.%s.%s" % (head, claims, base64.urlsafe_b64encode(sig).rstrip(b"=").decode())


LEAK_MARKERS = (".ts:", "at Object.", "stack", "syntax error", "relation \"", "pg_",
                "postgres", "SQLSTATE", "violates", "Deno")


def leaks(raw):
    text = raw.decode(errors="replace") if isinstance(raw, bytes) else json.dumps(raw)
    return [m for m in LEAK_MARKERS if m in text]



def raw_call_rest(path, token, schema, body=b'{"p_user_id":"00000000-0000-0000-0000-000000000000"}'):
    """A Data API call with a user token. Returns (status, text)."""
    h = {"apikey": base.ANON, "authorization": "Bearer " + token, "content-type": "application/json"}
    if schema:
        h["Content-Profile"] = schema
        h["Accept-Profile"] = schema
    req = urllib.request.Request(base.API + "/rest/v1/" + path, data=body, method="POST", headers=h)
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return r.status, r.read().decode(errors="replace")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode(errors="replace")


def main():
    print("=== fixtures: A and B connected, C unrelated (the attacker)")
    a = base.build_profile("sp-a", "CA-ON", base.NEARBY, "Ada")
    b = base.build_profile("sp-b", "CA-ON", base.TORONTO, "Bo")
    c = base.build_profile("sp-c", "CA-ON", base.NEARBY, "Cy")
    if None in (a, b, c):
        return 1
    session, conv = chat.connect(a, b)
    if conv is None:
        return 1
    conn = base.sql("select id from app.connections where conversation_id = '%s'" % conv)[0]["id"]
    ta, tc = TOKENS[a["call"]], TOKENS[c["call"]]
    status, sent = a["call"]("chat-send", {"conversation_id": conv, "body": "probe",
                                           "client_token": str(uuid.uuid4())})
    check("fixture: A can send in the A-B conversation (positive control)", status in (200, 201),
          str(status))

    # ------------------------------------------------------------------ 1. authentication
    print("\n=== 1. authentication — every consumer endpoint, four bad bearers")
    fns = sorted(p for p in os.listdir(os.path.join(os.path.dirname(__file__), "..", "..",
                                                    "supabase", "functions"))
                 if not p.startswith("_") and os.path.isdir(os.path.join(
                     os.path.dirname(__file__), "..", "..", "supabase", "functions", p)))
    # Shared-secret and public endpoints are probed separately below.
    # CORRECTED 2026-11-20 (rule 58): the two M11-B job workers post-date this list. They are JOBS authenticated by
    # the shared job secret (M11-B checkpoint; `verify_jwt = false` in config.toml), so a bad bearer gets the job's
    # opaque 200 refusal by design. Section 9a proves a VALID consumer token cannot run them either.
    special = {"assurance-callback", "jobs-maintenance", "jurisdiction-resolve",
               "checkins-dispatch", "notifications-dispatch", "contact-confirm",
               "privacy-export", "privacy-storage-cleanup"}
    consumer = [f for f in fns if f not in special]
    bad = {
        "no bearer": None,
        "the publishable key as bearer": base.ANON,
        "alg:none token naming A": forged(a["id"], "none"),
        "HS256 token naming A, guessed secret": forged(a["id"], "HS256"),
    }
    let_in, leaky = [], []
    for f in consumer:
        for label, tok in bad.items():
            h = {"apikey": base.ANON, "content-type": "application/json", "x-region": "ca-central-1"}
            if tok:
                h["authorization"] = "Bearer " + tok
            code, raw = raw_call(f, h)
            if code not in (401, 403):
                let_in.append("%s/%s=%s" % (f, label, code))
            if leaks(raw):
                leaky.append(f)
    check("%d consumer endpoints x 4 bad bearers: every one refused 401/403" % len(consumer),
          not let_in, "; ".join(let_in[:8]))
    check("and no refusal carries a stack, SQL or runtime detail", not leaky, ",".join(leaky[:8]))
    code, _ = a["call"]("restriction-status", {})
    check("positive control: A's real bearer is served (restriction-status 200)", code == 200,
          str(code))

    print("\n=== 1b. shared-secret jobs and the public endpoint")
    for f in ("jobs-maintenance", "checkins-dispatch", "notifications-dispatch", "assurance-callback"):
        code, raw = raw_call(f, {"apikey": base.ANON, "authorization": "Bearer " + ta,
                                 "content-type": "application/json"})
        # CORRECTED EXPECTATION (first run, 2026-11-18). This check first required 401/403 and
        # failed on three endpoints that answered 200. Their source shows why: jobs-maintenance,
        # checkins-dispatch and assurance-callback refuse with an OPAQUE `200 {"error":
        # "unavailable"}` by design, so the response never confirms the endpoint or a
        # reference exists; notifications-dispatch answers 401. The property is the refusal
        # and that no job ran — a run returns its results, a refusal returns only the word.
        try:
            out = json.loads(raw or b"{}")
        except ValueError:
            out = {}
        # assurance-callback's refusal is its constant-shape `{"outcome": "unavailable", "_pad"}`
        # (padded so the length cannot tell a refusal from an accepted callback).
        refused = code in (401, 403) or (code == 200 and (
            (out.get("error") in ("unavailable", "unauthorized") and set(out) == {"error"})
            or (out.get("outcome") == "unavailable" and set(out) <= {"outcome", "_pad"})))
        check("%s refuses a consumer bearer without its secret (%s %s)" % (f, code, out.get("error")),
              refused and not leaks(raw), "%s %s" % (code, raw[:120]))
    shapes = set()
    for f in ("jobs-maintenance", "checkins-dispatch", "notifications-dispatch"):
        code, raw = raw_call(f, {"apikey": base.ANON, "authorization": "Bearer " + ta,
                                 "content-type": "application/json", "x-job-secret": "wrong-secret"})
        shapes.add((code, raw))
    check("F5: the three scheduled jobs refuse a wrong secret in ONE shape %s" % sorted(shapes),
          len(shapes) == 1, str(shapes))
    code, raw = raw_call("jurisdiction-resolve", {"apikey": base.ANON,
                                                  "content-type": "application/json"},
                         json.dumps({"jurisdiction_code": "CA-ON"}).encode())
    body = json.loads(raw or b"{}") if code == 200 else {}
    check("jurisdiction-resolve is public and answers only its approved projection",
          code == 200 and not any(k in json.dumps(body) for k in ("user", "email", "policy_id")),
          "%s %s" % (code, raw[:120]))

    print("\n=== 1c. deployed gateway configuration")
    status, deployed = base.http("GET", "https://api.supabase.com/v1/projects/%s/functions"
                                 % base.PROJECT, {"Authorization": "Bearer " + base.MGMT})
    open_at_gateway = sorted(f["slug"] for f in deployed if not f.get("verify_jwt"))
    # CORRECTED 2026-11-20 (rule 58): M11-B added two job workers designed the same way as jobs-maintenance (job
    # secret, `verify_jwt = false` in config.toml — M11-B checkpoint). The list now names them; any OTHER endpoint
    # open at the gateway still fails.
    check("only the five designed endpoints skip gateway JWT verification",
          open_at_gateway == ["assurance-callback", "jobs-maintenance", "jurisdiction-resolve",
                              "privacy-export", "privacy-storage-cleanup"],
          str(open_at_gateway))
    check("every function directory is deployed, and nothing else is",
          sorted(f["slug"] for f in deployed) == fns,
          str(set(f["slug"] for f in deployed) ^ set(fns)))

    # ------------------------------------------------------------------ 2. operator privilege
    print("\n=== 2. operator privilege — a consumer bearer on the admin functions")
    for f, body in (("admin-moderation", {"action": "queue"}), ("admin-support", {"action": "queue"}),
                    ("admin-analytics", {"action": "weeks"})):
        code, out = a["call"](f, body)
        check("%s refuses a consumer (%s %s)" % (f, code, out.get("error")),
              code in (401, 403) and "reports" not in out and "cases" not in out, str(out)[:120])
    code, out = a["call"]("admin-moderation", {"action": "restrict", "report_id": str(uuid.uuid4()),
                                               "kind": "permanent", "rationale": "x"})
    check("a consumer cannot apply a restriction", code in (401, 403), "%s %s" % (code, out))

    # ------------------------------------------------------------------ 3. cross-user isolation
    print("\n=== 3. cross-user isolation — C against A and B's resources")
    probes = [
        ("chat-messages", {"conversation_id": conv}, {"conversation_id": "{x}"}),
        ("chat-send", {"conversation_id": conv, "body": "intrusion", "client_token": str(uuid.uuid4())},
         {"conversation_id": "{x}", "body": "intrusion", "client_token": str(uuid.uuid4())}),
        ("chemistry-summary", {"session_id": session}, {"session_id": "{x}"}),
        ("games-reveal", {"session_id": session, "round_index": 0}, {"session_id": "{x}", "round_index": 0}),
        ("calls-start", {"connection_id": conn, "medium": "voice"}, {"connection_id": "{x}", "medium": "voice"}),
        ("dates-plan", {"conversation_id": conv}, {"conversation_id": "{x}"}),
    ]
    parity_off = []
    for f, real, unknown in probes:
        code, out = c["call"](f, real)
        check("%s: C is refused on A-B's resource (%s %s)" % (f, code, out.get("error")),
              400 <= code < 500 and code != 429, str(out)[:160])
        ucode, uout = c["call"](f, json.loads(json.dumps(unknown).replace("{x}", str(uuid.uuid4()))))
        if (code, out.get("error"), sorted(out)) != (ucode, uout.get("error"), sorted(uout)):
            parity_off.append("%s: foreign %s/%s vs unknown %s/%s" % (f, code, out.get("error"),
                                                                       ucode, uout.get("error")))
    check("a foreign id and a nonexistent id are refused identically (no existence oracle)",
          not parity_off, "; ".join(parity_off))
    n = base.sql("select count(*) n from app.messages where conversation_id = '%s' and sender_id = '%s'"
                 % (conv, c["id"]))[0]["n"]
    check("and nothing C sent landed in the conversation", int(n) == 0, str(n))
    code, out = a["call"]("chat-messages", {"conversation_id": conv})
    check("positive control: A reads the same conversation", code == 200 and out.get("messages"),
          str(code))

    code, out = c["call"]("connections-list", method="GET")
    check("C's connection list holds nothing of A or B",
          code == 200 and out.get("connections") == [], str(out)[:160])
    code, out = c["call"]("restriction-status", {"user_id": a["id"]})
    code2, mine = c["call"]("restriction-status", {})
    check("a body naming A is ignored: C gets C's own restriction status", code == 200 and out == mine,
          "%s vs %s" % (str(out)[:80], str(mine)[:80]))
    code, out = c["call"]("entitlements-view", {"user_id": a["id"]})
    code2, mine = c["call"]("entitlements-view", {})
    check("a body naming A is ignored: C gets C's own entitlements", code == 200 and out == mine,
          str(out)[:120])

    status, opened = a["call"]("support-cases", {"action": "open", "category": "account_access",
                                                 "body": "Synthetic probe case."})
    case_id = (opened or {}).get("case_id")
    check("fixture: A opens a Help request", status in (200, 201) and case_id, str(opened)[:120])
    for action, extra in (("case", {}), ("reply", {"body": "intrusion"})):
        code, out = c["call"]("support-cases", dict({"action": action, "case_id": case_id}, **extra))
        ucode, uout = c["call"]("support-cases", dict({"action": action, "case_id": str(uuid.uuid4())},
                                                      **extra))
        check("support-cases %s: C refused on A's case, same as an unknown id (%s/%s)"
              % (action, code, ucode),
              400 <= code < 500 and (code, out.get("error")) == (ucode, uout.get("error")),
              "%s %s | %s %s" % (code, out, ucode, uout))

    # ------------------------------------------------------------------ 4. mass assignment
    print("\n=== 4. client-asserted authority (mass assignment)")
    before = base.sql("select age_eligibility_state, jurisdiction_code, verification_state, "
                      "comfort_ceiling from app.users where id = '%s'" % c["id"])[0]
    code, _ = c["call"]("profile-upsert", {"display_name": "Cy", "id": a["id"], "user_id": a["id"],
                                           "age_eligibility_state": "ineligible",
                                           "jurisdiction_code": "US-TX", "verification_state": "verified",
                                           "comfort_ceiling": "after_dark", "role": "safety_lead"})
    after = base.sql("select age_eligibility_state, jurisdiction_code, verification_state, "
                     "comfort_ceiling from app.users where id = '%s'" % c["id"])[0]
    a_name = base.sql("select display_name from app.profiles where user_id = '%s'" % a["id"])[0]
    check("profile-upsert with authority fields: C's authoritative state unchanged (%s)" % code,
          before == after, "%s -> %s" % (before, after))
    check("and A's profile is untouched", a_name["display_name"] == "Ada", str(a_name))
    is_op = base.sql("select count(*) n from app.operators where auth_subject = '%s'" % c["id"])[0]["n"]
    check("and C is not an operator", int(is_op) == 0, str(is_op))
    tok = str(uuid.uuid4())
    a["call"]("chat-send", {"conversation_id": conv, "body": "sender probe", "client_token": tok,
                            "sender_id": b["id"]})
    who = base.sql("select sender_id from app.messages where client_token = '%s'" % tok)
    check("chat-send naming B as sender: the stored sender is A",
          who and who[0]["sender_id"] == a["id"], str(who))

    # ------------------------------------------------------------------ 5. replay
    print("\n=== 5. replay")
    for _ in range(3):
        a["call"]("chat-send", {"conversation_id": conv, "body": "replay", "client_token": tok})
    n = base.sql("select count(*) n from app.messages where client_token = '%s'" % tok)[0]["n"]
    check("the same client_token four times: one message", int(n) == 1, str(n))

    status, slot = c["call"]("media-slot", {"content_type": "image/png", "byte_size": 70})
    url = slot.get("upload_url")
    png = base.tiny_png()
    code, _ = base.http("PUT", url, {"content-type": "image/png", "authorization": "Bearer " + tc,
                                     "x-upsert": "true"}, raw=png)
    c["call"]("media-confirm", {"media_id": slot["media_id"], "hold_for_review": True})
    base.sql("select app.review_media('%s'::uuid, true, 'security-probe')" % slot["media_id"])
    swapped = png + b"\x00" * 32
    code, _ = base.http("PUT", url, {"content-type": "image/png", "authorization": "Bearer " + tc,
                                     "x-upsert": "true"}, raw=swapped)
    path = base.sql("select storage_path from app.profile_media where id = '%s'"
                    % slot["media_id"])[0]["storage_path"]
    scode, stored = base.http("POST", "%s/storage/v1/object/info/%s/%s" % (base.API, "profile-media", path),
                              {"apikey": base.SERVICE, "authorization": "Bearer " + base.SERVICE})
    if scode >= 300:
        scode, stored = base.http("GET", "%s/storage/v1/object/info/%s/%s" % (base.API, "profile-media",
                                                                         path),
                                  {"apikey": base.SERVICE, "authorization": "Bearer " + base.SERVICE})
    size = (stored or {}).get("size") or ((stored or {}).get("metadata") or {}).get("size")
    if code in (200, 201) and size == len(swapped):
        finding("file access", "HIGH — the signed UPLOAD url still accepts an upsert AFTER the photo "
                "was confirmed and approved (http %s; stored size now %s bytes): an approved photo can "
                "be replaced without re-review within the url's lifetime" % (code, size))
    else:
        check("a reviewed photo cannot be replaced through its upload url (http %s, size %s)"
              % (code, size), True)

    # ------------------------------------------------------------------ 6. file access
    print("\n=== 6. file access — the private bucket")
    a_path = base.sql("select storage_path from app.profile_media where user_id = '%s' limit 1"
                      % a["id"])[0]["storage_path"]
    for label, h in (("no credential", {}), ("C's bearer", {"authorization": "Bearer " + tc,
                                                             "apikey": base.ANON})):
        code, out = base.http("GET", "%s/storage/v1/object/profile-media/%s" % (base.API, a_path), h)
        check("A's photo by path with %s: refused (%s)" % (label, code), code in (400, 401, 403, 404),
              str(code))
        code, out = base.http("GET", "%s/storage/v1/object/public/profile-media/%s" % (base.API, a_path), h)
        check("A's photo by PUBLIC path with %s: refused (%s)" % (label, code),
              code in (400, 401, 403, 404), str(code))
    code, out = base.http("POST", "%s/storage/v1/object/list/profile-media" % base.API,
                          {"authorization": "Bearer " + tc, "apikey": base.ANON,
                           "content-type": "application/json"}, {"prefix": a["id"]})
    check("C cannot list A's folder (%s)" % code, code >= 400 or out == [], str(out)[:120])
    code, out = base.http("PUT", "%s/storage/v1/object/profile-media/%s/x.png" % (base.API, a["id"]),
                          {"authorization": "Bearer " + tc, "apikey": base.ANON,
                           "content-type": "image/png"}, raw=png)
    check("C cannot write into A's folder directly (%s)" % code, code >= 400, str(code))
    code, out = base.http("GET", "%s/storage/v1/object/profile-media/%s" % (base.API, a_path),
                          {"authorization": "Bearer " + base.SERVICE, "apikey": base.SERVICE})
    check("positive control: the object exists and the server can read it (%s)" % code,
          code == 200, str(code))
    bucket = base.sql("select public, file_size_limit, allowed_mime_types from storage.buckets "
                      "where id = 'profile-media'")[0]
    check("the bucket is private", bucket["public"] is False, str(bucket))
    if not bucket.get("allowed_mime_types") or not bucket.get("file_size_limit"):
        finding("file access", "MEDIUM — the bucket itself sets no %s; type and size are checked only "
                "when the slot is issued, and the signed upload carries whatever the client sends"
                % " and no ".join(k for k in ("allowed_mime_types", "file_size_limit")
                                    if not bucket.get(k)))

    # ------------------------------------------------------------------ 7. input abuse
    print("\n=== 7. input abuse")
    h = {"apikey": base.ANON, "authorization": "Bearer " + ta, "content-type": "application/json",
         "x-region": "ca-central-1"}
    for label, raw in (("malformed JSON", b"{not json"), ("a JSON array", b"[1,2]"),
                       ("2 MB body", json.dumps({"conversation_id": conv, "body": "x" * 2_000_000,
                                                "client_token": str(uuid.uuid4())}).encode())):
        code, out = raw_call("chat-send", h, raw)
        check("chat-send with %s: a 4xx, never a 500, nothing leaked (%s)" % (label, code),
              400 <= code < 500 and not leaks(out), "%s %s" % (code, out[:120]))
    code, out = raw_call("chat-send", h, b"", method="GET")
    check("chat-send by GET: refused without a 500 (%s)" % code, 400 <= code < 500, str(code))
    lit = "'; drop table app.messages; -- <script>x</script>"
    tok2 = str(uuid.uuid4())
    a["call"]("chat-send", {"conversation_id": conv, "body": lit, "client_token": tok2})
    got = base.sql("select body = %s ok from app.messages where client_token = '%s'"
                   % ("$q$" + lit + "$q$", tok2))
    check("hostile text is stored literally (parameterised)", got and got[0]["ok"] is True, str(got))
    code, _ = c["call"]("dates-plan", {"conversation_id": "not-a-uuid"})
    check("a malformed id is a 4xx, not a 500 (%s)" % code, 400 <= code < 500, str(code))

    # ------------------------------------------------------------------ 8. throttling, reports
    # CR-051 (approved 2026-11-18) turned the F1-F3 FINDINGS of the first run into REQUIRED
    # CONTROLS, so they are checks now. The limits are read from policy, never assumed here.
    print("\n=== 8. CR-051 — throttling (F1), report deduplication (F2), report context (F3)")

    def limit(bucket):
        return int(base.sql("select max_requests n from policy.rate_limits where bucket = '%s'"
                            % bucket)[0]["n"])

    for f, bucket, body, who in (
        ("chat-send", "chat_send_minute", lambda i: {"conversation_id": conv, "body": "burst %d" % i,
                                                     "client_token": str(uuid.uuid4())}, b),
        ("discovery-feed", "discovery_feed_minute", lambda i: {}, c),
    ):
        n = limit(bucket)
        # Fixed windows on the minute: start a burst early in a window, so a boundary falling
        # mid-burst cannot make the limit look looser than it is. B has sent nothing yet.
        if time.time() % 60 > 20:
            time.sleep(60 - time.time() % 60 + 1)
        codes = [who["call"](f, body(i))[0] for i in range(n + 5)]
        ok = sum(1 for x in codes if x in (200, 201))
        limited = sum(1 for x in codes if x == 429)
        print("  %s: limit %d/min — %d accepted, %d throttled, other %s" % (
            f, n, ok, limited, sorted(set(x for x in codes if x not in (200, 201, 429)))))
        check("%s: requests up to the policy limit are served (positive control)" % f,
              ok >= n - 2 and all(x in (200, 201) for x in codes[:n - 2]), str(codes[:n]))
        check("%s: requests past the limit are refused 429" % f,
              limited >= 3 and all(x == 429 for x in codes[n + 1:]), str(codes[n - 2:]))
        # CORRECTED 2026-11-20 (rule 58): this check used to run AFTER the discovery-feed burst, which first waits
        # for a fresh minute — so B's chat window had reset and a 201 was correct. It now runs straight after the
        # chat-send burst, inside the same window; the assertion is unchanged.
        if f == "chat-send":
            code, out = b["call"]("chat-send", {"conversation_id": conv, "body": "x",
                                                "client_token": str(uuid.uuid4())})
            check("the throttled refusal says rate_limited and nothing more",
                  code == 429 and out.get("error") == "rate_limited" and set(out) <= {"error", "correlation_id"},
                  "%s %s" % (code, out))
            # Moved here with the check above (same reason): B is throttled only inside this window.
            for pf, pbody in (("safety-resources", {}), ("restriction-status", {}),
                              ("support-cases", {"action": "list"})):
                pcode, _ = b["call"](pf, pbody)
                check("while throttled, protected %s is still served (%s)" % (pf, pcode), pcode == 200, str(pcode))

    code, _ = b["call"]("chat-messages", {"conversation_id": conv})
    check("and an unrelated read is still served (only the send bucket is spent)", code == 200, str(code))

    # F2 — 30 identical reports, A about B (a real connection): never refused, merged into one.
    before = int(base.sql("select count(*) n from app.user_reports where reporter_id = '%s' "
                          "and subject_id = '%s'" % (a["id"], b["id"]))[0]["n"])
    acks = [a["call"]("safety-report", {"user_id": b["id"], "reason": "spam_or_scam"}) for _ in range(30)]
    check("30 identical reports: every one acknowledged (a report is never throttled)",
          all(code == 200 for code, _ in acks), str(sorted(set(code for code, _ in acks))))
    ids = set(out.get("report_id") for _, out in acks)
    check("and every acknowledgement names the same report, in the same shape",
          len(ids) == 1 and all(sorted(out) == ["blocked", "report_id"] for _, out in acks), str(ids))
    row = base.sql("select count(*) n, max(repeat_count) rc from app.user_reports where reporter_id = '%s' "
                   "and subject_id = '%s' and reason = 'spam_or_scam'" % (a["id"], b["id"]))[0]
    check("stored as ONE report counted 30 times — merged, not discarded (%s)" % row,
          int(row["n"]) == 1 and int(row["rc"]) == 30, str(row))
    audited = base.sql("select count(*) n from audit.events where event_type = 'safety.report_submitted' "
                       "and after_state ->> 'report_id' = '%s'" % ids.pop())[0]["n"]
    check("and each of the 30 submissions is audited (%s)" % audited, int(audited) == 30, str(audited))
    code, out = a["call"]("safety-report", {"user_id": b["id"], "reason": "underage"})
    after = int(base.sql("select count(*) n from app.user_reports where reporter_id = '%s' "
                         "and subject_id = '%s'" % (a["id"], b["id"]))[0]["n"])
    check("a different reason is a new report (positive control)", code == 200 and after == before + 2,
          "%s %s -> %s" % (code, before, after))

    # F3 — no interaction context: one refusal, identical for a stranger and a nonexistent id.
    code, out = c["call"]("safety-report", {"user_id": a["id"], "reason": "harassment"})
    ucode, uout = c["call"]("safety-report", {"user_id": str(uuid.uuid4()), "reason": "harassment"})
    check("a stranger cannot be reported: 403 report_context_required (%s %s)" % (code, out.get("error")),
          code == 403 and out.get("error") == "report_context_required", str(out))
    check("and a nonexistent id answers IDENTICALLY (no existence oracle)",
          (code, out.get("error"), sorted(out)) == (ucode, uout.get("error"), sorted(uout)),
          "%s %s | %s %s" % (code, out, ucode, uout))
    code, out = c["call"]("safety-report", {"user_id": a["id"], "reason": "harassment",
                                            "conversation_id": conv})
    check("naming someone else's conversation does not create a context (%s)" % code,
          code == 403 and out.get("error") == "report_context_required", str(out))
    stored = base.sql("select count(*) n from app.user_reports where reporter_id = '%s'" % c["id"])[0]["n"]
    check("and nothing C attempted was stored", int(stored) == 0, str(stored))
    code, out = b["call"]("safety-report", {"user_id": a["id"], "reason": "harassment",
                                            "conversation_id": conv})
    check("the counterparty in that conversation can report (positive control)", code == 200, str(out))

    for _ in range(6):
        code, out = c["call"]("support-cases", {"action": "open", "category": "account_access",
                                                "body": "burst"})
    check("positive control: support-cases keeps its own M10-D limit (%s)" % out.get("error"),
          out.get("error") in ("too_many_open_cases", "too_many_new_cases"), str(out))

    # ------------------------------------------------------------------ 9. session revocation
    print("\n=== 9. session revocation (token replay after sign-out)")
    code, _ = c["call"]("restriction-status", {})
    check("before sign-out C's bearer is served (%s)" % code, code == 200, str(code))
    lcode, _ = base.http("POST", base.API + "/auth/v1/logout?scope=global",
                         {"apikey": base.ANON, "authorization": "Bearer " + tc})
    code, _ = c["call"]("restriction-status", {})
    if code == 200:
        finding("authentication", "MEDIUM — after a global sign-out (http %s) the same access token is "
                "still accepted by the domain API until it expires" % lcode)
    else:
        check("after a global sign-out (%s) the same access token is refused (%s)" % (lcode, code),
              code == 401, str(code))

    # ------------------------------------------------------------------ 10. side channels
    print("\n=== 10. privacy side channels — timing (A probes, 12 samples each)")
    def timed(body):
        out = []
        for _ in range(12):
            t = time.perf_counter()
            b["call"]("chat-messages", body)
            out.append((time.perf_counter() - t) * 1000)
        return statistics.median(out)
    foreign = base.sql("select id from app.conversations where id <> '%s' limit 1" % conv)
    if foreign:
        tf = timed({"conversation_id": foreign[0]["id"]})
        tu = timed({"conversation_id": str(uuid.uuid4())})
        print("  median ms — someone else's conversation %.0f · nonexistent %.0f" % (tf, tu))
        if abs(tf - tu) > 75:
            finding("privacy side channel", "chat-messages answers a foreign and a nonexistent "
                    "conversation in measurably different time (%.0f vs %.0f ms median)" % (tf, tu))

    # ------------------------------------------------------------------ 9. M11-B/C/E surfaces
    # Added 2026-11-20 (M11-F remaining scope §4 item 1): the deletion/export entry points (M11-B), the release-gate
    # and verification workflows (M11-C) and the jurisdiction kill switch (CR-055) post-date this probe.
    print("\n=== 9. M11-B/C/E surfaces")
    # 9a. JOBS never run for a person's token. A VALID consumer JWT is not the job secret.
    for job in ("privacy-export", "privacy-storage-cleanup", "jobs-maintenance", "checkins-dispatch"):
        code, raw = raw_call(job, {"apikey": base.ANON, "content-type": "application/json",
                                   "x-region": "ca-central-1", "authorization": "Bearer " + ta})
        body = raw.decode(errors="replace") if isinstance(raw, (bytes, bytearray)) else str(raw)
        check("9a %s: a valid CONSUMER token does not run the job (the opaque refusal)" % job,
              code != 404 and '"unavailable"' in body and "processed" not in body and "claimed" not in body,
              "%s %s" % (code, body[:120]))
    # 9b. OPERATOR endpoints refuse a consumer, including the privacy actions.
    for action in ("request_deletion", "export_request", "export_link", "verify_identity"):
        code, raw = raw_call("admin-support", {"apikey": base.ANON, "content-type": "application/json",
                                               "x-region": "ca-central-1", "authorization": "Bearer " + ta},
                             body=json.dumps({"action": action, "case_id": str(uuid.uuid4())}).encode())
        check("9b admin-support %s: refused for a consumer (operator identity is server-side)" % action,
              code in (401, 403), "%s %s" % (code, str(raw)[:120]))
    # 9c. NOTHING in `privacy` is executable by a client role; the M11-C and CR-055 workflow functions are not
    # either. PAIRED: each one EXISTS (so "not executable" is not "not there").
    priv = base.sql("select count(*)::int n, count(*) filter (where has_function_privilege('authenticated', p.oid, "
                    "'execute') or has_function_privilege('anon', p.oid, 'execute'))::int exec from pg_proc p "
                    "join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'privacy'")[0]
    check("9c no privacy function is executable by anon or authenticated (positive: %s exist)" % priv["n"],
          priv["n"] > 0 and priv["exec"] == 0, str(priv))
    wf = ["policy.record_gate_pass", "policy.revoke_gate_pass", "policy.verify_safety_resource",
          "policy.verify_drinking_age", "policy.set_release_state", "policy.registration_permitted",
          "app.jurisdiction_interaction_permitted", "app.suspend_jurisdiction_interactions", "app.restricted_for",
          "app.apply_restriction", "privacy.execute_account_deletion"]
    rows = base.sql("select n.nspname || '.' || p.proname fn, bool_or(has_function_privilege('authenticated', p.oid, "
                    "'execute') or has_function_privilege('anon', p.oid, 'execute')) client from pg_proc p "
                    "join pg_namespace n on n.oid = p.pronamespace where n.nspname || '.' || p.proname in (%s) "
                    "group by 1" % ", ".join("'%s'" % f for f in wf))
    found = {r["fn"]: r["client"] for r in rows}
    check("9c positive: every workflow function exists (%d of %d)" % (len(found), len(wf)), len(found) == len(wf),
          str(sorted(set(wf) - set(found))))
    check("9c no gate, verification, release-state, kill-switch, restriction or deletion function is client-executable",
          not any(found.values()), str([f for f, c in found.items() if c]))
    # 9d. RATCHET on what `authenticated` may execute in app/policy/audit. CR-056 (0100) removed the five SECURITY DEFINER
    # helpers and added two caller-bound RLS wrappers; the rest are trigger functions and invoker helpers (M5–M10). Reachable only with a SQL channel no client has (rules 73, 76) — recorded as an
    # INFORMATIONAL finding, never widened: a new entry fails here.
    allowed = set("""app.rls_caller_is_interactive app.rls_caller_is_participant app.account_restrictions_guard app.array_is_ascending app.assert_timezone_known app.current_user_id
      app.enforce_answer_option_exists app.enforce_rendering_budget app.enforce_rendering_version
      app.message_whitespace app.notify_date_option
      app.notify_date_plan_change app.operators_not_consumers app.quantise_to_cell app.rederive_location_cells
      app.refuse_prompt_source_delete app.reject_scope_change app.support_public_status app.touch_updated_at
      app.venues_provider_classification_guard audit.reject_mutation policy.assert_non_biometric_path
      policy.bump_cache_token policy.capabilities_protected_stays policy.enforcement_capabilities_protected_stays
      policy.entitlement_capabilities_unprotected policy.flag_shape_ok policy.flags_guard policy.gate_write_guard
      policy.rate_limits_version policy.restriction_capabilities_guard
      policy.safety_resources_append_only policy.sync_gates_passed""".split())
    granted = {r["fn"] for r in base.sql(
        "select distinct n.nspname || '.' || p.proname fn from pg_proc p join pg_namespace n on n.oid = p.pronamespace "
        "where n.nspname in ('app', 'policy', 'audit', 'privacy') and has_function_privilege('authenticated', p.oid, 'execute')")}
    check("9d no NEW function became executable by `authenticated` (ratchet over the %d pre-M11 grants)" % len(allowed),
          granted <= allowed, str(sorted(granted - allowed)))
    # 9e. The five SECURITY DEFINER helpers in that list (is_interactive, is_participant, has_live_biometric_consent,
    # policy.resolve, policy.pair_ceiling) DO answer about other people when called as `authenticated` in SQL — they are
    # oracles at the SQL level (measured 2026-11-20). What keeps them unexploitable is that NO path from a user token
    # reaches SQL: (1) PostgREST refuses every domain schema — paired with the same call against `public`, which reaches
    # PostgREST and answers "function not found", so the refusal is the schema boundary, not an unreachable target
    # (rule 74); (2) the client roles cannot log in; (3) GraphQL is not enabled.
    for fn_name in ("is_interactive", "is_participant", "has_live_biometric_consent", "resolve", "pair_ceiling"):
        for sch in ("app", "policy"):
            code, raw = raw_call_rest("rpc/" + fn_name, ta, sch)
            check("9e PostgREST refuses %s.%s for a user token (PGRST106)" % (sch, fn_name),
                  code == 406 and "PGRST106" in raw, "%s %s" % (code, raw[:100]))
    code, raw = raw_call_rest("rpc/is_interactive", ta, "public")
    check("9e positive: the same token reaches PostgREST on `public` (PGRST202, not a transport failure)",
          code == 404 and "PGRST202" in raw, "%s %s" % (code, raw[:100]))
    roles = base.sql("select bool_or(rolcanlogin) l from pg_roles where rolname in ('anon', 'authenticated')")[0]["l"]
    check("9e the client roles cannot open a database connection (NOLOGIN)", roles is False, str(roles))
    code, raw = raw_call_rest("../graphql/v1", ta, None, body=b'{"query":"{ __typename }"}')
    check("9e GraphQL exposes nothing (extension not enabled)", "not enabled" in raw or code in (404, 400),
          "%s %s" % (code, raw[:100]))
    # CR-056 (0100): the five SECURITY DEFINER helpers no longer answer to a client role even in SQL. Measured as
    # `authenticated` inside a rolled-back transaction (suite 490 holds the same in SQL).
    oracles = base.sql(
        "select count(*) filter (where has_function_privilege('authenticated', p.oid, 'execute') "
        "or has_function_privilege('anon', p.oid, 'execute'))::int n from pg_proc p join pg_namespace n "
        "on n.oid = p.pronamespace where (n.nspname, p.proname) in (('app','is_interactive'), ('app','is_participant'), "
        "('app','has_live_biometric_consent'), ('policy','resolve'), ('policy','pair_ceiling'))")[0]["n"]
    check("9d CR-056: no client role may EXECUTE the five definer helpers (direct SQL included)", oracles == 0, str(oracles))

    # TEARDOWN. This suite files ~30 reports a run (the F2 merge check). Left open they saturate
    # the shared DEV moderation queue, which lists the oldest 50 — the first post-CR-051 regression
    # failed admin_e2e exactly that way (2026-11-18). They are closed through the product's own
    # AUDITED review path as a DEV fixture moderator: never deleted, reopenable by a safety lead.
    mine = ", ".join("'%s'" % u["id"] for u in (a, b, c))
    closed = base.sql(
        "select count(app.review_report((select id from app.operators where role = 'moderator' "
        "and active order by created_at limit 1), r.id, 'no_violation', "
        "'Synthetic security-probe report (M11-F teardown).')) n from app.user_reports r "
        "where r.reviewed_at is null and r.reporter_id in (%s)" % mine)[0]["n"]
    print("\nteardown: %s synthetic reports closed through the audited review path" % closed)

    print("\nCHECKS: %d   FAILURES: %d   FINDINGS: %d" % (base.CHECKS, base.FAILURES, len(FINDINGS)))
    for area, text in FINDINGS:
        print("  FINDING [%s] %s" % (area, text))
    return 1 if base.FAILURES else 0


if __name__ == "__main__":
    sys.exit(main())
