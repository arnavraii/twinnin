"""dates_e2e.py — M9-A, through the deployed endpoints, with two real users.

WHAT THE SQL SUITE CANNOT PROVE. `300_date_plans.sql` calls the domain functions directly
and proves the state machine. It never crosses the gateway, so it cannot show that the
endpoints authenticate, that authorization survives the REST layer, that an unrelated caller
is refused by the deployed function rather than only by the function it wraps, or that the
HTTP status codes mean what the client will act on. That is this file (rule 60).

THE CLAIM THIS EXISTS TO ATTACK: that two people agreed, and that what they agreed to is
lawful for both of them. Every section below tries to make the server assert one of those
wrongly — a one-sided vote, a repeated vote, an ineligible venue, an unacknowledged border,
a stranger, a blocked pair.

DEV only. Synthetic accounts on the reserved `.invalid` TLD (rule 59). No token value is
printed (rule 50).

    set -a; . ./.env; set +a
    python -I tests/hosted/dates_e2e.py
"""

import json
import os
import sys
import urllib.error
import urllib.request
import uuid
from datetime import datetime, timedelta, timezone

sys.path.insert(0, "tests/hosted")

import chat_e2e as chat  # noqa: E402
import new_user_match_e2e as base  # noqa: E402

API = os.environ["SUPABASE_URL"].rstrip("/")
ANON = os.environ["SUPABASE_ANON_KEY"]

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


def call(who, fn, body=None, method="POST", query=""):
    """Calls an endpoint AS a person.

    `who` is the per-user caller the fixture builder returns, so every request carries a
    real hosted session and the region header the deployed functions expect — the same path
    the app takes. A bare token would have been a second way of doing this, and the two
    would eventually disagree about headers.
    """
    return who(fn + query, body, method)


def unauthenticated(fn, body):
    """One deliberately bad token, for the negative that needs no identity."""
    req = urllib.request.Request("%s/functions/v1/%s" % (API, fn),
                                 data=json.dumps(body).encode(), method="POST")
    req.add_header("apikey", ANON)
    req.add_header("authorization", "Bearer not-a-token")
    req.add_header("content-type", "application/json")
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return r.status, {}
    except urllib.error.HTTPError as e:
        return e.code, {}


def when(days):
    return (datetime.now(timezone.utc) + timedelta(days=days)).isoformat()


def venue(name):
    return chat.one("select id from app.venues where name = %s;"
                    % ("'" + name.replace("'", "''") + "'"))


