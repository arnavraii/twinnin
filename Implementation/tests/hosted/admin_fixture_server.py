"""admin_fixture_server.py — M10-B/C. A LOCAL stand-in for the endpoints the admin page calls,
so the page can be exercised in a real browser without a credential leaving the machine.

The REAL server behaviour — operator resolution, permissions, audit, refusals — is proven by
`admin_e2e.py` against hosted DEV. This proves the PAGE: that it renders the queue and a report,
places a narrative containing markup as TEXT, hides controls by role, and switches language.

    python -I tests/hosted/admin_fixture_server.py            # 127.0.0.1:8788
    python -I tests/hosted/admin_dev.py --fixture-config      # points admin/config.local.js here

Loopback only. Synthetic data. The "password" is any string; nothing is checked or stored.
"""

import json
from http.server import BaseHTTPRequestHandler, HTTPServer

ORIGIN = "http://127.0.0.1:8787"
# A scratch copy of the page may run on 8789 so a review does not disturb a live session on 8787.
ORIGINS = (ORIGIN, "http://127.0.0.1:8789")
ROLE = {"value": "moderator", "name": None}
NARRATIVE = "He kept messaging after I said no. <script>alert('xss')</script> <b>not bold</b>"
REPORTS = [
    {"report_id": "11111111-1111-4111-8111-111111111111", "reason": "underage",
     "created_at": "2026-11-18T09:00:00Z", "reviewed_at": None, "reporter_jurisdiction": "US-NY",
     "subject_jurisdiction": "CA-ON", "cross_border": True, "subject_open_reports": 1,
     "subject_total_reports": 1, "also_blocked": False, "has_narrative": False, "priority": True,
     "narrative": None},
    {"report_id": "22222222-2222-4222-8222-222222222222", "reason": "harassment",
     "created_at": "2026-11-18T08:00:00Z", "reviewed_at": None, "reporter_jurisdiction": "CA-ON",
     "subject_jurisdiction": "CA-QC", "cross_border": False, "subject_open_reports": 2,
     "subject_total_reports": 3, "also_blocked": True, "has_narrative": True, "priority": False,
     "narrative": NARRATIVE},
]
REVIEWS = {}

# M10-C. Counts as the server returns them (0079: one closed ISO week per cell, no totals):
# a suppressed cell has NO value.
DASHBOARD = [
    {"week_start": "2026-11-09", "metric": "accounts.created", "kind": "derived", "jurisdiction_code": "CA-ON", "locale": "en-CA", "value": 412, "suppressed": False},
    {"week_start": "2026-11-09", "metric": "accounts.created", "kind": "derived", "jurisdiction_code": "CA-QC", "locale": "fr-CA", "value": 97, "suppressed": False},
    {"week_start": "2026-11-09", "metric": "accounts.created", "kind": "derived", "jurisdiction_code": "US-NY", "locale": "en-US", "value": None, "suppressed": True},
    {"week_start": "2026-11-09", "metric": "connections.participants", "kind": "derived", "jurisdiction_code": "CA-ON", "locale": "en-CA", "value": 58, "suppressed": False},
    {"week_start": "2026-11-09", "metric": "safety.reports", "kind": "derived", "jurisdiction_code": "CA-QC", "locale": "fr-CA", "value": None, "suppressed": True},
    {"week_start": "2026-11-09", "metric": "discovery.feed_served", "kind": "counter", "jurisdiction_code": "CA-ON", "locale": "en-CA", "value": 1830, "suppressed": False},
]
FLAGS = [
    {"flag_key": "discover.feed_intro", "version": 2, "description": "Warmer first line on an empty feed",
     "variants": ["control", "warm"], "weights": [50, 50], "jurisdictions": None, "state": "running",
     "created_by": "Fixture product_lead", "created_at": "2026-11-17T09:00:00Z",
     "started_at": "2026-11-17T09:05:00Z", "stopped_at": None},
    {"flag_key": "discover.feed_intro", "version": 1, "description": "Warmer first line on an empty feed",
     "variants": ["control", "warm"], "weights": [80, 20], "jurisdictions": ["CA-ON"], "state": "stopped",
     "created_by": "Fixture product_lead", "created_at": "2026-11-10T09:00:00Z",
     "started_at": "2026-11-10T09:05:00Z", "stopped_at": "2026-11-16T17:00:00Z"},
]
# M10-D. One support request; the person's words include markup, which must render as TEXT.
CASE = {"case_id": "33333333-3333-4333-8333-333333333333", "category": "safety", "status": "open",
        "urgent": True, "created_at": "2026-11-18T08:30:00Z", "updated_at": "2026-11-18T08:30:00Z",
        "first_response_at": None, "resolution": None, "jurisdiction_code": "CA-QC", "locale": "fr-CA",
        "assigned_to": None,
        "messages": [{"from": "user", "internal": False, "operator": None, "at": "2026-11-18T08:30:00Z",
                      "body": "Quelqu'un me suit depuis notre rendez-vous. <img src=x onerror=alert(1)>"}]}
