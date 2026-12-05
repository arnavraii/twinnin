"""load_latency.py — M11-F load and Canada/US latency against hosted DEV.

    python -I tests/hosted/load_latency.py [--pairs 10]      (environment from Implementation/.env)

WHAT IT IS, AND IS NOT
  * A BOUNDED load test of the shared DEV project (Supabase, ca-central-1, smallest compute: 60
    Postgres connections). It is NOT a capacity test of production — none exists — and its
    numbers describe DEV only. Every stage has a CIRCUIT BREAKER: if transport errors and 5xx
    exceed 10% of the last 100 requests, or p95 of the last 100 exceeds 8 s, the stage stops.
  * Clients are synthetic `.invalid` users built through the product (rule 59). Each virtual user
    keeps ONE persistent HTTPS connection, as the app's HTTP client does.
  * Latency is measured from THIS workstation. "Canada" below means this real network path.
    US paths are MODELED, not measured: server time (measured total minus the measured TCP
    round-trip) plus an ASSUMED US round-trip. A real US vantage point needs a host there,
    which nobody has approved.

Results: p50/p95/p99, throughput, error rate per stage and per endpoint; Postgres connections
and transaction rate sampled every 5 s; rate limiting under load; protected safety access while
one person's general budget is exhausted. JSON + text land in hosted-evidence/m11f/.
Nothing here prints a token or a key (rule 50).
"""

import http.client
import json
import os
import random
import socket
import statistics
import sys
import threading
import time
import uuid
from datetime import datetime, timedelta, timezone
from urllib.parse import urlparse

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import new_user_match_e2e as base  # noqa: E402

TOKENS = {}
_caller = base.caller


def _capture(tok):
    fn = _caller(tok)
    TOKENS[fn] = tok
    return fn


base.caller = _capture
import chat_e2e as chat  # noqa: E402

HOST = urlparse(base.API).hostname
LOCK = threading.Lock()
RECORDS = []          # (stage, fn, status, ms, t, code)
SAMPLES = []          # (stage, t, conns, active, xacts)
STAGE = {"name": "setup", "stop": False}
PROTECTED = {"safety-resources", "restriction-status", "support-cases"}


# ------------------------------------------------------------------ the instrumented client
class Client:
    """One person, one persistent HTTPS connection."""

    def __init__(self, user):
        self.user = user
        self.tok = TOKENS[user["call"]]
        self.conn = None

    def _open(self):
        self.conn = http.client.HTTPSConnection(HOST, 443, timeout=30)

    def call(self, fn, body=None, record=True):
        payload = json.dumps(body if body is not None else {}).encode()
        headers = {"apikey": base.ANON, "authorization": "Bearer " + self.tok,
                   "content-type": "application/json", "x-region": "ca-central-1"}
        t0 = time.perf_counter()
        status, out, detail = 0, {}, None
        for attempt in (1, 2):
            try:
                if self.conn is None:
                    self._open()
                self.conn.request("POST", "/functions/v1/" + fn, body=payload, headers=headers)
                r = self.conn.getresponse()
                raw = r.read()
                status = r.status
                try:
                    out = json.loads(raw or b"{}")
                except ValueError:
                    out = {}
                if status >= 500:
                    # WHO answered: our functions always send a JSON `error`; a gateway or edge does not. Server
                    # header and the first bytes of the error body only — an error body carries no personal data.
                    detail = "server=%s body=%s" % (r.getheader("server"), raw[:60].decode(errors="replace"))
                if r.getheader("connection", "").lower() == "close":
                    self.conn.close()
                    self.conn = None
                break
            except (http.client.HTTPException, OSError) as e:
                detail = type(e).__name__
                # A dropped keep-alive is reconnected ONCE (that is what a client does); a second
                # failure is a transport error and counts as one.
                if self.conn is not None:
                    self.conn.close()
                self.conn = None
                status = 0
                if attempt == 2:
                    break
        ms = (time.perf_counter() - t0) * 1000
        if record:
            with LOCK:
                RECORDS.append((STAGE["name"], fn, status, ms, time.time(),
                                out.get("error") if isinstance(out, dict) else None, detail))
        return status, out


