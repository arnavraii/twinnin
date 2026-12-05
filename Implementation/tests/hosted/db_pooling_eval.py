"""db_pooling_eval.py — CR-052 evaluation: direct connections vs the transaction pooler.

    python -I tests/hosted/db_pooling_eval.py [--skip-regressions]

BOUNDED before/after on shared DEV:
  1. DIRECT (as deployed): connection scaling — 24 workers over 20 synthetic users, against 4, 12 and
     24 DISTINCT functions for 15 s each; Postgres connections sampled by holder every second;
     errors, protected-path errors and latency recorded.
  2. Set TWINNIN_DB_POOLER_URL (server-only secret; the string is never printed) and wait until
     backends appear as `Supavisor`.
  3. POOLER: the same scaling run; then the full load harness and functional regressions.
  4. FINALLY — whatever happened — delete the secret and verify, by connection holder, that the
     functions are back on direct connections. The evaluation never leaves DEV switched.
"""

import json
import os
import statistics
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import load_latency as L  # noqa: E402

base = L.base
PROJECT = "xzscnstibtjcdgsygqlt"
SECRET = "TWINNIN_DB_POOLER_URL"
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")

ENDPOINTS = [  # every one authenticates, checks restriction and (unless protected) takes a rate token
    ("safety-resources", {}), ("restriction-status", {}), ("connections-list", {}),
    ("profile-readiness", {}), ("matches-list", {}), ("games-state", {}),
    ("entitlements-view", {}), ("flags-view", {}), ("interests-list", {}), ("media-list", {}),
    ("notifications-preferences", {}), ("calls-incoming", {}), ("support-cases", {"action": "list"}),
    ("chat-header", {}), ("chat-messages", {}), ("dates-view", {}), ("games-reveal", {}),
    ("chemistry-summary", {}), ("calls-status", {}), ("dates-plan", {}),
    ("conversations-archive", {}), ("age-eligibility-status", {}), ("games-round", {}),
    ("games-abandon", {}),
]
PROTECTED = {"safety-resources", "restriction-status", "support-cases"}


