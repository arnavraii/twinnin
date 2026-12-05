#!/usr/bin/env python3
"""places_quota.py — reads and sets the DEV Places (New) per-minute quotas.

    GCP_TOKEN=$(gcloud auth print-access-token) python -I tests/hosted/places_quota.py list
    GCP_TOKEN=$(gcloud auth print-access-token) python -I tests/hosted/places_quota.py set

Uses the Service Usage consumer-quota API, because the Cloud Quotas CLI is a beta component
that cannot be installed non-interactively here. A consumer override can only LOWER a limit
below Google's default, which is exactly what a DEV cap is for.

**The caps are what stops a loop from becoming a bill.** The billing alert does not: Google
budget alerts notify and never stop spending.

The access token is a one-hour user credential read from the environment and never printed.
DEV project only.
"""

import json
import os
import sys
import urllib.error
import urllib.request

PROJECT = "twinnin-513703"
BASE = ("https://serviceusage.googleapis.com/v1beta1/projects/%s/services/"
        "places.googleapis.com" % PROJECT)

# CONSERVATIVE DEV CAPS, per minute, per project. Matched to methods by a substring of the
# metric name, so a renamed metric shows up as "no match" rather than silently uncapped.
CAPS = {
    "searchtext": 60,
    "getplace": 120,
    "getphotomedia": 60,
    # EVERY METHOD WE NEVER CALL IS CAPPED AT ZERO. The key has no application restriction
    # a Supabase function can satisfy, so if it leaks, these are what a thief would reach
    # for — autocomplete's default is 12,000 a minute.
    "autocompleteplaces": 0,
    "searchnearby": 0,
    "lookupmedia": 0,
    "searchmedia": 0,
    "lookupreviewposts": 0,
    "searchreviewposts": 0,
    "lookupusercontentsummary": 0,
}


def call(method, url, body=None):
    req = urllib.request.Request(
        url,
        data=None if body is None else json.dumps(body).encode(),
        method=method,
        headers={
            "Authorization": "Bearer " + os.environ["GCP_TOKEN"],
            "Content-Type": "application/json",
            "X-Goog-User-Project": PROJECT,
        },
    )
    try:
        with urllib.request.urlopen(req) as r:
            return r.status, json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read() or b"{}")


def metrics():
    status, out = call("GET", BASE + "/consumerQuotaMetrics?view=FULL")
    if status != 200:
        print("http %s: %s" % (status, json.dumps(out)[:400]))
        return []
    return out.get("metrics", [])


def per_minute_limits():
    for m in metrics():
        for lim in m.get("consumerQuotaLimits", []):
            if lim.get("unit", "").endswith("/min/{project}"):
                yield m, lim


def main(argv):
    mode = argv[0] if argv else "list"
    found = {}
    for m, lim in per_minute_limits():
        name = m.get("metric", "")
        buckets = lim.get("quotaBuckets", [])
        effective = buckets[0].get("effectiveLimit") if buckets else None
        default = buckets[0].get("defaultLimit") if buckets else None
        print("%-70s effective=%s default=%s" % (name, effective, default))
        key = next((k for k in CAPS if k in name.lower().replace("_", "").replace("/", "")), None)
        if key:
            found[key] = lim

    if mode != "set":
        return 0

    rc = 0
    for key, cap in CAPS.items():
        lim = found.get(key)
        if lim is None:
            print("NO MATCH for %s — not capped, check the metric names above" % key)
            rc = 1
            continue
        status, out = call(
            "POST",
            "https://serviceusage.googleapis.com/v1beta1/%s/consumerOverrides?force=true" % lim["name"],
            {"overrideValue": str(cap)},
        )
        print("cap %-14s -> %d/min: http %s %s" % (key, cap, status,
                                                    "" if status == 200 else json.dumps(out)[:300]))
        if status != 200:
            rc = 1
    return rc


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