def is_error(status):
    return status == 0 or status >= 500


# ------------------------------------------------------------------ workloads
def when(days):
    return (datetime.now(timezone.utc) + timedelta(days=days)).isoformat()


def realistic(client, pair, think):
    """One person using the app: mostly reading, sometimes writing, now and then a safety screen."""
    conv, conn_id, venue = pair["conv"], pair["conn"], pair["venue"]
    r = random.random()
    if r < 0.28:
        client.call("chat-messages", {"conversation_id": conv, "limit": 30})
    elif r < 0.40:
        client.call("chat-send", {"conversation_id": conv, "body": "load %d" % random.randint(0, 9999),
                                  "client_token": str(uuid.uuid4())})
    elif r < 0.48:
        client.call("discovery-feed", {})
    elif r < 0.55:
        client.call("connections-list", {})
    elif r < 0.63:
        client.call("games-state", {})
    elif r < 0.68:
        _, plan = client.call("dates-plan", {"conversation_id": conv})
        if plan.get("plan_id"):
            pair["plan"] = plan["plan_id"]
    elif r < 0.73:
        if pair.get("plan"):
            client.call("dates-view", {"plan_id": pair["plan"]})
    elif r < 0.75:
        if pair.get("plan") and venue:
            _, opt = client.call("dates-option", {"plan_id": pair["plan"], "venue_id": venue,
                                                  "date_type": "coffee", "when": when(5)})
            if opt.get("option_id"):
                client.call("dates-vote", {"option_id": opt["option_id"]})
    elif r < 0.78:
        code, started = client.call("calls-start", {"connection_id": conn_id, "medium": "voice"})
        call_id = started.get("call_id")
        if call_id:
            client.call("calls-status", {"call_id": call_id})
            client.call("calls-end", {"call_id": call_id})
    elif r < 0.84:
        client.call("chat-header", {"conversation_id": conv})
    elif r < 0.92:
        client.call("safety-resources", {})
    else:
        client.call("restriction-status", {})
    if think:
        time.sleep(random.uniform(*think))


def game_driver(a, b, match_id, until):
    """A pair plays real rounds, end to end, for as long as the stage runs."""
    while not STAGE["stop"] and time.time() < until:
        code, inv = a.call("games-invite", {"match_id": match_id, "game_type": "would_you_rather"})
        if not inv.get("invitation_id"):
            time.sleep(2)
            continue
        code, resp = b.call("games-invitation-respond", {"invitation_id": inv["invitation_id"],
                                                         "accept": True})
        session = resp.get("session_id")
        if not session:
            time.sleep(2)
            continue
        a.call("games-ready", {"session_id": session})
        b.call("games-ready", {"session_id": session})
        code, rnd = a.call("games-round", {"session_id": session})
        opts = [o.get("option_key") for o in (rnd.get("options") or [])]
        if opts:
            a.call("games-answer", {"session_id": session, "round_index": rnd["round_index"],
                                    "option_key": opts[0]})
            b.call("games-answer", {"session_id": session, "round_index": rnd["round_index"],
                                    "option_key": opts[-1]})
            a.call("games-reveal", {"session_id": session, "round_index": rnd["round_index"]})
        a.call("games-complete", {"session_id": session})
        time.sleep(random.uniform(1, 3))


def sampler(until):
    last = None
    while time.time() < until and not STAGE.get("done"):
        try:
            row = base.sql("select count(*) total, count(*) filter (where state = 'active') active, "
                           "(select sum(xact_commit + xact_rollback) from pg_stat_database) xacts "
                           "from pg_stat_activity")[0]
            with LOCK:
                SAMPLES.append((STAGE["name"], time.time(), int(row["total"]), int(row["active"]),
                                int(row["xacts"])))
        except SystemExit:
            pass
        time.sleep(5)


