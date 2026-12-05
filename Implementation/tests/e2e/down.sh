#!/usr/bin/env bash
# down.sh — tear the local end-to-end stack down.
#
# Separate from up.sh so that a run can be inspected after it finishes, and so
# that a failed run leaves its logs rather than cleaning away the evidence.
set -uo pipefail

RUNTIME="${E2E_RUNTIME_DIR:-${TMPDIR:-/tmp}/twinnin-e2e}"

for c in twinnin-e2e-gotrue twinnin-e2e-rest twinnin-e2e-pg \
         twinnin-e2e-fn-age-eligibility-status twinnin-e2e-fn-age-eligibility-submit \
         twinnin-e2e-fn-discovery-feed twinnin-e2e-fn-discovery-decide \
         twinnin-e2e-fn-matches-list twinnin-e2e-fn-preferences-update; do
  docker rm -f "$c" >/dev/null 2>&1
done

if [ -f "$RUNTIME/gateway.pid" ]; then
  kill "$(cat "$RUNTIME/gateway.pid")" >/dev/null 2>&1
  rm -f "$RUNTIME/gateway.pid"
fi

# The generated credentials go with the stack they belonged to. They are
# throwaway by construction, but leaving a key file behind on a development
# machine is a habit worth not forming.
rm -f "$RUNTIME/env.sh"

# Teardown deliberately tolerates a container that is already gone — removing
# something twice is not an error. What it must NOT tolerate is a container that
# is still running, because the next run would then reuse a dirty environment
# and report results from it. So the end state is verified rather than assumed:
# this is the error handling, in place of `set -e`, which would abort on the
# first already-absent container and leave the rest standing.
SURVIVORS=$(docker ps -a --format '{{.Names}}' 2>/dev/null | grep -c '^twinnin-e2e-')
if [ "${SURVIVORS:-0}" -ne 0 ]; then
  echo "FAIL: $SURVIVORS stack container(s) survived teardown:"
  docker ps -a --format '{{.Names}}' | grep '^twinnin-e2e-' | sed 's/^/  /'
  echo "The next run would inherit them. Remove them before re-running."
  exit 1
fi

echo "stack down"
