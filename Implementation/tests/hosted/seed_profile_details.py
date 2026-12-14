#!/usr/bin/env python3
"""seed_profile_details.py — CR-079: give every DEV TEST account structured profile details.

"Looking for" became REQUIRED for Discover (CR-079), so without this every synthetic test account would leave the
owner's Discover. Each synthetic account gets a varied, deterministic set of details through `app.set_profile_details`
(the same domain function the app uses), some shown and some hidden, so "At a glance" can be reviewed — including that
a HIDDEN value never appears.

DEV ONLY and SYNTHETIC ACCOUNTS ONLY (`app.is_synthetic_account`). The real account is never touched: the owner sets
their own details in the app. Re-runnable: each run replaces the synthetic accounts' details with the same values.

    set -a; . ./.env; set +a
    python -I tests/hosted/seed_profile_details.py
"""

import json
import os
import sys
import urllib.error
import urllib.request

PROJECT = "xzscnstibtjcdgsygqlt"
if PROJECT not in os.environ.get("SUPABASE_URL", ""):
    print("refusing to run: SUPABASE_URL is not the DEV project")
    sys.exit(1)


def sql(statement):
    req = urllib.request.Request(
        f"https://api.supabase.com/v1/projects/{PROJECT}/database/query",
        data=json.dumps({"query": statement}).encode(), method="POST",
        headers={"Authorization": "Bearer " + os.environ["SUPABASE_ACCESS_TOKEN"],
                 "Content-Type": "application/json", "User-Agent": "twinnin-dev-tooling"})
    try:
        with urllib.request.urlopen(req, timeout=600) as r:
            return json.loads(r.read().decode() or "[]")
    except urllib.error.HTTPError as e:
        print("sql failed:", e.code, e.read()[:300])
        sys.exit(1)


# Synthetic variety: cycled by account, so every value and both visibilities appear somewhere.
PROFILES = [
    {"gender_public": True, "pronouns": "she_her", "pronouns_public": True, "intent": "long_term",
     "intent_public": True, "relationship_style": "monogamous", "relationship_style_public": True,
     "smoking": "never", "smoking_public": True, "drinking": "socially", "drinking_public": True,
     "family_plans": "want", "family_plans_public": True, "height_cm": 168, "height_public": True,
     "occupation": "Product Designer", "occupation_public": True, "languages": ["en", "fr"],
     "languages_public": True},
    {"intent": "open_to_either", "intent_public": True, "drinking": "occasionally", "drinking_public": True,
     "cannabis": "never", "cannabis_public": False, "education": "university", "education_public": True,
     "hometown": "Hamilton", "hometown_public": True, "orientation": "bisexual", "orientation_public": False},
    {"gender_public": True, "intent": "short_term", "intent_public": True, "smoking": "trying_to_quit",
     "smoking_public": True, "children": "dont_have", "children_public": True, "height_cm": 183,
     "height_public": True, "occupation": "Teacher", "occupation_public": True, "religion": "spiritual",
     "religion_public": False},
    {"intent": "friends_first", "intent_public": False, "drinking": "sober", "drinking_public": True,
     "languages": ["en", "hi", "pa"], "languages_public": True, "education": "graduate", "education_public": True},
    {"intent": "not_sure", "intent_public": True},
]


def main():
    if sql("select app.environment_kind() as k")[0]["k"] != "dev":
        print("refusing to run: this database is not marked dev")
        return 1
    # ONE statement (the Management API throttles a call per account): each synthetic account, in a stable order,
    # takes the profile at its position in the cycle.
    cycle = ",".join(
        "(" + str(n) + ", '" + json.dumps(p).replace("'", "''") + "'::jsonb)" for n, p in enumerate(PROFILES))
    sql(f"""
        do $$
        declare r record;
        begin
          for r in
            with ids as (
              select u.id, (row_number() over (order by u.created_at, u.id) - 1) % {len(PROFILES)} as k
                from app.users u join app.profiles p on p.user_id = u.id
               where app.is_synthetic_account(u.id))
            select ids.id, c.d from ids join (values {cycle}) as c(k, d) on c.k = ids.k
          loop
            perform app.set_profile_details(r.id, r.d);
          end loop;
        end $$""")
    out = sql("""
        select count(*) filter (where app.is_synthetic_account(d.user_id)) as synthetic,
               count(*) filter (where not app.is_synthetic_account(d.user_id)) as real
          from app.profile_details d""")[0]
    print(f"synthetic accounts with details: {out['synthetic']}; real accounts with details: {out['real']} "
          "(only ever set by their owner in the app)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
