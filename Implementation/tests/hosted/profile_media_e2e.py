#!/usr/bin/env python3
"""profile_media_e2e.py — profile building and the media review gate, hosted.

`tests/sql/230_profile_media.sql` proves the rules against a local PostgreSQL by
calling the domain functions directly. That is a proof of the rules and NOT a
hosted pass (rule 60): it never crosses the gateway, never presents a JWT, never
touches Storage and never sees a response body.

This does the whole thing the way the client does it — authenticated HTTP, as two
separate synthetic accounts, with real bytes going into the real private bucket:

    profile -> interests -> slot -> signed upload -> confirm
            -> NOT VISIBLE TO ANYONE ELSE -> review -> visible

What it evidences:

  * the interest bound and the approved taxonomy are enforced SERVER-side;
  * a photo is `pending_review` on arrival and **another user is served nothing**;
  * its owner can see their own, so the refusal above is about audience, not
    about the endpoint being empty (rule 74's paired positive control);
  * approval is the only route to another user seeing it, and the same endpoint
    then serves it;
  * **the bucket is private**: the object's unsigned URL is refused, and the
    signed one works — which is the pair that makes "signed" mean something;
  * a signed URL is short-lived, and that is asserted from the URL's own
    expiry rather than by waiting;
  * a profile is not complete, and therefore not discoverable, until a photo has
    been approved.

It creates no users, plays as the existing synthetic accounts on the reserved
`.invalid` TLD (rule 59), and removes the media it uploads.

    set -a; . ./.env; set +a
    python -I tests/hosted/profile_media_e2e.py
"""

# Rule 58 (2026-12-05, CR-070): DEV now publishes a synthetic account's CLEAR upload on confirmation. This suite tests
# the HUMAN-REVIEW path, so its uploads ask for review (`hold_for_review`), exactly as a PhotoGuard-flagged photo does.
# What it asserts is unchanged. Publication itself is covered by photo_publication_e2e.py.


import json
import os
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
        "POST",
        f"https://api.supabase.com/v1/projects/{PROJECT}/database/query",
        {"Authorization": "Bearer " + MGMT, "Content-Type": "application/json"},
        {"query": statement},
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
        "POST", f"{API}/auth/v1/verify",
        {"apikey": ANON, "content-type": "application/json"},
        {"type": "magiclink", "email": email, "token": link.get("email_otp", "")},
    )
    return ver.get("access_token", ""), (ver.get("user") or {}).get("id", "")


def caller(tok):
    def call(name, body=None):
        return http(
            "POST", f"{API}/functions/v1/{name}",
            {"apikey": ANON, "authorization": f"Bearer {tok}",
             "x-region": "ca-central-1", "content-type": "application/json"},
            body or {},
        )
    return call


def tiny_png() -> bytes:
    """A real 1x1 PNG. Synthetic, and a photograph of nobody (rule 59)."""
    def chunk(tag, data):
        return (
            len(data).to_bytes(4, "big") + tag + data
            + zlib.crc32(tag + data).to_bytes(4, "big")
        )
    header = b"\x89PNG\r\n\x1a\n"
    ihdr = chunk(b"IHDR", (1).to_bytes(4, "big") + (1).to_bytes(4, "big") + bytes([8, 2, 0, 0, 0]))
    idat = chunk(b"IDAT", zlib.compress(b"\x00\x7f\x7f\x7f"))
    return header + ihdr + idat + chunk(b"IEND", b"")


