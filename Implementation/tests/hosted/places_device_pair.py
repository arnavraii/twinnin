"""Builds a connected pair with a date plan of REAL Google venues, for the device run.

The device user (A) needs a plan whose emphasised option is a Google venue, so the capture
shows the M3 §2.6 media band with real Google photography and its credits. A plan is
EMPHASISED-BUT-OPEN when both people voted for an option that still waits on something —
here, a New York dinner for an Ontario pair, which waits on each person acknowledging the
cross-border notice. That is a real product state, not a staged one.

Everything is done through the deployed endpoints, as each participant. DEV only; synthetic
accounts on the reserved `.invalid` TLD (rule 59). No token is printed: the device session is
minted by `review_token.py`, and nothing here or in a captured frame carries a token.

    set -a; . ./.env; set +a
    python -I tests/hosted/places_device_pair.py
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


def main() -> int:
    a = base.build_profile("dev-places-a", "CA-ON", base.NEARBY, "Ada")
    b = base.build_profile("dev-places-b", "CA-ON", base.TORONTO, "Bo")
    if a is None or b is None:
        return 1
    _session, conv = chat.connect(a, b)
    if conv is None:
        return 1
    ta, tb = a["call"], b["call"]

    code, areas = ta("dates-venues", {"areas_only": True})
    if areas.get("provider") != "google_places":
        print("the deployed provider is not google_places")
        return 1
    area = {x["name"]: x["area_id"] for x in areas["areas"]}
    downtown = next(v for k, v in area.items() if "Downtown" in k)
    manhattan = next(v for k, v in area.items() if "Manhattan" in k)

    code, plan = ta("dates-plan", {"conversation_id": conv})
    plan_id = plan["plan_id"]

    _, ny = ta("dates-venues", {"area_id": manhattan, "category": "restaurant"})
    _, cafes = ta("dates-venues", {"area_id": downtown, "category": "cafe"})
    _, bars = tb("dates-venues", {"area_id": downtown, "category": "bar"})

    code, dinner = ta("dates-option", {
        "plan_id": plan_id, "place_id": ny["venues"][0]["id"], "area_id": manhattan,
        "date_type": "dinner",
        "when": when(10, 23), "note": "If we are ever in New York.",
    })
    code2, coffee = ta("dates-option", {
        "plan_id": plan_id, "place_id": cafes["venues"][0]["id"], "area_id": downtown,
        "date_type": "coffee",
        "when": when(4, 15),
    })
    code3, drinks = tb("dates-option", {
        "plan_id": plan_id, "place_id": bars["venues"][1]["id"], "area_id": downtown,
        "date_type": "drinks",
        "when": when(5, 0),
    })
    print("options: dinner %s, coffee %s, drinks %s" % (code, code2, code3))

    # BOTH VOTE FOR THE NEW YORK DINNER. It cannot confirm until each of them acknowledges
    # the cross-border notice, so it is the decision — emphasised — while the plan is open.
    ta("dates-vote", {"option_id": dinner["option_id"]})
    code, voted = tb("dates-vote", {"option_id": dinner["option_id"]})
    print("both voted for the New York dinner; confirmed=%s (expected None: notices outstanding)"
          % voted.get("confirmed_option_id"))

    print()
    print("TWINNIN_DEVICE_CONVERSATION=%s" % conv)
    print("TWINNIN_DEVICE_PLAN=%s" % plan_id)
    print("TWINNIN_DEVICE_DINNER_OPTION=%s" % dinner["option_id"])
    print("  REVIEW_EMAIL=%s python -I tests/hosted/review_token.py" % a["email"])
    print("  device user : %s (%s)" % (a["email"], a["id"]))
    print("  counterparty: %s" % b["email"])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
