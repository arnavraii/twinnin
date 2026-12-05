"""privacy_entry_e2e.py — M11-B phase 3, hosted: both new steps are DISABLED over real HTTP.

    python -I tests/hosted/privacy_entry_e2e.py <scratch>/operators.local.json

  * the Storage cleanup job refuses without its secret (the one opaque job refusal), and WITH it answers
    `disabled` having claimed nothing;
  * the operator entry point refuses a real safety lead with `operator_entry_disabled` — before any
    verification or request is recorded; a malformed request is refused at the edge; a consumer token is
    not an operator;
  * afterwards DEV holds no verification, no deletion request and no cleanup task.

Synthetic `.invalid` accounts only; no credential or token is printed (rule 50). Deletes nothing.
"""

import json
import os
import sys
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import new_user_match_e2e as base  # noqa: E402

FAILS = 0


def check(name, ok, detail=""):
    global FAILS
    print("%s  %s%s" % ("PASS" if ok else "FAIL", name, ("   " + detail) if (detail and not ok) else ""))
    FAILS += 0 if ok else 1


def post(fn, body, headers):
    req = urllib.request.Request(base.API + "/functions/v1/" + fn, data=json.dumps(body).encode(),
                                 headers={"content-type": "application/json", "x-region": "ca-central-1",
                                          "apikey": os.environ["SUPABASE_PUBLISHABLE_KEY"], **headers},
                                 method="POST")
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return r.status, json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e:
        try:
            return e.code, json.loads(e.read() or b"{}")
        except ValueError:
            return e.code, {}


def sign_in(email, password):
    req = urllib.request.Request(base.API + "/auth/v1/token?grant_type=password",
                                 data=json.dumps({"email": email, "password": password}).encode(),
                                 headers={"content-type": "application/json",
                                          "apikey": os.environ["SUPABASE_PUBLISHABLE_KEY"]}, method="POST")
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.loads(r.read())["access_token"]


def main(creds_path):
    print("=== the Storage cleanup job")
    code, out = post("privacy-storage-cleanup", {}, {})
    check("without the job secret: the one opaque job refusal", code == 200 and out == {"error": "unavailable"},
          "http %s %s" % (code, out))
    code, out = post("privacy-storage-cleanup", {}, {"x-job-secret": os.environ["TWINNIN_JOB_SECRET"]})
    check("with the secret: DISABLED, nothing claimed", code == 200 and out.get("disabled") is True
          and out.get("claimed") == 0, "http %s %s" % (code, out))

    print("=== the operator entry point")
    creds = json.load(open(creds_path, encoding="utf-8"))
    lead = sign_in(creds["safety_lead"]["email"], creds["safety_lead"]["password"])
    person = base.build_profile("priv-a", "CA-ON", base.NEARBY, "Pia")
    if person is None:
        return 1
    code, out = person["call"]("support-cases", {"action": "open", "category": "data_rights",
                                                 "body": "Please delete my account. M11-B test."})
    case = (out or {}).get("case_id")
    check("POSITIVE — the person opens a data_rights case", code == 201 and case, "http %s %s" % (code, out))

    auth = {"authorization": "Bearer " + lead}
    code, out = post("admin-support", {"action": "verify_identity", "case_id": case, "method": "test",
                                       "evidence_ref": "test"}, auth)
    check("a safety lead is refused: the entry point is DISABLED", code == 403
          and out.get("error") == "operator_entry_disabled", "http %s %s" % (code, out))
    code, out = post("admin-support", {"action": "request_deletion", "case_id": case,
                                       "verification_id": "not-a-uuid"}, auth)
    check("a request without a valid verification id is refused at the edge", code == 400
          and out.get("error") == "verification_required", "http %s %s" % (code, out))
    code, out = post("admin-support", {"action": "queue"}, auth)
    check("POSITIVE — the same operator token works for an enabled action", code == 200, "http %s" % code)
    # The person's own caller carries their consumer token; a consumer is never an operator.
    code, out = person["call"]("admin-support", {"action": "verify_identity", "case_id": case, "method": "x",
                                                 "evidence_ref": "y"})
    check("a consumer token is not an operator", code in (401, 403), "http %s %s" % (code, out))

    print("=== the export service (phase 4)")
    code, out = post("privacy-export", {}, {})
    check("export job without the secret: the one opaque job refusal", code == 200 and out == {"error": "unavailable"},
          "http %s %s" % (code, out))
    code, out = post("privacy-export", {}, {"x-job-secret": os.environ["TWINNIN_JOB_SECRET"]})
    check("export job with the secret: DISABLED, nothing built", code == 200 and out.get("disabled") is True
          and out.get("claimed") == 0, "http %s %s" % (code, out))
    code, out = post("admin-support", {"action": "export_request", "case_id": case,
                                       "verification_id": "00000000-0000-0000-0000-000000000000"}, auth)
    check("a safety lead's export request is refused: DISABLED", code == 403
          and out.get("error") == "export_requests_disabled", "http %s %s" % (code, out))
    code, out = post("admin-support", {"action": "export_link",
                                       "request_id": "00000000-0000-0000-0000-000000000000"}, auth)
    check("an export link is refused: delivery DISABLED", code == 403
          and out.get("error") == "export_delivery_disabled", "http %s %s" % (code, out))
    code, out = person["call"]("admin-support", {"action": "export_link",
                                                 "request_id": "00000000-0000-0000-0000-000000000000"})
    check("a consumer cannot ask for an export link", code in (401, 403), "http %s %s" % (code, out))

    rows = base.sql("select (select count(*) from privacy.identity_verifications) v, "
                    "(select count(*) from privacy.deletion_requests) r, "
                    "(select count(*) from privacy.storage_cleanup_tasks) t, "
                    "(select count(*) from privacy.export_requests) e")
    check("nothing was recorded: no verification, request, task or export",
          rows[0] == {"v": 0, "r": 0, "t": 0, "e": 0}, str(rows))

    print("\nFAILURES: %d" % FAILS)
    return 0 if FAILS == 0 else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