def breaker():
    with LOCK:
        recent = [r for r in RECORDS if r[0] == STAGE["name"]][-100:]
    if len(recent) < 50:
        return None
    err = sum(1 for r in recent if is_error(r[2])) / len(recent)
    p95 = sorted(r[3] for r in recent)[int(len(recent) * 0.95) - 1]
    if err > 0.10:
        return "error rate %.0f%% over the last 100" % (err * 100)
    if p95 > 8000:
        return "p95 %.0f ms over the last 100" % p95
    return None


def run_stage(name, clients, pairs_of, seconds, think, games=None):
    STAGE.update(name=name, stop=False)
    until = time.time() + seconds
    aborted = {"why": None}

    def vu(c):
        while time.time() < until and not STAGE["stop"]:
            realistic(c, pairs_of[id(c)], think)

    threads = [threading.Thread(target=vu, args=(c,)) for c in clients]
    for a, b, match_id in games or []:
        threads.append(threading.Thread(target=game_driver, args=(a, b, match_id, until)))
    for t in threads:
        t.start()
    while any(t.is_alive() for t in threads):
        time.sleep(2)
        why = breaker()
        if why and not STAGE["stop"]:
            aborted["why"] = why
            STAGE["stop"] = True
    for t in threads:
        t.join()
    print("  stage %-14s %s" % (name, "ABORTED: " + aborted["why"] if aborted["why"] else "completed"))
    return aborted["why"]


# ------------------------------------------------------------------ rate limiting under load
def saturation_check(sat, results):
    """One person exhausts the GENERAL budget under load; protected paths must still answer."""
    n = int(base.sql("select max_requests n from policy.rate_limits where bucket = 'general'")[0]["n"])
    clients = [Client(sat) for _ in range(12)]
    codes = []

    def burst(c, k):
        for _ in range(k):
            codes.append(c.call("games-state", {}, record=False)[0])

    per = (n + 40) // len(clients) + 1
    ts = [threading.Thread(target=burst, args=(c, per)) for c in clients]
    for t in ts:
        t.start()
    for t in ts:
        t.join()
    results["general_limit"] = n
    results["general_burst"] = {"sent": len(codes), "served": codes.count(200), "throttled": codes.count(429),
                                "other": sorted(set(c for c in codes if c not in (200, 429)))}
    probe = Client(sat)
    results["after_exhaustion"] = {
        "general_endpoint": probe.call("games-state", {}, record=False)[0],
        "safety-resources": probe.call("safety-resources", {}, record=False)[0],
        "restriction-status": probe.call("restriction-status", {}, record=False)[0],
        "support-cases": probe.call("support-cases", {"action": "list"}, record=False)[0],
    }


def chat_limit_under_load(client, pair, results):
    n = int(base.sql("select max_requests n from policy.rate_limits where bucket = 'chat_send_minute'")[0]["n"])
    if time.time() % 60 > 15:
        time.sleep(60 - time.time() % 60 + 1)
    codes = [client.call("chat-send", {"conversation_id": pair["conv"], "body": "limit %d" % i,
                                       "client_token": str(uuid.uuid4())}, record=False)[0]
             for i in range(n + 5)]
    results["chat_limit"] = {"limit": n, "served": sum(1 for c in codes if c in (200, 201)),
                             "throttled": codes.count(429)}


# ------------------------------------------------------------------ reporting
def pct(xs, p):
    xs = sorted(xs)
    return xs[min(len(xs) - 1, max(0, int(round(p / 100 * len(xs))) - 1))] if xs else None


def tcp_rtt(n=15):
    out = []
    for _ in range(n):
        t0 = time.perf_counter()
        s = socket.create_connection((HOST, 443), timeout=10)
        out.append((time.perf_counter() - t0) * 1000)
        s.close()
        time.sleep(0.2)
    return statistics.median(out)


