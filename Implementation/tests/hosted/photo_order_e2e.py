#!/usr/bin/env python3
"""photo_order_e2e.py — My Photos REORDER and MAIN PHOTO, hosted (owner, 2026-12-04; 0125).

Through the gateway as the synthetic Alice (owner) and Bob (another person), with real bytes:
  * a full new order is saved and served back to the owner in that order (the first is the main photo);
  * ORDER IS NEVER APPROVAL: Bob is served APPROVED photos only, in the new order — a waiting photo moved first is
    still invisible to him;
  * a partial list, a duplicate and someone else's order are refused (400) and nothing moves (paired with the
    positive control above);
  * the old one-photo-per-place rule still refuses a clash (SQLSTATE 23P01) for every other writer.

    set -a; . ./.env; set +a
    python -I tests/hosted/photo_order_e2e.py
"""

# Rule 58 (2026-12-05, CR-070): DEV now publishes a synthetic account's CLEAR upload on confirmation. This suite tests
# the HUMAN-REVIEW path, so its uploads ask for review (`hold_for_review`), exactly as a PhotoGuard-flagged photo does.
# What it asserts is unchanged. Publication itself is covered by photo_publication_e2e.py.


import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import photo_replace_e2e as h  # noqa: E402  (the same synthetic accounts, HTTP and pacing helpers)


def main():
    alice_tok, alice_id = h.token(h.ALICE)
    bob_tok, _ = h.token(h.BOB)
    if not alice_tok or not bob_tok:
        print("could not obtain both tokens")
        return 1
    alice, bob = h.caller(alice_tok), h.caller(bob_tok)
    check, sql = h.check, h.sql

    print("My Photos — reorder and main photo, hosted")
    sql(f"update app.profile_media set state = 'removed', retired_at = coalesce(retired_at, now()) "
        f"where user_id = '{alice_id}' and state in ('pending_review', 'approved')")

    ids = []
    for shade in (40, 90, 140):
        status, slot = alice("media-slot", {"content_type": "image/png", "byte_size": len(h.png(shade))})
        h.http("PUT", slot["upload_url"], {"content-type": "image/png"}, raw=h.png(shade))
        alice("media-confirm", {"media_id": slot["media_id"], "hold_for_review": True})
        ids.append(slot["media_id"])
    a, b, c = ids
    sql(f"select app.review_media('{a}'::uuid, true, 'e2e-reviewer'), app.review_media('{c}'::uuid, true, 'e2e-reviewer')")

    def mine():
        _, out = alice("media-list", {})
        return [p["id"] for p in sorted(out.get("photos", []), key=lambda p: p["slot"])]

    def bobs():
        _, out = bob("media-list", {"user_id": alice_id})
        return [p["id"] for p in sorted(out.get("photos", []), key=lambda p: p["slot"])]

    check("start: the owner sees a, b, c in upload order", mine() == [a, b, c], str(mine()))
    check("start: Bob sees the approved a, c only", bobs() == [a, c], str(bobs()))

    status, out = alice("media-reorder", {"order": [b, c, a]})
    check("POSITIVE CONTROL: a full new order is saved", status == 200, f"{status} {str(out)[:120]}")
    check("the owner is served it in that order; the waiting b is the main photo", mine() == [b, c, a], str(mine()))
    check("ORDER IS NOT APPROVAL: Bob is still served approved photos only, in the new order (c then a)",
          bobs() == [c, a], str(bobs()))
    st = sql(f"select state::text as s from app.profile_media where id = '{b}'")[0]["s"]
    check("the waiting photo is still pending review", st == "pending_review", st)

    for name, order in (("a partial list", [b, c]), ("a duplicate", [b, b, a]), ("a garbage id", [b, c, "x"])):
        status, out = alice("media-reorder", {"order": order})
        check(f"{name} is refused", status == 400, f"{status} {str(out)[:120]}")
    status, out = bob("media-reorder", {"order": [b, c, a]})
    check("nobody can order someone else's photos", status == 400, f"{status} {str(out)[:120]}")
    check("...and after every refusal nothing moved", mine() == [b, c, a], str(mine()))

    clash = sql(
        "do $$ begin "
        f"insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at) "
        f"values ('{alice_id}', '{alice_id}/clash-probe.png', 'image/png', 10, 0, 'pending_review', now()); "
        "raise exception 'inserted'; exception when exclusion_violation then null; end $$; select 'refused' as r"
    )
    check("a second photo in an occupied place is still refused (23P01)", clash and clash[0].get("r") == "refused",
          str(clash)[:160])

    for mid in (a, b, c):
        alice("media-remove", {"media_id": mid})
    check("cleaned up: nothing of this run is served", mine() == [] and bobs() == [])

    print(f"\n{h.CHECKS} checks   FAILURES: {h.FAILURES}")
    return 1 if h.FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
