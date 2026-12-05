#!/usr/bin/env python3
"""guessme_e2e.py -- Guess Me, two real users, against the hosted Canadian DEV project.

`tests/sql/220_guess_me_subject.sql` proves the subject model against a local
PostgreSQL by calling the domain functions directly. That is a proof of the rules
and NOT a hosted pass (rule 60): it never crosses the gateway, never presents a JWT
and never sees a response body. This script plays the game the way the client does
-- one authenticated HTTP call per step, as two separate synthetic accounts -- and
checks what each of them is actually SENT.

What it evidences (M7 G3 decisions 1, 2 and the privacy requirement):

  * the server assigns the round's subject; the two participants receive opposite
    roles for the same round, and neither request carries anything that could choose;
  * the role is stable across retries of the same round;
  * the role ALTERNATES across rounds;
  * before the authoritative reveal, neither participant receives anything about the
    other -- not the option, not whether they have answered. The predictor's view of
    the round is compared byte for byte before and after the subject answers;
  * after it, both receive both keys, and the keys mean what the role says they mean;
  * an identical answer retry is idempotent and a different one is refused.

Every negative here is paired with a positive control (rule 74): "the predictor is
sent nothing about the subject" would pass trivially against an endpoint that sent
nothing to anybody, so the same endpoint is shown returning both keys once the
server releases them.

It creates no users. It plays as the existing synthetic accounts on the reserved
`.invalid` TLD (rule 59) and leaves the session it played closed.

Exit status is the number of failed checks, capped at 1. An unreachable endpoint is
a failure, never a pass.

    set -a; . ./.env; set +a
    python -I tests/hosted/guessme_e2e.py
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

# The DEV guard, before anything is called. This script changes hosted state.
if PROJECT not in API:
    print("refusing to run: SUPABASE_URL is not the DEV project")
    sys.exit(1)

FAILURES = 0
CHECKS = 0
# Calls the residency guard refused (503 `region_not_pinned`, rule 47). REPORTED, never
# hidden: the guard refusing to process personal data outside ca-central-1 is the control
# working, and it was first seen in the wild during the Would You Rather capture. A
# refused call did nothing -- the guard is the function's first act -- so it is retried,
# and the assertion on the eventual response decides. It is counted here so that an
# availability problem cannot disappear into a passing run.
RESIDENCY_REFUSALS = 0


def check(name, ok, detail=""):
    global FAILURES, CHECKS
    CHECKS += 1
    if not ok:
        FAILURES += 1
    print(("PASS  " if ok else "FAIL  ") + name + (("   " + detail) if detail and not ok else ""))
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
    """Set-up and read-back only. The GAME is never played through this."""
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
    """A real token from the hosted auth service, the way the device gets one."""
    _, link = http(
        "POST", f"{API}/auth/v1/admin/generate_link",
        {"apikey": SERVICE, "authorization": f"Bearer {SERVICE}"},
        {"type": "magiclink", "email": email},
    )
    _, verified = http(
        "POST", f"{API}/auth/v1/verify", {"apikey": ANON},
        {"type": "magiclink", "email": email, "token": link.get("email_otp", "")},
    )
    return verified.get("access_token", "")


def caller(tok):
    def call(name, body=None):
        global RESIDENCY_REFUSALS
        for _ in range(5):
            # `x-region` is the client contract (app/lib/config/environment.dart): every
            # call that touches personal data names the Canadian region, and the server
            # guard fails closed when the instance is anywhere else.
            status, out = http(
                "POST", f"{API}/functions/v1/{name}",
                {"apikey": ANON, "authorization": f"Bearer {tok}",
                 "x-region": "ca-central-1"}, body or {},
            )
            if status == 503 and out.get("error") == "region_not_pinned":
                RESIDENCY_REFUSALS += 1
                time.sleep(2)
                continue
            break
        return status, out
    return call


alice = caller(token(ALICE))
bob = caller(token(BOB))

print("Guess Me -- hosted two-user flow")
print()

# ---------------------------------------------------------------- a clean table
sql("update app.game_sessions set status='abandoned' where status='active'")
sql("update app.game_invitations set status='withdrawn', responded_at=now() "
    "where status='pending'")

status, listed = alice("matches-list")
match = next((m for m in listed.get("matches", []) if m.get("display_name") == "Bob"), None)
if not check("positive control: the caller has a live match to play in",
             status == 200 and match is not None, f"{status} {listed}"):
    sys.exit(1)

# ---------------------------------------------------------------- invite -> session
status, invited = alice("games-invite", {"match_id": match["id"], "game_type": "guess_me"})
check("an invitation to Guess Me is created", status == 201, f"{status} {invited}")

# A hostile client names a subject. There is no such parameter, so it is not that the
# server refuses it -- it never reads it. Proven below by the role being what the
# stored round says, for a session whose invitation carried the attempt.
_, state = bob("games-state")
pending = [i for i in state.get("invitations", []) if i.get("is_invitee")]
status, accepted = bob("games-invitation-respond",
                       {"invitation_id": pending[0]["id"] if pending else "", "accept": True})
check("the invitee accepts and a session exists", status in (200, 201), f"{status} {accepted}")

_, state = alice("games-state")
session = next((s for s in state.get("sessions", []) if s.get("game_type") == "guess_me"), None)
if not check("the session is Guess Me, and starts at Icebreaker (rule 15)",
             session is not None and session.get("intensity_level") == "icebreaker",
             str(state)):
    sys.exit(1)
sid = session["id"]

check("alice is ready", alice("games-ready", {"session_id": sid})[0] == 200)
check("bob is ready", bob("games-ready", {"session_id": sid})[0] == 200)


def round_for(call, extra=None):
    body = {"session_id": sid}
    body.update(extra or {})
    return call("games-round", body)


def reveal_for(call, index):
    return call("games-reveal", {"session_id": sid, "round_index": index})


def answer(call, index, key):
    return call("games-answer", {"session_id": sid, "round_index": index, "option_key": key})


ROLES = {"subject", "predictor"}
subjects = []      # who was the subject, round by round, as the participants were told


def play(label, subject_key, prediction_key, hostile=False):
    """One whole round. Returns nothing; every claim is a check."""
    print()
    print(f"-- {label}")

    # The first caller builds the round. A hostile body tries to be the subject, to pick
    # the role and to name the subject outright; the response must be what the stored
    # round says, whatever was sent.
    extra = None
    if hostile:
        extra = {"role": "subject", "subject": True, "subject_user_id": match["counterparty_id"]}
    sa, ra = round_for(alice, extra)
    sb, rb = round_for(bob)
    if not check("both participants are served the round",
                 sa == 200 and sb == 200, f"{sa} {ra} / {sb} {rb}"):
        return
    index = ra["round_index"]

    check("it is the same round, the same source and the same version for both",
          rb["round_index"] == index and ra["source_id"] == rb["source_id"]
          and ra["source_version"] == rb["source_version"])
    check("each is told a role, and the two roles are opposite",
          {ra.get("role"), rb.get("role")} == ROLES, f"{ra.get('role')} / {rb.get('role')}")
    check("the options are TEXT, with a label for every key (full option parity)",
          len(ra["options"]) == 2
          and all(o.get("option_key") and (o.get("label") or "").strip() for o in ra["options"])
          and [o["option_key"] for o in ra["options"]] == [o["option_key"] for o in rb["options"]],
          str(ra["options"]))

    stored = sql(f"select subject_user_id::text s from app.game_rounds "
                 f"where session_id='{sid}' and round_index={index}")[0]["s"]
    alice_is_subject = ra.get("role") == "subject"
    check("the role each was told is the subject the server STORED on the round",
          (stored == match["counterparty_id"]) == (not alice_is_subject) and stored is not None)
    if hostile:
        check("a request body naming a subject changes nothing: the stored subject decides",
              (ra.get("role") == "subject") == (stored != match["counterparty_id"]))
    subjects.append("alice" if alice_is_subject else "bob")

    # Retry, reconnect, resume: the same round and the same role, every time.
    again = [round_for(alice)[1], round_for(bob)[1], round_for(alice)[1]]
    check("a retried request returns the same round and never reassigns the role",
          again[0].get("role") == ra["role"] and again[1].get("role") == rb["role"]
          and again[2].get("role") == ra["role"]
          and all(r.get("round_index") == index for r in again))

    subject, predictor = (alice, bob) if alice_is_subject else (bob, alice)

    # ---- before anyone has answered
    _, before_round = round_for(predictor)
    _, before_reveal = reveal_for(predictor, index)
    _, before_state = predictor("games-state")
    check("before any answer, the reveal is closed and carries no key at all",
          before_reveal.get("revealed") is False
          and before_reveal.get("own_option_key") is None
          and before_reveal.get("other_option_key") is None, str(before_reveal))

    # ---- the subject answers; the predictor must not be able to tell
    s1, a1 = answer(subject, index, subject_key)
    check("the subject's truthful answer is accepted, and nothing is revealed by it",
          s1 == 200 and a1.get("accepted") is True and a1.get("revealed") is False,
          f"{s1} {a1}")

    _, after_round = round_for(predictor)
    _, after_reveal = reveal_for(predictor, index)
    _, after_state = predictor("games-state")
    check("the predictor's round is byte-identical before and after the subject answers",
          json.dumps(before_round, sort_keys=True) == json.dumps(after_round, sort_keys=True))
    check("the predictor's reveal is byte-identical before and after the subject answers",
          json.dumps(before_reveal, sort_keys=True) == json.dumps(after_reveal, sort_keys=True))
    check("the predictor's lobby state is byte-identical before and after the subject answers",
          json.dumps(before_state, sort_keys=True) == json.dumps(after_state, sort_keys=True))
    leaked = json.dumps([after_round, after_reveal, after_state])
    check("nothing the predictor is sent carries a timestamp or a progress field",
          not any(w in leaked for w in ("answered", "_at\"", "progress", "pending", "accura")))

    _, subject_waiting = reveal_for(subject, index)
    check("the waiting subject sees only its own key and nothing of a prediction",
          subject_waiting.get("revealed") is False
          and subject_waiting.get("own_option_key") == subject_key
          and subject_waiting.get("other_option_key") is None, str(subject_waiting))

    # ---- an answer locks on commit
    s_same, r_same = answer(subject, index, subject_key)
    other_key = "b" if subject_key == "a" else "a"
    s_diff, r_diff = answer(subject, index, other_key)
    check("an identical answer retry is idempotent", s_same == 200 and r_same.get("accepted") is True,
          f"{s_same} {r_same}")
    check("a DIFFERENT answer after commit is refused (409), and reveals nothing",
          s_diff == 409 and "option" not in json.dumps(r_diff).replace("invalid_option", ""),
          f"{s_diff} {r_diff}")

    # ---- the prediction completes the round
    s2, a2 = answer(predictor, index, prediction_key)
    check("the prediction is accepted and the server releases the reveal",
          s2 == 200 and a2.get("accepted") is True and a2.get("revealed") is True, f"{s2} {a2}")

    _, rs = reveal_for(subject, index)
    _, rp = reveal_for(predictor, index)
    # The positive control for every "carries no key" above: the same endpoint, the same
    # callers, and now both keys are there.
    check("positive control: after the reveal BOTH participants receive BOTH keys",
          rs.get("revealed") is True and rp.get("revealed") is True
          and rs.get("own_option_key") == subject_key
          and rs.get("other_option_key") == prediction_key
          and rp.get("own_option_key") == prediction_key
          and rp.get("other_option_key") == subject_key, f"{rs} / {rp}")
    check("the reveal names the same role the round did, for each participant",
          rs.get("role") == "subject" and rp.get("role") == "predictor")
    check("the reveal carries no verdict: accuracy is derived from the two keys and the role",
          set(rs.keys()) == {"revealed", "role", "own_option_key", "other_option_key"}
          and set(rp.keys()) == set(rs.keys()), str(sorted(rs.keys())))

    accurate = prediction_key == subject_key
    truthful = rs["own_option_key"] if rs.get("role") == "subject" else rs["other_option_key"]
    guessed = rp["own_option_key"] if rp.get("role") == "predictor" else rp["other_option_key"]
    check(f"prediction == the subject's truthful key is {accurate}, read from either chair",
          (truthful == guessed) == accurate
          and truthful == subject_key and guessed == prediction_key)

    prov = sql(f"select u.user_id::text uid, u.provenance::text p from app.game_answer_provenance u "
               f"where u.session_id='{sid}' and u.round_index={index}")
    by_user = {row["uid"]: row["p"] for row in prov}
    check("provenance: the subject's key is an own answer and the predictor's is a prediction",
          len(by_user) == 2 and by_user.get(stored) == "own_answer"
          and sorted(by_user.values()) == ["own_answer", "prediction"], str(by_user))


play("round 1: an accurate guess", "a", "a", hostile=True)
play("round 2: a different guess", "b", "a")
play("round 3: the roles come back round", "a", "b")
play("round 4", "b", "b")

print()
print("-- across the session")
check("the subject alternates every round, so both participants hold both roles",
      len(subjects) == 4 and all(subjects[i] != subjects[i + 1] for i in range(3))
      and set(subjects) == {"alice", "bob"}, str(subjects))

rounds = sql(f"select count(*) n, count(subject_user_id) s, count(distinct subject_user_id) d "
             f"from app.game_rounds where session_id='{sid}'")[0]
check("every stored round has a subject, and exactly two people held it",
      rounds["n"] == 4 and rounds["s"] == 4 and rounds["d"] == 2, str(rounds))

status, summary = alice("chemistry-summary", {"session_id": sid})
dims = summary.get("dimensions", [])
check("D-M4-12 is open: four played rounds still present every dimension as unavailable",
      status == 200 and len(dims) > 0
      and all(d.get("presentation") == "unavailable" for d in dims), f"{status} {summary}")
check("and no dimension carries a value, a band or a numeral",
      all(d.get("value") is None and d.get("band_key") is None for d in dims), str(dims))

status, done = alice("games-complete", {"session_id": sid})
check("the session completes", status == 200 and done.get("status") == "complete"
      and done.get("rounds_played") == 4, f"{status} {done}")

print()
print(f"{CHECKS} checks   FAILURES: {FAILURES}   "
      f"residency refusals retried: {RESIDENCY_REFUSALS}")
sys.exit(1 if FAILURES else 0)
