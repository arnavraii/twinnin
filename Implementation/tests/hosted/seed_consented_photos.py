#!/usr/bin/env python3
"""seed_consented_photos.py — CR-084 (owner, 2026-12-10): consented real photos on DEV synthetic accounts.

The ONE recorded exception to rule 59. Three named adults consented (Ammu, Ravi, Subh); their photos go ONLY on
synthetic, eligible DEV accounts:

    * Ammu's photos on every account whose gender identity is `woman`;
    * Ravi's on the first `man` account and Subh's on the second (by account id).

Photos are read from a folder of ALREADY-CLEANED JPEGs named `<person>_<n>.jpg` (decoded, orientation applied, every
byte of metadata discarded by re-encoding, at most 1440 px — see CR-084). The originals never enter the repository.

For each target account: its live photos are removed through the domain function `app.remove_media` and their objects
deleted (a body-less DELETE with NO content-type — CR-066), then the new photos are uploaded to the PRIVATE
`profile-media` bucket and approved through `app.review_media`, named `seed-consented-photos`. Every copy is written to
`consented_photos_manifest.json`, and `--remove` takes every listed copy down the same way.

SYNTHETIC ONLY: every write re-checks `app.is_synthetic_account`; a real account is never touched. DEV only.

    set -a; . ./.env; set +a
    python -I tests/hosted/seed_consented_photos.py --photos <clean folder> --dry-run
    python -I tests/hosted/seed_consented_photos.py --photos <clean folder>
    python -I tests/hosted/seed_consented_photos.py --remove      # take every listed copy down
"""

import argparse
import io
import json
import os
import sys
import time
import urllib.error
import urllib.request
import uuid
from concurrent.futures import ThreadPoolExecutor

from PIL import Image

PROJECT = "xzscnstibtjcdgsygqlt"
API = os.environ.get("SUPABASE_URL", "").rstrip("/")
if PROJECT not in API:
    print("refusing to run: SUPABASE_URL is not the DEV project")
    sys.exit(1)
SERVICE = os.environ["SUPABASE_SERVICE_ROLE_KEY"]
MGMT = os.environ["SUPABASE_ACCESS_TOKEN"]
REVIEWER = "seed-consented-photos"
MANIFEST = os.path.join(os.path.dirname(os.path.abspath(__file__)), "consented_photos_manifest.json")
PER_ACCOUNT = 6

# --assign-genders (owner, 2026-12-11: "update and distribute gender to all accounts"): the synthetic fixtures whose
# gender is `prefer_not_to_say` get `woman` or `man` — by the fixture NAME where it reads as one, otherwise alternating.
# Never the `cat_a` suite-isolation fixtures (their category is the hosted game suite's own isolation), never a real
# account. The previous value is recorded in the manifest, so `--restore-genders` puts every one back.
WOMEN = {"ada", "di", "bea", "ana", "pia", "gia", "bex", "eve", "ivy", "mia", "zoe", "una", "ola", "nia", "liv"}
MEN = {"bo", "cy", "ben", "ivo", "hal", "max", "leo", "sam", "tom", "ed", "al", "ian", "jon", "ned", "rex"}


def sql(statement):
    req = urllib.request.Request(
        f"https://api.supabase.com/v1/projects/{PROJECT}/database/query",
        data=json.dumps({"query": statement}).encode(), method="POST",
        headers={"Authorization": "Bearer " + MGMT, "Content-Type": "application/json",
                 "User-Agent": "twinnin-dev-tooling"})
    # The Management API rate-limits (429): back off and retry rather than stop half way.
    for attempt in range(12):
        try:
            with urllib.request.urlopen(req, timeout=180) as r:
                return json.loads(r.read().decode() or "[]")
        except urllib.error.HTTPError as e:
            if e.code not in (429, 500, 502, 503, 504) or attempt == 11:
                raise
        except (urllib.error.URLError, ConnectionError, TimeoutError):
            if attempt == 11:
                raise
        time.sleep(min(60, 5 * (attempt + 1)))
    return []


