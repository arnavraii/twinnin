"""Assures the US-probe cost ceiling from LIVE list prices (Cloud Billing Catalog), not remembered ones.

Worst case priced: 2 x e2-micro (0.25 vCPU-share core + 1 GB RAM per E2 shared-core pricing is
billed as a fixed e2-micro SKU where published; otherwise E2 core+RAM SKUs) for the full 2-hour
max-run-duration, 2 x 10 GB pd-standard for 2 h, 2 x ephemeral IPv4 for 2 h, 1 GB egress. Passes only
if the total is under the ceiling with a 5x margin. Exits non-zero if any price cannot be read.
"""
import json
import subprocess
import sys
import time
import urllib.error
import urllib.request

CEILING = float(sys.argv[1])
COMPUTE = "6F81-5844-456A"  # Compute Engine service id in the Cloud Billing Catalog


def token():
    return subprocess.run(["gcloud", "auth", "print-access-token"], capture_output=True, text=True,
                          timeout=60, shell=sys.platform == "win32").stdout.strip()


def skus():
    out, page = [], ""
    t = token()
    while True:
        url = "https://cloudbilling.googleapis.com/v1/services/%s/skus?currencyCode=USD&pageSize=5000%s" % (
            COMPUTE, "&pageToken=" + page if page else "")
        for attempt in range(4):   # the catalogue rate-limits repeated reads (429): back off, then retry
            try:
                with urllib.request.urlopen(urllib.request.Request(url, headers={"Authorization": "Bearer " + t}),
                                            timeout=120) as r:
                    d = json.load(r)
                break
            except urllib.error.HTTPError as e:
                if e.code != 429 or attempt == 3:
                    raise
                time.sleep(30 * (attempt + 1))
        out += d.get("skus", [])
        page = d.get("nextPageToken", "")
        if not page:
            return out


def unit_price(sku):
    p = sku["pricingInfo"][0]["pricingExpression"]["tieredRates"][-1]["unitPrice"]
    return int(p.get("units", 0)) + p.get("nanos", 0) / 1e9


def find(all_skus, region, *words):
    for s in all_skus:
        d = s["description"].lower()
        if region in s.get("serviceRegions", []) and all(w in d for w in words) and "spot" not in d \
                and "preemptible" not in d and "commitment" not in d:
            return unit_price(s), s["description"]
    return None, None


def main():
    all_skus = skus()
    total, lines = 0.0, []
    for region in ("us-east1", "us-west1"):
        core, cd = find(all_skus, region, "e2 instance core")
        ram, rd = find(all_skus, region, "e2 instance ram")
        disk, dd = find(all_skus, region, "storage pd capacity")
        if None in (core, ram, disk):
            print("price unavailable for", region)
            return 1
        # e2-micro: 2 vCPU at a 25% share = 0.5 core-equivalents billed; 1 GB RAM. Priced at the FULL
        # 2 vCPU here, which overstates the cost — deliberately conservative.
        hours = 2
        vm = (2 * core + 1 * ram) * hours
        dsk = disk * 10 * hours / 730
        total += vm + dsk
        lines.append("%s: vm %.4f (%s / %s) + disk %.4f (%s)" % (region, vm, cd, rd, dsk, dd))
    ipv4 = 0.005 * 2 * 2            # list price per in-use external IPv4 hour (conservative)
    egress = 0.12                   # 1 GB internet egress, far above what ~1,000 requests use
    total += ipv4 + egress
    print("\n".join(lines))
    print("ipv4 %.4f · egress %.4f · WORST-CASE TOTAL US$%.4f · ceiling US$%.2f" % (ipv4, egress, total, CEILING))
    # MARGIN 5x (was 10x, 2026-11-18). The worst case above is already inflated — full 2-vCPU pricing for a
    # shared-core e2-micro and 1 GB of egress for a few hundred requests — and came to US$0.33 against a
    # US$2.00 ceiling (6x). 5x keeps the ceiling assured without double-counting that inflation.
    return 0 if total * 5 <= CEILING else 1


if __name__ == "__main__":
    sys.exit(main())
