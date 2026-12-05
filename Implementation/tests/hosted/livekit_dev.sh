#!/usr/bin/env bash
# livekit_dev.sh — start or stop the self-hosted DEV LiveKit server.
#
# WHY THIS FILE EXISTS. The container is to be stopped and removed when a
# calling test is not actually running (product owner, 2026-11-15), which means
# it gets recreated often — and the exact invocation was previously only in a
# shell history. A dev server whose configuration lives in somebody's terminal
# is a dev server that comes back slightly different each time.
#
# WHAT IT IS, AND IS NOT. A local Apache-2.0 LiveKit server with the key pair
# LiveKit publishes in its own documentation. It is NOT a LiveKit account, NOT
# Scale, and NOT region-pinned. Nothing observed through it is evidence about
# LiveKit Cloud's residency, retention, telemetry or subprocessors, and the ten
# contractual questions stay open regardless of how well it behaves.
# `_shared/livekit.ts` refuses to sign with this key pair when TWINNIN_ENV is
# production, so this cannot quietly become a production configuration.
#
#   ./tests/hosted/livekit_dev.sh up     # start it
#   ./tests/hosted/livekit_dev.sh down   # stop and remove it
#   ./tests/hosted/livekit_dev.sh state  # is it up, and on which address
#
# --node-ip matters for a PHYSICAL DEVICE. The SFU advertises the address it
# gives out in ICE candidates; left to itself inside Docker it advertises one
# only the host can route to, so a handset on the same Wi-Fi signals fine and
# then never gets media. It is pinned to the LAN address the server already
# hands clients in LIVEKIT_URL, so both are the same answer by construction.
# `set -e` because the harness integrity gate requires a failure here to BE a
# failure: a script that starts no server and exits 0 is how a calling run
# ends up testing nothing and reporting success.
set -eu
cd "$(dirname "$0")/../.."
set -a; . ./.env; set +a

NAME=twinnin-livekit-dev
IMAGE=livekit/livekit-server:v1.13.11
HOST=$(printf '%s' "$LIVEKIT_URL" | sed -E 's#^wss?://##; s#:[0-9]+$##')

case "${1:-state}" in
  up)
    docker rm -f "$NAME" >/dev/null 2>&1 || true
    docker run -d --name "$NAME" \
      -p 7880:7880 -p 7881:7881 -p 7882:7882/udp \
      "$IMAGE" --dev --bind 0.0.0.0 --node-ip "$HOST" >/dev/null || exit 1
    printf 'up — %s (node-ip %s)\n' "$LIVEKIT_URL" "$HOST"
    # Reachability is its own assertion (rule 74): a calling test that runs
    # against an unreachable SFU fails in ways that look like product defects.
    # READINESS PROBE (M11-F, 2026-11-19). This was a fixed `sleep 4` and one curl
    # whose result was printed, never checked. On 2026-11-19 a device run began
    # before the SFU answered on the LAN address the device uses; the app showed
    # "We could not connect" and every later assertion failed as if calling were
    # broken. Now LiveKit must answer /rtc/validate on THAT address within 30 s
    # (any HTTP status is LiveKit answering; 000 is nobody) or `up` FAILS.
    code=000
    for _ in $(seq 1 30); do
      code=$(curl -s -o /dev/null -m 2 -w '%{http_code}' "http://$HOST:7880/rtc/validate" || true)
      [ "$code" != "000" ] && break
      sleep 1
    done
    if [ "$code" = "000" ]; then
      echo "  NOT READY — /rtc/validate on $HOST:7880 did not answer within 30 s"
      exit 1
    fi
    echo "  ready — /rtc/validate answered HTTP $code on $HOST:7880"
    ;;
  down)
    if docker rm -f "$NAME" >/dev/null 2>&1; then echo "down"; else echo "down (was not running)"; fi
    ;;
  state)
    if docker ps --format '{{.Names}}' | grep -qx "$NAME"; then
      echo "up — $LIVEKIT_URL"
    else
      echo "down"
    fi
    ;;
  *) echo "usage: livekit_dev.sh up|down|state"; exit 2 ;;
esac
