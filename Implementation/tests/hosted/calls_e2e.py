"""M8-D hosted — calling, end to end, against the Canadian DEV project.

Real Auth JWTs, the deployed `calls-*` functions, and a REAL LiveKit server: the
tokens this suite receives are presented to an actual SFU and either admitted or
refused by it. Nothing about the provider half is asserted from our own code.

WHAT THIS SUITE IS ARRANGED AROUND. A call is the first thing in this product
where a client holds a live session that the server cannot see into. So the
question running through every section is the same one:

    can anything about the media session make a call permitted,
    or keep one alive, after the domain layer has said no?

The answer has to be no at three separate layers, and each is tested here:

  1. **The domain layer** refuses to produce a grant (§D, §E).
  2. **The token** carries only what the grant said, and is signed, so a client
     cannot widen it — not the room, not the capabilities, not the expiry (§C).
  3. **The provider** enforces that signature, which is checked by presenting
     tampered and expired tokens to the actual server and being refused (§C).

Run:

    set -a; . ./.env; set +a
    python -I tests/hosted/calls_e2e.py

DEV ONLY. Synthetic accounts on the reserved `.invalid` TLD.
"""

import base64
import hashlib
import hmac
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request
import uuid

sys.path.insert(0, "tests/hosted")

import chat_e2e as chat  # noqa: E402
import new_user_match_e2e as base  # noqa: E402

TORONTO = base.TORONTO
NEARBY = base.NEARBY
check = base.check
sql = base.sql
one = chat.one

LK_URL = os.environ.get("LIVEKIT_URL", "")
LK_KEY = os.environ.get("LIVEKIT_API_KEY", "")
LK_SECRET = os.environ.get("LIVEKIT_API_SECRET", "")

# `ws://host:7880` for the SDK, `http://host:7880` for the validate endpoint.
LK_HTTP = LK_URL.replace("ws://", "http://").replace("wss://", "https://")


# ---------------------------------------------------------------- token tools
def decode(token):
    """The token's payload, decoded but NOT verified.

    Decoding a JWT needs no secret — it is base64, not encryption — so this is
    reading what we were handed, not trusting it. Every claim read here is then
    checked against the provider's own verification in §C.
    """
    part = token.split(".")[1]
    part += "=" * (-len(part) % 4)
    return json.loads(base64.urlsafe_b64decode(part))


def resign(payload, secret):
    """Re-encodes a payload and signs it with `secret`.

    Used to forge the tokens §C presents to the real server: one with a changed
    room, one already expired, one signed with the wrong key. A test that only
    ever showed the server a valid token would prove nothing about what it
    refuses.
    """
    def seg(obj):
        return base64.urlsafe_b64encode(
            json.dumps(obj, separators=(",", ":")).encode()
        ).rstrip(b"=").decode()

    signing_input = "%s.%s" % (seg({"alg": "HS256", "typ": "JWT"}), seg(payload))
    sig = hmac.new(
        secret.encode(), signing_input.encode(), hashlib.sha256
    ).digest()
    return "%s.%s" % (
        signing_input,
        base64.urlsafe_b64encode(sig).rstrip(b"=").decode(),
    )


def validate(token):
    """Presents a token to the REAL LiveKit server. 200 means it would admit it."""
    req = urllib.request.Request(
        "%s/rtc/validate?access_token=%s" % (LK_HTTP, token)
    )
    try:
        with urllib.request.urlopen(req, timeout=15) as r:
            return r.status
    except urllib.error.HTTPError as e:
        return e.code
    except Exception:
        return 0


def lk_cli(*args):
    """Runs the vendor's own CLI against the local server, as an admin."""
    try:
        out = subprocess.run(
            [
                "docker", "run", "--rm", "livekit/livekit-cli:latest",
                *args,
                # The host LAN address, which a container on Docker Desktop
                # routes to directly — the same address the emulator uses.
                "--url", LK_HTTP,
                "--api-key", LK_KEY, "--api-secret", LK_SECRET,
            ],
            capture_output=True, text=True, timeout=90,
        )
        # BOTH COALESCED. One of these comes back as None in some
        # subprocess/encoding combinations on Windows, and concatenating it
        # raised a TypeError that the except clause below then reported as a
        # provider failure — a harness bug wearing the costume of a product one.
        return out.returncode, ((out.stdout or "") + (out.stderr or ""))
    except Exception as exc:  # noqa: BLE001
        return 1, str(exc)