# Functional completion (2026-11-26). A data_rights case for the rights panel. The server's switches are OFF on DEV, so
# the stand-in refuses export and deletion the way the server does (`operator_entry_disabled`); verification succeeds
# so the panel's flow can be seen. (The invitations section was removed by CR-061, 2026-11-27.)
RIGHTS = {"case_id": "55555555-5555-4555-8555-555555555555", "category": "data_rights", "status": "open",
          "urgent": False, "created_at": "2026-11-26T08:00:00Z", "updated_at": "2026-11-26T08:00:00Z",
          "first_response_at": None, "resolution": None, "jurisdiction_code": "CA-ON", "locale": "en-CA",
          "assigned_to": None,
          "messages": [{"from": "user", "internal": False, "operator": None, "at": "2026-11-26T08:00:00Z",
                        "body": "I'd like a copy of my data."}]}

# M11-A. Restrictions on report 2's subject, and an appeal case about one. The stand-in mirrors
# the server's rules: review first, kind by role, the applier may not decide the appeal.
USER = {"user_id": "77777777-7777-4777-8777-777777777777",
        "login": {"email": "fixture.dira@twinnin-dev.invalid", "phone": None, "last_sign_in_at": "2026-11-26T09:00:00Z",
                  "method": "email"},
        "account": {"created_at": "2026-11-20T10:00:00Z", "last_active_at": "2026-11-26T09:05:00Z",
                    "jurisdiction_code": "CA-ON", "locale": "en-CA", "timezone": "America/Toronto", "deleted_at": None,
                    "account_verified": True, "age_eligibility_state": "eligible", "age_band": "25-34",
                    "comfort_ceiling": "icebreaker"},
        "profile": {"display_name": "Dira", "bio": "Likes hiking <b>and</b> bad puns", "gender_identity": "woman",
                    "updated_at": "2026-11-21T10:00:00Z", "interests": ["hiking", "jazz", "cooking"]},
        "photos": [{"photo_id": "88888888-8888-4888-8888-888888888888", "position": 1, "state": "approved",
                    "uploaded_at": "2026-11-20T10:05:00Z"}],
        "restrictions": [], "counts": {"reports_made": 0, "reports_received": 1, "matches": 2, "connections": 1},
        "support_cases": [], "test_account": True}
RESTRICTIONS = []
APPEAL = {"case_id": "44444444-4444-4444-8444-444444444444", "category": "appeal", "status": "escalated",
          "urgent": True, "created_at": "2026-11-18T11:00:00Z", "updated_at": "2026-11-18T11:00:00Z",
          "first_response_at": None, "resolution": None, "jurisdiction_code": "CA-QC", "locale": "fr-CA",
          "assigned_to": None,
          "restriction": {"restriction_id": "55555555-5555-4555-8555-555555555555", "kind": "suspension",
                          "category": "harassment", "effective_from": "2026-11-18T10:30:00Z",
                          "expires_at": "2026-12-18T10:30:00Z", "lifted_at": None,
                          "rationale": "Repeated contact after a clear no.", "applied_by": "Fixture safety_lead"},
          "messages": [{"from": "user", "internal": False, "operator": None, "at": "2026-11-18T11:00:00Z",
                        "body": "Je pense que c'est une erreur."}]}
