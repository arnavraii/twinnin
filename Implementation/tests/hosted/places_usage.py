#!/usr/bin/env python3
"""places_usage.py — actual Places (New) request counts from Cloud Monitoring.

    GCP_TOKEN=$(gcloud auth print-access-token) python -I tests/hosted/places_usage.py [hours]

Reads `serviceruntime.googleapis.com/api/request_count` for `places.googleapis.com`,
summed over the window and grouped by METHOD and RESPONSE CODE CLASS. This is Google's own
count of what reached it — the thing a bill is computed from — rather than our tally of what
we meant to send.

The token is a one-hour user credential read from the environment and never printed.
"""

import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timedelta, timezone

PROJECT = "twinnin-513703"


def main(argv):
    hours = int(argv[0]) if argv else 6
    end = datetime.now(timezone.utc)
    start = end - timedelta(hours=hours)
    params = {
        "filter": 'metric.type="serviceruntime.googleapis.com/api/request_count" '
                  'AND resource.type="consumed_api" '
                  'AND resource.labels.service="places.googleapis.com"',
        "interval.startTime": start.isoformat().replace("+00:00", "Z"),
        "interval.endTime": end.isoformat().replace("+00:00", "Z"),
        "aggregation.alignmentPeriod": "%ds" % (hours * 3600),
        "aggregation.perSeriesAligner": "ALIGN_SUM",
        "aggregation.crossSeriesReducer": "REDUCE_SUM",
        "aggregation.groupByFields": ["resource.labels.method",
                                      "metric.labels.response_code_class"],
    }
    query = urllib.parse.urlencode(params, doseq=True)
    req = urllib.request.Request(
        "https://monitoring.googleapis.com/v3/projects/%s/timeSeries?%s" % (PROJECT, query),
        headers={"Authorization": "Bearer " + os.environ["GCP_TOKEN"]},
    )
    try:
        with urllib.request.urlopen(req) as r:
            out = json.loads(r.read())
    except urllib.error.HTTPError as e:
        print("http %s %s" % (e.code, e.read()[:300]))
        return 1

    rows = []
    for ts in out.get("timeSeries", []):
        method = ts["resource"]["labels"].get("method", "?").split(".")[-1]
        code = ts["metric"]["labels"].get("response_code_class", "?")
        total = sum(int(p["value"].get("int64Value", 0)) for p in ts.get("points", []))
        rows.append((method, code, total))
    print("window: last %d h, ending %s" % (hours, end.strftime("%Y-%m-%d %H:%M UTC")))
    for method, code, total in sorted(rows):
        print("  %-28s %-4s %d" % (method, code, total))
    print("  %-28s %-4s %d" % ("TOTAL", "", sum(r[2] for r in rows)))
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
