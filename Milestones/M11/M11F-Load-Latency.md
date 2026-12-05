# M11-F — Load and Canada/US latency (DEV, first measurement)

**Status: DEV BASELINE ACCEPTED — performance remediation OPEN (CR-052 evaluated, §8 — at approval) (2026-11-18).**
*Earlier status:* MEASURED ON DEV — RETURNED FOR APPROVAL. A bounded test of the shared DEV
project, not a production capacity test (no production exists). M11 OPEN; real-user beta unauthorized.
Harness: `tests/hosted/load_latency.py`. Evidence: `hosted-evidence/m11f/load-full-10pairs-20261118-1709.json`,
`load_full_run-2026-11-18.txt`, `load-smoke-2pairs-20261118-1701.json`.

## 1. What was tested, and how

- **Target:** Supabase DEV, `ca-central-1`, smallest compute — Postgres `max_connections` **60**
  (3 reserved). Edge functions open their own pool per isolate (`postgres.js`, max 2); Auth holds ~10;
  platform services ~4. **Infrastructure assumptions:** all of these are DEV defaults, unmeasured for
  production.
- **Users:** 10 connected pairs + 1 saturation user, synthetic `.invalid`, built through the product.
  One persistent HTTPS connection per virtual user (as the app's client keeps one).
- **Realistic mix** (think time 1–3 s — far busier than a person reading): chat read 28% · chat send
  12% · discovery 8% · connections 7% · game state 8% · date plan/view/option+vote 12% · call
  start/status/end 3% · chat header 6% · safety resources / restriction notice 16%. Plus **real game
  rounds** end to end per pair (invite → respond → ready → round → answer ×2 → reveal → complete).
- **Stages:** 4 → 10 → 20 users (60 s each), then **stress** 20 users with no think time (45 s).
  **Circuit breaker** on every stage: > 10% errors or p95 > 8 s over the last 100 → stop. It stopped
  the stress stage; nothing ran past it.
- **Not loaded on purpose:** venue search (Google quota/cost), the notification dispatcher (it would
  send real FCM pushes), call media (only the call API was exercised; the self-hosted LiveKit was up
  for the run and down after).

## 2. Results

| Stage | Users | Req/s | Error rate | 429 | p50 | p95 | p99 | Peak PG conns | PG xact/s |
|---|---|---|---|---|---|---|---|---|---|
| warm | 4 | 1.7 | 0% | 0 | 249 | 564 | 719 | 39 | 17 |
| realistic | 10 | 11.8 | **0%** | 0 | 201 | 491 | 649 | 65 | 102 |
| realistic | 20 | 29.1 | **1.06%** | 22 | 205 | **390** | 565 | 65 | 253 |
| stress | 20 | 38.8 | **7.5% — breaker tripped** | 6 | 418 | 1485 | 1976 | 65 | 348 |

Milliseconds, measured end to end from this workstation (median TCP round-trip 39–49 ms). Every
error was `500 internal`, spread across endpoints (chat, games, calls, dates, connections — and the
**protected** safety resources and restriction notice), never one endpoint.

**Per endpoint at 20 users** (p50 / p95 ms): chat read 180/511 · chat send 258/750 · discovery
309/766 · game answer 231/371 · round 173/404 · reveal 241/485 · date plan 233/529 · date view
249/574 · call start 307/939 · safety resources 191/508 · restriction notice 237/475.

**Rate limiting under load — held exactly.** Chat: 30 served, then 429 (limit 30/min). One person's
general budget: **600 served, then 429** (41 throttled; 7 `500` from the platform saturation above).
**Protected access while that budget was exhausted: safety resources 200, restriction notice 200,
Help 200** while the same person's ordinary endpoint got 429 — the overall limit does **not** block a
protected path.

## 3. Bottleneck (measured, not yet confirmed from server logs)

**Postgres connections.** The 500s begin as sampled connections reach the ceiling (65 incl. reserved
slots, every loaded stage). A bounded diagnostic isolates it: 16 concurrent workers on **4** functions
for 20 s served 1,758 requests (~88/s) with **zero** errors while edge connections grew to 28 — so the
limit is not request rate; it is **distinct busy functions × isolates × 2 connections each**. The real
mix touches ~25 functions, and 25+ pools × 2 + ~13 platform connections exceed 60. The platform's
logs API is unavailable on this project, so the exact error text is not observed; the conclusion
rests on the connection samples and the diagnostic.

**Consequence for safety access:** a protected path is never refused by *our* limiter, but when the
*platform* runs out of connections it fails like everything else. The client already renders safety
resources offline (M9-D), so the person still sees them; the restriction notice and Help would show
their error state.

## 4. Canada / US latency

- **Measured (actual path):** this workstation → `ca-central-1`, TCP round-trip 39–49 ms. **Where this
  workstation is has not been established by measurement**, so this is "a real network path", not a
  verified Canadian city.
- **Server time (derived):** total minus one round-trip — about 150–200 ms p50 for most endpoints,
  which includes the Auth `getUser` hop every request makes.
- **US — MODELED, not measured:** server time + an *assumed* round-trip of 25 ms (US east) or 75 ms
  (US west): e.g. chat read p95 ≈ 490 / 540 ms, game answer ≈ 350 / 400, discovery ≈ 740 / 790.
  **No US probe was run** — it needs a host in the US, which is not approved.

## 5. Against proposed thresholds (ours, not yet approved)

| Threshold | Result |
|---|---|
| p95 ≤ 1,000 ms at realistic load | **PASS** (390–564 ms) |
| p99 ≤ 2,000 ms at realistic load | **PASS** (565–719 ms) |
| Error rate < 1% at realistic load | **FAIL at 20 users (1.06%)**; pass at 4 and 10 |
| No 5xx on protected paths | **FAIL under saturation** (safety resources 4, restriction notice 5 of ~55 each) |
| Stress without breaker trip | **FAIL** (7.5%) |
| Rate limits enforced under load; protected paths exempt | **PASS** |

**Measured capacity of DEV:** about **20 very active concurrent users (~29 req/s)** before errors
appear. That says nothing about production, which would be sized separately.

## 6. Options (need a decision — none implemented)

1. **Pool through the transaction pooler** for edge functions (Supavisor, port 6543) instead of a
   per-isolate direct pool — connection count then stops scaling with the number of functions. A change
   to rule 73's server-side access path (`_shared/db.ts`) → needs a CR. *Recommended to evaluate first.*
2. Lower the per-isolate pool to 1 — halves demand; cheap; does not remove the scaling.
3. Larger compute for the environment that serves people — a cost decision (CR-049 environment).
4. A protected-path reserve (e.g. a dedicated small pool for safety endpoints) — only if (1) is not enough.

## 7. Not executed (never passes)

Real US (and verified-Canadian) geographic probes · notification dispatch fan-out (real FCM) · call
media load · venue search (Google) · soak test (hours) · production-sized environment · server-side
timings from platform logs (API unavailable) · device-side latency (Android/iOS).

## 8. CR-052 evaluation — direct connections vs the transaction pooler (2026-11-18)

**Root cause, observed:** inside Edge Functions `SUPABASE_DB_URL` is a **direct** connection — backends
appear as `postgres.js`; a backend reached through the pooler appears as `Supavisor`. `_shared/db.ts`
assumed a pooler that was not in the path. **Compatibility with transaction pooling, checked in code:** no
session-level `SET`/`set_config` anywhere; identity reaches SQL as an explicit parameter (`p_actor`),
never a session GUC; advisory locks are `_xact_` only; `prepare: false`; multi-statement work uses
`begin()` (one backend per transaction). Evaluation switch: `TWINNIN_DB_POOLER_URL` (server-only
secret; unset = unchanged), set only inside two bounded windows, each ended in `finally` and verified
by connection holder. **DEV is back on direct connections now.**

**Scaling (24 workers, 20 users, 15 s per level, same request mix):**

| Busy functions | Direct: req/s · errors (protected) · peak edge conns | Pooler: req/s · errors (protected) · peak pooled conns |
|---|---|---|
| 4 | 111 · **0** (0 of 832) · 34 | 131 · **0** (0 of 980) · 7 |
| 12 | 113 · **35** (1 of 280) · 40 | 122 · **0** (0 of 301) · 8 |
| 24 | 113 · **263** (**92 of 216**) · 33 | 113 · **0** (0 of 215) · 8 |

**Load harness under the pooler (same stages as §2):** warm / 10 / 20 users — **0% errors** (direct:
0 / 0 / 1.06%); p95 514 / 438 / 627 ms; **p99 at 20 users 3,255 ms** (direct 565); stress — **0% errors**
but **p95 5,176 ms, p99 17.8 s → breaker tripped on latency** (direct tripped on errors). Requests now
**queue** instead of failing: the pooler used only ~8 backend connections. **Pooling alone does not meet
the targets** — it removes the errors (including every protected-path 5xx) and exposes the pool size
as the next limit.

**Rate limits under the pooler:** exact — a timed burst at the top of a window: 600 served, 48 refused,
identical to direct; protected paths 200 with the budget exhausted. (In the stress stage the burst
served 648/648 because queueing stretched it past the one-minute window — a measurement artefact,
shown by the timed rerun.)

**Functional regressions under the pooler:** security 112/0 · chat 123/0 · dates 65/0 · game **81/81**
on the second window. The **first** pooler window's game run exited 1 and its output was not captured
(only the last three lines, all PASS) — **unexplained; recorded, not dismissed.**

**Proposed smallest safe correction (not adopted — needs approval):** (1) route Edge Functions through
the transaction pooler (set the switch on DEV); (2) then raise the pooler's `default_pool_size` within
the existing 60-connection database (not a bigger database) and re-measure p99 and stress; (3) re-run
the game suite under the pooler three times to close the unexplained exit. Rule 73 holds: the
connection stays server-only and no schema exposure changes.

## 9. CR-052 tuning and adoption on DEV (2026-11-18)

**Pool size, measured.** Two bounded runs (the first was confounded — unpaced game drivers exhausted
the hourly invite limit, so later sizes saw lighter load; the second paced one game per pair per 30 s,
0 throttles, equal workload). Headroom guard: stop at 49 client connections (60 − 3 reserved − 8 kept
for administration, migrations and safety-critical requests); never reached.

| Pool size | 20 users p50/p95/p99 ms | Stress p95/p99 ms | Errors | Protected 5xx | Peak pooled (active) | Peak total conns |
|---|---|---|---|---|---|---|
| platform default (behaves as ~15) | 219 / 507 / 758 | **10,864 / 12,659 — breaker** (16 of 16 active) | 0 | 0 | 16 (16) | 32 |
| 15 (first run) | 207 / 382 / 595 | **13,442 / 15,793 — breaker** | 0 | 0 | 16 (16) | 33 |
| 20 | 216 / 530 / 684 | 1,146 / 2,178 | 0 | 0 | 20 (10) | 36 |
| **25** | 212 / 772 / 1,222 · (first run 216 / 472 / 740) | **414 / 616** · (first run 379 / 1,416) | 0 | 0 | 15–17 (≤ 5) | 31–34 |
| 30 (first run) | 205 / 422 / 617 | 496 / 1,597 | 0.05% | 0 | 17 (10) | 34 |

**Protected paths during connection saturation** (not only with a budget exhausted): at every size,
zero 5xx — but at the default and 15, protected p95 reached ~9–10 s (queued behind everything else).
At 25 protected p95 stayed 303–577 ms. **Size 25 is the smallest that meets every target at 20 users
and under stress, twice.**

**Adopted as DEV default** (conditions met: connection limits held; transaction semantics reviewed and
regressions green under the pooler; game suite 3/3 clean in full output). **Rollback verified:**
`python -I tests/hosted/pooler_mode.py rollback` → backends `postgres.js` (direct), switch unset, pool
size back to default; `adopt` → `Supavisor`, size 25. Current state: **pooler, size 25.**

**Regressions under the adopted pooler:** security 112 · admin 21 · restriction 34 · support 36 ·
analytics 33 · connection 67 · chat 123 · discovery 64 · dates 65 · date safety 45 · notifications 96
(after draining a 310-item notification backlog my load runs queued — stub provider, nothing sent) ·
resources 14 · entitlements 11 · venue 32 · authorization 19 · calls 128 · game **83/83 ×5** (two new
checks on the round-2 answers).

**The intermittent game failure is REPRODUCED, not explained:** one more run (after adoption) failed
the same way — `games-complete` → `409 round_still_open` — with full output; the two round-2 answers
were unchecked, so the cause was hidden. They are checked now; 5 runs since, all 83/83. Tally under the
pooler: **2 failures in 12 runs**; under direct connections, 0 in ~6 (too few to call it
pooler-specific). OPEN until the next occurrence shows the failing answer.

**US East/West probes — NOT RUN.** Approved within US$2 and prepared (`tests/hosted/us_probe/`: e2-micro
×2 with `--max-run-duration=2h --instance-termination-action=DELETE`, no service account, SSH keys
blocked, serial-console results, live-price ceiling check, cleanup with listing). **Blocked: `gcloud`
needs an interactive re-authentication** only the owner can do; nothing was provisioned. C17 X14
recorded. US numbers remain MODELED (§4) until then.

## 10. Real US East / West measurements (2026-11-19) — MEASURED, replacing the §4 model

Two `e2-micro` VMs (project `twinnin-513703`; approved ceiling US$2; live-price worst case US$0.33),
`--max-run-duration=2h --instance-termination-action=DELETE` (deletion did not depend on the script),
no service account or scopes, project SSH keys blocked, only three synthetic users' short-lived tokens
and the publishable key in metadata; results via the serial console. **Pooler at size 25.**

| Endpoint (p50 / p95 / p99 ms) | us-east1-b | us-west1-b |
|---|---|---|
| safety-resources | 153 / 318 / 817 | 155 / 207 / 338 |
| restriction-status | 217 / 342 / 653 | 223 / 341 / 500 |
| connections-list | 216 / 332 / 819 | 222 / 363 / 608 |
| games-state | 187 / 272 / 549 | 194 / 484 / 1,299 |
| profile-readiness | 243 / 409 / 653 | 226 / 274 / 454 |
| matches-list | 193 / 324 / 480 | 199 / 309 / 372 |
| **requests / errors** | **270 / 0** | **270 / 0** |

45 sequential keep-alive requests per endpoint per region (3 users × 15) — small samples, so p99 is
the worst of ~45, not a stable percentile. **All under the approved p95 ≤ 1 s and p99 ≤ 2 s.**

**The §4 model was wrong, and is withdrawn.** TCP round-trip from the VMs was only 13 ms (east) and
9 ms (west): `*.supabase.co` terminates at a nearby edge, not in Montreal, so "total minus RTT" never
isolated server time — the edge→`ca-central-1` hop sits inside every request. The same applies to the
workstation figures in §2. Measured US latency is in line with (west: slightly better than) the
workstation path.

**Cleanup, verified independently through Google Cloud:** `instances list`, `disks list`,
`addresses list` all empty; audit log: east inserted 02:07:36, deleted 02:11:23 (≈ 3 min 47 s); west
inserted 02:07:53, deleted 02:11:46 (≈ 3 min 53 s). **Estimated charge: under US$0.01** (≈ 7.7
VM-minutes of e2-micro + ephemeral IPv4 + negligible disk and egress; free-tier eligible). The
Compute Engine API remains enabled on the project (no cost without resources).
