#!/usr/bin/env python3
"""m7_exit_e2e.py -- the M7 exit gate's two-user lifecycle, for ALL FIVE games.

CR-018 makes M7's exit conjunctive: every one of the five renderers must have a
hosted two-user end-to-end pass, not four of them plus an argument. The existing
hosted suites cover Would You Rather (`game_session_e2e.py`) and Guess Me
(`guessme_e2e.py`) in depth, and those remain the detailed proofs. This one asks
the shorter question of each game in turn, against the hosted Canadian DEV
project, as two separate authenticated accounts:

    invite -> accept -> ready -> round -> both answer -> reveal -> complete

and checks the things that must be true of every game whatever its renderer:

  * a round is constructed only once BOTH participants are ready;
  * both participants receive the same source at the same version -- one round,
    not one each;
  * BEFORE the second answer, the first answerer is sent nothing about the other
    (`revealed` false, no counterparty key). This is the privacy invariant, and
    it is the one a renderer cannot be trusted to enforce for itself;
  * AFTER it, both are sent both keys -- the paired positive control, so that
    "nothing was disclosed" cannot pass by the endpoint disclosing nothing ever
    (rule 74);
  * an identical answer retry is idempotent; a different one is refused;
  * the session completes.

It plays as the existing synthetic accounts on the reserved `.invalid` TLD
(rule 59), creates no users, and leaves every session it opens closed.

Exit status is the number of failed checks, capped at 1. An unreachable endpoint
is a failure, never a pass.

    set -a; . ./.env; set +a
    python -I tests/hosted/m7_exit_e2e.py
"""

import json
import os
import sys
import time
import urllib.error
import urllib.request

API = os.environ["SUPABASE_URL"].rstrip("/")
ANON = os.environ["SUPABASE_ANON_KEY"]
SERVICE = os.environ["SUPABASE_SERVICE_ROLE_KEY"]
MGMT = os.environ["SUPABASE_ACCESS_TOKEN"]
PROJECT = "xzscnstibtjcdgsygqlt"

ALICE = "alice.m7@twinnin-dev.invalid"
BOB = "bob.m7@twinnin-dev.invalid"

GAMES = [
    "chemistry_cards",
    "would_you_rather",
    "who_is_more_likely",
    "guess_me",
    "red_green_flag",
]

if PROJECT not in API:
    print("refusing to run: SUPABASE_URL is not the DEV project")
    sys.exit(1)

FAILURES = 0
CHECKS = 0
RESIDENCY_REFUSALS = 0


def check(name, ok, detail=""):
    global FAILURES, CHECKS
    CHECKS += 1
    if not ok:
        FAILURES += 1
    print(
        ("PASS  " if ok else "FAIL  ")
        + name
        + (("   " + detail) if detail and not ok else "")
    )
    return ok


