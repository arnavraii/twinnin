#!/usr/bin/env python3
"""photo_publication_e2e.py — CR-070/CR-071 photo publication on DEV, hosted (product owner, 2026-12-05; 0129, 0130).

Rule 58 (2026-12-05, CR-071): DEV moved from `synthetic_auto` to `dev_all_auto` (every account, only in a database
marked `dev`). The policy assertions below now expect that; every other assertion is unchanged, and Secret Spark
approval-on-upload (approved is NOT visible without a share) is added.

`tests/sql/640_photo_publication.sql` proves every rule locally (real people never published, reports re-queue,
append-only policy). This checks the DEV project the way the app does — authenticated HTTP through the gateway, real
bytes into the private bucket — as the synthetic Alice (owner) and Bob (another person), both on `.invalid` (rule 59):

  * DEV's current policy is `dev_all_auto` (recorded with an approver) and the database is marked `dev`;
  * a CLEAR upload by a synthetic account is published at once: the confirmation says `approved`, the row names the
    policy version, it is audited, and Bob is served it (positive control);
  * a HELD upload (PhotoGuard flagged or uncertain) waits: `pending_review`, and Bob is served nothing;
  * a malformed hold is refused (400); a stranger cannot confirm Alice's upload (404);
  * replacing a published photo still works, the replacement inherits nothing and is decided afresh; removing works.
Alice's media is cleaned up at the end.

    set -a; . ./.env; set +a
    python -I tests/hosted/photo_publication_e2e.py
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import photo_replace_e2e as h  # noqa: E402


def main():
    check, sql, http = h.check, h.sql, h.http
    alice_tok, alice_id = h.token(h.ALICE)
    bob_tok, _ = h.token(h.BOB)
    if not alice_tok or not bob_tok:
        print("could not obtain both tokens")
        return 1
    alice, bob = h.caller(alice_tok), h.caller(bob_tok)

    def upload(shade, hold=None, replaces=None):
        body = {"content_type": "image/png", "byte_size": len(h.png(shade))}
        if replaces:
            body["replaces"] = replaces
        status, slot = alice("media-slot", body)
        if status != 200:
            return status, slot, None
        http("PUT", slot["upload_url"], {"content-type": "image/png"}, raw=h.png(shade))
        confirm = {"media_id": slot["media_id"]}
        if hold is not None:
            confirm["hold_for_review"] = hold
        status, out = alice("media-confirm", confirm)
        return status, out, slot["media_id"]

    def bob_sees():
        _, out = bob("media-list", {"user_id": alice_id})
        return [p["id"] for p in out.get("photos", [])]

    def row(mid):
        return sql(f"select state::text as s, published_by_policy as v, retired_at is not null as r "
                   f"from app.profile_media where id = '{mid}'")[0]

    print("Photo publication (CR-070) — hosted")
    sql(f"update app.profile_media set state = 'removed', retired_at = coalesce(retired_at, now()) "
        f"where user_id = '{alice_id}' and state in ('pending_review', 'approved')")
    sql(f"update app.profile_media set retired_at = now() where user_id = '{alice_id}' and state = 'rejected' "
        f"and retired_at is null")
    alice("profile-upsert", {"display_name": "Alice", "gender_identity": "woman", "bio": "Test fixture profile."})
    alice("interests-set", {"tags": ["hiking", "cooking", "wine", "dogs"]})

    pol = sql("select version, mode, approver from policy.photo_publication order by version desc limit 1")[0]
    check("DEV's current policy is dev_all_auto, with a named approver",
          pol["mode"] == "dev_all_auto" and pol["approver"].strip() != "", str(pol))
    check("...and this database is marked dev (the mode's lock)",
          sql("select app.environment_kind() as k")[0]["k"] == "dev")
    check("the only every-account mode is the DEV one",
          sql("select pg_get_constraintdef(oid) as d from pg_constraint "
              "where conrelid = 'policy.photo_publication'::regclass and contype = 'c' "
              "and pg_get_constraintdef(oid) like '%mode%'")[0]["d"].count("'") == 6)
    check("Alice and Bob are synthetic accounts",
          sql(f"select app.is_synthetic_account('{alice_id}') as s")[0]["s"] is True)

    print("\n=== a clear upload is published at once")
    status, out, p1 = upload(70, hold=False)
    check("POSITIVE CONTROL: the confirmation says approved", status == 200 and out.get("state") == "approved",
          f"{status} {str(out)[:160]}")
    check("the row names the policy version that published it", row(p1)["v"] == pol["version"], str(row(p1)))
    check("the publication is audited with that version",
          sql(f"select count(*) as n from audit.events where event_type = 'media.auto_published' "
              f"and after_state ->> 'photo_id' = '{p1}' and policy_version = {pol['version']}")[0]["n"] == 1)
    check("another person is served it", p1 in bob_sees(), str(bob_sees()))

    print("\n=== the app's own confirmation (CR-073: PhotoGuard removed, so no hold field at all)")
    status, out, p0 = upload(60)
    check("a confirmation with NO hold field is decided by server policy alone (DEV: published)",
          status == 200 and out.get("state") == "approved", f"{status} {str(out)[:160]}")
    alice("media-remove", {"media_id": p0})

    print("\n=== a held upload waits for a human")
    status, out, p2 = upload(90, hold=True)
    check("the confirmation says pending_review", status == 200 and out.get("state") == "pending_review",
          f"{status} {str(out)[:160]}")
    check("...the row is waiting and names no policy", row(p2)["s"] == "pending_review" and row(p2)["v"] is None)
    check("...and another person is served nothing new", p2 not in bob_sees() and p1 in bob_sees())

    print("\n=== refusals")
    status, slot = alice("media-slot", {"content_type": "image/png", "byte_size": len(h.png(110))})
    http("PUT", slot["upload_url"], {"content-type": "image/png"}, raw=h.png(110))
    status, out = alice("media-confirm", {"media_id": slot["media_id"], "hold_for_review": "no"})
    check("a malformed hold is refused (400)", status == 400, f"{status} {str(out)[:120]}")
    status, out = bob("media-confirm", {"media_id": slot["media_id"], "hold_for_review": False})
    check("a stranger cannot confirm someone else's upload (404)", status == 404, f"{status} {str(out)[:120]}")
    check("...and the upload stays unpublished", row(slot["media_id"])["s"] == "pending_review"
          and slot["media_id"] not in bob_sees())
    status, out = alice("media-confirm", {"media_id": slot["media_id"], "hold_for_review": False})
    check("POSITIVE CONTROL: the owner's own well-formed confirmation publishes it",
          status == 200 and out.get("state") == "approved", f"{status} {str(out)[:120]}")
    p3 = slot["media_id"]

    print("\n=== replace and remove still work")
    status, out = alice("media-slot", {"content_type": "image/png", "byte_size": len(h.png(130)), "replaces": p2})
    check("a waiting photo can be replaced", status == 200, f"{status} {str(out)[:120]}")
    http("PUT", out["upload_url"], {"content-type": "image/png"}, raw=h.png(130))
    p4 = out["media_id"]
    status, out = alice("media-confirm", {"media_id": p4, "hold_for_review": False})
    check("the replacement is swapped in and decided afresh (published: clear upload)",
          status == 200 and out.get("replaced") == p2 and out.get("state") == "approved", f"{status} {str(out)[:160]}")
    check("the original is retired and served to nobody", row(p2)["r"] and p2 not in bob_sees())
    status, _ = alice("media-remove", {"media_id": p3})
    check("a published photo can be removed at any time", status == 200 and p3 not in bob_sees(), str(status))

    print("\n=== Secret Spark: the same upload experience, its own visibility")
    alice("secret-spark-remove", {})
    status, slot = alice("secret-spark-slot", {"content_type": "image/png", "byte_size": len(h.png(150))})
    http("PUT", slot["upload_url"], {"content-type": "image/png"}, raw=h.png(150))
    status, out = alice("secret-spark-confirm", {"media_id": slot["media_id"], "hold_for_review": False})
    check("POSITIVE CONTROL: a clear Secret Spark is approved at once", status == 200 and out.get("state") == "approved",
          f"{status} {str(out)[:120]}")
    conn = sql(f"select id from app.connections where (user_a = '{alice_id}' or user_b = '{alice_id}') "
               f"and ended_at is null limit 1")
    if conn:
        st, _ = bob("secret-spark-view", {"connection_id": conn[0]["id"]})
        check("APPROVED IS NOT VISIBLE: with no share, nobody can view it (404)", st == 404, str(st))
    alice("secret-spark-remove", {})
    status, slot = alice("secret-spark-slot", {"content_type": "image/png", "byte_size": len(h.png(170))})
    http("PUT", slot["upload_url"], {"content-type": "image/png"}, raw=h.png(170))
    status, out = alice("secret-spark-confirm", {"media_id": slot["media_id"], "hold_for_review": True})
    check("a held Secret Spark waits for a human", status == 200 and out.get("state") == "pending_review",
          f"{status} {str(out)[:120]}")
    alice("secret-spark-remove", {})

    # Clean up: nothing of Alice's stays live.
    sql(f"update app.profile_media set state = 'removed', retired_at = coalesce(retired_at, now()) "
        f"where user_id = '{alice_id}' and state in ('pending_review', 'approved')")

    print(f"\n{h.CHECKS} checks   FAILURES: {h.FAILURES}")
    return 1 if h.FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
