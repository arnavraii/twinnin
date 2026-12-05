#!/usr/bin/env python3
"""m11h_partner.py — the COUNTERPARTY's half of the m11h emulator journey, through the deployed functions.

    TWINNIN_DEVICE_PARTNER=<email> python -I tests/hosted/m11h_partner.py enter <game>
    TWINNIN_DEVICE_PARTNER=<email> python -I tests/hosted/m11h_partner.py accept
    TWINNIN_DEVICE_PARTNER=<email> python -I tests/hosted/m11h_partner.py leave

Plays as the synthetic partner with a token the auth service issued (review_token.py's method). Prints only the
server's `state` (and nothing that is a credential, rule 50). DEV only; synthetic `.invalid` accounts (rule 59).
"""
import json
import os
import subprocess
import sys
import urllib.request

API = os.environ["SUPABASE_URL"].rstrip("/")
ANON = os.environ["SUPABASE_ANON_KEY"]


def token() -> str:
    env = dict(os.environ, REVIEW_EMAIL=os.environ["TWINNIN_DEVICE_PARTNER"])
    out = subprocess.run([sys.executable, "-I", "tests/hosted/review_token.py"], env=env,
                         capture_output=True, text=True, check=True).stdout.split()
    return out[0]


def call(tok: str, body: dict) -> dict:
    req = urllib.request.Request(API + "/functions/v1/games-now", data=json.dumps(body).encode(), method="POST")
    for k, v in {"apikey": ANON, "authorization": "Bearer " + tok, "content-type": "application/json",
                 "x-region": "ca-central-1"}.items():
        req.add_header(k, v)
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read().decode() or "{}")


def main() -> int:
    tok = token()
    action = sys.argv[1]
    if action == "enter":
        out = call(tok, {"action": "enter", "game_type": sys.argv[2]})
    elif action == "accept":
        st = call(tok, {"action": "status"})
        if not st.get("pairing_id"):
            print("no-pairing")
            return 1
        call(tok, {"action": "respond", "pairing_id": st["pairing_id"], "accept": True})
        out = call(tok, {"action": "status"})
    elif action == "leave":
        out = call(tok, {"action": "leave"})
    else:
        print("unknown action")
        return 2
    print(out.get("state", "none"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