def summarise(stages, rtt, extra):
    report = {"host_region": "ca-central-1", "measured_tcp_rtt_ms": round(rtt, 1), "stages": {},
              "endpoints": {}, "checks": extra}
    for name, vus, aborted in stages:
        rs = [r for r in RECORDS if r[0] == name]
        if not rs:
            continue
        span = max(r[4] for r in rs) - min(r[4] for r in rs) or 1
        lat = [r[3] for r in rs if not is_error(r[2])]
        smp = [s for s in SAMPLES if s[0] == name]
        tps = None
        if len(smp) >= 2:
            tps = round((smp[-1][4] - smp[0][4]) / max(1, smp[-1][1] - smp[0][1]), 1)
        report["stages"][name] = {
            "virtual_users": vus, "aborted": aborted, "requests": len(rs),
            "throughput_rps": round(len(rs) / span, 1),
            "error_rate_pct": round(100 * sum(1 for r in rs if is_error(r[2])) / len(rs), 2),
            "throttled_429": sum(1 for r in rs if r[2] == 429),
            "business_4xx": sum(1 for r in rs if 400 <= r[2] < 500 and r[2] != 429),
            "errors_by_endpoint": {fn: sum(1 for r in rs if r[1] == fn and is_error(r[2]))
                                   for fn in sorted(set(r[1] for r in rs if is_error(r[2])))},
            "error_codes": sorted({"%s %s" % (r[2], r[5]) for r in rs if is_error(r[2])}),
            "p50_ms": round(pct(lat, 50) or 0), "p95_ms": round(pct(lat, 95) or 0),
            "p99_ms": round(pct(lat, 99) or 0),
            "pg_connections_max": max((s[2] for s in smp), default=None),
            "pg_active_max": max((s[3] for s in smp), default=None),
            "pg_xacts_per_s": tps,
            "protected_p95_ms": round(pct([r[3] for r in rs if r[1] in PROTECTED and not is_error(r[2])], 95) or 0),
            # M11-F (2026-11-20): WHEN each error happened, so a burst can be told from a trickle (the first soak was
            # stopped by a burst that could not be placed in time).
            "error_timeline": [{"t_s": round(r[4] - min(x[4] for x in rs), 1), "fn": r[1], "status": r[2],
                                "code": r[5], "ms": round(r[3]), "detail": r[6],
                                "class": "protected" if r[1] in PROTECTED else "general"} for r in rs if is_error(r[2])],
            # M11-F (2026-11-20): endpoint classification for EVERY stage (it used to exist only for the peak stages)
            # and the database read over time, so an error burst can be set against what the database was doing.
            "by_endpoint": {fn: {"n": len(xs := [r for r in rs if r[1] == fn]),
                                 "class": "protected" if fn in PROTECTED else "general",
                                 "errors": sum(1 for r in xs if is_error(r[2])),
                                 "throttled": sum(1 for r in xs if r[2] == 429),
                                 "p95_ms": round(pct([r[3] for r in xs if not is_error(r[2])], 95) or 0)}
                            for fn in sorted(set(r[1] for r in rs))},
            "db_timeline": [{"t_s": round(x[1] - min(y[1] for y in smp), 0), "conns": x[2], "active": x[3]}
                            for i, x in enumerate(smp) if i % 6 == 0],
        }
    peak = [r for r in RECORDS if r[0] in ("realistic-20", "stress-20")]
    for fn in sorted(set(r[1] for r in peak)):
        xs = [r[3] for r in peak if r[1] == fn and not is_error(r[2])]
        if len(xs) < 5:
            continue
        p50, p95 = pct(xs, 50), pct(xs, 95)
        report["endpoints"][fn] = {
            "n": len(xs), "p50_ms": round(p50), "p95_ms": round(p95), "p99_ms": round(pct(xs, 99)),
            "errors": sum(1 for r in peak if r[1] == fn and is_error(r[2])),
            "error_detail": sorted({"%s %s" % (r[2], r[5]) for r in peak if r[1] == fn and is_error(r[2])}),
            "codes_4xx": sorted(set(r[5] for r in peak if r[1] == fn and 400 <= r[2] < 500 and r[5])),
            # MODELED, not measured: server time + an assumed US round-trip to ca-central-1.
            "modeled_us_east_p95_ms": round(p95 - rtt + 25),
            "modeled_us_west_p95_ms": round(p95 - rtt + 75),
        }
    return report


