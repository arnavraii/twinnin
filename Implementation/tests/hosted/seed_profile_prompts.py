#!/usr/bin/env python3
"""seed_profile_prompts.py — gives the DEV TEST accounts profile prompt answers (owner, 2026-12-04; 0126).

SYNTHETIC ACCOUNTS ONLY (rule 59): an account is touched only when `app.is_synthetic_account` says so (an `.invalid`
address or a 555-01xx number). A real account is never written. Answers are written through the domain function
`app.set_profile_prompts`, the same writer the app uses, so every rule (three at most, active questions, 1-150
characters) applies to the seed too.

Each account gets exactly 3 answers (owner, 2026-12-05: minimum 3), chosen deterministically from the account id so a re-run gives the same result.
Accounts that already have 3 answers are left alone unless --replace is given. The answer texts below are invented,
generic and describe nobody.

    set -a; . ./.env; set +a
    python -I tests/hosted/seed_profile_prompts.py            # only test accounts with fewer than 3 answers
    python -I tests/hosted/seed_profile_prompts.py --replace  # every test account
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

# Invented, generic answers per question code (owner-review drafts, like the questions themselves).
ANSWERS = {
    "ideal_sunday": ["Late breakfast, a long walk, then a board game with friends.",
                     "Farmers market in the morning, a nap, and something slow-cooked for dinner.",
                     "A bike ride by the water and a coffee I take far too long to finish."],
    "ask_me_about": ["The sourdough starter I keep alive against all odds.",
                     "Why I think every city has one perfect bench.",
                     "The time I got lost and found the best noodle shop in town."],
    "beat_you_at": ["Cribbage. I learned from my grandmother and she did not go easy.",
                    "Any trivia round about 90s music.",
                    "Mini golf. Windmill hole included."],
    "green_flag": ["You ask a follow-up question and actually listen to the answer.",
                   "You're kind to the people serving the coffee.",
                   "You can laugh at yourself."],
    "small_joy": ["The first sip of coffee on a cold morning.",
                  "Finding a song I'd forgotten I loved.",
                  "A dog in a tiny raincoat."],
    "best_trip": ["A week on the east coast eating far too much seafood.",
                  "A spontaneous train trip with no plan and one backpack.",
                  "Camping by a lake where the stars were unreal."],
    "learning_now": ["How to make fresh pasta without wearing all of it.",
                     "Beginner rock climbing. My forearms disagree.",
                     "Enough French to order dessert with confidence."],
    "go_to_order": ["An oat flat white and whatever pastry looks the most dramatic.",
                    "Spicy ramen, extra egg.",
                    "Tacos. Always one more than I planned."],
    "harmless_take": ["Breakfast for dinner is the best dinner.",
                      "Board games are better than movies on a first hangout.",
                      "Pineapple belongs on pizza and I will not be taking questions."],
    "first_date": ["Coffee and a walk somewhere with a good view.",
                   "A low-stakes game night at a quiet bar.",
                   "A gallery visit followed by debating which piece was best."],
    "rewatch": ["Anything with a cozy baking competition.",
                "A detective show I can quote by heart.",
                "The same nature documentary series, every winter."],
    "weekend_plan": ["At a trivia night, pretending I'm not competitive.",
                     "On a trail, then at a patio.",
                     "Trying a recipe that is definitely too ambitious."],
}


def sql(statement):
    req = urllib.request.Request(
        f"https://api.supabase.com/v1/projects/{PROJECT}/database/query",
        data=json.dumps({"query": statement}).encode(), method="POST",
        headers={"Authorization": "Bearer " + os.environ["SUPABASE_ACCESS_TOKEN"], "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(req, timeout=300) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        print("sql failed:", e.code, e.read()[:300])
        sys.exit(1)


def main():
    replace = "--replace" in sys.argv
    # The pool goes to the database as one literal, and the choice per account is made THERE (deterministic from the
    # account id), so one statement seeds every test account through the domain function.
    pool = json.dumps(ANSWERS).replace("'", "''")
    out = sql(f"""
      do $$
      declare r record; pool jsonb := '{pool}'::jsonb; codes text[]; picked jsonb; h bigint;
      begin
        select array_agg(code order by position) into codes from app.profile_prompt_questions where active;
        for r in
          select u.id from app.users u join app.profiles p on p.user_id = u.id
           where app.is_synthetic_account(u.id)
             and ({'true' if replace else '(select count(*) from app.profile_prompt_answers a where a.user_id = u.id) < 3'})
        loop
          -- THREE distinct questions (owner, 2026-12-05: minimum 3), chosen deterministically from the account id.
          h := abs(hashtext(r.id::text));
          select jsonb_agg(jsonb_build_object('question', q.code,
                   'answer', pool -> q.code ->> ((h / 3) % jsonb_array_length(pool -> q.code))::int) order by q.k)
            into picked
            from (select code, hashtext(r.id::text || code) as k from unnest(codes) code
                   order by hashtext(r.id::text || code) limit 3) q;
          perform app.set_profile_prompts(r.id, picked);
        end loop;
      end $$;
      select count(distinct a.user_id) as accounts, count(*) as answers,
             -- Rule 58: this used to count ANY real account holding answers, which fails as soon as a real person
             -- answers in the app (the owner did, 2026-12-05). What the seed must prove is that IT wrote no real row:
             -- rows changed in this transaction.
             count(*) filter (where not app.is_synthetic_account(a.user_id)
                                and a.updated_at >= transaction_timestamp()) as real_accounts_touched
        from app.profile_prompt_answers a;
    """)
    print(json.dumps(out))
    if out and out[0].get("real_accounts_touched", 1) != 0:
        print("FAIL: a non-synthetic account holds answers")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
