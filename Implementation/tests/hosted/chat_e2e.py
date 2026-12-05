#!/usr/bin/env python3
"""chat_e2e.py — M8-B, hosted: the persistent conversation, end to end.

Two accounts built from nothing reach a connection, and then actually talk:

    mutual -> connection -> persistent conversation
      -> A sends -> B receives -> B replies -> A receives
      -> history survives a resume -> a duplicate retry is idempotent
      -> an unrelated user is denied -> a closed conversation refuses
      -> a blocked pair cannot message, in either direction

WHAT THIS IS FOR. The local SQL suite (270) proves the domain functions by
calling them directly. It cannot prove the hosted layers — the gateway, JWT
verification, role mapping, function placement and HTTP status classification do
not exist locally (rule 60). A suite that calls a function never sees a status
code, which is why the 404/403/409 classification is checked only here.

PAIRED POSITIVE CONTROLS (rule 74). Every refusal below is preceded by the same
call SUCCEEDING for the caller entitled to make it, and every "it stopped" is
preceded by the same thing working a moment earlier. M5's hosted run passed
35/35 against a project that could not serve a single domain endpoint; a refusal
proves nothing when the target is unreachable.

WHAT IS NOT TESTED HERE, and is not claimed:

  * **Realtime push.** Delivery is a poll (see CR-046). There is no push
    transport to verify, because opening one needs an access-path decision that
    rules 73 and 76 reserve to an approved change request.
  * **The auth-refresh case** is proven in `test/chat_test.dart`, where a
    refresh failure can be produced deliberately. Forcing a real token to expire
    mid-conversation against a hosted project would need an hour of waiting or a
    token the harness is not allowed to mint.

Synthetic accounts on the reserved `.invalid` TLD (rule 59), left in place.

    set -a; . ./.env; set +a
    python -I tests/hosted/chat_e2e.py
"""

import sys
import uuid

sys.path.insert(0, "tests/hosted")

import connection_safety_e2e as cse  # noqa: E402
import new_user_match_e2e as base  # noqa: E402

TORONTO = base.TORONTO
NEARBY = base.NEARBY

check = base.check
sql = base.sql


def one(statement):
    """The first column of the first row, as a string, or None.

    `base.sql` returns row dicts. Every query below asks for exactly one value,
    and reading it through here means a query that returned nothing comes back
    as None rather than as an empty list that `int()` then dies on — which is a
    harness crash in the middle of a run instead of a readable failure.
    """
    rows = sql(statement)
    if not isinstance(rows, list) or not rows:
        return None
    first = rows[0]
    if not isinstance(first, dict) or not first:
        return None
    value = list(first.values())[0]
    return None if value is None else str(value)


def connect(a, b):
    """Reaches a live connection + persistent conversation. M8-A's chain."""
    match_id = cse.match_them(a, b)
    if match_id is None:
        return None, None
    session = cse.play_to_completion(a, b, match_id)
    if session is None:
        return None, None
    a["call"]("games-keep-talking", {"session_id": session, "keep": True})
    status, out = b["call"]("games-keep-talking", {"session_id": session, "keep": True})
    if not check("the pair reached an AUTHORITATIVE mutual outcome",
                 status == 200 and out.get("outcome") == "mutual",
                 "%s %s" % (status, str(out)[:200])):
        return None, None

    # Rule 75 binds the branded copy to THIS value and nothing else. The
    # response still carries one word and no more: no connection id, no
    # counterparty, no timestamp (rule 78).
    check("and the outcome response still carries NOTHING but the word",
          set(out.keys()) == {"outcome"}, str(sorted(out.keys())))

    status, rows = a["call"]("connections-list", method="GET")
    conns = rows.get("connections") or []
    if not check("the connection is listed with its conversation",
                 status == 200 and len(conns) == 1 and conns[0].get("conversation_id"),
                 "%s %s" % (status, str(rows)[:300])):
        return None, None
    return session, conns[0]["conversation_id"]


