#!/usr/bin/env python3
"""photo_replace_e2e.py — non-blocking photo onboarding and REPLACE, hosted (owner, 2026-12-04; 0124).

`tests/sql/600_photo_replacement.sql` proves the rules on a local PostgreSQL. This does it the way the client does —
authenticated HTTP through the gateway, real bytes into the real private bucket — as two synthetic accounts on the
reserved `.invalid` TLD (rule 59): Alice (the owner) and Bob (another person, the viewer).

The owner's validation list, each a section below:
  upload -> pending (and the profile is not discoverable, so continuing never needs a moderator) · pending -> replace
  -> new pending · a replacement that never uploads (cancelled / failed) leaves the original · repeated replacement
  taps · the old photo cannot reappear · approval after upload · rejection and retry · NO unapproved photo is ever
  served to another person.

Every refusal is paired with a positive control (rule 74). It cleans up its own media.

    set -a; . ./.env; set +a
    python -I tests/hosted/photo_replace_e2e.py
"""

# Rule 58 (2026-12-05, CR-070): DEV now publishes a synthetic account's CLEAR upload on confirmation. This suite tests
# the HUMAN-REVIEW path, so its uploads ask for review (`hold_for_review`), exactly as a PhotoGuard-flagged photo does.
# What it asserts is unchanged. Publication itself is covered by photo_publication_e2e.py.


import json
import os
import time
import sys
import urllib.error
import urllib.request
import zlib

API = os.environ["SUPABASE_URL"].rstrip("/")
ANON = os.environ["SUPABASE_ANON_KEY"]
SERVICE = os.environ["SUPABASE_SERVICE_ROLE_KEY"]
MGMT = os.environ["SUPABASE_ACCESS_TOKEN"]
REVIEWER_SECRET = os.environ.get("TWINNIN_REVIEWER_SECRET", "")
PROJECT = "xzscnstibtjcdgsygqlt"

ALICE = "alice.m7@twinnin-dev.invalid"
BOB = "bob.m7@twinnin-dev.invalid"

if PROJECT not in API:
    print("refusing to run: SUPABASE_URL is not the DEV project")
    sys.exit(1)

FAILURES = 0
CHECKS = 0


def check(name, ok, detail=""):
    global FAILURES, CHECKS
    CHECKS += 1
    if not ok:
        FAILURES += 1
    print(("PASS  " if ok else "FAIL  ") + name + (("   " + detail) if detail and not ok else ""))
    return ok


def http(method, url, headers, body=None, raw=None):
    data = raw if raw is not None else (json.dumps(body).encode() if body is not None else None)
    req = urllib.request.Request(url, data=data, method=method)
    for k, v in headers.items():
        req.add_header(k, v)
    try:
        with urllib.request.urlopen(req, timeout=90) as r:
            payload = r.read()
            try:
                return r.status, json.loads(payload.decode() or "{}")
            except Exception:
                return r.status, {"bytes": len(payload)}
    except urllib.error.HTTPError as e:
        payload = e.read()
        try:
            return e.code, json.loads(payload.decode())
        except Exception:
            return e.code, {"raw": payload[:200].decode(errors="replace")}


def sql(statement):
    status, out = http(
        "POST", f"https://api.supabase.com/v1/projects/{PROJECT}/database/query",
        {"Authorization": "Bearer " + MGMT, "Content-Type": "application/json"}, {"query": statement},
    )
    if status >= 300:
        print("sql failed:", status, str(out)[:200])
        sys.exit(1)
    return out


def token(email):
    _, link = http(
        "POST", f"{API}/auth/v1/admin/generate_link",
        {"apikey": SERVICE, "authorization": f"Bearer {SERVICE}", "content-type": "application/json"},
        {"type": "magiclink", "email": email},
    )
    _, ver = http(
        "POST", f"{API}/auth/v1/verify", {"apikey": ANON, "content-type": "application/json"},
        {"type": "magiclink", "email": email, "token": link.get("email_otp", "")},
    )
    return ver.get("access_token", ""), (ver.get("user") or {}).get("id", "")