def storage(method, path, data=None):
    """One storage call with retries. A DELETE carries NO content-type (CR-066: a body-less JSON DELETE is refused)."""
    headers = {"apikey": SERVICE, "authorization": f"Bearer {SERVICE}"}
    if data is not None:
        headers.update({"content-type": "image/jpeg", "x-upsert": "false"})
    for attempt in range(5):
        req = urllib.request.Request(f"{API}/storage/v1/object/profile-media/{path}", data=data, method=method,
                                     headers=headers)
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                return r.status
        except urllib.error.HTTPError as e:
            if e.code < 500 and e.code != 429:
                return e.code
        except (urllib.error.URLError, ConnectionError, TimeoutError):
            pass
        time.sleep(1.5 * (attempt + 1))
    return 0


def take_down(user, media_id, path):
    """Domain removal first (the photo stops being servable), then the object. Returns (removed, object_status)."""
    r = sql(f"select app.remove_media('{user}'::uuid, '{media_id}'::uuid) as ok "
            f"where app.is_synthetic_account('{user}'::uuid)")
    removed = bool(r and r[0]["ok"])
    status = storage("DELETE", path) if removed else None
    return removed, status


def targets():
    rows = sql("""
        select u.id::text as id, p.gender_identity as g
          from app.users u join app.profiles p on p.user_id = u.id
         where u.age_eligibility_state = 'eligible' and u.deleted_at is null
           and app.is_synthetic_account(u.id) and p.gender_identity in ('woman', 'man')
         order by u.id""")
    women = [r["id"] for r in rows if r["g"] == "woman"]
    men = [r["id"] for r in rows if r["g"] == "man"]
    plan = {u: "ammu" for u in women}
    for i, u in enumerate(men):
        plan[u] = ("ravi", "subh")[i % 2]
    return plan


def assign_genders(manifest, dry):
    rows = sql("""
        select u.id::text as id, lower(p.display_name) as name
          from app.users u join app.profiles p on p.user_id = u.id
         where app.is_synthetic_account(u.id) and p.gender_identity = 'prefer_not_to_say'
           and p.matching_category = 'unspecified'
         order by u.id""")
    flip = 0
    choice = {}
    for r in rows:
        if r["name"] in WOMEN:
            choice[r["id"]] = "woman"
        elif r["name"] in MEN:
            choice[r["id"]] = "man"
        else:
            choice[r["id"]] = ("woman", "man")[flip % 2]
            flip += 1
    n_w = sum(1 for g in choice.values() if g == "woman")
    print(f"genders to assign: {len(choice)} ({n_w} woman, {len(choice) - n_w} man)")
    if dry or not choice:
        return
    done = 0
    items = list(choice.items())
    for i in range(0, len(items), 200):
        part = items[i:i + 200]
        values = ",".join(f"('{u}'::uuid, '{g}')" for u, g in part)
        # Each change goes through the gender-change trigger (M0 10.4), which audits it without values.
        res = sql(f"""
            update app.profiles p
               set gender_identity = v.g,
                   matching_category = case v.g when 'woman' then 'women' else 'men' end
              from (values {values}) v(u, g)
             where p.user_id = v.u and app.is_synthetic_account(v.u)
               and p.gender_identity = 'prefer_not_to_say' and p.matching_category = 'unspecified'
            returning p.user_id::text as id""")
        for row in res:
            manifest.setdefault("genders", []).append(
                {"user_id": row["id"], "before": "prefer_not_to_say", "before_category": "unspecified",
                 "after": choice[row["id"]]})
        done += len(res)
        json.dump(manifest, open(MANIFEST, "w", encoding="utf-8"), indent=1)
    print(f"genders assigned: {done}")


def restore_genders(manifest):
    entries = manifest.get("genders", [])
    for i in range(0, len(entries), 200):
        part = entries[i:i + 200]
        values = ",".join(f"('{e['user_id']}'::uuid, '{e['before']}', '{e['before_category']}')" for e in part)
        sql(f"""update app.profiles p set gender_identity = v.g, matching_category = v.c
                  from (values {values}) v(u, g, c)
                 where p.user_id = v.u and app.is_synthetic_account(v.u)""")
    manifest["genders"] = []
    json.dump(manifest, open(MANIFEST, "w", encoding="utf-8"), indent=1)
    print(f"genders restored: {len(entries)}")


