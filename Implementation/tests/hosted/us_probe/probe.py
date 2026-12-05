#!/usr/bin/env python3
"""probe.py — runs ON a temporary US VM (startup script). Standard library only.

Measures, from the VM's real network location, the latency of the Twinnin DEV API in ca-central-1:
TCP connect round-trip, then sequential keep-alive requests per endpoint as three synthetic users.
Inputs come from instance metadata: the API host, the publishable key and short-lived synthetic
access tokens (expire within the hour). No service key and no database address ever reach the VM.
Results are written to the serial console between markers; nothing listens for inbound traffic.
"""
import http.client
import json
import socket
import statistics
import time
import urllib.request


def meta(key):
    req = urllib.request.Request(
        "http://metadata.google.internal/computeMetadata/v1/instance/attributes/" + key,
        headers={"Metadata-Flavor": "Google"})
    return urllib.request.urlopen(req, timeout=10).read().decode()


def pct(xs, p):
    xs = sorted(xs)
    return round(xs[min(len(xs) - 1, max(0, int(round(p / 100 * len(xs))) - 1))]) if xs else None


def main():
    host = meta("probe-host")
    anon = meta("probe-anon")
    tokens = json.loads(meta("probe-tokens"))
    zone = urllib.request.urlopen(urllib.request.Request(
        "http://metadata.google.internal/computeMetadata/v1/instance/zone",
        headers={"Metadata-Flavor": "Google"}), timeout=10).read().decode().rsplit("/", 1)[-1]

    rtt = []
    for _ in range(25):
        t0 = time.perf_counter()
        s = socket.create_connection((host, 443), timeout=10)
        rtt.append((time.perf_counter() - t0) * 1000)
        s.close()
        time.sleep(0.2)

    endpoints = [("safety-resources", {}), ("restriction-status", {}), ("connections-list", {}),
                 ("games-state", {}), ("profile-readiness", {}), ("matches-list", {})]
    results = {}
    for fn, body in endpoints:
        lat, codes = [], {}
        for tok in tokens:
            conn = http.client.HTTPSConnection(host, 443, timeout=30)
            for _ in range(15):
                t0 = time.perf_counter()
                try:
                    conn.request("POST", "/functions/v1/" + fn, body=json.dumps(body),
                                 headers={"apikey": anon, "authorization": "Bearer " + tok,
                                          "content-type": "application/json", "x-region": "ca-central-1"})
                    r = conn.getresponse()
                    r.read()
                    st = r.status
                except Exception:
                    conn.close()
                    conn = http.client.HTTPSConnection(host, 443, timeout=30)
                    st = 0
                ms = (time.perf_counter() - t0) * 1000
                codes[str(st)] = codes.get(str(st), 0) + 1
                if st == 200:
                    lat.append(ms)
                time.sleep(0.3)
            conn.close()
        results[fn] = {"n": len(lat), "p50_ms": pct(lat, 50), "p95_ms": pct(lat, 95),
                       "p99_ms": pct(lat, 99), "codes": codes}

    out = {"zone": zone, "tcp_rtt_ms_median": round(statistics.median(rtt), 1),
           "tcp_rtt_ms_p95": pct(rtt, 95), "endpoints": results, "measured": True}
    with open("/dev/ttyS0", "w") as tty:
        tty.write("\n===TWINNIN-PROBE-BEGIN===\n" + json.dumps(out) + "\n===TWINNIN-PROBE-END===\n")


if __name__ == "__main__":
    main()
