"""pool_tuning.py — CR-052 tuning: the 20-user mixed workload at several transaction-pooler sizes.

    python -I tests/hosted/pool_tuning.py [--sizes default,15,25,30]

BOUNDED on shared DEV. The pooler switch (TWINNIN_DB_POOLER_URL) and the pool size are set only for
this run and BOTH are restored in `finally` (pool size back to the platform default, switch removed),
then verified. Headroom guard: if Postgres client connections reach HEADROOM_LIMIT the current stage
stops — capacity is kept for administration, migrations and safety-critical requests.

Per size: realistic 20 users (60 s, think 1–3 s, real game rounds) then stress (30 s, no think).
Recorded: p50/p95/p99, error rate, protected-path errors and latency, pooled backends by state and wait
type, total connections, Postgres transaction rate.
"""

import json
import os
import sys
import threading
import time
import urllib.error
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import db_pooling_eval as E  # noqa: E402

L, base = E.L, E.base
POOLER_CFG = "https://api.supabase.com/v1/projects/%s/config/database/pooler" % E.PROJECT
MAX_CONN = 60
RESERVED = 3                    # superuser_reserved_connections
HEADROOM_LIMIT = MAX_CONN - RESERVED - 8   # keep >= 8 slots free for admin / migrations / safety


def pool_size(value=..., ):
    h = {"Authorization": "Bearer " + os.environ["SUPABASE_ACCESS_TOKEN"], "Content-Type": "application/json"}
    if value is not ...:
        req = urllib.request.Request(POOLER_CFG, data=json.dumps({"default_pool_size": value}).encode(),
                                     method="PATCH", headers=h)
        urllib.request.urlopen(req, timeout=60).read()
    with urllib.request.urlopen(urllib.request.Request(POOLER_CFG, headers=h), timeout=60) as r:
        return [x["default_pool_size"] for x in json.load(r)]


SAMPLES = []

# PACED GAMES (fix, 2026-11-18). The first tuning run let every pair's driver invite back to back, so
# the same users exhausted the hourly game-invite limit (30/h) part-way through and the LATER pool
# sizes saw a lighter workload — the sizes were not comparable. One game per pair every 30 s is both
# realistic and inside the limit for the whole run.
_original_driver = L.game_driver


def paced_driver(a, b, match_id, until):
    while not L.STAGE["stop"] and time.time() < until:
        _original_driver(a, b, match_id, time.time() + 0.05)   # exactly one game
        time.sleep(30)


L.game_driver = paced_driver


def sampler(stop):
    while not stop["v"]:
        try:
            rows = base.sql(
                "select coalesce(nullif(application_name,''), usename) h, state, "
                "coalesce(wait_event_type, '-') w, count(*) n from pg_stat_activity "
                "where backend_type = 'client backend' group by 1, 2, 3")
            total = sum(int(r["n"]) for r in rows)
            pooled = [r for r in rows if r["h"] == "Supavisor"]
            SAMPLES.append({
                "stage": L.STAGE["name"], "t": time.time(), "total": total,
                "pooled": sum(int(r["n"]) for r in pooled),
                "pooled_active": sum(int(r["n"]) for r in pooled if r["state"] == "active"),
                "pooled_waiting_lock": sum(int(r["n"]) for r in pooled if r["w"] == "Lock"),
                "direct": sum(int(r["n"]) for r in rows if r["h"] == "postgres.js"),
            })
            if total >= HEADROOM_LIMIT:
                L.STAGE["stop"] = True
                print("  HEADROOM GUARD: %d client connections — stage stopped" % total)
        except SystemExit:
            pass
        time.sleep(2)


def stage_summary(name):
    rs = [r for r in L.RECORDS if r[0] == name]
    if not rs:
        return None
    lat = [r[3] for r in rs if not L.is_error(r[2])]
    prot = [r for r in rs if r[1] in L.PROTECTED]
    smp = [s for s in SAMPLES if s["stage"] == name]
    span = max(r[4] for r in rs) - min(r[4] for r in rs) or 1
    return {
        "requests": len(rs), "rps": round(len(rs) / span, 1),
        "error_rate_pct": round(100 * sum(1 for r in rs if L.is_error(r[2])) / len(rs), 2),
        "throttled_429": sum(1 for r in rs if r[2] == 429),
        "throttled_by_endpoint": {f: sum(1 for r in rs if r[1] == f and r[2] == 429)
                                  for f in sorted(set(r[1] for r in rs if r[2] == 429))},
        "p50_ms": round(L.pct(lat, 50) or 0), "p95_ms": round(L.pct(lat, 95) or 0),
        "p99_ms": round(L.pct(lat, 99) or 0),
        "protected_requests": len(prot),
        "protected_errors": sum(1 for r in prot if L.is_error(r[2])),
        "protected_p95_ms": round(L.pct([r[3] for r in prot if not L.is_error(r[2])], 95) or 0),
        "protected_p99_ms": round(L.pct([r[3] for r in prot if not L.is_error(r[2])], 99) or 0),
        "peak_total_conns": max((s["total"] for s in smp), default=None),
        "peak_pooled": max((s["pooled"] for s in smp), default=None),
        "peak_pooled_active": max((s["pooled_active"] for s in smp), default=None),
        "peak_direct": max((s["direct"] for s in smp), default=None),
    }


