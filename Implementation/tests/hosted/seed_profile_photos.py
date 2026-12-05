#!/usr/bin/env python3
"""seed_profile_photos.py — gives the DEV TEST accounts enough photos for a full Chemistry Story (owner, 2026-12-05).

Most test accounts have 2-3 answers but ONE photo, so their story reads Photo 1 → Q1 → Q2 → Q3 and the questions never
sit between photos. This tops each test account up to SIX live photos (owner: minimum 6), so Discover shows the canonical order
Photo 1 → Q1 → Photo 2 → Q2 → Q3 → Photo 3 → Photo 4 (`domain/story.dart`).

SYNTHETIC ACCOUNTS ONLY (rule 59): an account is touched only when `app.is_synthetic_account` says so (an `.invalid`
address or a 555-01xx number) — a real account is never written. The images are GENERATED here: abstract warm
gradients with soft light, a photograph of nobody — no person, no face, nothing downloaded.

Each photo goes into the PRIVATE `profile-media` bucket under the account's own folder, gets its row, and is approved
through the domain function `app.review_media` (the same decision every photo goes through), named `seed-profile-photos`.
Existing photos and their order are never changed; only empty positions are filled. A re-run adds nothing new.

    set -a; . ./.env; set +a
    python -I tests/hosted/seed_profile_photos.py --dry-run     # count what would be added
    python -I tests/hosted/seed_profile_photos.py               # every eligible test account, up to 6 photos
    python -I tests/hosted/seed_profile_photos.py --limit 50    # the first 50 accounts only
"""

import argparse
import io
import json
import os
import random
import sys
import urllib.error
import urllib.request
import time
import uuid
from concurrent.futures import ThreadPoolExecutor

from PIL import Image, ImageChops, ImageDraw, ImageFilter

PROJECT = "xzscnstibtjcdgsygqlt"
API = os.environ.get("SUPABASE_URL", "").rstrip("/")
if PROJECT not in API:
    print("refusing to run: SUPABASE_URL is not the DEV project")
    sys.exit(1)
SERVICE = os.environ["SUPABASE_SERVICE_ROLE_KEY"]
MGMT = os.environ["SUPABASE_ACCESS_TOKEN"]
TARGET = 6          # owner, 2026-12-05: every test account has the full six photos
REVIEWER = "seed-profile-photos"

# Warm, low-key palettes in the app's black-and-gold world (top colour, bottom colour, light colour).
PALETTES = [
    ((58, 34, 30), (16, 12, 14), (230, 170, 90)),
    ((30, 40, 58), (10, 12, 18), (210, 180, 120)),
    ((64, 44, 24), (20, 14, 10), (250, 200, 110)),
    ((40, 30, 52), (12, 10, 16), (220, 160, 140)),
    ((26, 48, 44), (10, 16, 14), (200, 190, 130)),
    ((70, 36, 40), (18, 10, 12), (240, 180, 120)),
    ((44, 44, 40), (14, 14, 12), (230, 200, 150)),
    ((52, 38, 62), (14, 10, 20), (210, 170, 200)),
    ((34, 52, 66), (8, 14, 20), (180, 200, 220)),
    ((60, 50, 30), (16, 14, 8), (240, 210, 140)),
    ((48, 28, 22), (14, 8, 8), (250, 150, 90)),
    ((30, 36, 30), (10, 12, 10), (210, 220, 160)),
]


def make_image(seed: int) -> bytes:
    """A 600x800 abstract portrait: a vertical gradient, soft out-of-focus lights, a gentle vignette. Nobody in it."""
    rnd = random.Random(seed)
    top, bottom, light = PALETTES[seed % len(PALETTES)]
    w, h = 600, 800
    grad = Image.new("RGB", (w, h))
    gd = ImageDraw.Draw(grad)
    for y in range(h):
        t = y / (h - 1)
        gd.line([(0, y), (w, y)], fill=tuple(int(top[i] * (1 - t) + bottom[i] * t) for i in range(3)))
    glow = Image.new("RGB", (w, h), (0, 0, 0))
    d = ImageDraw.Draw(glow)
    for _ in range(rnd.randint(7, 12)):
        r = rnd.randint(30, 110)
        cx, cy = rnd.randint(0, w), rnd.randint(0, int(h * 0.8))
        k = rnd.uniform(0.25, 0.7)
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=tuple(int(c * k) for c in light))
    glow = glow.filter(ImageFilter.GaussianBlur(rnd.randint(18, 30)))
    out = ImageChops.add(grad, glow)
    vig = Image.new("L", (w, h), 0)
    vd = ImageDraw.Draw(vig)
    for i in range(40):
        vd.rectangle([i * 6, i * 8, w - i * 6, h - i * 8], outline=int(255 * (1 - i / 40) ** 2 * 0.6), width=8)
    vig = vig.filter(ImageFilter.GaussianBlur(40))
    out = Image.composite(Image.new("RGB", (w, h), (0, 0, 0)), out, vig)
    buf = io.BytesIO()
    out.save(buf, "JPEG", quality=82, optimize=True)
    return buf.getvalue()


