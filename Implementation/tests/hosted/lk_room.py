"""Asks the LiveKit server what is actually happening in a room (M8-D).

The vendor CLI's participant list is one line per person — "probe-user (ACTIVE)
tracks: 1" — which cannot answer the questions the device run has to answer:
WHICH tracks, of which kind, and muted or not. This reads the same server's
admin API directly and prints a compact, assertable summary:

    participants=2 audio=1 video=2 muted=0
    ada                 audio:live video:live
    bo                  video:live

That is what makes the two-way claim measurable rather than photographed: the
SFU is the thing that would know whether the other person can hear you, and the
mute assertion is read back from it instead of from a dimmed button.

    python -I tests/hosted/lk_room.py <room>            # summary + per-participant
    python -I tests/hosted/lk_room.py <room> --json     # the raw rows

DEV ONLY. The admin token is minted here from the DEV key pair and lives for 60
seconds; it is never printed (rule 50).
"""

import base64
import hashlib
import hmac
import json
import os
import sys
import time
import urllib.error
import urllib.request

URL = os.environ.get("LIVEKIT_URL", "").replace("ws://", "http://").replace(
    "wss://", "https://"
)
KEY = os.environ.get("LIVEKIT_API_KEY", "")
SECRET = os.environ.get("LIVEKIT_API_SECRET", "")

def kind_of(track):
    """The track kind, lower-cased, from either protobuf JSON encoding.

    LiveKit's Twirp endpoint returns `type` as the enum NAME ("VIDEO") when it
    encodes to JSON, and as the ordinal (0 = AUDIO, 1 = VIDEO, 2 = DATA) in the
    canonical proto3 encoding. Both are handled, because an instrument that
    silently counted zero tracks would make every media assertion in the device
    run pass by reporting nothing — found exactly that way, against a room that
    demonstrably had a video track in it.
    """
    raw = track.get("type")
    if isinstance(raw, int):
        return {0: "audio", 1: "video", 2: "data"}.get(raw, str(raw))
    return str(raw).lower()


def admin_token(room):
    """An admin grant for ONE room, for sixty seconds.

    Deliberately narrow even though this is a test harness: a read-everything
    token lying around in a repository is the habit that ends up in a product.
    """
    now = int(time.time())
    payload = {
        "iss": KEY,
        "sub": "harness",
        "jti": "harness-%d" % now,
        "nbf": now - 5,
        "exp": now + 60,
        "video": {"room": room, "roomAdmin": True},
    }

    def seg(obj):
        return base64.urlsafe_b64encode(
            json.dumps(obj, separators=(",", ":")).encode()
        ).rstrip(b"=").decode()

    signing_input = "%s.%s" % (seg({"alg": "HS256", "typ": "JWT"}), seg(payload))
    sig = hmac.new(SECRET.encode(), signing_input.encode(), hashlib.sha256).digest()
    return "%s.%s" % (
        signing_input,
        base64.urlsafe_b64encode(sig).rstrip(b"=").decode(),
    )


def participants(room):
    req = urllib.request.Request(
        "%s/twirp/livekit.RoomService/ListParticipants" % URL,
        data=json.dumps({"room": room}).encode(),
        headers={
            "Authorization": "Bearer %s" % admin_token(room),
            "Content-Type": "application/json",
        },
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=20) as r:
        return json.loads(r.read().decode()).get("participants", []) or []


def main():
    if len(sys.argv) < 2:
        print("usage: lk_room.py <room> [--json]")
        return 2
    if not (URL and KEY and SECRET):
        print("LIVEKIT_URL / LIVEKIT_API_KEY / LIVEKIT_API_SECRET are unset")
        return 2

    room = sys.argv[1]
    try:
        people = participants(room)
    except urllib.error.HTTPError as e:
        print("participants=0 audio=0 video=0 muted=0")
        print("  (the server refused: %s %s)" % (e.code, e.read().decode()[:120]))
        return 1
    except Exception as exc:  # noqa: BLE001
        print("participants=0 audio=0 video=0 muted=0")
        print("  (%s)" % exc)
        return 1

    if "--json" in sys.argv:
        print(json.dumps(people, indent=2)[:4000])
        return 0

    audio = video = muted = 0
    lines = []
    for p in people:
        parts = []
        for t in p.get("tracks", []) or []:
            kind = kind_of(t)
            is_muted = bool(t.get("muted"))
            if kind == "audio":
                audio += 1
            if kind == "video":
                video += 1
            if is_muted:
                muted += 1
            parts.append("%s:%s" % (kind, "muted" if is_muted else "live"))
        lines.append("  %-38s %s" % (p.get("identity", "?"), " ".join(parts) or "(no tracks)"))

    print("participants=%d audio=%d video=%d muted=%d" % (len(people), audio, video, muted))
    for ln in lines:
        print(ln)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
