"""Builds a connected pair with a CONFIRMED date at a real Google venue, for the M9-C device run.

The device user (A) needs a confirmed plan so the after-care rows exist: calendar, share with
someone you trust, safety check-in, and — once the date has happened — "How did it go?". The
venue is a Toronto café and both people are in Ontario, so nothing waits on a cross-border
notice or a drinking-age rule: both votes confirm it, server-side, as in production.

Two later device states need TIME to pass, which a capture cannot wait for. They are moved on
in the DEV database, the same way `date_safety_e2e.py` does, and only on this pair's rows:

    python -I tests/hosted/date_safety_device_pair.py --due  <checkin_id>   # check-in is due now
    python -I tests/hosted/date_safety_device_pair.py --past <option_id>    # the date has happened

Everything else goes through the deployed endpoints, as each participant. DEV only; synthetic
accounts on the reserved `.invalid` TLD (rule 59). No token is printed: the device session is
minted by `review_token.py`, and nothing here or in a captured frame carries a token.

    set -a; . ./.env; set +a
    python -I tests/hosted/date_safety_device_pair.py
"""

import sys
from datetime import datetime, timedelta, timezone

sys.path.insert(0, "tests/hosted")

import chat_e2e as chat  # noqa: E402
import new_user_match_e2e as base  # noqa: E402

sys.stdout.reconfigure(encoding="utf-8")


def when(days, hour):
    d = datetime.now(timezone.utc) + timedelta(days=days)
    return d.replace(hour=hour, minute=0, second=0, microsecond=0).isoformat()


def due(checkin_id):
    # The check-in's time has come: what the dispatcher's own scheduled -> due step does.
    base.sql("update app.date_checkins set due_at = now() - interval '1 minute', "
             "state = 'due' where id = '%s' and state = 'scheduled'" % checkin_id)
    print(base.sql("select state::text from app.date_checkins where id = '%s'" % checkin_id))
    return 0


def past(option_id):
    # The date has happened, so "How did it go?" opens (server rule, unchanged).
    base.sql("update app.date_plan_options set proposed_at = now() - interval '3 hours' "
             "where id = '%s'" % option_id)
    print(base.sql("select proposed_at from app.date_plan_options where id = '%s'" % option_id))
    return 0


def main() -> int:
    a = base.build_profile("dev-safety-a", "CA-ON", base.NEARBY, "Ada")
    b = base.build_profile("dev-safety-b", "CA-ON", base.TORONTO, "Bo")
    if a is None or b is None:
        return 1
    base.sql("update app.users set timezone = 'America/Toronto' where id in ('%s','%s')"
             % (a["id"], b["id"]))
    _session, conv = chat.connect(a, b)
    if conv is None:
        return 1
    ta, tb = a["call"], b["call"]

    code, areas = ta("dates-venues", {"areas_only": True})
    if areas.get("provider") != "google_places":
        print("the deployed provider is not google_places")
        return 1
    downtown = next(x["area_id"] for x in areas["areas"] if "Downtown" in x["name"])

    code, plan = ta("dates-plan", {"conversation_id": conv})
    plan_id = plan["plan_id"]
    _, cafes = ta("dates-venues", {"area_id": downtown, "category": "cafe"})
    code, coffee = ta("dates-option", {
        "plan_id": plan_id, "place_id": cafes["venues"][0]["id"], "area_id": downtown,
        "date_type": "coffee",
        "when": when(2, 23),
    })
    print("coffee option: %s" % code)
    ta("dates-vote", {"option_id": coffee["option_id"]})
    code, voted = tb("dates-vote", {"option_id": coffee["option_id"]})
    print("confirmed=%s (expected the coffee option)" % voted.get("confirmed_option_id"))

    print()
    print("TWINNIN_DEVICE_CONVERSATION=%s" % conv)
    print("TWINNIN_DEVICE_PLAN=%s" % plan_id)
    print("TWINNIN_DEVICE_OPTION=%s" % coffee["option_id"])
    print("  REVIEW_EMAIL=%s python -I tests/hosted/review_token.py" % a["email"])
    print("  device user : %s (%s)" % (a["email"], a["id"]))
    print("  counterparty: %s" % b["email"])
    return 0


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "--due":
        raise SystemExit(due(sys.argv[2]))
    if len(sys.argv) == 3 and sys.argv[1] == "--past":
        raise SystemExit(past(sys.argv[2]))
    raise SystemExit(main())