def sql(statement):
    req = urllib.request.Request(
        f"https://api.supabase.com/v1/projects/{PROJECT}/database/query",
        data=json.dumps({"query": statement}).encode(), method="POST",
        headers={"Authorization": "Bearer " + MGMT, "Content-Type": "application/json",
                 "User-Agent": "twinnin-dev-tooling"})
    with urllib.request.urlopen(req, timeout=120) as r:
        return json.loads(r.read().decode() or "[]")


def put(path: str, data: bytes) -> int:
    """Uploads one object; retries a dropped connection or a 5xx/429 with back-off. Returns the final status."""
    for attempt in range(5):
        req = urllib.request.Request(
            f"{API}/storage/v1/object/profile-media/{path}", data=data, method="POST",
            headers={"apikey": SERVICE, "authorization": f"Bearer {SERVICE}", "content-type": "image/jpeg",
                     "x-upsert": "false"})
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


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--limit", type=int, default=0)
    args = ap.parse_args()

    # Eligible synthetic accounts with a profile, and the positions their live photos already hold.
    rows = sql(f"""
        select u.id::text as id,
               coalesce(array_agg(m.position order by m.position) filter (where m.id is not null), '{{}}') as used
          from app.users u
          join app.profiles p on p.user_id = u.id
          left join app.profile_media m
            on m.user_id = u.id and m.retired_at is null and m.state in ('pending_review', 'approved')
           -- a claimed slot whose upload never happened holds no photo (0132), but it does hold the position

         where u.age_eligibility_state = 'eligible' and u.deleted_at is null and app.is_synthetic_account(u.id)
         group by u.id order by u.id {"limit " + str(args.limit) if args.limit else ""}""")
    plan = []
    for r in rows:
        used = set(r["used"] or [])
        free = [p for p in range(6) if p not in used]
        need = max(0, TARGET - len(used))
        for pos in free[:need]:
            plan.append((r["id"], pos))
    print(f"{len(rows)} test accounts; {len(plan)} photos to add (up to {TARGET} each)")
    if args.dry_run or not plan:
        return 0

    images = [make_image(i) for i in range(len(PALETTES))]
    print(f"generated {len(images)} abstract images, {min(map(len, images))}-{max(map(len, images))} bytes")

    def upload(item):
        user, pos = item
        data = images[(hash(user) + pos) % len(images)]
        path = f"{user}/{uuid.uuid4()}.jpg"
        return (user, pos, path, len(data)) if put(path, data) in (200, 201) else None

    # In batches: upload, then write and approve THAT batch's rows at once — a crash never leaves many orphaned objects.
    uploaded = added = 0
    with ThreadPoolExecutor(4) as pool:
        for i in range(0, len(plan), 100):
            batch = [x for x in pool.map(upload, plan[i:i + 100]) if x]
            uploaded += len(batch)
            if not batch:
                continue
            values = ",".join(
                f"('{u}'::uuid, '{p}', 'image/jpeg', {n}, {pos}::smallint)" for u, pos, p, n in batch)
            # Re-checked synthetic at write time; approved through the domain decision.
            r = sql(f"""
                with ins as (
                  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state,
                                                 uploaded_at)
                  select v.u, v.p, v.c, v.n, v.pos, 'pending_review', now()
                    from (values {values}) v(u, p, c, n, pos)
                   where app.is_synthetic_account(v.u)
                  returning id)
                select count(*) filter (where app.review_media(id, true, '{REVIEWER}')) as approved from ins""")
            added += r[0]["approved"]
            print(f"  {min(i + 100, len(plan))}/{len(plan)}: uploaded {uploaded}, approved {added}", flush=True)
    print(f"uploaded {uploaded} / {len(plan)}; approved {added} new photos")
    left = sql("""select count(*) as n from (select u.id from app.users u join app.profiles p on p.user_id=u.id
                   left join app.profile_media m on m.user_id=u.id and m.retired_at is null and m.state='approved'
                   where u.age_eligibility_state='eligible' and app.is_synthetic_account(u.id)
                   group by u.id having count(m.id) < 6) s""")[0]["n"]
    print(f"test accounts still under six approved photos: {left}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