def main():
    sizes = ["25", "default", "20"]
    if "--sizes" in sys.argv:
        sizes = sys.argv[sys.argv.index("--sizes") + 1].split(",")
    original = pool_size()
    if E.secret_present():
        print("ABORT: the pooler switch is already set")
        return 3
    print("=== original pool size %s · headroom guard at %d connections" % (original, HEADROOM_LIMIT))

    print("=== setup: 10 connected pairs (synthetic)")
    venue = L.chat.one("select id from app.venues where name = 'Dark Horse Espresso';")
    pairs = []
    for i in range(10):
        a = base.build_profile("pt-a%d" % i, "CA-ON", base.NEARBY, "Ta%d" % i)
        b = base.build_profile("pt-b%d" % i, "CA-ON", base.TORONTO, "Tb%d" % i)
        session, conv = L.chat.connect(a, b)
        if conv is None:
            return 1
        conn = base.sql("select id from app.connections where conversation_id = '%s'" % conv)[0]["id"]
        match = base.sql("select match_id from app.game_sessions where id = '%s'" % session)[0]["match_id"]
        pairs.append({"a": a, "b": b, "conv": conv, "conn": conn, "venue": venue, "match": match})
    clients, pair_of, games = [], {}, []
    for p in pairs:
        ca, cb = L.Client(p["a"]), L.Client(p["b"])
        clients += [ca, cb]
        pair_of[id(ca)] = pair_of[id(cb)] = p
        games.append((L.Client(p["a"]), L.Client(p["b"]), p["match"]))

    result = {"original_pool_size": original, "headroom_limit": HEADROOM_LIMIT, "sizes": {}}
    stop = {"v": False}
    threading.Thread(target=sampler, args=(stop,), daemon=True).start()
    try:
        url = os.environ["SUPABASE_DB_URL"].replace(":5432/", ":6543/")
        E.mgmt("POST", "/secrets", [{"name": E.SECRET, "value": url}])
        ok, _ = E.wait_for([pairs[0]["a"]], pooled=True)
        print("=== pooler switch on, backends pooled: %s" % ok)
        if not ok:
            return 1
        for size in sizes:
            applied = pool_size(None if size == "default" else int(size))
            time.sleep(30)  # let the pooler apply the new size
            print("\n=== pool size %s (reported %s)" % (size, applied))
            res = {}
            for name, secs, think in (("real20@%s" % size, 60, (1, 3)), ("stress@%s" % size, 30, (0, 0.15))):
                why = L.run_stage(name, clients, pair_of, secs, think, games)
                res[name.split("@")[0]] = dict(stage_summary(name) or {}, aborted=why)
                print("  %s %s" % (name, res[name.split("@")[0]]))
                time.sleep(15)
            result["sizes"][size] = res
        if "--game-runs" in sys.argv:
            # The unexplained exit: the game suite three times under the pooler, FULL output kept.
            import subprocess
            env = dict(os.environ, TWINNIN_API_URL=os.environ["SUPABASE_URL"],
                       TWINNIN_PUBLISHABLE_KEY=os.environ["SUPABASE_PUBLISHABLE_KEY"],
                       E2E_SERVICE_KEY=os.environ["SUPABASE_SERVICE_ROLE_KEY"], E2E_DB_URL=url)
            result["game_runs"] = []
            for i in range(3):
                pr = subprocess.run([sys.executable, "-I", "tests/hosted/game_session_e2e.py"], cwd=E.ROOT,
                                    capture_output=True, text=True, encoding="utf-8", errors="replace", env=env)
                path = os.path.join(E.ROOT, "hosted-evidence", "m11f", "pooler-game-run%d-%s.txt" % (
                    i + 1, time.strftime("%Y%m%d-%H%M")))
                with open(path, "w", encoding="utf-8") as f:
                    f.write(pr.stdout + "\n--- stderr ---\n" + pr.stderr)
                fails = [l for l in pr.stdout.splitlines() if l.startswith("FAIL")]
                result["game_runs"].append({"exit": pr.returncode, "fails": fails[:10],
                                            "summary": ([l for l in pr.stdout.splitlines() if "checks" in l] or [""])[-1],
                                            "file": os.path.basename(path)})
                print("  game run %d: exit %s %s %s" % (i + 1, pr.returncode, result["game_runs"][-1]["summary"], fails[:3]))
    finally:
        print("\n=== restore (runs whatever happened)")
        restored = pool_size(None if original == [None] else original[0])
        E.mgmt("DELETE", "/secrets", [E.SECRET])
        ok, h = E.wait_for([pairs[0]["a"]], pooled=False)
        result["restore"] = {"pool_size": restored, "secret_gone": not E.secret_present(), "direct_again": ok}
        print("  pool size %s · secret gone %s · direct again %s" % (restored, result["restore"]["secret_gone"], ok))
        stop["v"] = True
    out = os.path.join(E.ROOT, "hosted-evidence", "m11f", "pool-tuning-%s.json" % time.strftime("%Y%m%d-%H%M"))
    with open(out, "w", encoding="utf-8") as f:
        json.dump(result, f, indent=2)
    print("written:", os.path.basename(out))
    return 0


if __name__ == "__main__":
    sys.exit(main())
