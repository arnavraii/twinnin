#!/usr/bin/env python3
"""seed_likes_for_owner.py — every DEV TEST account sparks the owner's own account, so the owner's Spark on any of them
is a mutual match and shows the match screen (owner, 2026-12-05: "when i click spark ... it shows match").

DEV ONLY and SYNTHETIC ACTORS ONLY: each like is recorded by `app.record_discovery_decision` with a SYNTHETIC account
(`app.is_synthetic_account`) as the actor — the same domain function the app uses, so eligibility, blocks and release
state still apply. The real account is only the SUBJECT: none of its profile data or its own decisions are written.
Accounts the owner has already decided on are skipped, so no match is ever created behind the owner's back — a match
happens only when the owner sparks. Re-run it after sparking to top the likes up again.

    set -a; . ./.env; set +a
    python -I tests/hosted/seed_likes_for_owner.py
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


def main():
    if sql("select app.environment_kind() as k")[0]["k"] != "dev":
        print("refusing to run: this database is not marked dev")
        return 1
    out = sql("""
      do $$
      declare me uuid; s record;
      begin
        -- Exactly ONE real account exists on DEV (the owner's); refuse if that ever stops being true.
        select u.id into strict me from app.users u join app.profiles p on p.user_id = u.id
         where not app.is_synthetic_account(u.id);
        for s in select u.id from app.users u
                  where app.is_synthetic_account(u.id) and u.age_eligibility_state = 'eligible'
                    and not exists (select 1 from app.discovery_decisions d where d.actor_id = me and d.subject_id = u.id)
        loop
          perform app.record_discovery_decision(s.id, me, 'like');
        end loop;
      end $$;
      with me as (select u.id from app.users u join app.profiles p on p.user_id = u.id
                   where not app.is_synthetic_account(u.id))
      select (select count(*) from app.discovery_decisions d, me
               where d.subject_id = me.id and d.decision = 'like' and app.is_synthetic_account(d.actor_id)) as liked,
             (select count(*) from app.matches m, me where m.user_lo = me.id or m.user_hi = me.id) as matches""")
    print(f"test accounts that have sparked you: {out[0]['liked']}; your matches so far: {out[0]['matches']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