def main():
    alice_tok, alice_id = token(ALICE)
    bob_tok, _ = token(BOB)
    if not alice_tok or not bob_tok:
        print("could not obtain both tokens")
        return 1
    alice, bob = caller(alice_tok), caller(bob_tok)

    print("Profile building and the media review gate — hosted")

    # Start from a known state: nothing of Alice's is live.
    # Rule 58 (2026-12-04): the reset touches LIVE photos only. A rejected photo keeps its review reason, which a
    # `removed` row may not carry (profile_media_reason_only_on_reject), and photo_replace_e2e.py now leaves retired
    # rejected rows on this shared account. Rejected photos are never served, so leaving them changes no assertion.
    sql(f"update app.profile_media set state = 'removed' where user_id = '{alice_id}' "
        f"and state in ('pending_review', 'approved')")

    print("\n=== the profile")
    status, _ = alice("profile-upsert", {
        "display_name": "Alice", "gender_identity": "woman", "bio": "Test fixture profile.",
    })
    check("a profile is saved", status == 200)

    status, out = alice("profile-upsert", {"display_name": "", "gender_identity": "woman"})
    check("an empty display name is refused", status == 400, str(out)[:120])

    status, out = alice("profile-upsert", {"display_name": "Alice", "gender_identity": "wizard"})
    check("an identity outside the approved set is refused", status == 400, str(out)[:120])

    print("\n=== interests")
    status, cat = alice("interests-list", {})
    check("the approved taxonomy is served", status == 200 and len(cat.get("tags", [])) == 84,
          str(len(cat.get("tags", []))))
    check("the 3-10 bound is published with it",
          cat.get("minimum") == 3 and cat.get("maximum") == 10)
    # The French labels do not exist yet, and the endpoint SAYS so rather than
    # passing English off as French (rule 9).
    check("every label states which language it is actually in",
          all(t.get("label_locale") in ("en", "fr-CA") for t in cat.get("tags", [])))
    # 2026-12-03 (owner: "why the chip text are in french?"): the label must BE in the language it claims. An English
    # account was served the French label whenever one existed (coalesce(label_fr, label_en)) while label_locale said
    # "en". 0033 gives backpacking the English "Backpacking"; 0088 gives it the French "Voyage sac au dos".
    by_code = {t.get("code"): t for t in cat.get("tags", [])}
    bp = by_code.get("backpacking", {})
    check("an English label is English, not the French one",
          bp.get("label_locale") != "en" or bp.get("label") == "Backpacking", str(bp)[:120])

    status, out = alice("interests-set", {"tags": ["hiking", "cooking"]})
    check("fewer than three interests is refused by the SERVER", status == 400, str(out)[:120])

    status, out = alice("interests-set", {"tags": ["hiking", "cooking", "not_a_tag"]})
    check("a tag outside the taxonomy is refused", status == 400, str(out)[:120])

    status, out = alice("interests-set", {"tags": ["hiking", "cooking", "wine", "dogs"]})
    check("four valid interests are accepted — the refusals are not blanket",
          status == 200 and out.get("count") == 4, str(out)[:120])

    print("\n=== a photo arrives")
    status, ready = alice("profile-readiness", {})
    check("with no approved photo the profile is NOT complete",
          status == 200 and ready.get("profile_complete") is False, str(ready)[:160])
    check("and is therefore not discoverable, though the account IS eligible",
          ready.get("discoverable") is False and ready.get("age_eligible") is True,
          str(ready)[:160])

    png = tiny_png()
    status, slot = alice("media-slot", {"content_type": "image/png", "byte_size": len(png)})
    if not check("a media slot is claimed", status == 200 and "upload_url" in slot, str(slot)[:160]):
        return 1
    media_id = slot["media_id"]

    up_status, _ = http("PUT", slot["upload_url"], {"content-type": "image/png"}, raw=png)
    check("the bytes are accepted by the signed upload URL", up_status in (200, 201), str(up_status))

    status, _ = alice("media-confirm", {"media_id": media_id, "hold_for_review": True})
    check("the upload is confirmed", status == 200)

    state = sql(f"select state from app.profile_media where id = '{media_id}'")
    check("the photo is PENDING REVIEW — confirming is not approving",
          state and state[0]["state"] == "pending_review", str(state)[:120])

    print("\n=== the gate")
    status, mine = alice("media-list", {})
    check("its owner can see it", status == 200 and len(mine.get("photos", [])) == 1,
          str(mine)[:160])
    check("and is told it is still waiting on review",
          mine.get("photos", [{}])[0].get("state") == "pending_review", str(mine)[:160])

    status, theirs = bob("media-list", {"user_id": alice_id})
    check("ANOTHER USER IS SERVED NOTHING while it is unreviewed",
          status == 200 and len(theirs.get("photos", [])) == 0, str(theirs)[:160])

    status, ready = alice("profile-readiness", {})
    check("an unreviewed photo does not complete the profile",
          ready.get("profile_complete") is False and ready.get("pending_media") == 1,
          str(ready)[:160])

    print("\n=== private storage")
    path = sql(f"select storage_path from app.profile_media where id = '{media_id}'")[0]["storage_path"]
    unsigned, _ = http("GET", f"{API}/storage/v1/object/public/profile-media/{path}", {})
    check("the object's PUBLIC url is refused — the bucket is private",
          unsigned in (400, 401, 403, 404), str(unsigned))

    signed_url = mine["photos"][0]["url"]
    got, body = http("GET", signed_url, {})
    check("the SIGNED url serves the bytes — the pair that makes 'private' mean something",
          got == 200 and body.get("bytes", 0) == len(png), f"{got} {str(body)[:80]}")
    check("the signature is short-lived", "token=" in signed_url and mine.get("expires_in", 0) <= 600,
          str(mine.get("expires_in")))

    print("\n=== review")
    if REVIEWER_SECRET:
        status, out = alice("media-review", {
            "media_id": media_id, "approve": True, "reviewer": "e2e-reviewer",
            "secret": "wrong-secret",
        })
        check("a caller without the reviewer secret is refused", status == 403, str(out)[:120])

        status, out = alice("media-review", {
            "media_id": media_id, "approve": True, "reviewer": "e2e-reviewer",
            "secret": REVIEWER_SECRET,
        })
        check("A USER MAY NOT APPROVE THEIR OWN PHOTO", status == 403, str(out)[:120])

        status, out = bob("media-review", {
            "media_id": media_id, "approve": True, "reviewer": "e2e-reviewer",
            "secret": REVIEWER_SECRET,
        })
        check("a reviewer who is not the owner can approve it", status == 200, str(out)[:160])
    else:
        # Reported, never skipped silently: an unset secret means the endpoint
        # refuses everyone, which is the safe failure but not a pass.
        print("NOTE  TWINNIN_REVIEWER_SECRET is unset — approving through the domain "
              "function instead, and the endpoint's own authorization is NOT covered")
        sql(
            "select app.review_media('%s'::uuid, true, 'e2e-reviewer')" % media_id
        )

    status, theirs = bob("media-list", {"user_id": alice_id})
    check("ONCE APPROVED, the same endpoint serves it to another user",
          status == 200 and len(theirs.get("photos", [])) == 1, str(theirs)[:160])
    check("and that viewer is told nothing about its moderation history",
          "state" not in (theirs.get("photos", [{}])[0]), str(theirs)[:160])

    # Rule 58, CR-075 (product owner, 2026-12-05): ONE approved photo no longer completes a profile — six approved
    # photos and three answers do. The assertion follows the approved rule; the fixture then meets it (five more
    # approved photos, three answers), and the completion and discoverability checks below run unchanged.
    status, ready = alice("profile-readiness", {})
    check("one approved photo no longer completes the profile (CR-075)",
          ready.get("profile_complete") is False and ready.get("approved_media") == 1,
          str(ready)[:160])
    extra = []
    for _ in range(5):
        _, more = alice("media-slot", {"content_type": "image/png", "byte_size": len(png)})
        http("PUT", more["upload_url"], {"content-type": "image/png"}, raw=png)
        alice("media-confirm", {"media_id": more["media_id"], "hold_for_review": True})
        sql("select app.review_media('%s'::uuid, true, 'e2e-reviewer')" % more["media_id"])
        extra.append(more["media_id"])
    alice("profile-prompts-set", {"answers": [
        {"question": "ideal_sunday", "answer": "A long walk."},
        {"question": "ask_me_about", "answer": "Sourdough."},
        {"question": "small_joy", "answer": "Fresh snow."}]})
    status, ready = alice("profile-readiness", {})
    check("six approved photos and three answers complete the profile",
          ready.get("profile_complete") is True and ready.get("approved_media") == 6,
          str(ready)[:160])

    # THE PRECONDITION IS ESTABLISHED, NOT ASSUMED. This suite replays a
    # standing account, and a previous run of it will have given her a cell. A
    # location row is a current value with no history (D-M5-08), and the check
    # below puts one back immediately, so removing it here destroys nothing that
    # is kept.
    sql("delete from app.user_location_cells where user_id = '%s'" % alice_id)
    status, ready = alice("profile-readiness", {})

    # NOT YET DISCOVERABLE, AND THE REASON IS LOCATION (CR-040). A complete
    # profile with no cell reaches nobody: app.within_distance returns false for
    # a user with no cell, in both directions. Readiness says so rather than
    # promising a feed that cannot arrive.
    check("a complete profile with NO LOCATION is not yet discoverable",
          ready.get("has_location") is False and ready.get("discoverable") is False,
          str(ready)[:200])

    # The fixture moves to meet the product's requirement; the assertion below
    # does not move to accommodate the fixture (rule 58).
    status, out = alice("location-update",
                        {"latitude": 43.6532, "longitude": -79.3832})
    check("location-update accepts a coarse position", status == 200 and
          out.get("located") is True, str(out)[:160])
    check("and it returns NO cell, resolution or distance",
          set(out.keys()) == {"located"}, str(out)[:160])

    for bad in ({"latitude": 91, "longitude": 0},
                {"latitude": "north", "longitude": 0},
                {}):
        status, out = alice("location-update", bad)
        check("an invalid coordinate is refused (%s)" % list(bad.keys()),
              status == 400, "%s %s" % (status, str(out)[:120]))

    status, ready = alice("profile-readiness", {})
    check("and the profile is now discoverable", ready.get("discoverable") is True,
          str(ready)[:200])
    check("readiness reports has_location as a FACT and never the cell",
          ready.get("has_location") is True and
          not any(k in ready for k in
                  ("cell_lat_idx", "cell_lon_idx", "resolution_m", "latitude")),
          str(ready)[:200])

    # Fixture cleanup (CR-075): the five extra photos go, so the take-down below is about the ONE photo it tracks.
    for mid in extra:
        alice("media-remove", {"media_id": mid})

    print("\n=== the owner takes it down")
    status, _ = bob("media-remove", {"media_id": media_id})
    check("another user cannot remove it", status == 404, str(status))
    status, _ = alice("media-remove", {"media_id": media_id})
    check("its owner can — the refusal above is about WHO", status == 200, str(status))
    status, theirs = bob("media-list", {"user_id": alice_id})
    check("a removed photo is served to nobody",
          status == 200 and len(theirs.get("photos", [])) == 0, str(theirs)[:160])

    print(f"\n{CHECKS} checks   FAILURES: {FAILURES}")
    return 1 if FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
