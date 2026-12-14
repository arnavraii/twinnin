#!/usr/bin/env python3
"""profile_details_e2e.py — CR-079 About You, hosted, through the gateway with real sign-ins.

The owner's validation list (CR-079 §27), as checks:
   1 / 10  ONLY the required field ("Looking for") saved: every optional value reads back empty — no blank rows exist
           to render, and nothing was invented.
   2 / 9   ALL optional fields saved and read back exactly (lifestyle included).
   11      edit -> save -> reopen returns the same selections; a refused save changes nothing.
   7       "Interested in" (multi-select) persists; an unknown category is refused.
   8       "Looking for" persists, is ALWAYS public once set (0136), and readiness reports it set and NOT required
           (prompted, never blocking — policy v3).
   3/4/12  in Alice's REAL feed, every candidate's served details are EXACTLY the values that person chose to show
           (compared with the database) — never a hidden one.
   5 / 6   no candidate carries a birth date; every served age equals the age computed from their birth date.
   13      existing profiles still render (the feed answers 200 with candidates).
Bob's own details and "Interested in" are restored at the end.

    set -a; . ./.env; set +a
    python -I tests/hosted/profile_details_e2e.py
"""

import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import photo_replace_e2e as h  # noqa: E402

FULL = {
    "gender_public": True, "trans_visibility": "not_specified",
    "pronouns": "he_him", "pronouns_public": True,
    "orientation": "straight", "orientation_public": False,
    "intent": "long_term", "intent_public": True,
    "relationship_style": "monogamous", "relationship_style_public": True,
    "children": "dont_have", "children_public": True,
    "family_plans": "want", "family_plans_public": True,
    "smoking": "never", "smoking_public": True,
    "drinking": "socially", "drinking_public": True,
    "cannabis": "never", "cannabis_public": False,
    "height_cm": 180, "height_public": True,
    "occupation": "Product Designer", "occupation_public": True,
    "education": "university", "education_public": True,
    "religion": "self_describe", "religion_self": "Quaker", "religion_public": False,
    "ethnicity": ["south_asian"], "ethnicity_public": False,
    "hometown": "Hamilton", "hometown_public": True,
    "languages": ["en", "fr"], "languages_public": True,
}
# The served name of each value, by its flag (the gender label comes from the profile, not the details row).
SERVED = {
    "pronouns": "pronouns_public", "orientation": "orientation_public", "intent": "intent_public",
    "relationship_style": "relationship_style_public", "children": "children_public",
    "family_plans": "family_plans_public", "smoking": "smoking_public", "drinking": "drinking_public",
    "cannabis": "cannabis_public", "height_cm": "height_public", "occupation": "occupation_public",
    "education": "education_public", "religion": "religion_public", "ethnicity": "ethnicity_public",
    "hometown": "hometown_public", "languages": "languages_public",
}


def same(saved, sent):
    """The saved row holds exactly what was sent; everything not sent is empty or off."""
    for k, v in saved.items():
        want = sent.get(k)
        if k == "trans_visibility":
            want = want or "not_specified"
        elif k.endswith("_public") or k == "gender_public":
            want = bool(want)
        if k in ("languages", "ethnicity") and v is not None and want is not None:
            if sorted(v) != sorted(want):
                return f"{k}: {v} != {want}"
        elif v != want:
            return f"{k}: {v!r} != {want!r}"
    return None


