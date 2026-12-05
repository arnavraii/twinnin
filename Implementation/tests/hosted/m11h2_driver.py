#!/usr/bin/env python3
"""m11h2_driver.py — the server-side half of the m11h2 emulator journey (product owner decisions, 2026-11-26).

The emulator holds the DEVICE user; the PARTNER acts only through the deployed functions, signed in as themselves
(review_token.py's method). The device user's own token is used ONLY to set up a session's first two rounds, so the
device journey starts at the round that completes a level; every decision the journey tests is taken on the device.

    TWINNIN_DEVICE_PARTNER=<email> DEVICE_EMAIL=<email> python -I tests/hosted/m11h2_driver.py <action> [arg]

Actions print one value (an id, a state or a reaction), never a credential (rule 50). DEV only; synthetic `.invalid`
accounts (rule 59).
"""
import json
import os
import subprocess
import sys
import urllib.error
import urllib.request

API = os.environ["SUPABASE_URL"].rstrip("/")
ANON = os.environ["SUPABASE_ANON_KEY"]


def token(email: str) -> str:
    env = dict(os.environ, REVIEW_EMAIL=email)
    out = subprocess.run([sys.executable, "-I", "tests/hosted/review_token.py"], env=env,
                         capture_output=True, text=True, check=True).stdout.split()
    return out[0]


def call(tok: str, fn: str, body: dict):
    req = urllib.request.Request(API + "/functions/v1/" + fn, data=json.dumps(body).encode(), method="POST")
    for k, v in {"apikey": ANON, "authorization": "Bearer " + tok, "content-type": "application/json",
                 "x-region": "ca-central-1"}.items():
        req.add_header(k, v)
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return r.status, json.loads(r.read().decode() or "{}")
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read().decode() or "{}")


def partner() -> str:
    return token(os.environ["TWINNIN_DEVICE_PARTNER"])


def device() -> str:
    return token(os.environ["DEVICE_EMAIL"])


def session_of(tok: str):
    _, st = call(tok, "games-state", {})
    sessions = st.get("sessions") or []
    return sessions[0] if sessions else None


def answer(tok: str, session: str, last: bool):
    _, rnd = call(tok, "games-round", {"session_id": session})
    # Red Flag, Green Flag answers with its two fixed keys, not per-prompt options (red_green_flag_stage.dart).
    keys = [o.get("option_key") for o in (rnd.get("options") or [])] or ["red_flag", "green_flag"]
    status, _ = call(tok, "games-answer", {"session_id": session, "round_index": rnd.get("round_index"),
                                           "option_key": keys[-1] if last else keys[0]})
    return status, rnd.get("round_index")


def main() -> int:
    action = sys.argv[1]
    arg = sys.argv[2] if len(sys.argv) > 2 else None
    p = partner()
    if action == "setup_session":
        d = device()
        for t in (p, d):
            call(t, "account-settings", {"comfort": "flirty"})
        existing = session_of(p)
        if existing:  # a re-run against the same pair continues its session rather than failing on a second one
            session = existing["id"]
        else:
            _, ml = call(p, "matches-list", {})
            match = (ml.get("matches") or [{}])[0].get("id")
            _, inv = call(p, "games-invite", {"match_id": match, "game_type": "red_green_flag"})
            _, acc = call(d, "games-invitation-respond", {"invitation_id": inv.get("invitation_id"), "accept": True})
            session = acc.get("session_id")
        call(p, "games-ready", {"session_id": session})
        call(d, "games-ready", {"session_id": session})
        for _ in range(2):  # rounds 1-2; the device plays round 3, which completes the level
            answer(p, session, last=True)
            answer(d, session, last=False)
        print(session)
    elif action == "partner_answer":
        s = session_of(p)
        status, idx = answer(p, s["id"], last=True)
        print("%s round=%s" % (status, idx))
    elif action == "partner_reactions":
        s = session_of(p)
        _, st = call(p, "games-reveal", {"session_id": s["id"], "round_index": int(arg)})
        _, out = call(p, "games-reactions", {"action": "list", "session_id": s["id"], "round_index": int(arg)})
        print(out.get("theirs") or "none")
    elif action == "partner_react":
        s = session_of(p)
        idx, reaction = arg.split(":")
        status, _ = call(p, "games-reactions", {"action": "send", "session_id": s["id"], "round_index": int(idx),
                                               "reaction": reaction})
        print(status)
    elif action == "partner_escalate_yes":
        s = session_of(p)
        _, st = call(p, "games-escalation", {"session_id": s["id"], "action": "state"})
        if not st.get("offered"):
            print("not-offered")
            return 1
        status, _ = call(p, "games-escalation", {"session_id": s["id"], "action": "decide",
                                                 "from_level": st["from_level"], "raise": True})
        print(status)
    elif action == "finish":
        # The round the device left open is answered by both through the server, then the session completes —
        # a session cannot complete with a round open (round_still_open), and the next part needs the pair free.
        s = session_of(p)
        if not s:
            print("none")
            return 0
        answer(p, s["id"], last=True)
        answer(device(), s["id"], last=False)
        status, out = call(p, "games-complete", {"session_id": s["id"]})
        print("%s %s" % (status, out.get("status")))
    elif action == "call":
        _, cl = call(p, "connections-list", {})
        conn = (cl.get("connections") or [{}])[0].get("id")
        status, out = call(p, "calls-start", {"connection_id": conn, "medium": "voice"})
        print(out.get("call_id") or "failed-%s" % status)
    elif action == "accept_in_call":
        _, st = call(p, "calls-game", {"action": "state", "call_id": arg})
        inv = st.get("invitation") or {}
        if not inv.get("id") or inv.get("mine"):
            print("no-invitation")
            return 1
        status, out = call(p, "games-invitation-respond", {"invitation_id": inv["id"], "accept": True})
        call(p, "games-ready", {"session_id": out.get("session_id")})
        print(out.get("session_id") or "failed-%s" % status)
    elif action == "end_call":
        status, _ = call(p, "calls-end", {"call_id": arg})
        print(status)
    else:
        print("unknown action")
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