PROTECTED = ("safety", "account", "age", "eligibility", "assurance", "consent", "privacy", "location",
             "jurisdiction", "policy", "moderation", "enforcement", "entitlement", "pricing",
             "intensity", "chemistry")


class H(BaseHTTPRequestHandler):
    def _send(self, status, body=None):
        self.send_response(status)
        origin = self.headers.get("Origin")
        self.send_header("Access-Control-Allow-Origin", origin if origin in ORIGINS else ORIGIN)
        self.send_header("Access-Control-Allow-Headers", "authorization, content-type, apikey, x-region")
        self.send_header("Access-Control-Allow-Methods", "POST, OPTIONS")
        self.send_header("content-type", "application/json")
        self.end_headers()
        if body is not None:
            self.wfile.write(json.dumps(body).encode())

    def log_message(self, *args):  # nothing logged
        pass

    def do_OPTIONS(self):
        self._send(204)

    def do_POST(self):
        n = int(self.headers.get("content-length") or 0)
        b = json.loads(self.rfile.read(n) or b"{}")
        if self.path.startswith("/auth/v1/token"):
            # The "role" is chosen by the email local part, so both roles can be shown.
            email = b.get("email", "")
            ROLE["name"] = "Fixture safety_lead two" if email.startswith("lead2") else None
            ROLE["value"] = ("owner" if email.startswith("owner")  # CR-060: the single operator
                             else "safety_lead" if email.startswith("lead")
                             else "product_lead" if email.startswith("prod")
                             else "support_agent" if email.startswith("agent") else "moderator")
            ROLE["name"] = ROLE.get("name") or "Fixture " + ROLE["value"]
            return self._send(200, {"access_token": "fixture"})
        if self.path == "/functions/v1/admin-users":
            return self._users(b)
        if self.path == "/functions/v1/admin-support":
            return self._support(b)
        if self.path == "/functions/v1/admin-analytics":
            return self._analytics(b)
        if self.path != "/functions/v1/admin-moderation":
            return self._send(404, {"error": "not_found"})
        a = b.get("action")
        perms = self._perms()
        if b.get("action") in ("restrictions", "restrict", "lift"):
            return self._enforcement(b, perms)
        if a == "whoami":
            return self._send(200, {"display_name": ROLE["name"], "role": ROLE["value"], "permissions": perms})
        if a == "queue":
            rows = [{k: v for k, v in r.items() if k != "narrative"} for r in REPORTS
                    if b.get("include_reviewed") or not r["reviewed_at"]]
            return self._send(200, {"reports": rows})
        r = next((x for x in REPORTS if x["report_id"] == b.get("report_id")), None)
        if r is None:
            return self._send(404, {"error": "not_found"})
        if a == "report":
            d = dict(r, reporter_id="aaaaaaaa-0000-4000-8000-000000000001",
                     subject_id="bbbbbbbb-0000-4000-8000-000000000002",
                     conversation_id=None, session_id=None, reviews=REVIEWS.get(r["report_id"], []))
            # CR-051 (F2): the report with a narrative stands for three merged submissions, one of
            # which added a statement — written with markup, which must render as characters.
            if r.get("narrative"):
                d.update(repeat_count=3, last_repeated_at="2026-11-18T12:10:00Z",
                         additional_statements=[{"narrative": "It happened again. <b>bold?</b>",
                                                 "at": "2026-11-18T12:10:00Z"}])
            else:
                d.update(repeat_count=1, last_repeated_at=None, additional_statements=[])
            return self._send(200, {"report": d})
        if a == "review":
            if r["reviewed_at"]:
                return self._send(422, {"error": "already_reviewed"})
            r["reviewed_at"] = "2026-11-18T10:00:00Z"
            REVIEWS.setdefault(r["report_id"], []).append(
                {"outcome": b.get("outcome"), "note": b.get("note"), "at": r["reviewed_at"],
                 "operator": "Fixture " + ROLE["value"]})
            return self._send(201, {"review_id": "r1"})
        if a == "reopen":
            if "reports.reopen" not in perms:
                return self._send(403, {"error": "operator_forbidden"})
            r["reviewed_at"] = None
            return self._send(200, {"reopened": True})
        return self._send(400, {"error": "unknown_action"})


    def _perms(self):
        if ROLE["value"] == "owner":  # CR-060: every permission any role holds, plus request_deletion
            out = set()
            for r in ("moderator", "safety_lead", "product_lead", "support_agent"):
                ROLE["value"] = r
                out |= set(self._perms())
            ROLE["value"] = "owner"
            return sorted((out - {"data_rights.request_export"})
                          | {"data_rights.request_deletion", "users.read", "users.correct", "users.delete"})
        return {"moderator": ["enforcement.apply_temporary", "enforcement.read", "reports.read", "reports.review"],
                "safety_lead": ["analytics.read", "enforcement.apply_permanent", "enforcement.apply_suspension",
                                "enforcement.apply_temporary", "enforcement.lift", "enforcement.read", "flags.read",
                                "reports.read", "reports.reopen", "reports.review"],
                "product_lead": ["analytics.read", "flags.manage", "flags.read"],
                "support_agent": ["data_rights.identity_verified", "data_rights.request_export",
                                  "support.diagnostics", "support.handle", "support.read"]}[ROLE["value"]] + (
                    ["support.diagnostics", "support.escalations", "support.handle", "support.read"]
                    if ROLE["value"] == "safety_lead" else [])

    def _enforcement(self, b, perms):
        a = b.get("action")
        if "enforcement.read" not in perms:
            return self._send(403, {"error": "operator_forbidden"})
        if a == "restrictions":
            return self._send(200, {"restrictions": RESTRICTIONS})
        if a == "restrict":
            need = {"temporary_restriction": "enforcement.apply_temporary", "suspension": "enforcement.apply_suspension",
                    "permanent": "enforcement.apply_permanent"}.get(b.get("kind"))
            if need not in perms:
                return self._send(403, {"error": "operator_forbidden"})
            r = next((x for x in REPORTS if x["report_id"] == b.get("report_id")), None)
            if r is None or not r["reviewed_at"]:
                return self._send(422, {"error": "review_required"})
            if not (b.get("rationale") or "").strip():
                return self._send(400, {"error": "rationale_required"})
            if any(x["active"] for x in RESTRICTIONS):
                return self._send(422, {"error": "already_restricted"})
            RESTRICTIONS.insert(0, {"restriction_id": "66666666-6666-4666-8666-666666666666", "kind": b["kind"],
                                    "category": b.get("category"), "effective_from": "2026-11-18T12:00:00Z",
                                    "expires_at": None if b["kind"] == "permanent" else "2026-11-25T12:00:00Z",
                                    "lifted_at": None, "active": True, "rationale": b["rationale"],
                                    "applied_by": "Fixture " + ROLE["value"], "lift_reason": None})
            return self._send(201, {"restriction_id": "66666666-6666-4666-8666-666666666666"})
        if "enforcement.lift" not in perms:
            return self._send(403, {"error": "operator_forbidden"})
        if not (b.get("reason") or "").strip():
            return self._send(400, {"error": "reason_required"})
        for x in RESTRICTIONS:
            if x["restriction_id"] == b.get("restriction_id"):
                x.update(active=False, lifted_at="2026-11-18T12:30:00Z", lift_reason=b["reason"])
        return self._send(200, {"lifted": True})

    # CR-062 (2026-11-27). A stand-in for admin-users: one synthetic account, so the page can be seen. The REAL
    # behaviour (permissions, audit, the synthetic test, the DEV-only delete) is proven by suite 580 and users_e2e.py.
    def _users(self, b):
        perms, a = self._perms(), b.get("action")
        if "users.read" not in perms:
            return self._send(403, {"error": "operator_forbidden"})
        # 0121: the list needs no reason; everything else does.
        if a != "list" and not (b.get("reason") or "").strip():
            return self._send(400, {"error": "reason_required"})
        if a == "search":
            return self._send(200, {"users": [{"user_id": USER["user_id"], "email": USER["login"]["email"], "phone": None,
                                               "display_name": USER["profile"]["display_name"],
                                               "jurisdiction_code": "CA-ON", "age_eligibility_state": "eligible",
                                               "created_at": "2026-11-20T10:00:00Z", "deleted": False}]})
        if a == "list":
            rows = [{"user_id": USER["user_id"], "email": USER["login"]["email"], "phone": None,
                     "display_name": USER["profile"]["display_name"], "jurisdiction_code": "CA-ON",
                     "age_eligibility_state": "eligible", "created_at": "2026-11-20T10:00:00Z", "deleted": False,
                     "test_account": True},
                    {"user_id": "99999999-9999-4999-8999-999999999999", "email": "person@example.test", "phone": None,
                     "display_name": "Realname", "jurisdiction_code": "CA-QC",
                     "age_eligibility_state": "unknown", "created_at": "2026-11-19T10:00:00Z", "deleted": False,
                     "test_account": False}]
            if b.get("dir") == "asc":
                rows.reverse()
            return self._send(200, {"users": rows, "total": 2, "offset": 0, "page_size": 50,
                                    "sort": b.get("sort"), "dir": b.get("dir")})
        if a == "record":
            return self._send(200, {"user": USER, "dev_test_delete_available": True})
        if a == "correct" and b.get("field") == "bio" and b.get("value"):
            return self._send(422, {"error": "bio_may_only_be_cleared_or_trimmed"})
        if a in ("correct", "reject_photo", "require_age_check", "delete_test_account"):
            return self._send(200, {"ok": True})
        return self._send(400, {"error": "unknown_action"})

    def _support(self, b):
        perms, a = self._perms(), b.get("action")
        if "support.read" not in perms:
            return self._send(403, {"error": "operator_forbidden"})
        if a == "queue":
            rows = []
            for c in (APPEAL, CASE, RIGHTS):
                rows.append(dict({k: c[k] for k in ("case_id", "category", "status", "urgent", "created_at",
                                                     "updated_at", "jurisdiction_code", "locale", "assigned_to")},
                                 first_response_due="2026-11-18T12:30:00Z", overdue=False, message_count=1))
            return self._send(200, {"cases": rows})
        if a == "queue":
            row = {k: CASE[k] for k in ("case_id", "category", "status", "urgent", "created_at", "updated_at",
                                        "jurisdiction_code", "locale", "assigned_to")}
            return self._send(200, {"cases": [dict(row, first_response_due="2026-11-18T12:30:00Z", overdue=False,
                                                   message_count=1)]})
        if a == "case":
            return self._send(200, {"case": APPEAL if b.get("case_id") == APPEAL["case_id"]
                                    else RIGHTS if b.get("case_id") == RIGHTS["case_id"] else CASE})
        if a == "verify_identity":
            if "data_rights.identity_verified" not in perms:
                return self._send(403, {"error": "operator_forbidden"})
            return self._send(200, {"verification_id": "77777777-7777-4777-8777-777777777777"})
        if a in ("export_request", "request_deletion", "export_link"):
            # The execution switches are OFF on DEV (M11-B): the server refuses, and so does the stand-in.
            return self._send(403, {"error": "operator_entry_disabled"})
        if a == "decide_appeal":
            if "support.escalations" not in perms:
                return self._send(403, {"error": "operator_forbidden"})
            if ROLE["name"] == APPEAL["restriction"]["applied_by"]:
                return self._send(403, {"error": "appeal_not_independent"})
            if not (b.get("reason") or "").strip():
                return self._send(400, {"error": "reason_required"})
            APPEAL["status"] = "resolved"
            APPEAL["resolution"] = "restriction_lifted" if b.get("lift") else "restriction_upheld"
            if b.get("lift"):
                APPEAL["restriction"]["lifted_at"] = "2026-11-18T13:00:00Z"
            return self._send(200, {"ok": True})
        if a == "diagnostics":
            return self._send(200, {"diagnostics": {
                "account_created_on": "2026-11-02", "jurisdiction_code": "CA-QC", "locale": "fr-CA",
                "timezone": "America/Toronto", "deletion_requested": False, "last_active_on": "2026-11-18",
                "age_eligibility": "eligible", "interactive": True,
                "profile": {"has_profile": True, "interest_count": 4, "approved_media": 2, "pending_media": 0,
                            "profile_complete": True},
                "has_location": True, "discoverable": True,
                "notifications": {"push_enabled": True, "quiet_hours_set": False, "active_devices": {"android": 1}},
                "active_connections": 2, "entitlements": [], "open_support_cases": 1}})
        if a == "resources":
            return self._send(200, {"resources": [
                {"resource_type": "emergency", "name_en": "Emergency services", "name_fr": "Services d'urgence",
                 "phone": "911", "sms": None, "url": None, "status": "cited_unverified"},
                {"resource_type": "crisis", "name_en": "988 Suicide Crisis Helpline", "name_fr": None,
                 "phone": "988", "sms": "988", "url": "https://988.ca", "status": "cited_unverified"}]})
        if CASE["status"] == "escalated" and "support.escalations" not in perms:
            return self._send(403, {"error": "operator_forbidden"})
        if a == "take":
            CASE["assigned_to"] = "Fixture " + ROLE["value"]
        elif a in ("reply", "note"):
            CASE["messages"].append({"from": "operator", "internal": a == "note", "operator": "Fixture " + ROLE["value"],
                                     "at": "2026-11-18T09:00:00Z", "body": b.get("body", "")})
        elif a == "escalate":
            if not (b.get("reason") or "").strip():
                return self._send(400, {"error": "reason_required"})
            CASE["status"] = "escalated"
        elif a == "resolve":
            CASE["status"], CASE["resolution"] = "resolved", b.get("resolution")
        return self._send(200, {"ok": True})

    def _analytics(self, b):
        perms, a = self._perms(), b.get("action")
        need = {"dashboard": "analytics.read", "flags": "flags.read", "flag_population": "flags.read",
                "flag_create": "flags.manage", "flag_start": "flags.manage", "flag_stop": "flags.manage"}.get(a)
        if need is None:
            return self._send(400, {"error": "unknown_action"})
        if need not in perms:
            return self._send(403, {"error": "operator_forbidden"})
        if a == "dashboard":
            return self._send(200, {"rows": DASHBOARD})
        if a == "flags":
            return self._send(200, {"flags": FLAGS})
        if a == "flag_population":
            return self._send(200, {"population": [{"variant": "control", "people": 183, "suppressed": False},
                                                   {"variant": "warm", "people": 176, "suppressed": False}]})
        if not (b.get("reason") or "").strip():
            return self._send(400, {"error": "reason_required"})
        if a == "flag_create":
            if b.get("key", "").split(".")[0] in PROTECTED:
                return self._send(422, {"error": "flag_protected"})
            FLAGS.insert(0, {"flag_key": b["key"], "version": 1, "description": b.get("description", ""),
                             "variants": b.get("variants", []), "weights": b.get("weights", []),
                             "jurisdictions": b.get("jurisdictions"), "state": "draft",
                             "created_by": "Fixture product_lead", "created_at": "2026-11-18T10:00:00Z",
                             "started_at": None, "stopped_at": None})
            return self._send(201, {"version": 1})
        f = next((x for x in FLAGS if x["flag_key"] == b.get("key") and x["version"] == b.get("version")), None)
        if f is None:
            return self._send(404, {"error": "not_found"})
        f["state"] = "running" if a == "flag_start" else "stopped"
        return self._send(200, {"ok": True})


if __name__ == "__main__":
    HTTPServer(("127.0.0.1", 8788), H).serve_forever()
