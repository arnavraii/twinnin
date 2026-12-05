"""venues_booking_e2e.py — M9-B, through the deployed endpoints.

TWO CLAIMS UNDER TEST, both of which would be invisible in a screenshot:

  1. SEARCH TAKES AN AREA AND NEVER A LOCATION. The endpoint accepts no coordinate, and
     sending one changes nothing — the result for a given area is identical whether or not
     a position is attached to the request.
  2. A CONFIRMED PLAN IS NOT A RESERVATION. Booking state is `none` on a confirmed plan, a
     handoff records only that somebody left, and `confirmed` cannot be reached without a
     provider reference the server was given.

The jurisdiction chain is checked end to end at the same time: the venue's jurisdiction is
what drives the drinking-age gate, the cross-border notice and the currency — so a venue in
New York must produce all three consequences from one choice.

DEV only; synthetic accounts on the reserved `.invalid` TLD (rule 59).

    set -a; . ./.env; set +a
    python -I tests/hosted/venues_booking_e2e.py
"""

import json
import os
import sys
from datetime import datetime, timedelta, timezone

sys.path.insert(0, "tests/hosted")

import chat_e2e as chat  # noqa: E402
import new_user_match_e2e as base  # noqa: E402

FAILURES = 0
CHECKS = 0


def check(name, ok, detail=""):
    global FAILURES, CHECKS
    CHECKS += 1
    print("%s  %s%s" % ("PASS" if ok else "FAIL", name,
                        "" if ok or not detail else "  — %s" % detail))
    if not ok:
        FAILURES += 1
    return ok


def when(days):
    return (datetime.now(timezone.utc) + timedelta(days=days)).isoformat()