def shrink(blob, side):
    """A smaller copy of an already-clean JPEG (DEV storage is the free tier). Re-encoded: still no metadata."""
    im = Image.open(io.BytesIO(blob)).convert("RGB")
    im.thumbnail((side, side), Image.LANCZOS)
    clean = Image.new("RGB", im.size)
    clean.paste(im)
    out = io.BytesIO()
    clean.save(out, "JPEG", quality=76, optimize=True)
    return out.getvalue()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--photos", help="folder of cleaned <person>_<n>.jpg files")
    ap.add_argument("--exclude", action="append", default=[], help="a file name to leave out (e.g. subh_1.jpg)")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--remove", action="store_true")
    ap.add_argument("--assign-genders", action="store_true")
    ap.add_argument("--restore-genders", action="store_true")
    ap.add_argument("--max-side", type=int, default=0, help="shrink each photo to this many pixels (0: as given)")
    ap.add_argument("--workers", type=int, default=3)
    args = ap.parse_args()
    manifest = json.load(open(MANIFEST, encoding="utf-8")) if os.path.exists(MANIFEST) else {"copies": []}
    if args.assign_genders:
        assign_genders(manifest, args.dry_run)
        return 0
    if args.restore_genders:
        restore_genders(manifest)
        return 0

    if args.remove:
        entries = manifest["copies"]
        done = 0
        for e in entries:
            removed, status = take_down(e["user_id"], e["media_id"], e["storage_path"])
            done += removed and status in (200, 204)
        print(f"removed {done} / {len(entries)} listed copies")
        return 0 if done == len(entries) else 1

    photos = {}
    for name in sorted(os.listdir(args.photos)):
        if name.endswith(".jpg") and "_" in name and name not in args.exclude:
            photos.setdefault(name.split("_")[0], []).append(name)
    for person in photos:
        photos[person] = photos[person][:PER_ACCOUNT]
    plan = targets()
    full = dict(plan)
    # Done = exactly six live consented photos and nothing else (read from the database, never assumed).
    done = {x["id"] for x in sql(f"""
        select m.user_id::text as id from app.profile_media m
         where m.state in ('pending_review', 'approved') and m.retired_at is null
         group by m.user_id
        having count(*) = 6 and count(*) filter (where m.reviewed_by = '{REVIEWER}') = 6""")}
    plan = {u: p for u, p in plan.items() if u not in done}
    if not plan:
        print("every target account already carries six consented photos")
    live = sql("""select m.user_id::text as u, m.id::text as id, m.storage_path as path
                    from app.profile_media m
                   where m.state in ('pending_review', 'approved') and m.retired_at is null
                     and m.user_id = any(array[%s]::uuid[])""" % ",".join(f"'{u}'" for u in plan) if plan else "select 1 where false")
    by_user = {}
    for r in live:
        by_user.setdefault(r["u"], []).append(r)
    counts = {p: sum(1 for v in plan.values() if v == p) for p in ("ammu", "ravi", "subh")}
    print(f"targets: {counts}; photos per person: { {p: len(v) for p, v in photos.items()} }; "
          f"live synthetic photos to replace: {len(live)}")
    for person in set(plan.values()):
        if len(photos.get(person, [])) < PER_ACCOUNT:
            print(f"refusing: {person} has fewer than {PER_ACCOUNT} photos")
            return 1
    if args.dry_run:
        return 0

    data = {p: [open(os.path.join(args.photos, n), "rb").read() for n in names] for p, names in photos.items()}
    if args.max_side:
        data = {p: [shrink(b, args.max_side) for b in blobs] for p, blobs in data.items()}
        print({p: f"{sum(map(len, b)) // len(b) // 1024} KB avg" for p, b in data.items()})
    totals = {"removed": 0, "deleted": 0, "added": 0}

    def one(item):
        user, person = item
        # ONE query: every live photo of this synthetic account is removed through the domain function, and the
        # objects to delete come back. (A partial earlier run's consented photos are redone, not mixed.)
        gone = sql(f"""
            select m.storage_path as path from app.profile_media m
             where m.user_id = '{user}'::uuid and app.is_synthetic_account(m.user_id)
               and m.state in ('pending_review', 'approved') and m.retired_at is null
               and app.remove_media(m.user_id, m.id)""")
        removed_old = len(gone)
        deleted_old = sum(storage("DELETE", g["path"]) in (200, 204) for g in gone)
        rows = []
        for pos, blob in enumerate(data[person][:PER_ACCOUNT]):
            path = f"{user}/{uuid.uuid4()}.jpg"
            if storage("POST", path, blob) in (200, 201):
                rows.append((pos, path, len(blob)))
        if not rows:
            return user, person, removed_old, deleted_old, []
        values = ",".join(f"('{user}'::uuid, '{p}', 'image/jpeg', {n}, {pos}::smallint)" for pos, p, n in rows)
        ins = sql(f"""
            with ins as (
              insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state,
                                             uploaded_at)
              select v.u, v.p, v.c, v.n, v.pos, 'pending_review', now()
                from (values {values}) v(u, p, c, n, pos)
               where app.is_synthetic_account(v.u)
              returning id, storage_path)
            select id::text as id, storage_path as path, app.review_media(id, true, '{REVIEWER}') as approved
              from ins""")
        return user, person, removed_old, deleted_old, ins

    with ThreadPoolExecutor(args.workers) as pool:
        for k, (user, person, ro, do, ins) in enumerate(pool.map(one, plan.items()), 1):
            totals["removed"] += ro
            totals["deleted"] += do
            totals["added"] += sum(bool(r["approved"]) for r in ins)
            if k % 50 == 0 or k == len(plan):
                print(f"  {k}/{len(plan)} accounts, {totals['added']} photos approved", flush=True)
    print(f"old synthetic photos removed {totals['removed']} (objects deleted {totals['deleted']}); "
          f"new photos approved {totals['added']}")
    # THE RECORD is rebuilt from the database, so a crash can never leave a copy unlisted.
    live = sql(f"""
        select m.user_id::text as user_id, m.id::text as media_id, m.storage_path
          from app.profile_media m
         where m.reviewed_by = '{REVIEWER}' and m.state in ('pending_review', 'approved') and m.retired_at is null
         order by 1, m.position""")
    person_of = {**full, **{c["user_id"]: c["person"] for c in manifest["copies"]}}
    manifest["copies"] = [{**c, "person": person_of.get(c["user_id"], "?")} for c in live]
    json.dump(manifest, open(MANIFEST, "w", encoding="utf-8"), indent=1)
    print(f"manifest: {len(live)} live consented copies")
    # Orphans: an object uploaded under a synthetic account's folder that no photo row refers to (a crashed run).
    orphans = sql("""
        select o.name from storage.objects o
         where o.bucket_id = 'profile-media'
           and app.is_synthetic_account(split_part(o.name, '/', 1)::uuid)
           and not exists (select 1 from app.profile_media m where m.storage_path = o.name)""")
    cleaned = sum(storage("DELETE", o["name"]) in (200, 204) for o in orphans)
    print(f"orphaned objects deleted: {cleaned} / {len(orphans)}")
    bad = sql("""select count(*) as n from (
                   select u.id from app.users u join app.profiles p on p.user_id = u.id
                     left join app.profile_media m on m.user_id = u.id and m.state = 'approved' and m.retired_at is null
                    where app.is_synthetic_account(u.id) and p.gender_identity in ('woman','man')
                      and u.age_eligibility_state = 'eligible' and u.deleted_at is null
                    group by u.id having count(m.id) <> 6) s""")[0]["n"]
    print(f"target accounts without exactly six approved photos: {bad}")
    return 0 if bad == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