def main():
    print("M8-D hosted — calling, end to end")
    print("  run id %s" % base.STAMP)

    if not (LK_URL and LK_KEY and LK_SECRET):
        print("FAIL: LIVEKIT_URL / LIVEKIT_API_KEY / LIVEKIT_API_SECRET are unset.")
        print("      The suite refuses to run without a provider to test against:")
        print("      a calling suite that skipped the provider would be a suite")
        print("      that passes because its target is unreachable (rule 74).")
        return 1

    # THE PROVIDER MUST BE UP BEFORE ANYTHING ELSE. Every refusal below is
    # measured against a server that admits a good token; if the server were
    # simply down, all of them would pass.
    reachable = validate("deliberately-not-a-token") == 401
    if not check("the LiveKit server is reachable and refuses a junk token",
                 reachable, "validate did not answer 401"):
        print("\n%d checks   FAILURES: %d" % (base.CHECKS, max(base.FAILURES, 1)))
        return 1

    # ================================================================ A. positive
    print("\n=== A. a connection, a call, and two people in one room")
    a = base.build_profile("ka", "CA-ON", NEARBY, "Ada")
    b = base.build_profile("kb", "CA-ON", TORONTO, "Bo")
    if a is None or b is None:
        print("\n%d checks   FAILURES: %d" % (base.CHECKS, max(base.FAILURES, 1)))
        return 1

    session, conv = chat.connect(a, b)
    if conv is None:
        print("\n%d checks   FAILURES: %d" % (base.CHECKS, max(base.FAILURES, 1)))
        return 1

    conn = one("select id from app.connections where conversation_id = '%s';" % conv)
    check("the pair has a live connection", conn is not None, str(conn))

    status, started = a["call"]("calls-start",
                                {"connection_id": conn, "medium": "voice"})
    check("A places a voice call",
          status == 201 and started.get("state") == "ringing",
          "%s %s" % (status, str(started)[:200]))
    call_id = started.get("call_id")
    join_a = started.get("join") or {}
    check("and is handed a join grant with a token and a media key",
          bool(join_a.get("token")) and bool(join_a.get("e2ee_key")),
          str(sorted(join_a.keys())))
    check("A is the initiator and is not told to wait for themselves",
          started.get("is_initiator") is True and started.get("reused") is False,
          str(started)[:200])

    # THE TOKEN IS REAL. Not "a token-shaped string" — the actual server would
    # admit it.
    check("the SERVER-MINTED token is accepted by the real LiveKit server",
          validate(join_a["token"]) == 200,
          "validate returned %s" % validate(join_a["token"]))

    status, inc = b["call"]("calls-incoming", method="POST")
    ring = (inc or {}).get("call")
    check("B's phone rings, with A named",
          status == 200 and ring and ring.get("call_id") == call_id
          and ring.get("counterparty_name") == "Ada",
          "%s %s" % (status, str(inc)[:200]))

    status, inc_a = a["call"]("calls-incoming", method="POST")
    check("and A is NOT rung by their own call",
          status == 200 and (inc_a or {}).get("call") is None, str(inc_a)[:160])

    status, accepted = b["call"]("calls-accept", {"call_id": call_id})
    join_b = (accepted or {}).get("join") or {}
    check("B accepts and the server says connected",
          status == 200 and accepted.get("state") == "connected"
          and bool(join_b.get("token")),
          "%s %s" % (status, str(accepted)[:200]))
    check("B's token is accepted by the real server too",
          validate(join_b.get("token", "")) == 200)

    pa, pb = decode(join_a["token"]), decode(join_b["token"])
    check("both are admitted to the SAME room",
          pa["video"]["room"] == pb["video"]["room"], str(pa["video"]["room"]))
    check("under DIFFERENT identities, which are opaque ids and not names",
          pa["sub"] != pb["sub"]
          and "Ada" not in join_a["token"]
          and "Bo" not in join_b["token"],
          "%s / %s" % (pa["sub"], pb["sub"]))
    check("and both hold the SAME media key, which E2EE requires",
          join_a.get("e2ee_key") == join_b.get("e2ee_key"))

    # ================================================================ B. the grant
    print("\n=== B. what the token is allowed to do")
    v = pa["video"]
    check("it grants joining ONE named room and nothing else",
          v.get("roomJoin") is True and isinstance(v.get("room"), str)
          and v["room"].startswith("c_"), str(v.get("room")))
    check("RECORDING IS REFUSED BY THE GRANT — a client cannot start an egress",
          v.get("roomRecord") is False, str(v.get("roomRecord")))
    check("no room administration, creation or listing",
          v.get("roomAdmin") is False and v.get("roomCreate") is False
          and v.get("roomList") is False and v.get("ingressAdmin") is False)
    check("no data channel — an unlogged side channel nothing needs",
          v.get("canPublishData") is False)
    check("a VOICE call may publish a microphone and NOTHING else",
          v.get("canPublishSources") == ["microphone"],
          str(v.get("canPublishSources")))
    check("screen share is not publishable",
          "screen_share" not in (v.get("canPublishSources") or []))
    ttl = pa["exp"] - pa["nbf"]
    check("and it is short-lived (<= 10 minutes), not a standing invitation",
          0 < ttl <= 610, "ttl %ss" % ttl)

    # The paired half: a VIDEO call's grant differs, so the restriction above is
    # the medium being enforced rather than a constant.
    status, vid = a["call"]("calls-start",
                            {"connection_id": conn, "medium": "video"})
    check("a second start on a live call returns the SAME call (reused)",
          status == 200 and vid.get("call_id") == call_id
          and vid.get("reused") is True,
          "%s %s" % (status, str(vid)[:200]))
    check("and its medium is still the LIVE call's, not the second caller's",
          vid.get("medium") == "voice", str(vid.get("medium")))

    # ================================================================ C. the provider enforces it
    print("\n=== C. the provider refuses what it should")
    good = join_a["token"]
    forged = dict(pa)
    forged["video"] = dict(pa["video"])
    forged["video"]["room"] = "c_" + uuid.uuid4().hex

    # A TAMPERED ROOM IS THE REAL "cannot join another room" TEST. The room is a
    # SIGNED CLAIM inside the token, not a parameter of the join — so the only
    # way a client could reach another room is by changing the claim, and that
    # is what is attempted here against the actual server.
    check("A TOKEN EDITED TO NAME ANOTHER ROOM IS REFUSED",
          validate(resign(forged, LK_SECRET + "x")) == 401)
    tampered = good.split(".")
    tampered[1] = base64.urlsafe_b64encode(
        json.dumps(forged, separators=(",", ":")).encode()
    ).rstrip(b"=").decode()
    check("and so is the original token with its room claim swapped in place",
          validate(".".join(tampered)) == 401)

    expired = dict(pa)
    expired["exp"] = int(time.time()) - 60
    expired["nbf"] = int(time.time()) - 3600
    check("AN EXPIRED TOKEN IS REFUSED, correctly signed or not",
          validate(resign(expired, LK_SECRET)) == 401)

    widened = dict(pa)
    widened["video"] = dict(pa["video"])
    widened["video"]["roomRecord"] = True
    check("a token edited to grant RECORDING is refused",
          validate(resign(widened, "not-the-signing-key")) == 401)

    # PAIRED: re-signing an UNCHANGED payload with the real key still works, so
    # the three refusals above are about the content and the expiry rather than
    # about `resign` producing something malformed.
    check("PAIRED CONTROL — an unmodified payload re-signed with the real key is accepted",
          validate(resign(pa, LK_SECRET)) == 200)

    # ================================================================ D. authorization
    print("\n=== D. who may not call")
    c = base.build_profile("kc", "CA-ON", TORONTO, "Cy")
    if c is not None:
        status, _ = c["call"]("calls-start",
                              {"connection_id": conn, "medium": "voice"})
        check("an unrelated user gets 404 for somebody else's connection",
              status == 404, str(status))
        status, _ = c["call"]("calls-status", {"call_id": call_id})
        check("and 404 for a call they are not in",
              status == 404, str(status))
        status, _ = c["call"]("calls-token", {"call_id": call_id})
        check("and cannot mint a token for it",
              status == 404, str(status))
        status, _ = c["call"]("calls-accept", {"call_id": call_id})
        check("and cannot answer it",
              status in (403, 404), str(status))

    status, _ = a["call"]("calls-start",
                          {"connection_id": str(uuid.uuid4()), "medium": "voice"})
    check("a connection that does not exist reads the same as one that is not yours",
          status == 404, str(status))

    status, _ = a["call"]("calls-start", {"connection_id": conn, "medium": "telepathy"})
    check("an unknown medium is refused at the boundary", status == 400, str(status))

    # AN INELIGIBLE COUNTERPARTY. Rule 63: an account that is not age eligible is
    # inert, and that includes being called.
    sql("update app.users set age_eligibility_state = 'additional_required' "
        "where id = '%s';" % b["id"])
    status, _ = a["call"]("calls-token", {"call_id": call_id})
    check("a token is NOT re-minted while the counterparty is ineligible",
          status == 403, str(status))
    status, inc2 = b["call"]("calls-incoming", method="POST")
    check("and an ineligible account is not served its own incoming calls",
          status == 403, str(status))
    sql("update app.users set age_eligibility_state = 'eligible' "
        "where id = '%s';" % b["id"])

    status, regrant = a["call"]("calls-token", {"call_id": call_id})
    check("PAIRED CONTROL — with eligibility restored, a token is minted again",
          status == 200 and bool((regrant.get("join") or {}).get("token")),
          "%s %s" % (status, str(regrant)[:160]))

    # ================================================================ E. reconnect
    print("\n=== E. reconnect asks again rather than reusing")
    fresh = (regrant.get("join") or {}).get("token")
    check("the re-grant is a DIFFERENT token", fresh != good)
    check("and the real server accepts it", validate(fresh) == 200)
    check("for the SAME room — a reconnect rejoins, it does not relocate",
          decode(fresh)["video"]["room"] == pa["video"]["room"])

    # ================================================================ F. the ending
    print("\n=== F. ending a call leaves everything else alone")
    status, ended = a["call"]("calls-end", {"call_id": call_id})
    check("A ends the call and it reads as completed",
          status == 200 and ended.get("state") == "ended"
          and ended.get("end_reason") == "completed",
          "%s %s" % (status, str(ended)[:200]))

    status, again = a["call"]("calls-end", {"call_id": call_id})
    check("a second end returns the first outcome rather than failing",
          status == 200 and again.get("end_reason") == "completed", str(again)[:160])

    status, _ = a["call"]("calls-token", {"call_id": call_id})
    check("AN ENDED CALL CAN NEVER BE JOINED AGAIN — no further token is issued",
          status == 409, str(status))

    status, hdr = a["call"]("chat-header", {"conversation_id": conv})
    check("the conversation is untouched and still sendable",
          status == 200 and hdr.get("can_send") is True,
          "%s %s" % (status, str(hdr)[:200]))
    status, sent = a["call"]("chat-send", {
        "conversation_id": conv,
        "body": "That was a good call.",
        "client_token": str(uuid.uuid4()),
    })
    check("and a message still sends after the call",
          status == 201, "%s %s" % (status, str(sent)[:160]))
    ended_conn = one("select coalesce(ended_at::text, 'live') from app.connections "
                     "where id = '%s';" % conn)
    check("the connection is still live", ended_conn == "live", str(ended_conn))

    # ================================================================ G. the block
    print("\n=== G. a block takes a call down and keeps it down")
    d = base.build_profile("kd", "CA-ON", NEARBY, "Di")
    e = base.build_profile("ke", "CA-ON", TORONTO, "Eli")
    if d is not None and e is not None:
        _, conv2 = chat.connect(d, e)
        conn2 = one("select id from app.connections where conversation_id = '%s';" % conv2)

        status, c2 = d["call"]("calls-start",
                               {"connection_id": conn2, "medium": "video"})
        call2 = c2.get("call_id")
        check("PAIRED CONTROL — the second pair can call before the block",
              status == 201 and bool(call2), "%s %s" % (status, str(c2)[:160]))
        e["call"]("calls-accept", {"call_id": call2})

        v2 = decode((c2.get("join") or {})["token"])["video"]
        check("a VIDEO call may publish a camera as well as a microphone",
              sorted(v2.get("canPublishSources") or []) == ["camera", "microphone"],
              str(v2.get("canPublishSources")))

        status, _ = e["call"]("safety-block", {"user_id": d["id"]})
        check("E blocks D", status in (200, 201), str(status))

        state2 = one("select state::text || '|' || coalesce(end_reason::text, 'none') "
                     "|| '|' || coalesce(ended_by::text, 'nobody') || '|' "
                     "|| coalesce(e2ee_key, 'cleared') as s from app.calls "
                     "where id = '%s';" % call2)
        check("THE LIVE CALL IS ENDED, with the collapsed reason, NO actor and no key",
              state2 == "ended|unavailable|nobody|cleared", str(state2))

        # BOTH SIDES SEE THE SAME THING. A single differing field would be the
        # side channel that tells the blocked user which of them acted.
        sd, se = d["call"]("calls-status", {"call_id": call2}), \
            e["call"]("calls-status", {"call_id": call2})
        strip = lambda r: {k: v for k, v in (r[1] or {}).items()  # noqa: E731
                           if k in ("state", "end_reason", "medium")}
        check("the blocker and the blocked user read IDENTICAL call status",
              sd[0] == se[0] == 200 and strip(sd) == strip(se),
              "%s vs %s" % (strip(sd), strip(se)))

        status, _ = d["call"]("calls-token", {"call_id": call2})
        check("the blocked user cannot re-mint a token", status == 409, str(status))
        status, _ = e["call"]("calls-token", {"call_id": call2})
        check("and neither can the blocker", status == 409, str(status))
        status, _ = d["call"]("calls-start",
                              {"connection_id": conn2, "medium": "voice"})
        check("and no new call can be placed, in either direction",
              status in (403, 404), str(status))
        status, _ = e["call"]("calls-start",
                              {"connection_id": conn2, "medium": "voice"})
        check("  (the blocker too)", status in (403, 404), str(status))

    # ================================================================ H. no artefact
    print("\n=== H. nothing was recorded, because there is nowhere to record to")
    cols = one("select count(*)::text from information_schema.columns "
               "where table_schema = 'app' and table_name = 'calls' "
               "and column_name ~* '(record|transcri|egress|media_url|stream|caption)';")
    check("app.calls has no recording, transcript or egress column", cols == "0", str(cols))

    tabs = one("select count(*)::text from information_schema.tables "
               "where table_schema in ('app','policy') "
               "and table_name ~* '(recording|transcript|egress|call_media)';")
    check("and no such table exists anywhere", tabs == "0", str(tabs))

    audit = one("select count(*)::text from audit.events where event_type ~* 'call';")
    check("no call reached the APPEND-ONLY audit ledger, which could never forget it",
          audit == "0", str(audit))

    # AND THE PROVIDER AGREES. Asked of the actual server rather than inferred
    # from our own code: if an egress had been started, it would be listed here.
    # ASKED OF THE ACTUAL SERVER, not inferred from our own code: if an egress
    # had been started, it would be listed here.
    #
    # The first version of this check passed when the CLI could not reach the
    # server (`listed or rc != 0`), which is precisely the failure rule 74 is
    # about — a check that passes because its target is unreachable is
    # indistinguishable from one that passes because the answer was right. The
    # CLI reachability is therefore its own assertion, and the egress assertion
    # depends on it.
    rc, out = lk_cli("room", "list")
    cli_ok = rc == 0
    check("the provider's own admin API is reachable, so the next check means something",
          cli_ok, "rc=%s out=%s" % (rc, out.strip()[:200]))

    if cli_ok:
        check("no room from this run is still open — a room never outlives its call",
              pa["video"]["room"] not in out, out.strip()[:200])

        rc, out = lk_cli("egress", "list")
        # TWO ACCEPTABLE ANSWERS, and the check names which one it got rather
        # than treating them as the same thing:
        #
        #   * an EMPTY list — the service is there and nothing was recorded;
        #   * "egress not connected" — this deployment has NO egress service at
        #     all, which is stronger, and is what a single-node development
        #     server without Redis reports.
        #
        # Either proves nothing was recorded. Conflating them would hide the day
        # the service appears, which is exactly the change this gate exists to
        # notice.
        absent = "not connected" in out
        has_ids = any(m in out for m in ("EgressID", "EGRESS ID", "RoomComposite"))
        check("THE LIVEKIT SERVER ITSELF REPORTS NO EGRESS, active or recorded",
              not has_ids, "rc=%s out=%s" % (rc, out.strip()[:300]))
        print("     (%s)" % ("the egress service is not connected at all"
                             if absent else "the egress list is empty"))

    print("\n%d checks   FAILURES: %d" % (base.CHECKS, base.FAILURES))
    print("NOT SHOWN HERE: two devices exchanging audio and video. That is")
    print("tests/hosted/calls_device.sh, which needs a real screen and a camera.")
    return 1 if base.FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
