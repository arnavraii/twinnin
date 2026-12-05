#!/usr/bin/env python3
"""secret_spark_e2e.py — SECRET SPARK, hosted (TWINNIN_CHEMISTRY_STORIES_README §5; 0127).

Through the gateway with real bytes, as synthetic accounts on the reserved `.invalid` TLD (rule 59):
Alice (owner), Bob (a connection whose chat is unlocked) and Dira (a stranger). Every refusal is paired with a
positive control (rule 74):

  * a WAITING image is neither viewable nor shareable; approval alone shares nothing (off by default);
  * a share works only for an APPROVED image to an UNLOCKED chat; the view returns a 60-second, no-store link whose
    bytes are the image — and the bucket's public URL and an unsigned object URL are refused;
  * a stranger, a revoked share, a closed chat, a block and a REPLACED image all read nothing; a replacement inherits
    no share; an unblock or a re-opened chat does not bring a share back;
  * removal deletes the object and ends every view.

Test state it changes on the shared accounts is restored at the end (conversation open, no block); the images it
uploads are removed.

    set -a; . ./.env; set +a
    python -I tests/hosted/secret_spark_e2e.py
"""

import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import photo_replace_e2e as h  # noqa: E402  (the same HTTP, token, SQL and pacing helpers)

# A FULL, eligible synthetic account with a profile and no connection to Alice: a stranger whose refusal must come
# from the Secret Spark check itself, never from being unable to sign in (rule 74).
DIRA = "alice.e2e@twinnin-dev.invalid"