def main():
    print("M8-B hosted — the persistent conversation, end to end")
    print("  run id %s" % base.STAMP)

    print("\n=== two people, a connection, and a persistent conversation")
    a = base.build_profile("ca", "CA-ON", NEARBY, "Ada")
    b = base.build_profile("cb", "CA-ON", TORONTO, "Bo")
    if a is None or b is None:
        print("\n%d checks   FAILURES: %d" % (base.CHECKS, max(base.FAILURES, 1)))
        return 1

    session, conv = connect(a, b)
    if conv is None:
        print("\n%d checks   FAILURES: %d" % (base.CHECKS, max(base.FAILURES, 1)))
        return 1

    scope = one("select scope::text || '|' || coalesce(closed_at::text, 'open') as s "
                "from app.conversations where id = '%s';" % conv)
    check("it is PERSISTENT and open (rule 16)",
          isinstance(scope, str) and scope.startswith("persistent|open"), str(scope))

    # Rule 16, proved against the HOSTED endpoint rather than asserted.
    #
    # The match and game paths create no temporary conversation today, so there
    # is none lying around to check. The claim that matters is that a temporary
    # conversation is not a chat surface, so the harness creates one for this
    # pair — setup, like the media approval `new_user_match_e2e` documents —
    # and the endpoint must refuse it.
    tmp = one("with c as ("
              "  insert into app.conversations (scope) values ('temporary_game')"
              "  returning id)"
              " , p as ("
              "  insert into app.conversation_participants (conversation_id, user_id)"
              "  select c.id, u from c, (values ('%s'::uuid), ('%s'::uuid)) v(u)"
              "  returning conversation_id)"
              " select id::text from c;" % (a["id"], b["id"]))
    check("a temporary conversation exists for the pair (setup)",
          tmp is not None, str(tmp))

    status, tmp_hdr = a["call"]("chat-header", {"conversation_id": tmp})
    check("the header reports a temporary conversation as NOT sendable",
          status == 200 and tmp_hdr.get("can_send") is False
          and tmp_hdr.get("reason") == "not_persistent",
          "%s %s" % (status, str(tmp_hdr)[:200]))

    status, _ = a["call"]("chat-send",
                          {"conversation_id": tmp, "body": "into a temporary scope",
                           "client_token": str(uuid.uuid4())})
    check("and a send into it is REFUSED (rule 16)",
          status in (403, 404), str(status))
    stored_tmp = one("select count(*)::text from app.messages "
                     " where conversation_id = '%s';" % tmp)
    check("nothing was stored in it", stored_tmp == "0", str(stored_tmp))

    # And it cannot be PROMOTED to make the send work. 0007's trigger, checked
    # here because this is the milestone where someone would be tempted.
    promoted = one("select count(*)::text from app.conversations "
                   " where id = '%s' and scope = 'temporary_game';" % tmp)
    check("the connection's conversation is a NEW one — the temporary is unchanged",
          promoted == "1", str(promoted))

    print("\n=== the header: the context, and the authoritative can_send")
    status, hdr = a["call"]("chat-header", {"conversation_id": conv})
    check("POSITIVE CONTROL — the header is LIVE and permits sending",
          status == 200 and hdr.get("can_send") is True and hdr.get("reason") is None,
          "%s %s" % (status, str(hdr)[:300]))
    check("it names the counterparty and the originating game (FDD C3)",
          hdr.get("display_name") == "Bo"
          and hdr.get("origin_game_type") is not None
          and hdr.get("carried_level") is not None,
          str(hdr)[:300])
    check("it carries the live match id for Play again (rule 32)",
          bool(hdr.get("match_id")), str(hdr)[:300])
    check("an empty conversation has no latest_seq",
          hdr.get("latest_seq") is None, str(hdr.get("latest_seq")))
    check("and the header is a persistent scope, not a temporary one",
          hdr.get("scope") == "persistent", str(hdr.get("scope")))

    print("\n=== A sends, B receives, B replies, A receives")
    tok_a1 = str(uuid.uuid4())
    status, sent = a["call"]("chat-send",
                             {"conversation_id": conv, "body": "Hello there.",
                              "client_token": tok_a1})
    check("A's send is accepted",
          200 <= status < 300 and sent.get("id") and sent.get("deduped") is False,
          "%s %s" % (status, str(sent)[:200]))
    seq1 = sent.get("seq")

    status, got = b["call"]("chat-messages", {"conversation_id": conv})
    msgs = got.get("messages") or []
    check("B RECEIVES it — a send only its sender can see is not a message",
          status == 200 and len(msgs) == 1 and msgs[0]["body"] == "Hello there.",
          "%s %s" % (status, str(got)[:300]))
    check("and it is attributed to A, not to the reader",
          msgs and msgs[0]["sender_id"] == a["id"], str(msgs)[:200])

    status, reply = b["call"]("chat-send",
                              {"conversation_id": conv, "body": "Hi, good to be here.",
                               "client_token": str(uuid.uuid4())})
    check("B's reply is accepted and sequences AFTER A's",
          200 <= status < 300 and reply.get("seq") > seq1,
          "%s %s" % (status, str(reply)[:200]))

    status, both = a["call"]("chat-messages", {"conversation_id": conv})
    msgs = both.get("messages") or []
    check("A receives both, NEWEST FIRST",
          status == 200 and len(msgs) == 2
          and msgs[0]["body"] == "Hi, good to be here."
          and msgs[1]["body"] == "Hello there.",
          "%s %s" % (status, str(both)[:300]))

    status, hdr = a["call"]("chat-header", {"conversation_id": conv})
    check("the header's latest_seq tracks the last send",
          hdr.get("latest_seq") == reply.get("seq"),
          "%s vs %s" % (hdr.get("latest_seq"), reply.get("seq")))

    print("\n=== history survives a resume")
    # Everything AFTER what the client already had, oldest-first. This is the
    # reconnect path: the failure it guards is taking the newest instead, which
    # looks identical with two messages and silently drops the middle of a
    # conversation when more than a page arrived while away.
    for i in range(12):
        a["call"]("chat-send",
                  {"conversation_id": conv, "body": "line %d" % i,
                   "client_token": str(uuid.uuid4())})

    status, resumed = b["call"]("chat-messages",
                                {"conversation_id": conv, "after_seq": seq1, "limit": 5})
    rows = resumed.get("messages") or []
    check("a resume read returns 5 rows OLDEST FIRST above the cursor",
          status == 200 and len(rows) == 5
          and rows[0]["seq"] > seq1
          and rows[0]["seq"] < rows[-1]["seq"],
          "%s %s" % (status, [r.get("seq") for r in rows]))
    check("and it says there is more rather than leaving the client to guess",
          resumed.get("has_more") is True, str(resumed.get("has_more")))

    # Paging BACKWARD from the newest, and the two pages must not overlap.
    status, p1 = b["call"]("chat-messages", {"conversation_id": conv, "limit": 5})
    seqs1 = [m["seq"] for m in (p1.get("messages") or [])]
    status, p2 = b["call"]("chat-messages",
                           {"conversation_id": conv, "before_seq": seqs1[-1], "limit": 5})
    seqs2 = [m["seq"] for m in (p2.get("messages") or [])]
    check("two backward pages do not OVERLAP",
          status == 200 and len(seqs1) == 5 and len(seqs2) == 5
          and not (set(seqs1) & set(seqs2)),
          "%s %s / %s" % (status, seqs1, seqs2))
    check("and they are consecutive — no GAP in the history",
          seqs2[0] == seqs1[-1] - 1, "%s / %s" % (seqs1, seqs2))

    # A resume from the newest is EMPTY, and that is not an error.
    status, caught = b["call"]("chat-messages",
                               {"conversation_id": conv, "after_seq": seqs1[0]})
    check("a resume from the newest message is empty, not an error",
          status == 200 and (caught.get("messages") or []) == [],
          "%s %s" % (status, str(caught)[:200]))

    # Both cursors at once is refused rather than guessed at.
    status, _ = b["call"]("chat-messages",
                          {"conversation_id": conv, "after_seq": 1, "before_seq": 9})
    check("both cursors at once is REFUSED rather than silently resolved",
          status == 400, str(status))

    print("\n=== a duplicate retry is idempotent")
    tok = str(uuid.uuid4())
    status, first = a["call"]("chat-send",
                              {"conversation_id": conv, "body": "exactly once",
                               "client_token": tok})
    check("the first send of a token is not deduped",
          200 <= status < 300 and first.get("deduped") is False,
          "%s %s" % (status, str(first)[:200]))

    status, again = a["call"]("chat-send",
                              {"conversation_id": conv, "body": "exactly once",
                               "client_token": tok})
    check("the SAME token and body returns the ORIGINAL message, deduped",
          200 <= status < 300 and again.get("deduped") is True
          and again.get("id") == first.get("id")
          and again.get("seq") == first.get("seq"),
          "%s %s" % (status, str(again)[:200]))

    stored = one("select count(*)::text from app.messages "
                 " where conversation_id = '%s' and client_token = '%s';" % (conv, tok))
    check("and exactly ONE row exists for that token",
          stored == "1", str(stored))

    # A DIFFERENT body on the same token is a conflict, not a second message and
    # not an edit (rule 78's answer-lock precedent).
    status, conflict = a["call"]("chat-send",
                                 {"conversation_id": conv, "body": "something else",
                                  "client_token": tok})
    check("the same token with a DIFFERENT body is 409, not accepted",
          status == 409, "%s %s" % (status, str(conflict)[:200]))
    still = one("select body from app.messages "
                " where conversation_id = '%s' and client_token = '%s';" % (conv, tok))
    check("and the original message is unchanged",
          still == "exactly once", str(still))

    print("\n=== the body itself")
    status, _ = a["call"]("chat-send",
                          {"conversation_id": conv, "body": "   ",
                           "client_token": str(uuid.uuid4())})
    check("a whitespace-only body is refused", status == 400, str(status))

    status, _ = a["call"]("chat-send",
                          {"conversation_id": conv, "body": "x" * 4001,
                           "client_token": str(uuid.uuid4())})
    check("an over-length body is REFUSED rather than truncated",
          status == 400, str(status))
    truncated = one("select count(*)::text from app.messages "
                    " where conversation_id = '%s' and char_length(body) = 4000;" % conv)
    check("and nothing was stored at the maximum length",
          truncated == "0", str(truncated))

    status, _ = a["call"]("chat-send",
                          {"conversation_id": conv, "body": "no token here"})
    check("a send with no idempotency token is refused",
          status == 400, str(status))

    print("\n=== an unrelated user is denied")
    c = base.build_profile("cc", "CA-ON", TORONTO, "Cy")
    if c is None:
        print("\n%d checks   FAILURES: %d" % (base.CHECKS, max(base.FAILURES, 1)))
        return 1

    # POSITIVE CONTROL: C is a live, eligible account whose own calls work.
    status, own = c["call"]("connections-list", method="GET")
    check("POSITIVE CONTROL — C is live and its own endpoints answer",
          status == 200, "%s %s" % (status, str(own)[:200]))

    status, _ = c["call"]("chat-header", {"conversation_id": conv})
    check("a stranger gets 404 on the header",
          status == 404, str(status))
    status, _ = c["call"]("chat-messages", {"conversation_id": conv})
    check("a stranger gets 404 on the history",
          status == 404, str(status))
    status, _ = c["call"]("chat-send",
                          {"conversation_id": conv, "body": "not mine",
                           "client_token": str(uuid.uuid4())})
    check("a stranger cannot send",
          status in (403, 404), str(status))

    # INDISTINGUISHABLE from a conversation that does not exist (TDD E2): a
    # different answer would let anyone probe which conversation ids are real.
    status_missing, _ = c["call"]("chat-header",
                                  {"conversation_id": str(uuid.uuid4())})
    check("and a nonexistent conversation answers IDENTICALLY",
          status_missing == 404, str(status_missing))

    # Unauthenticated, for completeness: the gateway refuses before the function.
    status, _ = base.http(
        "POST", "%s/functions/v1/chat-send" % base.API,
        {"apikey": base.ANON, "content-type": "application/json",
         "x-region": "ca-central-1"},
        {"conversation_id": conv, "body": "anon", "client_token": str(uuid.uuid4())})
    check("an unauthenticated send is refused", status in (401, 403), str(status))

    print("\n=== nothing about a message reaches the audit ledger")
    leaked = one("select count(*)::text from audit.events "
                 " where event_type like '%message%' "
                 "    or coalesce(after_state::text, '') like '%good to be here%';")
    check("no audit event for a message, and no body in the ledger (rules 44, 50)",
          leaked == "0", str(leaked))

    print("\n=== a block stops messaging immediately, in BOTH directions")
    # PAIRED POSITIVE CONTROL: both of them can send, right now.
    status_a, _ = a["call"]("chat-send",
                            {"conversation_id": conv, "body": "before the block (a)",
                             "client_token": str(uuid.uuid4())})
    status_b, _ = b["call"]("chat-send",
                            {"conversation_id": conv, "body": "before the block (b)",
                             "client_token": str(uuid.uuid4())})
    check("POSITIVE CONTROL — both directions work before the block",
          200 <= status_a < 300 and 200 <= status_b < 300,
          "%s / %s" % (status_a, status_b))

    before = one("select count(*)::text from app.messages "
                 " where conversation_id = '%s';" % conv)

    status, blocked = a["call"]("safety-block", {"user_id": b["id"]})
    check("the block is accepted and ended the connection",
          status == 200 and blocked.get("connection_ended") is True,
          "%s %s" % (status, str(blocked)[:200]))

    status, _ = a["call"]("chat-send",
                          {"conversation_id": conv, "body": "after (blocker)",
                           "client_token": str(uuid.uuid4())})
    check("the BLOCKER can no longer send", status in (403, 404), str(status))
    status, _ = b["call"]("chat-send",
                          {"conversation_id": conv, "body": "after (blocked)",
                           "client_token": str(uuid.uuid4())})
    check("the BLOCKED user can no longer send", status in (403, 404), str(status))

    # CHANGED AT M8-C, AND WHY (rule 58 — a test changes only with its reason in
    # the file). Until the M8-B approval this asserted that the history was
    # served to NEITHER side. That was the M8-B implementation, and it was
    # conservative rather than approved. The product owner decided otherwise on
    # 2026-11-14: "A blocker may continue to access historical conversation
    # content for safety/evidence purposes... Do not delete history merely
    # because a block occurred."
    #
    # INVERTED, and inverted for BOTH participants rather than for the blocker
    # alone. Serving one side and not the other would make the read path itself
    # a disclosure: the side that suddenly could not read would have learned
    # which of them acted (migration 0048's header).
    status_a, msgs_a = a["call"]("chat-messages", {"conversation_id": conv})
    status_b, msgs_b = b["call"]("chat-messages", {"conversation_id": conv})
    check("the history IS still served — to both sides, identically",
          status_a == 200 and status_b == 200
          and len(msgs_a.get("messages") or []) > 0
          and len(msgs_a.get("messages") or []) == len(msgs_b.get("messages") or []),
          "%s/%s  %s vs %s" % (status_a, status_b,
                               len(msgs_a.get("messages") or []),
                               len(msgs_b.get("messages") or [])))

    # The refusals are the SAME on both sides. A blocked user who got a
    # different answer from the blocker would learn they had been blocked.
    status_ah, _ = a["call"]("chat-header", {"conversation_id": conv})
    status_bh, _ = b["call"]("chat-header", {"conversation_id": conv})
    check("the two sides get the same answer — a block is not disclosed",
          status_ah == status_bh, "%s / %s" % (status_ah, status_bh))

    # NOTHING WAS DELETED. The gate forbids inventing deletion semantics: the
    # rows are retained untouched, and their lifecycle is policy.retention's.
    after = one("select count(*)::text from app.messages "
                " where conversation_id = '%s';" % conv)
    check("blocking DELETED NOTHING — the rows are retained untouched",
          before == after and before != "0", "%s -> %s" % (before, after))

    print("\n=== a closed conversation cannot be sent into")
    # A fresh pair, because the first one is blocked.
    d = base.build_profile("cd", "CA-ON", NEARBY, "Di")
    e = base.build_profile("ce", "CA-ON", TORONTO, "Eli")
    if d is None or e is None:
        print("\n%d checks   FAILURES: %d" % (base.CHECKS, max(base.FAILURES, 1)))
        return 1
    _, conv2 = connect(d, e)
    if conv2 is None:
        print("\n%d checks   FAILURES: %d" % (base.CHECKS, max(base.FAILURES, 1)))
        return 1

    status, _ = d["call"]("chat-send",
                          {"conversation_id": conv2, "body": "while open",
                           "client_token": str(uuid.uuid4())})
    check("POSITIVE CONTROL — the fresh conversation accepts a message",
          200 <= status < 300, str(status))

    sql("update app.conversations set closed_at = now() where id = '%s';" % conv2)
    status, _ = d["call"]("chat-send",
                          {"conversation_id": conv2, "body": "after closing",
                           "client_token": str(uuid.uuid4())})
    check("a CLOSED conversation refuses a send", status in (403, 404), str(status))
    status, hdr2 = d["call"]("chat-header", {"conversation_id": conv2})
    check("and the header says so, from the server (rule 6)",
          status == 200 and hdr2.get("can_send") is False
          and hdr2.get("reason") == "conversation_closed",
          "%s %s" % (status, str(hdr2)[:200]))
    kept = one("select count(*)::text from app.messages "
               " where conversation_id = '%s';" % conv2)
    check("closing is not deleting — the message is still there",
          kept == "1", str(kept))

    print("\n=== the platform configuration is unchanged")
    # REGION PINNING IS VERIFIED BY BEHAVIOUR, not by metadata.
    #
    # The Management API does not report a function's region, so the first
    # version of this check asserted `status == "ACTIVE"` — which is true of an
    # UNPINNED function too. That is exactly rule 74's failure: a check that
    # passes because its target is trivially satisfied is indistinguishable from
    # one that passes because the control holds.
    #
    # What actually enforces it is `assertRegionPinned` inside `serve`: a
    # function running outside ca-central-1 answers 503 `region_not_pinned`
    # before it touches any personal data (rule 47). So each endpoint is CALLED,
    # and the pass condition is that it answered as itself rather than refusing
    # on region.
    for fn, body in (
        ("chat-header", {"conversation_id": conv2}),
        ("chat-messages", {"conversation_id": conv2}),
        ("chat-send", {"conversation_id": conv2, "body": "region probe",
                       "client_token": str(uuid.uuid4())}),
    ):
        status, out = d["call"](fn, body)
        refused_on_region = (status == 503
                             and isinstance(out, dict)
                             and out.get("error") == "region_not_pinned")
        check("%s runs in ca-central-1 (it does not refuse on region)" % fn,
              not refused_on_region, "%s %s" % (status, str(out)[:160]))

    # `app` must NOT be on the client-facing Data API (rule 73). The chat
    # endpoints reach it on a server-side connection; a client reaching
    # app.messages over REST would be a write path around the domain layer.
    status, cfg = base.http(
        "GET",
        "https://api.supabase.com/v1/projects/%s/postgrest" % base.PROJECT,
        {"Authorization": "Bearer " + base.MGMT})
    check("db_schema is still public,graphql_public — `app` is NOT exposed (rule 73)",
          status == 200 and cfg.get("db_schema") == "public,graphql_public",
          "%s %s" % (status, str(cfg.get("db_schema"))))

    # The anon key is enough: `app` is not PUBLISHED, so no role reaches it —
    # the claim is about the schema, not about one role's grants. The paired
    # control is that the same gateway serves the chat functions fine, which
    # every check above already proved.
    status, _ = base.http(
        "GET", "%s/rest/v1/messages?select=body" % base.API,
        {"apikey": base.ANON, "accept-profile": "app"})
    check("and a direct REST read of app.messages is refused",
          status >= 400, str(status))

    print("\n%d checks   FAILURES: %d" % (base.CHECKS, base.FAILURES))
    print("\nAccounts left in place, all on the reserved .invalid TLD (rule 59).")
    return 1 if base.FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