def mgmt(method, path, body=None):
    req = urllib.request.Request("https://api.supabase.com/v1/projects/%s%s" % (PROJECT, path),
                                 data=None if body is None else json.dumps(body).encode(), method=method,
                                 headers={"Authorization": "Bearer " + os.environ["SUPABASE_ACCESS_TOKEN"],
                                          "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            raw = r.read()
            return r.status, (json.loads(raw) if raw else None)
    except urllib.error.HTTPError as e:
        return e.code, None


def secret_present():
    status, rows = mgmt("GET", "/secrets")
    return status == 200 and any(r["name"] == SECRET for r in rows)


def holders():
    rows = base.sql("select coalesce(nullif(application_name,''), usename) h, count(*) n "
                    "from pg_stat_activity where backend_type = 'client backend' group by 1")
    return {r["h"]: int(r["n"]) for r in rows}


def scaling(label, users):
    out = {}
    for n in (4, 12, 24):
        eps = ENDPOINTS[:n]
        samples, recs, stop = [], [], {"v": False}

        def sample():
            while not stop["v"]:
                try:
                    samples.append(holders())
                except SystemExit:
                    pass
                time.sleep(1)

        def worker(i):
            c = L.Client(users[i % len(users)])
            end = time.time() + 15
            k = i
            while time.time() < end:
                fn, body = eps[k % len(eps)]
                t0 = time.perf_counter()
                st, _ = c.call(fn, body, record=False)
                recs.append((fn, st, (time.perf_counter() - t0) * 1000))
                k += 1

        s = threading.Thread(target=sample)
        s.start()
        ws = [threading.Thread(target=worker, args=(i,)) for i in range(24)]
        for w in ws:
            w.start()
        for w in ws:
            w.join()
        time.sleep(2)
        stop["v"] = True
        s.join()
        lat = sorted(r[2] for r in recs if not L.is_error(r[1]))
        out[n] = {
            "requests": len(recs),
            "rps": round(len(recs) / 15, 1),
            "errors": sum(1 for r in recs if L.is_error(r[1])),
            "protected_errors": sum(1 for r in recs if r[0] in PROTECTED and L.is_error(r[1])),
            "protected_requests": sum(1 for r in recs if r[0] in PROTECTED),
            "throttled": sum(1 for r in recs if r[1] == 429),
            "p50_ms": round(statistics.median(lat)) if lat else None,
            "p95_ms": round(lat[int(len(lat) * 0.95) - 1]) if lat else None,
            "peak_direct_edge_conns": max((x.get("postgres.js", 0) for x in samples), default=0),
            "peak_pooled_conns": max((x.get("Supavisor", 0) for x in samples), default=0),
            "peak_total_conns": max((sum(x.values()) for x in samples), default=0),
        }
        print("  %-7s %2d functions: %s" % (label, n, out[n]))
        time.sleep(20)  # let idle isolate pools time out between levels (idle_timeout 20 s)
    return out


def wait_for(users, pooled, seconds=180):
    """Drive light traffic until backends show the expected holder."""
    c = L.Client(users[0])
    end = time.time() + seconds
    while time.time() < end:
        for fn, body in ENDPOINTS[:6]:
            c.call(fn, body, record=False)
        h = holders()
        if pooled and h.get("Supavisor", 0) > 0 and h.get("postgres.js", 0) == 0:
            return True, h
        if not pooled and h.get("postgres.js", 0) > 0:
            return True, h
        time.sleep(5)
    return False, holders()


def run(cmd, env=None):
    p = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace",
                       env=env, cwd=ROOT)
    tail = [l for l in p.stdout.splitlines() if l.strip()][-3:]
    return p.returncode, tail


def main():
    result = {"direct": None, "pooler": None, "regressions": {}, "switch": {}, "restore": {}}
    if secret_present():
        print("ABORT: %s is already set — the baseline would not be direct" % SECRET)
        return 3
    print("=== setup: 20 synthetic users")
    users = [base.build_profile("pe-%d" % i, "CA-ON", base.NEARBY, "Pe%d" % i) for i in range(20)]
    if any(u is None for u in users):
        return 1

    print("\n=== 1. DIRECT (as deployed)")
    result["direct"] = scaling("direct", users)
    try:
        print("\n=== 2. switch to the transaction pooler (secret value never printed)")
        url = os.environ["SUPABASE_DB_URL"].replace(":5432/", ":6543/")
        status, _ = mgmt("POST", "/secrets", [{"name": SECRET, "value": url}])
        ok, h = wait_for(users, pooled=True)
        result["switch"] = {"http": status, "backends_pooled": ok, "holders": h}
        print("  http %s · backends now pooled: %s · %s" % (status, ok, h))
        if ok:
            print("\n=== 3. POOLER")
            result["pooler"] = scaling("pooler", users)
            if "--skip-regressions" not in sys.argv:
                env = dict(os.environ, TWINNIN_API_URL=os.environ["SUPABASE_URL"],
                           TWINNIN_PUBLISHABLE_KEY=os.environ["SUPABASE_PUBLISHABLE_KEY"],
                           E2E_SERVICE_KEY=os.environ["SUPABASE_SERVICE_ROLE_KEY"],
                           E2E_DB_URL=url)
                for name, cmd in (("security", ["tests/hosted/security_probe_e2e.py"]),
                                  ("chat", ["tests/hosted/chat_e2e.py"]),
                                  ("game", ["tests/hosted/game_session_e2e.py"]),
                                  ("dates", ["tests/hosted/dates_e2e.py"]),
                                  ("load", ["tests/hosted/load_latency.py", "--pairs", "10"])):
                    code, tail = run([sys.executable, "-I"] + cmd, env)
                    result["regressions"][name] = {"exit": code, "tail": tail}
                    print("  %-8s exit=%s %s" % (name, code, tail[-1] if tail else ""))
    finally:
        print("\n=== 4. restore: remove the switch (runs whatever happened)")
        status, _ = mgmt("DELETE", "/secrets", [SECRET])
        ok, h = wait_for(users, pooled=False)
        result["restore"] = {"http": status, "secret_gone": not secret_present(), "backends_direct_again": ok,
                             "holders": h}
        print("  http %s · secret gone: %s · backends direct again: %s" % (
            status, result["restore"]["secret_gone"], ok))

    out = os.path.join(ROOT, "hosted-evidence", "m11f", "db-pooling-eval-%s.json" % time.strftime("%Y%m%d-%H%M"))
    with open(out, "w", encoding="utf-8") as f:
        json.dump(result, f, indent=2)
    print("\nwritten:", os.path.basename(out))
    return 0 if result["restore"].get("secret_gone") and result["restore"].get("backends_direct_again") else 3


if __name__ == "__main__":
    sys.exit(main())
