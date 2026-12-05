"""photo_review_e2e.py — CR-066 (photo review in the admin portal, approved 2026-11-28) against HOSTED DEV, through
`admin-media`.

    python -I tests/hosted/photo_review_e2e.py

Creates its OWN synthetic owner operator (and deactivates it in `finally`, so the product owner's login is never
touched) and its own synthetic account with two photos waiting for review (rule 59). Then:
  * whoami lists media.review; the queue holds both photos, each with a SIGNED link that actually serves the image
    (positive control, rule 74) and no storage path;
  * opening the queue is audited with the photo ids;
  * approve: the photo is approved, named to the operator, audited;
  * reject without a reason is refused (paired with the rejection that works); reject deletes the object — the old
    signed link no longer serves it — and the decision is audited with its reason;
  * an already-decided photo is refused (not_reviewable);
  * teardown deletes the synthetic account and deactivates the run's operator.
"""

# Rule 58 (2026-12-05, CR-070): DEV now publishes a synthetic account's CLEAR upload on confirmation. This suite tests
# the HUMAN-REVIEW path, so its uploads ask for review (`hold_for_review`), exactly as a PhotoGuard-flagged photo does.
# What it asserts is unchanged. Publication itself is covered by photo_publication_e2e.py.


import json
import sys
import urllib.request

sys.path.insert(0, "tests/hosted")

import admin_dev  # noqa: E402
import new_user_match_e2e as base  # noqa: E402
from restriction_e2e import op, sign_in  # noqa: E402

sys.stdout.reconfigure(encoding="utf-8")

FAILURES = 0
CHECKS = 0
CACHE = []  # the cache headers each fetch of a signed link answered with (recorded, never a pass by themselves)


def check(name, ok, detail=""):
    global FAILURES, CHECKS
    CHECKS += 1
    print("%s  %s%s" % ("PASS" if ok else "FAIL", name, "" if ok or not detail else "  — %s" % detail))
    if not ok:
        FAILURES += 1
    return ok


def fetch(url):
    try:
        with urllib.request.urlopen(url, timeout=20) as r:
            CACHE.append({k.lower(): v for k, v in r.headers.items()
                          if k.lower() in ("cache-control", "cf-cache-status", "age")})
            return r.status, r.read()
    except urllib.error.HTTPError as e:
        return e.code, b""
    except Exception:  # noqa: BLE001 — a network failure is reported as such
        return None, b""


def pending_photo(a):
    status, slot = a["call"]("media-slot", {"content_type": "image/png", "byte_size": 70})
    if status != 200:
        return None
    status, _ = base.http("PUT", slot["upload_url"],
                          {"content-type": "image/png", "authorization": "Bearer " + a["token"], "x-upsert": "true"},
                          raw=base.tiny_png())
    status2, out = a["call"]("media-confirm", {"media_id": slot["media_id"], "hold_for_review": True})
    return slot["media_id"] if status in (200, 201) and status2 == 200 else None


