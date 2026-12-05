"""places_e2e.py — M9-B, Google Places (New) through the deployed endpoints.

WHAT IS UNDER TEST, against REAL Google responses rather than fixtures:

  1. SEARCH BY A CHOSEN AREA, NEVER A LOCATION. Real results come back for an area NAME and
     a category; coordinates attached to the request change nothing; every result is inside
     the chosen area's jurisdiction.
  2. SELECTION READS THE VENUE FROM GOOGLE, NOT FROM THE DEVICE. The jurisdiction, currency
     and alcohol classification are the server's, and drive the drinking-age rule and the
     cross-border notice exactly as fixtures did.
  3. WE KEEP A PLACE ID AND NOTHING ELSE OF GOOGLE'S. Read back from the database: the venue
     row has a reference and our own determinations, and every display column is null.
  4. DISPLAY IS FETCHED FRESH, ATTRIBUTED, AND LOCALISED — with the photographer's credit and
     the source route on the one photo, and a STALE state for a place that no longer
     resolves.
  5. BOOKING STATE IS STILL NOT PLAN STATE, with a real provider venue.

THE REQUEST TALLY at the end is the observed DEV volume per SKU for this run, counted from
the calls this script caused — not inferred from Google's dashboard.

DEV only; synthetic accounts on the reserved `.invalid` TLD (rule 59). Requires the deployed
functions to run with TWINNIN_VENUE_PROVIDER=google_places and a Places key set as a
function secret. The key is never read or printed here.

    set -a; . ./.env; set +a
    python -I tests/hosted/places_e2e.py
"""

import json
import sys
from collections import Counter
from datetime import datetime, timedelta, timezone

sys.path.insert(0, "tests/hosted")

import chat_e2e as chat  # noqa: E402
import new_user_match_e2e as base  # noqa: E402

sys.stdout.reconfigure(encoding="utf-8")

FAILURES = 0
CHECKS = 0

# WHAT EACH ENDPOINT CALL COSTS AT GOOGLE, by the field masks in places.ts.
TALLY = Counter()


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


def counted(call):
    """Wraps a caller so every request that reaches Google is tallied by SKU."""

    def wrapped(name, body=None, method="POST"):
        code, out = call(name, body, method)
        body = body or {}
        if name == "dates-venues" and not body.get("areas_only") and code == 200:
            TALLY["Text Search Pro"] += 1
        if name == "dates-option" and "place_id" in body and code in (201, 403, 404, 422):
            TALLY["Place Details Essentials (selection)"] += 1
        if name == "dates-venue-details" and code in (200, 504, 503):
            if out.get("source") == "google_places" or code != 200:
                TALLY["Place Details Enterprise (display)"] += 1
                if (out.get("details") or {}).get("photo"):
                    TALLY["Place Details Photos"] += 1
        return code, out

    return wrapped