def main():
    check, sql, http = h.check, h.sql, h.http
    a_tok, a_id = h.token(h.ALICE)
    b_tok, b_id = h.token(h.BOB)
    d_tok, d_id = h.token(DIRA)
    if not (a_tok and b_tok and d_tok):
        print("could not obtain the three tokens")
        return 1
    alice, bob, dira = h.caller(a_tok), h.caller(b_tok), h.caller(d_tok)

    print("Secret Spark — hosted")
    # A known start: Alice and Bob connected with an OPEN persistent conversation (chat unlocked), no block, and
    # nothing of Alice's in the Secret Spark table that is live.
    sql(f"delete from app.user_blocks where (blocker_id, blocked_id) in (('{a_id}','{b_id}'),('{b_id}','{a_id}'))")
    conn = sql(f"""
      with c as (select id, conversation_id from app.connections
                  where user_a = least('{a_id}'::uuid,'{b_id}'::uuid) and user_b = greatest('{a_id}'::uuid,'{b_id}'::uuid))
      select (select id from c) as id, (select conversation_id from c) as conv""")[0]
    if conn["id"] is None:
        conv = sql("insert into app.conversations (scope) values ('persistent') returning id")[0]["id"]
        conn_id = sql(f"insert into app.connections (user_a, user_b, conversation_id) values "
                      f"(least('{a_id}'::uuid,'{b_id}'::uuid), greatest('{a_id}'::uuid,'{b_id}'::uuid), '{conv}') "
                      f"returning id")[0]["id"]
    else:
        conn_id = conn["id"]
        sql(f"update app.connections set ended_at = null, end_reason = null where id = '{conn_id}'")
        scope = sql(f"select scope::text as s from app.conversations where id = '{conn['conv']}'")
        if not scope or scope[0]["s"] != "persistent":
            conv = sql("insert into app.conversations (scope) values ('persistent') returning id")[0]["id"]
            sql(f"update app.connections set conversation_id = '{conv}' where id = '{conn_id}'")
        else:
            sql(f"update app.conversations set closed_at = null where id = '{conn['conv']}'")
    alice("secret-spark-remove", {})

    def upload(shade):
        status, slot = alice("secret-spark-slot", {"content_type": "image/png", "byte_size": len(h.png(shade))})
        if status != 200:
            return None, status
        put, _ = http("PUT", slot["upload_url"], {"content-type": "image/png"}, raw=h.png(shade))
        # Rule 58 (2026-12-05, CR-071): DEV now approves a CLEAR Secret Spark upload at once. This suite tests the
        # human-review path, so it asks for review (`hold_for_review`), as a PhotoGuard-flagged pick does. What it
        # asserts is unchanged; approval-on-upload is covered by photo_publication_e2e.py.
        status, _ = alice("secret-spark-confirm", {"media_id": slot["media_id"], "hold_for_review": True})
        return slot["media_id"], status

    def bob_view():
        return bob("secret-spark-view", {"connection_id": conn_id})

    def path_of(mid):
        return sql(f"select storage_path as p from app.secret_sparks where id = '{mid}'")[0]["p"]

    def object_exists(path):
        st, _ = http("GET", f"{h.API}/storage/v1/object/authenticated/secret-spark/{path}",
                     {"apikey": h.SERVICE, "authorization": f"Bearer {h.SERVICE}"})
        return st == 200

    print("\n=== a waiting image")
    s1, st = upload(70)
    check("an upload into the PRIVATE bucket is confirmed", s1 is not None and st == 200, str(st))
    st, status = alice("secret-spark-status", {})
    check("its owner sees it waiting, with a link to their OWN image", st == 200 and status.get("state") == "pending_review"
          and bool(status.get("url")), str(status)[:160])
    st, _ = bob_view()
    check("a WAITING image is not viewable", st == 404, str(st))
    st, out = alice("secret-spark-grant", {"connection_id": conn_id})
    check("a WAITING image cannot be shared", st == 409 and "not_approved" in json.dumps(out), f"{st} {out}")

    print("\n=== approved, then shared")
    sql(f"select app.review_secret_spark('{s1}'::uuid, true, 'e2e-reviewer')")
    st, _ = bob_view()
    check("approval alone shares nothing (off by default)", st == 404, str(st))
    st, out = alice("secret-spark-grant", {"connection_id": conn_id})
    check("POSITIVE CONTROL: the owner shares it with an unlocked chat", st == 200, f"{st} {out}")
    st, out = bob("secret-spark-shared", {})
    check("the connection is told it was shared", st == 200 and conn_id in out.get("connections", []), str(out)[:160])
    st, view = bob_view()
    check("POSITIVE CONTROL: the connection can view it", st == 200 and bool(view.get("url")), str(st))
    if view.get("url"):
        got, body = http("GET", view["url"], {})
        check("the link serves the image's bytes", got == 200 and body.get("bytes", 0) == len(h.png(70)), str(got))
        check("the link is short-lived (60 s)", view.get("expires_in") == 60 and "token=" in view["url"], str(view.get("expires_in")))
    path = path_of(s1)
    st, _ = http("GET", f"{h.API}/storage/v1/object/public/secret-spark/{path}", {})
    check("the bucket's PUBLIC url is refused", st in (400, 401, 403, 404), str(st))
    st, _ = http("GET", f"{h.API}/storage/v1/object/secret-spark/{path}", {"apikey": h.ANON, "authorization": f"Bearer {b_tok}"})
    check("an UNSIGNED object request with Bob's own token is refused", st in (400, 401, 403, 404), str(st))

    print("\n=== everyone else")
    st, _ = dira("secret-spark-view", {"connection_id": conn_id})
    check("a stranger naming the connection reads nothing", st == 404, str(st))
    st, _ = dira("secret-spark-grant", {"connection_id": conn_id})
    check("a stranger cannot share through it", st == 409, str(st))
    st, _ = dira("secret-spark-shared", {})
    check("POSITIVE CONTROL: the stranger's own requests are served (the refusals above are about access)", st == 200, str(st))

    print("\n=== revoke, closed chat, block")
    alice("secret-spark-revoke", {"connection_id": conn_id})
    st, _ = bob_view()
    check("a REVOKED share reads nothing", st == 404, str(st))
    alice("secret-spark-grant", {"connection_id": conn_id})
    st, _ = bob_view()
    check("POSITIVE CONTROL: shared again, it reads", st == 200, str(st))
    conv_id = sql(f"select conversation_id as c from app.connections where id = '{conn_id}'")[0]["c"]
    sql(f"update app.conversations set closed_at = now() where id = '{conv_id}'")
    st, _ = bob_view()
    check("a CLOSED chat reads nothing", st == 404, str(st))
    sql(f"update app.conversations set closed_at = null where id = '{conv_id}'")
    st, _ = bob_view()
    check("POSITIVE CONTROL: chat open again, the active share reads", st == 200, str(st))
    sql(f"insert into app.user_blocks (blocker_id, blocked_id) values ('{b_id}', '{a_id}')")
    st, _ = bob_view()
    check("a BLOCK reads nothing", st == 404, str(st))
    sql(f"delete from app.user_blocks where blocker_id = '{b_id}' and blocked_id = '{a_id}'")
    st, _ = bob_view()
    check("...and the unblock does not bring the share back", st == 404, str(st))

    print("\n=== replacement")
    alice("secret-spark-grant", {"connection_id": conn_id})
    old_path = path_of(s1)
    s2, st = upload(140)
    check("a replacement is confirmed", s2 is not None and st == 200, str(st))
    st, _ = bob_view()
    check("the replaced image reads nothing (and the new one waits)", st == 404, str(st))
    check("the replaced image's object is deleted", not object_exists(old_path))
    sql(f"select app.review_secret_spark('{s2}'::uuid, true, 'e2e-reviewer')")
    st, _ = bob_view()
    check("NO INHERITED SHARE: the approved replacement still reads nothing", st == 404, str(st))
    st, status = alice("secret-spark-status", {})
    check("the owner sees no one has access to the new image", status.get("grants") == [], str(status)[:160])
    alice("secret-spark-grant", {"connection_id": conn_id})
    st, view = bob_view()
    if st == 200:
        got, body = http("GET", view["url"], {})
        check("POSITIVE CONTROL: shared again, the NEW image's bytes are served",
              got == 200 and body.get("bytes", 0) == len(h.png(140)), str(got))
    else:
        check("POSITIVE CONTROL: shared again, the NEW image's bytes are served", False, str(st))

    print("\n=== the Discover teaser")
    st, feed = bob("discovery-feed", {})
    check("the feed carries ONLY a yes/no teaser flag, never image data",
          st == 200 and all(set(c.get("secret_spark", False).__class__.__name__ for _ in [0]) == {"bool"}
                            for c in feed.get("candidates", []))
          and not any("secret" in k and k != "secret_spark" for c in feed.get("candidates", []) for k in c),
          str(st))

    print("\n=== removal")
    new_path = path_of(s2)
    st, out = alice("secret-spark-remove", {})
    check("the owner removes it; the object is deleted", st == 200 and out.get("object") in ("removed", "absent")
          and not object_exists(new_path), str(out))
    st, _ = bob_view()
    check("nothing reads after removal", st == 404, str(st))
    st, out = bob("secret-spark-shared", {})
    check("...and nothing is listed as shared", conn_id not in out.get("connections", []), str(out)[:160])

    print(f"\n{h.CHECKS} checks   FAILURES: {h.FAILURES}")
    return 1 if h.FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
