#!/usr/bin/env bash
# rollback_recovery_container.sh — run the recovery gate where psql exists.
#
# `rollback_recovery.sh` needs psql, pg_dump and pg_restore against an empty
# database. A developer machine often has none of them, and the honest report
# of that is "not run" — never a pass, and never a product failure either
# (rule 58: a gate that could not run is not a gate that was met).
#
# So it runs in a throwaway postgres container with the repository mounted
# read-only. Nothing is written into the repository, nothing persists after it,
# and no other container is touched — the image is pulled by tag and the
# container is named for this gate alone.
#
#   bash tests/ci/rollback_recovery_container.sh
set -u

# A Windows path for the Docker daemon, and MSYS_NO_PATHCONV so the shell does
# not rewrite the target side of the mount into one — which produced an empty
# Target and a container that would not start.
REPO=$(cd "$(dirname "$0")/../.." && { pwd -W 2>/dev/null || pwd; })
NAME=twinnin-rollback-gate
FAILURES=0

docker rm -f "$NAME" >/dev/null 2>&1
MSYS_NO_PATHCONV=1 docker run -d --name "$NAME" -e POSTGRES_PASSWORD=postgres \
  --mount "type=bind,source=$REPO,target=/repo,readonly" postgres:15 >/dev/null || {
    echo "FAIL: the gate's own container would not start"; exit 1; }

for _ in $(seq 1 60); do
  docker exec "$NAME" pg_isready -U postgres >/dev/null 2>&1 && break
  sleep 1
done

MSYS_NO_PATHCONV=1 docker exec -u postgres -w /repo "$NAME" \
  bash tests/ci/rollback_recovery.sh || FAILURES=1

docker rm -f "$NAME" >/dev/null 2>&1

echo
if [ "$FAILURES" -eq 0 ]; then
  echo "ROLLBACK/RECOVERY GATE PASSED (in container)"
else
  echo "ROLLBACK/RECOVERY GATE FAILED"
fi
exit "$FAILURES"