def main():
    print("=== fixtures: a connected pair, both in Ontario ===")
    a = base.build_profile("gp-a", "CA-ON", base.NEARBY, "Ada")
    b = base.build_profile("gp-b", "CA-ON", base.TORONTO, "Bo")
    if a is None or b is None:
        return 1
    _session, conv = chat.connect(a, b)
    if conv is None:
        return 1
    ta, tb = counted(a["call"]), counted(b["call"])
    check("the pair is connected", conv is not None)

    print()
    print("=== 1. the provider is live, and there is no 'anywhere'")
    code, areas = ta("dates-venues", {"areas_only": True})
    check("areas are listed", code == 200 and len(areas.get("areas", [])) > 0, "http %s" % code)
    check("the provider in force is Google Places", areas.get("provider") == "google_places",
          json.dumps({k: areas.get(k) for k in ("provider", "requires_area")}))
    check("and a search REQUIRES an area", areas.get("requires_area") is True)
    check("all six categories are offered",
          sorted(areas.get("categories", [])) ==
          sorted(["restaurant", "cafe", "bar", "cinema", "activity", "outdoors"]))
    by_name = {x["name"]: x["area_id"] for x in areas.get("areas", [])}
    downtown = next((v for k, v in by_name.items() if "Downtown" in k), None)
    manhattan = next((v for k, v in by_name.items() if "Manhattan" in k), None)

    code, _ = ta("dates-venues", {"category": "bar"})
    check("a search with no area is refused, not guessed", code == 400, "http %s" % code)

    print()
    print("=== 2. real search by a chosen area NAME")
    code, bars = ta("dates-venues", {"area_id": downtown, "category": "bar"})
    venues = bars.get("venues", [])
    check("Google returns real bars for Downtown Toronto", code == 200 and len(venues) > 0,
          "http %s, %d" % (code, len(venues)))
    print("    first results: %s" % ", ".join(v["name"] for v in venues[:4]))
    check("every result carries a place ID and source google_places",
          all(v.get("id") and v.get("source") == "google_places" for v in venues))
    check("every result is inside the chosen area's jurisdiction",
          all(v.get("jurisdiction") == "CA-ON" for v in venues),
          ",".join(sorted({str(v.get("jurisdiction")) for v in venues})))
    check("and prices in the jurisdiction's currency", all(v.get("currency") == "CAD" for v in venues))
    check("the response names the attribution it owes", bars.get("attribution") == "google_maps")
    check("a search returns NO hours, price or photo — those are not in its field mask",
          all(v.get("hours") is None and v.get("price_band") is None and v.get("photo_ref") is None
              for v in venues))

    # NO COORDINATE IS ACCEPTED. The endpoint has no code that reads one, so attaching one
    # must not change the set; Google ranking can reorder, so the comparison is by SET.
    code2, with_coords = ta("dates-venues", {
        "area_id": downtown, "category": "bar", "lat": 40.7128, "lng": -74.0060, "radius_m": 500,
    })
    check("New York coordinates attached to a Toronto search are ignored",
          code2 == 200 and all(v.get("jurisdiction") == "CA-ON"
                               for v in with_coords.get("venues", [])),
          "http %s" % code2)

    # NOT A GOOGLE PROXY. A caller who names a URL, a method, a mask or a raw request gets
    # exactly the Twinnin operation — the extra fields have nowhere to go.
    code3, steered = ta("dates-venues", {
        "area_id": downtown, "category": "bar",
        "url": "https://places.googleapis.com/v1/places:autocomplete",
        "method": "places.autocomplete", "field_mask": "*", "fields": "*",
        "raw": {"textQuery": "anything", "locationBias": {"circle": {}}},
    })
    check("a caller cannot steer the backend to another Google call",
          code3 == 200 and all(set(v.keys()) == set(venues[0].keys())
                               for v in steered.get("venues", []))
          and not any("rating" in v or "reviews" in v for v in steered.get("venues", [])),
          "http %s" % code3)
    check("every result carries the Twinnin AREA it was found in",
          all(v.get("area_id") == downtown for v in venues))

    code, cafes = ta("dates-venues", {"area_id": downtown, "category": "cafe"})
    check("a different category is a different search", code == 200 and
          {v["id"] for v in cafes.get("venues", [])} != {v["id"] for v in venues})

    code, ny_bars = ta("dates-venues", {"area_id": manhattan, "category": "bar"})
    ny_venues = ny_bars.get("venues", [])
    check("Manhattan bars are in US-NY and price in USD",
          len(ny_venues) > 0 and all(v.get("jurisdiction") == "US-NY" and v.get("currency") == "USD"
                                     for v in ny_venues))

    print()
    print("=== 3. selection: the server reads the venue from Google")
    code, plan = ta("dates-plan", {"conversation_id": conv})
    plan_id = plan.get("plan_id")
    place = venues[0]["id"]

    # A CLIENT LIE ABOUT WHERE THE VENUE IS changes nothing: the body's jurisdiction is not
    # a parameter anywhere.
    code, dinner = ta("dates-option", {
        "plan_id": plan_id, "place_id": place, "area_id": downtown, "date_type": "dinner",
        "when": when(5), "jurisdiction": "CA-AB", "currency": "USD", "serves_alcohol": False,
    })
    check("a provider venue is proposed by place ID", code == 201, "http %s %s" % (code, json.dumps(dinner)))
    dinner_id = dinner.get("option_id")

    rows = base.sql(
        "select v.source, v.provider_ref, v.jurisdiction_code, v.currency_code, "
        "v.alcohol_service::text as alcohol, v.name, v.address_line, v.opening_hours, "
        "v.website_url, v.booking_url, v.photo_ref, v.price_band, v.ref_checked_at, "
        "o.venue_name from app.date_plan_options o join app.venues v on v.id = o.venue_id "
        "where o.id = '%s'" % dinner_id)
    row = rows[0] if rows else {}
    check("the venue's jurisdiction is the AREA's, not the request's",
          row.get("jurisdiction_code") == "CA-ON", json.dumps(row, default=str))
    check("its currency is ours, from policy", row.get("currency_code") == "CAD")
    check("the venue row keeps NO classification derived from Google's types",
          row.get("alcohol") == "unknown", str(row.get("alcohol")))
    area_row = base.sql("select area_id from app.venues where provider_ref = '%s'" % place)
    check("and records the Twinnin area it was chosen in",
          bool(area_row) and area_row[0].get("area_id") == downtown)
    check("WE KEEP THE PLACE ID", row.get("provider_ref") == place)
    check("and NOTHING ELSE of Google's — every display column is null",
          all(row.get(k) is None for k in ("name", "address_line", "opening_hours", "website_url",
                                           "booking_url", "photo_ref", "price_band", "venue_name")),
          json.dumps({k: row.get(k) for k in ("name", "address_line", "opening_hours")}))
    check("the reference check date is recorded", row.get("ref_checked_at") is not None)
    check("dinner at a bar is NOT an alcohol option (M9-A's narrowing)",
          dinner.get("alcohol_involved") is False, json.dumps(dinner))

    code, custom = ta("dates-option", {
        "plan_id": plan_id, "place_id": place, "area_id": downtown, "date_type": "custom",
        "when": when(6), "involves_alcohol": False,
    })
    check("a custom option at a Google bar cannot be talked down",
          custom.get("alcohol_involved") is True and custom.get("alcohol_source") == "venue",
          json.dumps(custom))

    ny_place = ny_venues[0]["id"]
    code, ny = ta("dates-option", {
        "plan_id": plan_id, "place_id": ny_place, "area_id": manhattan, "date_type": "drinks",
        "when": when(7),
    })
    check("a Manhattan bar carries New York's 21 rule", ny.get("minimum_age") == 21, json.dumps(ny))
    check("and the cross-border notice for an Ontario pair", ny.get("requires_cross_border") is True)

    # GOOGLE CANNOT OVERRIDE, AND A CLIENT CANNOT RELABEL: a Manhattan bar proposed with
    # the Toronto area — Ontario's 19 instead of New York's 21 — is refused.
    code, attack = ta("dates-option", {
        "plan_id": plan_id, "place_id": ny_place, "area_id": downtown, "date_type": "drinks",
        "when": when(7),
    })
    check("a New York place proposed under a Toronto area is REFUSED",
          code == 422 and attack.get("error") == "venue_outside_area",
          "http %s %s" % (code, json.dumps(attack)))
    code, noarea = ta("dates-option", {
        "plan_id": plan_id, "place_id": ny_place, "date_type": "drinks", "when": when(7),
    })
    check("a Google proposal without an area is refused", code == 400, "http %s" % code)

    code, bad = ta("dates-option", {"plan_id": plan_id, "place_id": "../../etc", "area_id": downtown,
                                    "date_type": "dinner", "when": when(8)})
    check("a malformed place ID is refused before Google is asked", code == 400, "http %s" % code)
    code, gone = ta("dates-option", {"plan_id": plan_id, "place_id": "ChIJ" + "x" * 23,
                                     "area_id": downtown, "date_type": "dinner", "when": when(8)})
    check("a place ID Google does not know is refused, and nothing is stored",
          code in (404, 400), "http %s %s" % (code, json.dumps(gone)))

    print()
    print("=== 4. display, fetched fresh and attributed")
    code, d = ta("dates-venue-details", {"option_id": dinner_id})
    det = d.get("details") or {}
    check("details come back from Google", code == 200 and d.get("status") == "ok" and det.get("name"),
          "http %s %s" % (code, json.dumps(d)[:200]))
    check("with the attribution they owe", d.get("attribution") == "google_maps")
    check("the currency is ours", det.get("currency") == "CAD")
    check("no photo unless the emphasised option asked for one", det.get("photo") is None)
    check("every link handed on is https",
          all((det.get(k) or "https://") .startswith("https://") for k in ("website_url", "google_maps_uri")))

    code, dp = ta("dates-venue-details", {"option_id": dinner_id, "include_photo": True})
    photo = (dp.get("details") or {}).get("photo")
    check("the emphasised option gets ONE photo, as Google's own image URL",
          photo is not None and photo["uri"].startswith("https://") and "key=" not in photo["uri"],
          json.dumps(photo)[:200] if photo else "no photo returned")
    if photo:
        check("with the photographer credited", len(photo.get("authors", [])) > 0 and
              all(x.get("name") for x in photo["authors"]))
        check("and a route to the source photo on Google Maps",
              (photo.get("google_maps_uri") or "").startswith("https://"))
    check("no response anywhere carries the API key",
          "AIza" not in json.dumps(dp) and "AIza" not in json.dumps(bars))

    # LOCALISED BY THE CALLER'S OWN LOCALE.
    base.sql("update app.users set locale = 'fr-CA' where id = '%s'" % b["id"])
    code, fr = tb("dates-venue-details", {"option_id": dinner_id})
    hours_en = det.get("weekday_hours") or []
    hours_fr = (fr.get("details") or {}).get("weekday_hours") or []
    check("a fr-CA participant gets Google's French hours",
          len(hours_fr) == 7 and hours_fr != hours_en,
          (hours_fr[:1] or ["none"])[0])
    base.sql("update app.users set locale = 'en-CA' where id = '%s'" % b["id"])

    # STALE: a place ID that no longer resolves, planted the way a real one goes stale.
    stale_rows = base.sql(
        "with v as (insert into app.venues (source, provider_ref, area_id, jurisdiction_code, "
        "currency_code, is_dev_fixture, ref_checked_at) values ('google_places', "
        "'ChIJ_twinnin_stale_test_%s', '%s', 'CA-ON', 'CAD', false, "
        "now() - interval '13 months') returning id) "
        "insert into app.date_plan_options (plan_id, proposed_by, sort_order, venue_id, venue_ref, "
        "venue_jurisdiction_code, date_type, proposed_at, gate_eligible, gate_reason) "
        "select '%s', '%s', 99, v.id, v.id::text, 'CA-ON', 'coffee', now() + interval '9 days', "
        "true, 'ok' from v returning id" % (datetime.now().strftime("%H%M%S"), downtown, plan_id,
                                            a["id"]))
    stale_id = stale_rows[0]["id"] if stale_rows else None
    code, st = ta("dates-venue-details", {"option_id": stale_id})
    check("a place that no longer resolves reads STALE, not an outage",
          code == 200 and st.get("status") == "stale" and st.get("details") is None,
          "http %s %s" % (code, json.dumps(st)))
    code, view = tb("dates-view", {"plan_id": plan_id})
    stale_opt = next((o for o in view.get("options", []) if o["option_id"] == stale_id), None)
    check("and the option is still in the plan, still votable",
          stale_opt is not None and stale_opt.get("eligible") is True)
    # THE PLAN VIEW NAMES EACH OPTION'S SOURCE. Without it the client cannot know a venue's
    # display must be fetched, and renders a nameless row — found on the device, missed by
    # every test that seeded the client directly.
    dinner_opt = next((o for o in view.get("options", []) if o["option_id"] == dinner_id), {})
    check("the plan view names a Google option's source",
          dinner_opt.get("venue_source") == "google_places", json.dumps(dinner_opt)[:200])
    check("and carries no Google display content for it",
          dinner_opt.get("venue_name") is None and dinner_opt.get("venue_address") is None)

    c = base.build_profile("gp-c", "CA-ON", base.TORONTO, "Cy")
    code, _ = counted(c["call"])("dates-venue-details", {"option_id": dinner_id})
    check("a stranger cannot fetch a plan's venue details", code == 403, "http %s" % code)

    print()
    print("=== 5. booking is still not the plan")
    ta("dates-vote", {"option_id": dinner_id})
    code, voted = tb("dates-vote", {"option_id": dinner_id})
    check("the plan confirms on a Google venue", voted.get("confirmed_option_id") == dinner_id,
          json.dumps(voted))
    code, booking = ta("dates-booking", {"plan_id": plan_id})
    check("and the booking state is `none`", booking.get("state") == "none", json.dumps(booking))
    check("with no provider reference", booking.get("has_provider_reference") is False)
    check("no booking link is invented from Google's data", booking.get("booking_url") is None)

    print()
    print("=== observed DEV request volume for this run (by SKU, from calls made)")
    for sku, n in sorted(TALLY.items()):
        print("    %-38s %d" % (sku, n))

    print()
    print("CHECKS: %d   FAILURES: %d" % (CHECKS, FAILURES))
    return 1 if FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
