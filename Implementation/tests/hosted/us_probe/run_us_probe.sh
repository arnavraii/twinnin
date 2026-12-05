#!/usr/bin/env bash
# run_us_probe.sh — M11-F real US East/West latency, within the approved limits (2026-11-18):
# two e2-micro VMs, us-east1 and us-west1, project twinnin-513703, at most 2 hours, cost ceiling US$2.
#
# HARD LIMITS ENFORCED BY THE PLATFORM, not by this script surviving:
#   --max-run-duration=2h --instance-termination-action=DELETE  (Compute Engine deletes the VM itself)
#   boot disk auto-deletes with the instance; no service account, no API scopes; project SSH keys
#   blocked; nothing listens; results leave through the serial console only.
# PRECONDITIONS (refuses otherwise): gcloud authenticated non-interactively; billing enabled; the
# Compute Engine API already enabled (this script never enables an API); a pricing check below the
# ceiling. Synthetic users are built locally; only their short-lived access tokens go to the VMs.
#
#   bash tests/hosted/us_probe/run_us_probe.sh
set -uo pipefail
cd "$(dirname "$0")/../../.."
PROJECT=twinnin-513703
NAMES=(twinnin-probe-east twinnin-probe-west)
ZONES=(us-east1-b us-west1-b)
CEILING_USD=2.00

fail() { echo "REFUSED: $*"; exit 1; }
timeout 60 gcloud auth print-access-token >/dev/null 2>&1 || fail "gcloud is not authenticated (run: gcloud auth login)"
[ "$(timeout 60 gcloud billing projects describe $PROJECT --format='value(billingEnabled)' 2>/dev/null)" = "True" ] \
  || fail "billing is not confirmed enabled on $PROJECT"
timeout 90 gcloud services list --enabled --project $PROJECT --filter="config.name:compute.googleapis.com" \
  --format="value(config.name)" 2>/dev/null | grep -q compute || fail "the Compute Engine API is not enabled (not enabling it here)"

# Ceiling: 2 VMs x 2 h of e2-micro + boot disks + ephemeral IPv4 + egress, at list price, must be
# under the ceiling with a 5x margin. Prices are read from the Cloud Billing Catalog, not assumed.
python -I tests/hosted/us_probe/price_check.py "$CEILING_USD" || fail "the cost ceiling could not be assured"

set -a; . ./.env; set +a
TOKENS_JSON=$(python -I tests/hosted/us_probe/mint_tokens.py) || fail "could not mint synthetic tokens"
HOST=$(python -I -c "import os,urllib.parse;print(urllib.parse.urlparse(os.environ['SUPABASE_URL']).hostname)")
META=$(cygpath -m "$(mktemp -d)")  # a Windows path: gcloud on Windows cannot read /tmp
printf '%s' "$TOKENS_JSON" > "$META/tokens"; printf '%s' "$HOST" > "$META/host"
printf '%s' "$SUPABASE_PUBLISHABLE_KEY" > "$META/anon"
cleanup() {
  echo "=== cleanup (runs whatever happened)"
  for i in 0 1; do
    timeout 180 gcloud compute instances delete "${NAMES[$i]}" --zone "${ZONES[$i]}" --project $PROJECT --quiet >/dev/null 2>&1
  done
  left=$(timeout 90 gcloud compute instances list --project $PROJECT --filter="name~^twinnin-probe-" --format="value(name)" 2>/dev/null)
  disks=$(timeout 90 gcloud compute disks list --project $PROJECT --filter="name~^twinnin-probe-" --format="value(name)" 2>/dev/null)
  echo "  instances left: ${left:-none} · disks left: ${disks:-none}"
  rm -rf "$META"
}
trap cleanup EXIT

for i in 0 1; do
  timeout 300 gcloud compute instances create "${NAMES[$i]}" --project $PROJECT --zone "${ZONES[$i]}" \
    --machine-type e2-micro --image-family debian-12 --image-project debian-cloud \
    --boot-disk-size 10GB --boot-disk-type pd-standard \
    --max-run-duration 2h --instance-termination-action DELETE \
    --no-service-account --no-scopes \
    --metadata block-project-ssh-keys=true \
    --metadata-from-file startup-script=tests/hosted/us_probe/probe.py,probe-tokens="$META/tokens",probe-host="$META/host",probe-anon="$META/anon" \
    --labels purpose=m11f-latency-probe,owner=twinnin-dev >/dev/null || fail "could not create ${NAMES[$i]}"
  echo "created ${NAMES[$i]} in ${ZONES[$i]} (self-deletes after 2 h at the latest)"
done

mkdir -p hosted-evidence/m11f
for i in 0 1; do
  out=""
  for _ in $(seq 1 60); do
    out=$(timeout 60 gcloud compute instances get-serial-port-output "${NAMES[$i]}" --zone "${ZONES[$i]}" \
          --project $PROJECT 2>/dev/null | sed -n '/===TWINNIN-PROBE-BEGIN===/,/===TWINNIN-PROBE-END===/p' | sed '1d;$d')
    [ -n "$out" ] && break
    sleep 10
  done
  [ -n "$out" ] && printf '%s\n' "$out" > "hosted-evidence/m11f/us-probe-${ZONES[$i]}-$(date +%Y%m%d-%H%M).json"
  echo "${ZONES[$i]}: ${out:-NO RESULT (not measured)}"
done