# PACING, not a product change: `media-slot` and `media-confirm` share the `media_write_minute` limit (20 a minute,
# policy data, CR-051). This run makes about two dozen such calls, so it spaces them out rather than ask for the
# limit to move (test-environment defects are fixed by isolation, never by changing product limits).
MEDIA_WRITES = ("media-slot", "media-confirm")
PACE_SECONDS = 3.5


def caller(tok):
    def call(name, body=None):
        if name in MEDIA_WRITES:
            time.sleep(PACE_SECONDS)
        return http(
            "POST", f"{API}/functions/v1/{name}",
            {"apikey": ANON, "authorization": f"Bearer {tok}", "x-region": "ca-central-1",
             "content-type": "application/json"},
            body or {},
        )
    return call


def png(shade: int) -> bytes:
    """A real 1x1 PNG of one grey. Synthetic, and a photograph of nobody (rule 59)."""
    def chunk(tag, data):
        return len(data).to_bytes(4, "big") + tag + data + zlib.crc32(tag + data).to_bytes(4, "big")
    ihdr = chunk(b"IHDR", (1).to_bytes(4, "big") + (1).to_bytes(4, "big") + bytes([8, 2, 0, 0, 0]))
    idat = chunk(b"IDAT", zlib.compress(bytes([0, shade, shade, shade])))
    return b"\x89PNG\r\n\x1a\n" + ihdr + idat + chunk(b"IEND", b"")


def object_exists(path):
    status, _ = http("GET", f"{API}/storage/v1/object/authenticated/profile-media/{path}",
                     {"apikey": SERVICE, "authorization": f"Bearer {SERVICE}"})
    return status == 200