def main():
    print("=== fixtures: a connected pair, one of them 18 ===")
    a = base.build_profile("dates-a", "CA-ON", base.NEARBY, "Ada")
    b = base.build_profile("dates-b", "CA-ON", base.TORONTO, "Bo")
    if a is None or b is None:
        return 1
    _session, conv = chat.connect(a, b)
    if conv is None:
        return 1

    # THE AGE THAT DRIVES EVERY GATING ASSERTION. Set directly, because the fixture builder
    # makes adults and the whole point here is a person who is an adult for Twinnin and a
    # minor for Ontario's liquor law.
    chat.one(
        "update app.users set declared_birth_date = (current_date - interval "
        "'18 years 2 months')::date where id = '%s' returning id;" % b["id"]
    )
    check("the pair is connected with a persistent conversation", conv is not None)

    ta, tb = a["call"], b["call"]

    print()
    print("=== 1. opening a plan, through the endpoint")
    code, plan = call(ta, "dates-plan", {"conversation_id": conv})
    check("A opens a date plan", code == 201, "http %s %s" % (code, plan))
    plan_id = plan.get("plan_id")

    code, again = call(tb, "dates-plan", {"conversation_id": conv})
    check("B gets the SAME plan rather than a second one",
          code == 200 and again.get("plan_id") == plan_id,
          "http %s %s" % (code, again))
    check("and it is reported as not newly created", again.get("created") is False)

    print()
    print("=== 2. proposing options")
    cafe = venue("Dark Horse Espresso")
    code, coffee = call(ta, "dates-option", {
        "plan_id": plan_id, "venue_id": cafe, "date_type": "coffee",
        "when": when(3), "note": "quiet enough to talk",
    })
    check("A proposes a coffee", code == 201, "http %s %s" % (code, coffee))
    check("and it is eligible", coffee.get("eligible") is True, json.dumps(coffee))
    coffee_id = coffee.get("option_id")

    code, dinner = call(tb, "dates-option", {
        "plan_id": plan_id, "venue_id": cafe, "date_type": "dinner", "when": when(4),
    })
    check("B counter-proposes a second option", code == 201, "http %s" % code)
    dinner_id = dinner.get("option_id")

    code, bad = call(ta, "dates-option", {
        "plan_id": plan_id, "venue_id": cafe, "date_type": "coffee", "when": when(-2),
    })
    check("an option in the past is refused", code == 400, "http %s %s" % (code, bad))

    print()
    print("=== 3. voting — and what ONE vote does not do")
    code, v1 = call(ta, "dates-vote", {"option_id": coffee_id})
    check("A votes", code == 200, "http %s %s" % (code, v1))
    check("ONE vote does not confirm", v1.get("confirmed_option_id") is None,
          json.dumps(v1))

    # THE SAME PERSON AGAIN IS NOT AGREEMENT. Idempotent, and still not mutual.
    code, v1b = call(ta, "dates-vote", {"option_id": coffee_id})
    check("the same vote again is idempotent", code == 200, "http %s" % code)
    check("and still does not confirm", v1b.get("confirmed_option_id") is None,
          json.dumps(v1b))

    print()
    print("=== 4. mutual votes confirm, SERVER-side")
    code, v2 = call(tb, "dates-vote", {"option_id": coffee_id})
    check("B votes for the same option", code == 200, "http %s" % code)
    check("the SERVER confirms it", v2.get("confirmed_option_id") == coffee_id,
          json.dumps(v2))

    code, view = call(ta, "dates-view", {"plan_id": plan_id})
    check("the plan reads as confirmed", view.get("plan", {}).get("state") == "confirmed",
          json.dumps(view.get("plan")))
    check("and names the selected option",
          view.get("plan", {}).get("selected_option_id") == coffee_id)
    # Votes are coordination, not consent (FDD B4) — both are visible, deliberately unlike
    # Keep Talking.
    opt = next((o for o in view.get("options", []) if o["option_id"] == coffee_id), {})
    check("both votes are visible to both participants",
          opt.get("my_vote") is True and opt.get("their_vote") is True, json.dumps(opt))
    check("a venue with hours exposes them", opt.get("venue_hours") is not None)
    check("and the venue's own currency travels with it",
          opt.get("venue_currency") == "CAD", str(opt.get("venue_currency")))

    print()
    print("=== 5. cancellation")
    code, cancelled = call(tb, "dates-cancel", {"plan_id": plan_id})
    check("either participant may cancel", code == 200, "http %s %s" % (code, cancelled))
    code, cancelled2 = call(tb, "dates-cancel", {"plan_id": plan_id})
    check("cancelling again is idempotent", code == 200, "http %s" % code)

    print()
    print("=== 6. the drinking-age gate: 18 / 19 / 21 on the same pair")
    code, plan2 = call(ta, "dates-plan", {"conversation_id": conv})
    plan2_id = plan2.get("plan_id")
    check("a new plan opens after the last one was cancelled", code == 201,
          "http %s %s" % (code, plan2))

    # CA-AB, minimum 18 — the 18-year-old qualifies.
    code, ab = call(ta, "dates-option", {
        "plan_id": plan2_id, "venue_id": venue("The Gaslamp"),
        "date_type": "drinks", "when": when(5),
    })
    check("drinks in an 18 province are eligible", ab.get("eligible") is True,
          json.dumps(ab))
    check("and the applied minimum age is 18", ab.get("minimum_age") == 18,
          str(ab.get("minimum_age")))

    # CA-ON, minimum 19 — the SAME pair, refused.
    code, on = call(ta, "dates-option", {
        "plan_id": plan2_id, "venue_id": venue("Bar Raval"),
        "date_type": "drinks", "when": when(5),
    })
    check("the same pair is NOT eligible in a 19 province", on.get("eligible") is False,
          json.dumps(on))
    check("the reason names the rule, not the person",
          on.get("reason") == "under_minimum_age", str(on.get("reason")))
    check("and the applied minimum age is 19", on.get("minimum_age") == 19,
          str(on.get("minimum_age")))

    # US-NY, minimum 21.
    code, ny = call(ta, "dates-option", {
        "plan_id": plan2_id, "venue_id": venue("Please Don't Tell"),
        "date_type": "drinks", "when": when(6),
    })
    check("a 21 state refuses them", ny.get("eligible") is False, json.dumps(ny))
    check("and the applied minimum age is 21", ny.get("minimum_age") == 21,
          str(ny.get("minimum_age")))

    print()
    print("=== 7. an INELIGIBLE option cannot confirm, however many votes it has")
    on_id = on.get("option_id")
    call(ta, "dates-vote", {"option_id": on_id})
    code, v = call(tb, "dates-vote", {"option_id": on_id})
    check("both vote for the ineligible option", code == 200, "http %s" % code)
    check("and it does NOT confirm", v.get("confirmed_option_id") != on_id,
          json.dumps(v))
    code, view2 = call(ta, "dates-view", {"plan_id": plan2_id})
    check("the plan is still open", view2.get("plan", {}).get("state") == "open",
          json.dumps(view2.get("plan")))

    print()
    print("=== 8. the cross-border notice blocks confirmation until BOTH acknowledge")
    code, cross = call(ta, "dates-option", {
        "plan_id": plan2_id, "venue_id": venue("Please Don't Tell"),
        "date_type": "dinner", "when": when(7),
    })
    cross_id = cross.get("option_id")
    check("a venue in the other country requires the notice",
          cross.get("requires_cross_border") is True, json.dumps(cross))

    call(ta, "dates-vote", {"option_id": cross_id})
    code, cv = call(tb, "dates-vote", {"option_id": cross_id})
    check("mutual votes do NOT confirm while the notice is outstanding",
          cv.get("confirmed_option_id") is None, json.dumps(cv))

    code, ack1 = call(ta, "dates-option", {"option_id": cross_id, "acknowledge": True})
    check("A acknowledges", code == 200, "http %s %s" % (code, ack1))
    check("ONE acknowledgement is not enough",
          ack1.get("confirmed_option_id") is None, json.dumps(ack1))

    code, ack2 = call(tb, "dates-option", {"option_id": cross_id, "acknowledge": True})
    check("both acknowledgements release the confirmation",
          ack2.get("confirmed_option_id") == cross_id, json.dumps(ack2))

    code, no_notice = call(ta, "dates-option", {"option_id": coffee_id,
                                                "acknowledge": True})
    check("acknowledging a notice that does not apply is refused",
          code == 400, "http %s %s" % (code, no_notice))

    print()
    print("=== 8b. THE CUSTOM BYPASS, through the deployed endpoint")
    # The gate originally keyed on `date_type = 'drinks'`, so describing a bar as
    # `custom` skipped the drinking-age rule. These are the attempts to defeat the fix,
    # made the way a client would make them rather than against the function directly.
    # A FRESH PLAN. The previous one confirmed in section 8, and a confirmed plan
    # takes no more options — the first version of this section ran against it and
    # every check failed with `invalid_body`. Worth noting that the one check that
    # PASSED there ("an undeclared custom option is refused") passed for the wrong
    # reason: it got its 400 from the closed plan, not from the declaration rule. The
    # positive controls around it are what exposed that.
    code, plan3 = call(ta, "dates-plan", {"conversation_id": conv})
    plan3_id = plan3.get("plan_id")
    check("a fresh plan opens for the bypass checks", plan3_id is not None,
          "http %s %s" % (code, plan3))

    bar = venue("Bar Raval")          # the server knows this one serves alcohol
    cafe = venue("Dark Horse Espresso")  # and knows this one does not

    # `drinks` cannot be declared harmless.
    code, drinks = call(ta, "dates-option", {
        "plan_id": plan3_id, "venue_id": cafe, "date_type": "drinks",
        "when": when(11), "involves_alcohol": False,
    })
    check("`drinks` declared harmless is still restricted",
          drinks.get("alcohol_involved") is True, json.dumps(drinks))
    check("and the TYPE is named as the deciding input",
          drinks.get("alcohol_source") == "date_type", str(drinks.get("alcohol_source")))
    check("so it is still refused for an under-age pair",
          drinks.get("eligible") is False and drinks.get("reason") == "under_minimum_age",
          json.dumps(drinks))

    # A custom option declaring alcohol IS gated.
    code, declared = call(ta, "dates-option", {
        "plan_id": plan3_id, "venue_id": cafe, "date_type": "custom",
        "when": when(12), "note": "a tasting evening", "involves_alcohol": True,
    })
    check("a custom option declaring alcohol is restricted",
          declared.get("alcohol_involved") is True, json.dumps(declared))
    check("and refused for an under-age pair",
          declared.get("eligible") is False, json.dumps(declared))

    # A custom option without alcohol is NOT gated unnecessarily.
    code, plain = call(ta, "dates-option", {
        "plan_id": plan3_id, "venue_id": cafe, "date_type": "custom",
        "when": when(13), "note": "a long walk", "involves_alcohol": False,
    })
    check("a custom option without alcohol is not restricted",
          plain.get("alcohol_involved") is False, json.dumps(plain))
    check("and is eligible", plain.get("eligible") is True, json.dumps(plain))

    # The free text changes nothing in either direction.
    code, lying_low = call(ta, "dates-option", {
        "plan_id": plan3_id, "venue_id": cafe, "date_type": "custom",
        "when": when(14), "note": "cocktails and wine and beer",
        "involves_alcohol": False,
    })
    check("a note full of drinks cannot raise the classification",
          lying_low.get("alcohol_involved") is False, json.dumps(lying_low))
    code, lying_high = call(ta, "dates-option", {
        "plan_id": plan3_id, "venue_id": cafe, "date_type": "custom",
        "when": when(15), "note": "absolutely no alcohol, only coffee",
        "involves_alcohol": True,
    })
    check("and a note denying it cannot lower one",
          lying_high.get("alcohol_involved") is True, json.dumps(lying_high))

    # THE CLIENT CANNOT DOWNGRADE A VENUE THE SERVER KNOWS SERVES ALCOHOL.
    code, downgrade = call(ta, "dates-option", {
        "plan_id": plan3_id, "venue_id": bar, "date_type": "custom",
        "when": when(16), "note": "just chatting", "involves_alcohol": False,
    })
    check("a known-serving venue overrides the client declaration",
          downgrade.get("alcohol_involved") is True, json.dumps(downgrade))
    check("and the VENUE is named as the deciding input",
          downgrade.get("alcohol_source") == "venue", str(downgrade.get("alcohol_source")))
    check("so the downgrade attempt changed nothing",
          downgrade.get("eligible") is False, json.dumps(downgrade))

    # An undeclared custom option is REFUSED rather than assumed either way.
    code, undeclared = call(ta, "dates-option", {
        "plan_id": plan3_id, "venue_id": cafe, "date_type": "custom",
        "when": when(17),
    })
    check("an undeclared custom option is refused at the endpoint",
          code == 400, "http %s %s" % (code, undeclared))

    # AND THE NARROWING: a coffee at a bar is NOT an alcohol option. The rule gates
    # buying alcohol, not being somewhere licensed — a gate that fires on things the
    # law permits teaches people the gate is noise.
    code, coffee_at_bar = call(ta, "dates-option", {
        "plan_id": plan3_id, "venue_id": bar, "date_type": "coffee", "when": when(18),
    })
    check("a coffee at a licensed venue is NOT restricted",
          coffee_at_bar.get("alcohol_involved") is False, json.dumps(coffee_at_bar))
    check("and remains eligible for an under-age pair",
          coffee_at_bar.get("eligible") is True, json.dumps(coffee_at_bar))

    print()
    print("=== 9. the boundary: a stranger, through the gateway")
    c = base.build_profile("dates-c", "CA-ON", base.TORONTO, "Cy")
    tc = c["call"]
    code, _ = call(tc, "dates-plan", {"conversation_id": conv})
    check("an unrelated user cannot open a plan on this conversation", code == 403,
          "http %s" % code)
    code, _ = call(tc, "dates-view", {"plan_id": plan2_id})
    check("and cannot read the plan", code == 403, "http %s" % code)
    code, _ = call(tc, "dates-vote", {"option_id": cross_id})
    check("and cannot vote on its options", code == 403, "http %s" % code)
    code, _ = call(tc, "dates-cancel", {"plan_id": plan2_id})
    check("and cannot cancel it", code == 403, "http %s" % code)

    print()
    print("=== 10. unauthenticated, and malformed")
    code, _ = unauthenticated("dates-plan", {"conversation_id": conv})
    check("an unauthenticated caller is refused", code in (401, 403), "http %s" % code)
    code, bad = call(ta, "dates-plan", {"conversation_id": "not-a-uuid"})
    check("a malformed id is a 400, not a 500", code == 400, "http %s %s" % (code, bad))
    code, bad = call(ta, "dates-option", {"plan_id": plan2_id,
                                          "venue_id": str(uuid.uuid4()),
                                          "date_type": "coffee", "when": when(2)})
    check("an unknown venue is refused", code == 400, "http %s %s" % (code, bad))

    print()
    print("=== 11. a block ends date planning, in both directions")
    code, _ = call(tb, "safety-block", {"user_id": a["id"]})
    check("B blocks A", code in (200, 201), "http %s" % code)
    code, _ = call(ta, "dates-plan", {"conversation_id": conv})
    check("the blocked user cannot open a plan", code == 403, "http %s" % code)
    code, _ = call(tb, "dates-plan", {"conversation_id": conv})
    # DISCLOSURE PARITY. The blocker is refused the same way, so neither side can use the
    # endpoint to learn what happened.
    check("and the blocker is refused in exactly the same way", code == 403,
          "http %s" % code)
    code, _ = call(ta, "dates-view", {"plan_id": plan2_id})
    check("the plan they had is no longer readable", code == 403, "http %s" % code)

    print()
    print("CHECKS: %d   FAILURES: %d" % (CHECKS, FAILURES))
    return 1 if FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
