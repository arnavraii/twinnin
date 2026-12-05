"""users_e2e.py — CR-062 (the admin user directory, approved 2026-11-27) against HOSTED DEV, through `admin-users`.

    python -I tests/hosted/admin_dev.py --owner <scratch>/owner.json      # if no owner login exists yet
    python -I tests/hosted/users_e2e.py <owner.json>

With the real Auth JWT of the synthetic `owner` operator (rule 59), on a synthetic account built for the run:
  * a search needs a reason; the account is found by email, with its login shown; the search is AUDITED by kind and
    count, never by the query;
  * the record carries the login and an age BAND, never the date of birth; opening it is audited;
  * the name is corrected; a bio cannot be rewritten (paired with a trim that works);
  * age eligibility can be removed (to additional_required);
  * the DEV-only test-account delete removes the account (positive control) and is audited; the account then no
    longer exists, so the run leaves nothing behind.
"""

import json
import sys

sys.path.insert(0, "tests/hosted")

import new_user_match_e2e as base  # noqa: E402
from restriction_e2e import op, sign_in  # noqa: E402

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
    code, me = op(own, "admin-moderation", {"action": "whoami"})
    check("whoami lists users.read, users.correct and users.delete",
          {"users.read", "users.correct", "users.delete"} <= set((me or {}).get("permissions", [])))

    a = base.build_profile("dir", "CA-ON", base.NEARBY, "Dira")
    if a is None:
        return 1
    try:
        code, out = op(own, "admin-users", {"action": "search", "query": a["email"], "reason": " "})
        check("a search needs a reason", code == 400 and (out or {}).get("error") == "reason_required",
              "http %s %s" % (code, out))
        code, out = op(own, "admin-users", {"action": "search", "query": a["email"], "reason": "users_e2e"})
        users = (out or {}).get("users") or []
        check("POSITIVE CONTROL: found by email, with the login shown",
              code == 200 and len(users) == 1 and users[0]["user_id"] == a["id"] and users[0]["email"] == a["email"],
              "http %s %s" % (code, str(out)[:200]))
        led = base.sql("select after_state ->> 'query_kind' k, after_state::text t from audit.events "
                       "where event_type = 'users.searched' and reason = 'users_e2e' order by occurred_at desc limit 1")
        check("the search is audited by KIND, never by the query",
              led and led[0]["k"] == "email" and "twinnin-dev.invalid" not in led[0]["t"], str(led))

        code, out = op(own, "admin-users", {"action": "record", "user_id": a["id"], "reason": "users_e2e view"})
        u = (out or {}).get("user") or {}
        check("the record shows the login and an age band",
              code == 200 and u.get("login", {}).get("email") == a["email"] and u.get("account", {}).get("age_band"),
              "http %s" % code)
        dob = base.sql("select declared_birth_date::text d from app.users where id = '%s'" % a["id"])[0]["d"]
        check("...never the date of birth", dob not in json.dumps(u))
        check("the account is recognised as a test account, and test delete is available on DEV",
              u.get("test_account") is True and (out or {}).get("dev_test_delete_available") is True)

        code, _ = op(own, "admin-users", {"action": "correct", "user_id": a["id"], "field": "display_name",
                                          "value": "Dira Two", "reason": "users_e2e rename"})
        name = base.sql("select display_name from app.profiles where user_id = '%s'" % a["id"])[0]["display_name"]
        check("the name is corrected", code == 200 and name == "Dira Two", "http %s %s" % (code, name))
        code, out = op(own, "admin-users", {"action": "correct", "user_id": a["id"], "field": "bio",
                                            "value": "words the person never wrote", "reason": "users_e2e"})
        check("a bio cannot be rewritten by an operator",
              code == 422 and (out or {}).get("error") == "bio_may_only_be_cleared_or_trimmed", "http %s %s" % (code, out))
        code, _ = op(own, "admin-users", {"action": "correct", "user_id": a["id"], "field": "bio", "value": "",
                                          "reason": "users_e2e clear"})
        check("POSITIVE CONTROL: a bio can be cleared", code == 200, "http %s" % code)

        code, out = op(own, "admin-users", {"action": "require_age_check", "user_id": a["id"], "reason": "users_e2e age"})
        st = base.sql("select age_eligibility_state::text s from app.users where id = '%s'" % a["id"])[0]["s"]
        check("age eligibility is removed, to additional_required", code == 200 and st == "additional_required",
              "http %s %s" % (code, st))
    finally:
        code, out = op(own, "admin-users", {"action": "delete_test_account", "user_id": a["id"],
                                            "reason": "users_e2e teardown"})
        check("POSITIVE CONTROL: the DEV test-account delete removes the account", code == 200, "http %s %s" % (code, out))
        left = base.sql("select (select count(*) from auth.users where id = '%s') + "
                        "(select count(*) from app.users where id = '%s') n" % (a["id"], a["id"]))[0]["n"]
        check("...nothing of the account remains", int(left) == 0, str(left))
        led = base.sql("select count(*) n from audit.events where event_type = 'users.test_account_deleted' "
                       "and subject_id = '%s'" % a["id"])[0]["n"]
        check("...and the deletion is audited", int(led) == 1, str(led))

    print("\nCHECKS: %d   FAILURES: %d" % (CHECKS, FAILURES))
    return 1 if FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1]))