def main():
    alice_tok, alice_id = token(ALICE)
    bob_tok, _ = token(BOB)
    if not alice_tok or not bob_tok:
        print("could not obtain both tokens")
        return 1
    alice, bob = caller(alice_tok), caller(bob_tok)
    created = []

    def claim(shade, replaces=None):
        body = {"content_type": "image/png", "byte_size": len(png(shade))}
        if replaces:
            body["replaces"] = replaces
        status, out = alice("media-slot", body)
        if status == 200:
            created.append(out["media_id"])
        return status, out

    def put(slot, shade):
        status, _ = http("PUT", slot["upload_url"], {"content-type": "image/png"}, raw=png(shade))
        return status

    def upload(shade, replaces=None):
        status, slot = claim(shade, replaces)
        if status != 200:
            return status, slot, None
        put(slot, shade)
        status, out = alice("media-confirm", {"media_id": slot["media_id"], "hold_for_review": True})
        return status, out, slot["media_id"]

    def mine():
        _, out = alice("media-list", {})
        return out

    def bob_sees():
        _, out = bob("media-list", {"user_id": alice_id})
        return [p["id"] for p in out.get("photos", [])]

    def state(mid):
        return sql(f"select state::text as s, retired_at is not null as r, storage_path as p, reviewed_at is null as unrev "
                   f"from app.profile_media where id = '{mid}'")[0]

    print("Photo onboarding and replacement — hosted")
    # A known start: nothing of Alice's is live or listed (rows are kept; only their state changes).
    sql(f"update app.profile_media set state = 'removed', retired_at = coalesce(retired_at, now()) "
        f"where user_id = '{alice_id}' and state in ('pending_review', 'approved')")
    sql(f"update app.profile_media set retired_at = now() where user_id = '{alice_id}' and state = 'rejected' "
        f"and retired_at is null")
    alice("profile-upsert", {"display_name": "Alice", "gender_identity": "woman", "bio": "Test fixture profile."})
    alice("interests-set", {"tags": ["hiking", "cooking", "wine", "dogs"]})

    print("\n=== upload -> pending -> continue")
    status, out, p1 = upload(60)
    check("an upload is confirmed", status == 200 and out.get("state") == "pending_review", str(out)[:160])
    check("it is pending review", state(p1)["s"] == "pending_review")
    _, ready = alice("profile-readiness", {})
    check("readiness counts it as uploaded (the step is done; continuing needs no moderator)",
          ready.get("pending_media") == 1, str(ready)[:160])
    check("...and it does NOT make the profile complete or discoverable",
          ready.get("profile_complete") is False and ready.get("discoverable") is False, str(ready)[:160])
    check("the owner sees it", [p["id"] for p in mine().get("photos", [])] == [p1])
    check("ANOTHER PERSON IS SERVED NOTHING", bob_sees() == [])

    print("\n=== a replacement that never uploads (cancelled / failed), and repeated taps")
    status, r1 = claim(70, replaces=p1)
    check("POSITIVE CONTROL: a waiting photo can be replaced (claim)", status == 200, str(r1)[:160])
    check("while the replacement is in flight the ORIGINAL is still the owner's photo",
          [p["id"] for p in mine().get("photos", [])] == [p1])
    _, ready = alice("profile-readiness", {})
    check("...and the in-flight one is not counted as a second photo", ready.get("pending_media") == 1,
          str(ready)[:160])
    status, r2 = claim(80, replaces=p1)
    check("a repeated tap claims again", status == 200, str(r2)[:160])
    check("...and ABANDONS the earlier claim", state(r1["media_id"])["s"] == "removed")
    status, _ = alice("media-confirm", {"media_id": r1["media_id"], "hold_for_review": True})
    check("the abandoned claim cannot be confirmed", status == 404, str(status))
    check("the original is untouched", state(p1)["s"] == "pending_review" and not state(p1)["r"])

    print("\n=== pending -> replace -> new pending")
    check("the replacement's bytes are accepted", put(r2, 80) in (200, 201))
    p1_path = state(p1)["p"]
    status, out = alice("media-confirm", {"media_id": r2["media_id"], "hold_for_review": True})
    p2 = r2["media_id"]
    check("confirming SWAPS it in", status == 200 and out.get("replaced") == p1, str(out)[:160])
    check("the new photo is pending review with NO review inherited",
          state(p2)["s"] == "pending_review" and state(p2)["unrev"])
    check("the original is retired (removed), its row kept", state(p1)["s"] == "removed" and state(p1)["r"])
    check("the original's object is deleted from the bucket", not object_exists(p1_path))
    check("the new photo's object is there (POSITIVE CONTROL for the check above)",
          object_exists(state(p2)["p"]))
    listed = mine().get("photos", [])
    check("the owner now sees ONLY the new photo, in the original's place",
          [p["id"] for p in listed] == [p2] and listed[0].get("state") == "pending_review", str(listed)[:160])
    audit = sql(f"select count(*)::int as n from audit.events where event_type = 'media.replaced' "
                f"and subject_id = '{alice_id}' and after_state ->> 'photo_id' = '{p2}'")
    check("the swap is audited", audit[0]["n"] == 1, str(audit))
    check("another person is still served nothing", bob_sees() == [])

    print("\n=== the old photo cannot reappear")
    status, out = claim(90, replaces=p1)
    check("a retired photo cannot be replaced again", status == 409, f"{status} {str(out)[:120]}")
    status, _ = alice("media-confirm", {"media_id": p2, "hold_for_review": True})
    check("confirming the swap twice does nothing", status == 404, str(status))
    check("the retired photo is listed to nobody",
          p1 not in [p["id"] for p in mine().get("photos", [])] and p1 not in bob_sees())
    status, _ = bob("media-slot", {"content_type": "image/png", "byte_size": 60, "replaces": p2})
    check("another person cannot replace your photo (unknown to them)", status == 404, str(status))

    print("\n=== approval after upload")
    if REVIEWER_SECRET:
        status, _ = bob("media-review", {"media_id": p2, "approve": True, "reviewer": "e2e-reviewer",
                                         "secret": REVIEWER_SECRET})
        check("a reviewer approves the replacement", status == 200, str(status))
    else:
        print("NOTE  TWINNIN_REVIEWER_SECRET is unset — approving through the domain function")
        sql(f"select app.review_media('{p2}'::uuid, true, 'e2e-reviewer')")
    check("ONCE APPROVED it is served to another person", bob_sees() == [p2])
    status, out = claim(95, replaces=p2)
    check("an APPROVED photo is not swapped for an unreviewed one", status == 409, f"{status} {str(out)[:120]}")

    print("\n=== rejection and retry")
    status, _, p3 = upload(100)
    check("a second photo is uploaded", status == 200)
    if REVIEWER_SECRET:
        status, _ = bob("media-review", {"media_id": p3, "approve": False, "reviewer": "e2e-reviewer",
                                         "reason": "e2e: not a photo of a person", "secret": REVIEWER_SECRET})
        check("a reviewer rejects it", status == 200, str(status))
    else:
        sql(f"select app.review_media('{p3}'::uuid, false, 'e2e-reviewer', 'e2e: not a photo of a person')")
    board = mine()
    check("the owner is shown it as NOT APPROVED — a state and place, no URL",
          board.get("rejected") == [{"id": p3, "slot": board["rejected"][0]["slot"]}]
          if board.get("rejected") else False, str(board.get("rejected"))[:160])
    check("another person sees only the approved photo", bob_sees() == [p2])
    status, out, p4 = upload(110, replaces=p3)
    check("the rejected photo is replaced", status == 200 and out.get("replaced") == p3, str(out)[:160])
    check("it stays REJECTED (who decided is kept) and is retired",
          state(p3)["s"] == "rejected" and state(p3)["r"])
    board = mine()
    check("the owner's not-approved list is empty again", board.get("rejected") == [], str(board)[:160])
    check("the retry is pending review", state(p4)["s"] == "pending_review" and state(p4)["unrev"])
    check("another person still sees only the approved photo", bob_sees() == [p2])

    print("\n=== the original changes while a replacement uploads")
    status, r5 = claim(120, replaces=p4)
    put(r5, 120)
    alice("media-remove", {"media_id": p4})
    r5_path = state(r5["media_id"])["p"]
    status, out = alice("media-confirm", {"media_id": r5["media_id"], "hold_for_review": True})
    check("nothing is swapped into a removed photo's place (409 replacement_stale)",
          status == 409 and "replacement_stale" in json.dumps(out), f"{status} {str(out)[:120]}")
    check("...the stale upload is served to nobody",
          r5["media_id"] not in [p["id"] for p in mine().get("photos", [])] and r5["media_id"] not in bob_sees())
    check("...and its object is deleted", not object_exists(r5_path))

    print("\n=== a rejected photo can be dismissed")
    status, _, p6 = upload(130)
    sql(f"select app.review_media('{p6}'::uuid, false, 'e2e-reviewer', 'e2e: not a photo of a person')")
    status, _ = alice("media-remove", {"media_id": p6})
    check("the owner dismisses a not-approved photo", status == 200, str(status))
    check("...it stays rejected and is no longer listed",
          state(p6)["s"] == "rejected" and mine().get("rejected") == [])

    print("\n=== never an unapproved photo to anyone else")
    served = sql(f"select count(*)::int as n from app.profile_media where user_id = '{alice_id}' "
                 f"and state <> 'approved' and id = any(array{[*bob_sees(), '00000000-0000-0000-0000-000000000000']}::uuid[])")
    check("of everything Bob is served, nothing is unapproved", served[0]["n"] == 0, str(served))

    # Clean up: everything this run made is taken down through the owner's own path.
    for mid in [p2]:
        alice("media-remove", {"media_id": mid})
    sql(f"update app.profile_media set state = 'removed', retired_at = coalesce(retired_at, now()) "
        f"where user_id = '{alice_id}' and state in ('pending_review', 'approved')")

    print(f"\n{CHECKS} checks   FAILURES: {FAILURES}")
    return 1 if FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