def main():
    print("=== fixtures: a connected pair ===")
    a = base.build_profile("vb-a", "CA-ON", base.NEARBY, "Ada")
    b = base.build_profile("vb-b", "CA-ON", base.TORONTO, "Bo")
    if a is None or b is None:
        return 1
    _session, conv = chat.connect(a, b)
    if conv is None:
        return 1
    ta, tb = a["call"], b["call"]
    check("the pair is connected", conv is not None)

    # THIS SUITE PROVES THE FIXTURE SEARCH PATH ("anywhere", date-type filtering, the
    # deliberately awkward fixture rows). With TWINNIN_VENUE_PROVIDER=google_places that
    # path is replaced by design, and its properties are proven by places_e2e.py. Running
    # here would fail for the wrong reason — or, worse, pass for one — so the suite refuses
    # and says NOT RUN, which is never a pass (rule 74).
    code, mode = ta("dates-venues", {"areas_only": True})
    if mode.get("provider", "dev_fixture") != "dev_fixture":
        print("NOT RUN: the deployed provider is %r; this suite requires dev_fixture "
              "(python -I tests/hosted/places_secret.py --provider dev_fixture)"
              % mode.get("provider"))
        return 2

    print()
    print("=== 1. areas, and what the endpoint will not accept")
    code, areas = ta("dates-venues", {"areas_only": True})
    check("areas are listed", code == 200 and len(areas.get("areas", [])) > 0,
          "http %s" % code)
    area_names = [x["name"] for x in areas.get("areas", [])]
    print("    areas: %s" % ", ".join(area_names))

    downtown = next((x["area_id"] for x in areas["areas"]
                     if "Downtown" in x["name"]), None)
    check("an area can be chosen by name", downtown is not None)

    # NO COORDINATE IS ACCEPTED. Sending one must change nothing — if it did, the
    # endpoint would be using a location it has no business having (rule 43).
    code, plain = ta("dates-venues", {"area_id": downtown})
    code2, with_coords = ta("dates-venues", {
        "area_id": downtown, "lat": 43.6532, "lng": -79.3832, "radius_m": 500,
    })
    check("a request carrying coordinates is not refused, it is IGNORED",
          code2 == 200, "http %s" % code2)
    check("and returns exactly what the area alone returns",
          [v["id"] for v in plain.get("venues", [])]
          == [v["id"] for v in with_coords.get("venues", [])],
          "the coordinates changed the result")

    print()
    print("=== 2. category filtering, driven by the date type")
    code, bars = ta("dates-venues", {"date_type": "drinks"})
    code, cafes = ta("dates-venues", {"date_type": "coffee"})
    bar_ids = {v["id"] for v in bars.get("venues", [])}
    cafe_ids = {v["id"] for v in cafes.get("venues", [])}
    check("drinks returns bars", len(bar_ids) > 0, str(len(bar_ids)))
    check("coffee returns cafes", len(cafe_ids) > 0, str(len(cafe_ids)))
    check("and the two sets do not overlap", bar_ids.isdisjoint(cafe_ids))

    code, every = ta("dates-venues", {"date_type": "custom"})
    check("custom offers everything",
          len({v["id"] for v in every.get("venues", [])}) >= len(bar_ids | cafe_ids))

    print()
    print("=== 3. what a venue carries")
    all_venues = every.get("venues", [])
    check("every venue carries its jurisdiction",
          all(v.get("jurisdiction") for v in all_venues))
    check("and its own currency", all(v.get("currency") for v in all_venues))
    check("a venue with no published hours is returned, with hours null",
          any(v.get("hours") is None for v in all_venues))
    check("a venue with no photo is returned, with the reference null",
          any(v.get("photo_ref") is None for v in all_venues))
    check("and a venue with no links at all exists in the set",
          any(v.get("website_url") is None and v.get("booking_url") is None
              for v in all_venues))

    # A LONG NAME IS A FIXTURE, not an accident: the row that breaks a confident layout.
    longest = max((v["name"] for v in all_venues), key=len)
    check("a deliberately long venue name is present", len(longest) > 60,
          "%d chars" % len(longest))

    # EVERY LINK IS https, enforced by a table constraint rather than by hope.
    check("every returned link is https",
          all((v.get("website_url") or "https://x").startswith("https://")
              and (v.get("booking_url") or "https://x").startswith("https://")
              for v in all_venues))

    print()
    print("=== 4. the jurisdiction chain: gate, notice and currency from one choice")
    ny = next(v for v in all_venues if v["jurisdiction"] == "US-NY")
    code, plan = ta("dates-plan", {"conversation_id": conv})
    plan_id = plan.get("plan_id")

    code, drinks = ta("dates-option", {
        "plan_id": plan_id, "venue_id": ny["id"], "date_type": "drinks",
        "when": when(5),
    })
    check("a New York venue drives the cross-border notice",
          drinks.get("requires_cross_border") is True, json.dumps(drinks))
    check("and the venue's jurisdiction drives the drinking-age rule",
          drinks.get("minimum_age") == 21, str(drinks.get("minimum_age")))
    check("and the venue's own currency travels with it", ny["currency"] == "USD",
          str(ny["currency"]))
    # NO CONVERSION ANYWHERE. There is no amount field and no rate; a band and a
    # currency, which is all FDD A5 permits.
    check("there is no converted amount anywhere in the payload",
          "converted" not in json.dumps(ny).lower()
          and "cad_equivalent" not in json.dumps(ny).lower())

    print()
    print("=== 5. M9-A's narrowing survives M9-B")
    bar = next(v for v in all_venues
               if v.get("serves_alcohol") and v["jurisdiction"] == "CA-ON")
    code, coffee_at_bar = ta("dates-option", {
        "plan_id": plan_id, "venue_id": bar["id"], "date_type": "coffee",
        "when": when(6),
    })
    check("a coffee at a licensed venue is still NOT an alcohol option",
          coffee_at_bar.get("alcohol_involved") is False, json.dumps(coffee_at_bar))
    code, custom_at_bar = ta("dates-option", {
        "plan_id": plan_id, "venue_id": bar["id"], "date_type": "custom",
        "when": when(7), "involves_alcohol": False,
    })
    check("but a custom option there still cannot be talked down",
          custom_at_bar.get("alcohol_involved") is True
          and custom_at_bar.get("alcohol_source") == "venue",
          json.dumps(custom_at_bar))

    print()
    print("=== 6. booking state is NOT plan state")
    coffee_id = coffee_at_bar.get("option_id")
    ta("dates-vote", {"option_id": coffee_id})
    code, voted = tb("dates-vote", {"option_id": coffee_id})
    check("the plan confirms", voted.get("confirmed_option_id") == coffee_id,
          json.dumps(voted))

    code, booking = ta("dates-booking", {"plan_id": plan_id})
    check("and the booking state is `none`", booking.get("state") == "none",
          json.dumps(booking))
    check("with no provider reference",
          booking.get("has_provider_reference") is False, json.dumps(booking))

    code, handoff = ta("dates-booking", {
        "plan_id": plan_id, "option_id": coffee_id, "handoff": True,
    })
    check("a handoff records only that somebody left",
          handoff.get("state") == "handoff_started", json.dumps(handoff))

    code, after = ta("dates-booking", {"plan_id": plan_id})
    check("and the status is still not a reservation",
          after.get("state") != "confirmed", json.dumps(after))
    check("still with no provider reference",
          after.get("has_provider_reference") is False, json.dumps(after))

    # NO CLIENT PATH REACHES `confirmed`. Not by asking for it, and not by sending it.
    code, forced = ta("dates-booking", {
        "plan_id": plan_id, "option_id": coffee_id, "handoff": True,
        "state": "confirmed", "provider_ref": "FAKE-123", "provider": "pretend",
    })
    check("a client cannot assert a booking state", forced.get("state") != "confirmed",
          json.dumps(forced))
    code, still = ta("dates-booking", {"plan_id": plan_id})
    check("and the stored state is unchanged by the attempt",
          still.get("state") == "handoff_started", json.dumps(still))

    print()
    print("=== 7. the boundary")
    c = base.build_profile("vb-c", "CA-ON", base.TORONTO, "Cy")
    tc = c["call"]
    code, _ = tc("dates-booking", {"plan_id": plan_id})
    check("an unrelated user cannot read the booking state", code == 403,
          "http %s" % code)
    code, _ = tc("dates-booking", {"plan_id": plan_id, "option_id": coffee_id,
                                   "handoff": True})
    check("nor start a handoff on it", code == 403, "http %s" % code)

    print()
    print("CHECKS: %d   FAILURES: %d" % (CHECKS, FAILURES))
    return 1 if FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