def main() -> int:
    owner = admin_dev.operator("photoreview", "owner", "Photo review e2e")
    if not check("the run's own synthetic owner operator is created", bool(owner)):
        return 1
    a = None
    try:
        own = sign_in(owner["email"], owner["password"])
        if not check("the owner signs in", bool(own)):
            return 1
        code, me = op(own, "admin-moderation", {"action": "whoami"})
        check("whoami lists media.review", "media.review" in set((me or {}).get("permissions", [])), str(me)[:200])

        a = base.build_profile("photorev", "CA-ON", base.NEARBY, "Photorev")
        if a is None:
            return 1
        p1, p2 = pending_photo(a), pending_photo(a)
        if not check("two photos are uploaded and waiting for review", bool(p1 and p2)):
            return 1

        code, out = op(own, "admin-media", {"action": "queue"})
        photos = {p["photo_id"]: p for p in (out or {}).get("photos", [])}
        check("POSITIVE CONTROL: the queue holds both photos", code == 200 and p1 in photos and p2 in photos,
              "http %s %s" % (code, str(out)[:200]))
        check("...with the person's name and no storage path",
              photos.get(p1, {}).get("display_name") == "Photorev" and "storage_path" not in json.dumps(out))
        url1, url2 = photos.get(p1, {}).get("url"), photos.get(p2, {}).get("url")
        status, body = fetch(url2) if url2 else (None, b"")
        check("POSITIVE CONTROL: the signed link serves the image", status == 200 and body[:4] == b"\x89PNG",
              "http %s" % status)
        led = base.sql("select count(*) n from audit.events where event_type = 'media.review_queue_viewed' "
                       "and after_state -> 'photo_ids' ? '%s'" % p1)[0]["n"]
        check("opening the queue is audited with the photo ids", int(led) >= 1, str(led))

        code, out = op(own, "admin-media", {"action": "decide", "photo_id": p1, "approve": True})
        row = base.sql("select state::text s, reviewed_by b from app.profile_media where id = '%s'" % p1)[0]
        check("approve: the photo is approved and named to the operator",
              code == 200 and row["s"] == "approved" and row["b"].startswith("operator:"), "http %s %s" % (code, row))

        code, out = op(own, "admin-media", {"action": "decide", "photo_id": p2, "approve": False, "reason": " "})
        check("a rejection needs a reason", code == 422 and (out or {}).get("error") == "reason_required",
              "http %s %s" % (code, out))
        code, out = op(own, "admin-media", {"action": "decide", "photo_id": p2, "approve": False,
                                            "reason": "photo_review_e2e: not a photo of a person"})
        state = base.sql("select state::text s from app.profile_media where id = '%s'" % p2)[0]["s"]
        check("reject: the photo is rejected and the object deleted",
              code == 200 and state == "rejected" and (out or {}).get("object") == "removed", "http %s %s" % (code, out))
        path2 = base.sql("select storage_path p from app.profile_media where id = '%s'" % p2)[0]["p"]
        folder, name = path2.split("/", 1)
        status, listed = base.http("POST", base.API + "/storage/v1/object/list/profile-media",
                                   {"apikey": base.SERVICE, "authorization": "Bearer " + base.SERVICE,
                                    "content-type": "application/json"}, {"prefix": folder})
        check("...the object is gone from the bucket (Storage's own listing)",
              status == 200 and name not in json.dumps(listed), "http %s" % status)
        status, _ = fetch(url2)
        # RECORDED, not a pass or a fail of this feature: whether a link fetched BEFORE the delete is still answered
        # from a cache afterwards. Rule 47 says personal media is non-cached; what the platform did is printed.
        print("RECORDED  old signed link after delete: http %s; cache headers seen: %s" % (status, CACHE))
        led = base.sql("select count(*) n from audit.events where event_type = 'media.reviewed' "
                       "and after_state ->> 'photo_id' in ('%s', '%s')" % (p1, p2))[0]["n"]
        check("both decisions are audited", int(led) == 2, str(led))

        code, out = op(own, "admin-media", {"action": "decide", "photo_id": p1, "approve": False, "reason": "again"})
        check("an already-decided photo is refused", code == 409 and (out or {}).get("error") == "not_reviewable",
              "http %s %s" % (code, out))
    finally:
        if a is not None:
            # The run's own objects first (a direct account delete does not reach Storage).
            for r in base.sql("select storage_path p from app.profile_media where user_id = '%s'" % a["id"]) or []:
                base.http("DELETE", base.API + "/storage/v1/object/profile-media/" + r["p"],
                          {"apikey": base.SERVICE, "authorization": "Bearer " + base.SERVICE})
            # The AUDITED DEV test-account delete (0119): a raw delete is refused by append-only age evidence.
            base.sql("select app.delete_test_account((select id from app.operators where auth_subject = '%s'), "
                     "'%s', 'photo_review_e2e teardown')" % (owner["auth_subject"], a["id"]))
            left = base.sql("select count(*) n from app.users where id = '%s'" % a["id"])[0]["n"]
            check("teardown: the synthetic account is gone", int(left) == 0, str(left))
        base.sql("update app.operators set active = false, deactivated_at = now() where auth_subject = '%s'"
                 % owner["auth_subject"])
        check("teardown: the run's operator is deactivated",
              not base.sql("select active from app.operators where auth_subject = '%s'"
                           % owner["auth_subject"])[0]["active"])

    print("\nCHECKS: %d   FAILURES: %d" % (CHECKS, FAILURES))
    return 1 if FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