def http(method, url, headers, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("content-type", "application/json")
    for k, v in headers.items():
        req.add_header(k, v)
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            raw = r.read().decode()
            return r.status, (json.loads(raw) if raw else {})
    except urllib.error.HTTPError as e:
        raw = e.read().decode()
        try:
            return e.code, json.loads(raw)
        except Exception:
            return e.code, {"raw": raw[:300]}


def sql(statement):
    """Set-up and read-back only. No game is ever PLAYED through this."""
    status, out = http(
        "POST",
        f"https://api.supabase.com/v1/projects/{PROJECT}/database/query",
        {"Authorization": "Bearer " + MGMT, "User-Agent": "twinnin-dev/1"},
        {"query": statement},
    )
    if status >= 300:
        print("sql failed:", status, str(out)[:200])
        sys.exit(1)
    return out


def token(email):
    _, link = http(
        "POST",
        f"{API}/auth/v1/admin/generate_link",
        {"apikey": SERVICE, "authorization": f"Bearer {SERVICE}"},
        {"type": "magiclink", "email": email},
    )
    _, verified = http(
        "POST",
        f"{API}/auth/v1/verify",
        {"apikey": ANON},
        {"type": "magiclink", "email": email, "token": link.get("email_otp", "")},
    )
    return verified.get("access_token", ""), (verified.get("user") or {}).get("id", "")


def caller(tok):
    def call(name, body=None):
        global RESIDENCY_REFUSALS
        for _ in range(5):
            status, out = http(
                "POST",
                f"{API}/functions/v1/{name}",
                {
                    "apikey": ANON,
                    "authorization": f"Bearer {tok}",
                    "x-region": "ca-central-1",
                },
                body or {},
            )
            if status == 503 and out.get("error") == "region_not_pinned":
                RESIDENCY_REFUSALS += 1
                time.sleep(2)
                continue
            return status, out
        return 503, {"error": "region_not_pinned"}

    return call


def play(game, alice, bob, match_id):
    """One game, start to finish, as two separate authenticated callers."""
    print(f"\n=== {game}")

    sql(
        "update app.game_sessions set status='abandoned' where status='active'"
    )
    sql(
        "update app.game_invitations set status='withdrawn', responded_at=now() "
        "where status='pending'"
    )

    # 201 for a created invitation, not 200 — the endpoint is correct and the
    # first version of this assertion was not.
    status, out = alice("games-invite", {"match_id": match_id, "game_type": game})
    if not check(
        f"{game}: the invitation is created", status in (200, 201), str(out)[:160]
    ):
        return
    invitation_id = out.get("invitation_id") or out.get("id")

    status, out = bob("games-invitation-respond", {"invitation_id": invitation_id, "accept": True})
    if not check(f"{game}: the invitation is accepted", status == 200, str(out)[:160]):
        return
    session_id = out.get("session_id")

    # A ROUND IS NOT BUILT UNTIL BOTH ARE READY (rule 78). The first ready call
    # must not produce one, and asking for a round at that point must refuse.
    status, out = alice("games-ready", {"session_id": session_id})
    check(f"{game}: one ready is not both ready", status == 200 and out.get("both_ready") is False, str(out)[:160])
    status, out = alice("games-round", {"session_id": session_id})
    check(
        f"{game}: no round is served before both are ready",
        status != 200,
        f"served a round anyway: {str(out)[:160]}",
    )

    status, out = bob("games-ready", {"session_id": session_id})
    check(f"{game}: both ready", status == 200, str(out)[:160])

    status, a_round = alice("games-round", {"session_id": session_id})
    if not check(f"{game}: a round is served once both are ready", status == 200, str(a_round)[:160]):
        return
    status, b_round = bob("games-round", {"session_id": session_id})
    check(f"{game}: the second caller receives the SAME round", status == 200
          and b_round.get("source_id") == a_round.get("source_id")
          and b_round.get("source_version") == a_round.get("source_version")
          and b_round.get("round_index") == a_round.get("round_index"),
          f"{str(a_round)[:80]} vs {str(b_round)[:80]}")

    index = a_round.get("round_index")
    keys = sql(
        "select option_key from app.prompt_option_slots "
        f"where source_id = '{a_round.get('source_id')}' order by slot_index"
    )
    keys = [row["option_key"] for row in keys]
    if not check(f"{game}: the round has option keys to answer with", len(keys) >= 2, str(keys)):
        return

    # Alice answers. She must learn NOTHING about Bob from having answered.
    status, out = alice(
        "games-answer",
        {"session_id": session_id, "round_index": index, "option_key": keys[0]},
    )
    check(f"{game}: the first answer is accepted", status == 200 and out.get("accepted") is True, str(out)[:160])
    check(f"{game}: one answer does not reveal", out.get("revealed") is False, str(out)[:160])

    status, peek = alice("games-reveal", {"session_id": session_id, "round_index": index})
    check(
        f"{game}: before the second answer, the counterparty's key is withheld",
        status == 200 and peek.get("revealed") is False and peek.get("other_option_key") is None,
        str(peek)[:200],
    )

    # IDEMPOTENT RETRY, and a different answer refused.
    status, out = alice(
        "games-answer",
        {"session_id": session_id, "round_index": index, "option_key": keys[0]},
    )
    check(f"{game}: an identical retry is idempotent", status == 200 and out.get("accepted") is True, str(out)[:160])
    status, out = alice(
        "games-answer",
        {"session_id": session_id, "round_index": index, "option_key": keys[1]},
    )
    check(f"{game}: a DIFFERENT answer is refused once committed", status == 409, str(out)[:160])

    # Bob answers, and now both may see both.
    status, out = bob(
        "games-answer",
        {"session_id": session_id, "round_index": index, "option_key": keys[1]},
    )
    check(f"{game}: the second answer is accepted", status == 200 and out.get("accepted") is True, str(out)[:160])
    check(f"{game}: the second answer reveals", out.get("revealed") is True, str(out)[:160])

    # THE PAIRED POSITIVE CONTROL (rule 74). "Nothing was disclosed" is only
    # worth anything if the same endpoint is shown disclosing when it should.
    for who, call in (("the first answerer", alice), ("the second", bob)):
        status, rev = call("games-reveal", {"session_id": session_id, "round_index": index})
        check(
            f"{game}: after both answers, {who} receives both keys",
            status == 200
            and rev.get("revealed") is True
            and rev.get("own_option_key")
            and rev.get("other_option_key"),
            str(rev)[:200],
        )

    status, out = alice("games-complete", {"session_id": session_id})
    check(f"{game}: the session completes", status == 200, str(out)[:160])


def main():
    a_tok, a_id = token(ALICE)
    b_tok, b_id = token(BOB)
    if not a_tok or not b_tok:
        print("could not obtain both tokens")
        return 1
    alice, bob = caller(a_tok), caller(b_tok)

    rows = sql(
        "select id from app.matches where "
        f"(user_lo = least('{a_id}'::uuid,'{b_id}'::uuid) and "
        f" user_hi = greatest('{a_id}'::uuid,'{b_id}'::uuid)) limit 1"
    )
    if not rows:
        print("no match between the two synthetic accounts")
        return 1
    match_id = rows[0]["id"]

    print("M7 exit — the two-user lifecycle, all five games, hosted")
    for game in GAMES:
        play(game, alice, bob, match_id)

    sql("update app.game_sessions set status='abandoned' where status='active'")
    sql(
        "update app.game_invitations set status='withdrawn', responded_at=now() "
        "where status='pending'"
    )

    print(
        f"\n{CHECKS} checks   FAILURES: {FAILURES}   "
        f"residency refusals retried: {RESIDENCY_REFUSALS}"
    )
    return 1 if FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