def main():
    pairs_n = int(sys.argv[sys.argv.index("--pairs") + 1]) if "--pairs" in sys.argv else 10
    print("=== setup: %d connected pairs + one saturation user (synthetic, built through the product)" % pairs_n)
    venue = chat.one("select id from app.venues where name = 'Dark Horse Espresso';")
    users, pairs = [], []
    for i in range(pairs_n):
        a = base.build_profile("ld-a%d" % i, "CA-ON", base.NEARBY, "La%d" % i)
        b = base.build_profile("ld-b%d" % i, "CA-ON", base.TORONTO, "Lb%d" % i)
        if a is None or b is None:
            return 1
        session, conv = chat.connect(a, b)
        if conv is None:
            return 1
        conn = base.sql("select id from app.connections where conversation_id = '%s'" % conv)[0]["id"]
        match = base.sql("select match_id from app.game_sessions where id = '%s'" % session)[0]["match_id"]
        pairs.append({"a": a, "b": b, "conv": conv, "conn": conn, "venue": venue, "match": match})
    sat = base.build_profile("ld-sat", "CA-ON", base.NEARBY, "Sat")

    clients, pair_of, games = [], {}, []
    for p in pairs:
        ca, cb = Client(p["a"]), Client(p["b"])
        clients += [ca, cb]
        pair_of[id(ca)] = pair_of[id(cb)] = p
        games.append((Client(p["a"]), Client(p["b"]), p["match"]))

    rtt = tcp_rtt()
    print("\n=== network: median TCP connect round-trip to %s: %.1f ms" % (HOST, rtt))

    print("\n=== stages")
    # --soak MINUTES (M11-F remaining scope §4 item 5, 2026-11-20): a warm-up then ONE long realistic stage at 10
    # users, same circuit breaker. Bounded by the caller (minutes); never the stress stage.
    soak = int(sys.argv[sys.argv.index("--soak") + 1]) if "--soak" in sys.argv else 0
    threading.Thread(target=sampler, args=(time.time() + max(3600, soak * 60 + 600),), daemon=True).start()
    stages, extra = [], {}
    plan = [("warm-4", 4, 45, (1, 3), []), ("realistic-10", 10, 60, (1, 3), games[:3]),
            ("realistic-20", len(clients), 60, (1, 3), games),
            ("stress-20", len(clients), 45, (0, 0.15), games)]
    if soak:
        plan = [("warm-4", 4, 45, (1, 3), []), ("soak-10", 10, soak * 60, (1, 3), games[:3])]
    side = []
    for name, vus, secs, think, g in plan:
        if name == "realistic-20":
            # rate limiting under load: one sender pushes past the per-minute chat limit mid-stage
            side.append(threading.Thread(target=chat_limit_under_load, args=(Client(pairs[0]["a"]), pairs[0], extra)))
            side[-1].start()
        if name == "stress-20":
            side.append(threading.Thread(target=saturation_check, args=(sat, extra)))
            side[-1].start()
        why = run_stage(name, clients[:vus], pair_of, secs, think, g)
        stages.append((name, len(clients[:vus]), why))
        if why:
            print("  circuit breaker tripped — no further stages (DEV is shared)")
            break
        time.sleep(10)
    for t in side:
        t.join()
    time.sleep(8)
    STAGE["done"] = True

    report = summarise(stages, rtt, extra)
    stamp = time.strftime("%Y%m%d-%H%M")
    out = os.path.join(os.path.dirname(__file__), "..", "..", "hosted-evidence", "m11f")
    os.makedirs(out, exist_ok=True)
    with open(os.path.join(out, "load-%s.json" % stamp), "w", encoding="utf-8") as f:
        json.dump(report, f, indent=2)
    print("\n=== results")
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