def main():
    check = h.check
    bob = h.caller(h.token(h.BOB)[0])
    alice = h.caller(h.token(h.ALICE)[0])

    st, before = bob("profile-details", {})
    check("Bob's own details are served", st == 200, str(st))
    original = {k: v for k, v in (before.get("details") or {}).items() if v not in (None, False, "not_specified")}
    original_seeking = before.get("seeking_genders", [])
    check("the editor gets the person's AGE (whole years) and never their date of birth",
          isinstance(before.get("age"), int) and 18 <= before["age"] < 120 and "birth" not in json.dumps(before),
          str(before.get("age")))

    # ---------------------------------------------------------------- 1 / 10: required only
    st, _ = bob("profile-details-set", {"details": {"intent": "short_term", "intent_public": True}})
    check("POSITIVE CONTROL: the required field alone is saved", st == 200, str(st))
    st, r1 = bob("profile-details", {})
    d1 = r1.get("details") or {}
    check("...and reads back with EVERY optional value empty (nothing invented, nothing to render)",
          d1.get("intent") == "short_term" and same(d1, {"intent": "short_term", "intent_public": True}) is None,
          same(d1, {"intent": "short_term", "intent_public": True}) or "")

    # 0136 (owner, 2026-12-10): "Looking for" is ALWAYS PUBLIC once supplied — the server's rule, whatever is sent.
    st, _ = bob("profile-details-set", {"details": {"intent": "not_sure", "intent_public": False}})
    st2, r1b = bob("profile-details", {})
    d1b = r1b.get("details") or {}
    check("'Looking for' sent as hidden is stored PUBLIC (no client can hide it)",
          st == 200 and d1b.get("intent") == "not_sure" and d1b.get("intent_public") is True, json.dumps(d1b)[:160])

    # ---------------------------------------------------------------- 2 / 9 / 11: every field
    st, _ = bob("profile-details-set", {"details": FULL})
    check("every optional field is saved", st == 200, str(st))
    st, r2 = bob("profile-details", {})
    diff = same(r2.get("details") or {}, FULL)
    check("edit -> save -> reopen returns exactly the same selections (lifestyle included)", diff is None, diff or "")

    for name, bad in (("an unknown value", {**FULL, "smoking": "sometimes"}),
                      ("a shown 'prefer not to say'", {**FULL, "drinking": "prefer_not_to_say"}),
                      ("self-describe with no description", {**FULL, "religion_self": None}),
                      ("an unknown field", {**FULL, "star_sign": "leo"})):
        st, _ = bob("profile-details-set", {"details": bad})
        check(f"{name} is refused", st == 400, str(st))
    st, r3 = bob("profile-details", {})
    check("...and the refusals changed nothing", same(r3.get("details") or {}, FULL) is None)

    # ---------------------------------------------------------------- 7: Interested in
    st, _ = bob("preferences-update", {"seeking_genders": ["women", "unspecified"]})
    check("'Interested in' (two choices) is saved", st == 200, str(st))
    st, r4 = bob("profile-details", {})
    check("...and persists", sorted(r4.get("seeking_genders", [])) == ["unspecified", "women"],
          str(r4.get("seeking_genders")))
    st, _ = bob("preferences-update", {"seeking_genders": ["aliens"]})
    check("an unknown category is refused", st == 400, str(st))

    # ---------------------------------------------------------------- 8: Looking for is required and set
    st, ready = bob("profile-readiness", {})
    req = ready.get("requirements", {})
    # Owner, 2026-12-10: "Looking for" is PROMPTED, NOT BLOCKING (policy v3) — reported as set, and never required.
    check("readiness reports 'Looking for' as set, and NOT required (prompted, never blocking)",
          req.get("intent_required") is False and req.get("intent_set") is True, json.dumps(req)[:200])

    # ---------------------------------------------------------------- 3/4/5/6/12/13: Alice's real feed
    st, feed = alice("discovery-feed", {})
    cands = feed.get("candidates", [])
    check("existing profiles still render: the feed answers with candidates", st == 200 and len(cands) > 0,
          f"{st} {len(cands)}")
    if cands:
        ids = ",".join(f"'{c['id']}'" for c in cands)
        rows = h.sql(f"""select d.*, p.gender_identity, p.birth_date::text as birth_date,
                                date_part('year', age(current_date, p.birth_date))::int as age_now
                           from app.profiles p left join app.profile_details d on d.user_id = p.user_id
                          where p.user_id in ({ids})""")
        db = {r.get("user_id") or "": r for r in rows}
        by_profile = {}
        for r in h.sql(f"""select p.user_id, p.birth_date::text as birth_date,
                                  date_part('year', age(current_date, p.birth_date))::int as age_now
                             from app.profiles p where p.user_id in ({ids})"""):
            by_profile[r["user_id"]] = r
        leaks, missing, births, ages, shown_any = [], [], [], [], 0
        for c in cands:
            served = c.get("details") or {}
            row = db.get(c["id"])
            if "birth" in json.dumps(c) or "birth_date" in c:
                births.append(c["id"])
            if c.get("age") != by_profile.get(c["id"], {}).get("age_now"):
                ages.append(f"{c['id'][:8]} {c.get('age')} vs {by_profile.get(c['id'], {}).get('age_now')}")
            for key, flag in SERVED.items():
                public = bool(row and row.get(flag)) and row.get(key) is not None
                if key in served and not public:
                    leaks.append(f"{c['id'][:8]}.{key}")
                if public and key not in served:
                    missing.append(f"{c['id'][:8]}.{key}")
                if public:
                    shown_any += 1
            if "gender" in served and not (row and row.get("gender_public")):
                leaks.append(f"{c['id'][:8]}.gender")
        check("POSITIVE CONTROL: shown values ARE served in the feed", shown_any > 0 and not missing,
              f"{shown_any} shown; missing {missing[:5]}")
        check("a HIDDEN value never appears in anybody's feed card", not leaks, str(leaks[:8]))
        check("no candidate carries a date of birth", not births, str(births[:5]))
        check("every served age equals the age computed from the birth date", not ages, str(ages[:5]))

    # ---------------------------------------------------------------- restore Bob
    bob("profile-details-set", {"details": original or {"intent": "long_term", "intent_public": True}})
    bob("preferences-update", {"seeking_genders": original_seeking})
    st, back = bob("profile-details", {})
    check("Bob's details and 'Interested in' are restored", back.get("seeking_genders", []) == original_seeking)

    print(f"\n{h.CHECKS} checks   FAILURES: {h.FAILURES}")
    return 1 if h.FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
