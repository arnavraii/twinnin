# M11-F — Security & QA (first checkpoint): game-suite isolation, M11-A follow-ups, admin browser check

**Status: first checkpoint PASS / FROZEN (2026-11-18) — this checkpoint, not the M11-F phase.**
Second checkpoint (security) at §4. *Earlier status:* CHECKPOINT ON DEV — RETURNED FOR APPROVAL.
M11-A PASS / FROZEN. M11 OPEN.
**M11-B, C, G not started. CR-049 draft only — no real-user environment.** This is the first
M11-F checkpoint: the rest of M11-F (security review / penetration test, load, CA/US latency,
iOS + Android device QA, accessibility) has not started.

## 1. What was done

| Item | Result |
|---|---|
| **Hosted game-session suite isolation** | Two test-environment defects, fixed by isolation — the server's random prompt selection and its option validation are **unchanged**: (1) **catalogue** — the suite's own prompts gain reviewed `en-US` renderings and its English players play in `en-US`, a locale **only its prompts render on DEV**, so the server's own choice can only land on them; the premise is **checked at runtime** (the suite stops `NOT RUN` if another prompt ever renders `en-US`); (2) **pair state** — chemistry evidence is pair-level and the reused alice/bob pair carried ~250 rounds from M7 renderer/device work, so a **fresh synthetic `.invalid` trio** is created per run. Also fixed: the audit-leak check's unanchored `(early|late)` matched "esca**late**d" in M10-D's support rows — now whole words, with a negative control (`escalated` → no match, an option key → match). **81/81.** |
| **CR-050 disclosure parity** (decision 2) | Migration **0086**: to other users a restricted and an ineligible counterparty are now indistinguishable — both stay listed in connections, read-only with history (an ineligible one used to vanish); date reads / cancel / check-in no longer depend on the counterparty's eligibility; both are hidden from matches. A blocked pair and a deleted account still disappear (different events). SQL P0–P6, hosted 3 checks. |
| **SF-09 on refusal** (decision 3) | The transport signals any `account_restricted` refusal (and nothing else — a `cannot_send` does not); the shell re-reads the status and shows SF-09 — **never over a protected surface**: Help (list, compose, thread), SF-09 itself and the appeal, and safety resources mark themselves `ProtectedSurface`. Data rights has no consumer screen yet; when it is built it must carry the marker. |
| **Admin browser verification** (CHANGES) | Loopback stand-in, review port (your 8787 console untouched): moderator — form hidden until a violation review; only *Temporary* offered; applied and listed with rationale; **no Lift**. Safety lead — all three kinds; Lift with reason works. Appeal case — restriction facts shown (operators only); generic Resolve hidden; the **applying lead is refused** ("You applied this restriction…"); an **independent lead lifts** → resolved *Restriction lifted*, decision buttons gone; French renders. One UI defect found and fixed: *Take this request* showed on a resolved case. Evidence: `Implementation/hosted-evidence/m11a-admin/` (3). |

## 2. Tests — reported separately

**PASSED (2026-11-18, hosted DEV unless stated):**
SQL 86 migrations · 0 failures · 331 assertions (400: 58) · game session **81/81** · restriction **34/0** ·
authorization **19/0** · admin/moderation **21/0** · support **36/0** · connection + safety **67/0** · chat
**123/0** · calling **128/0** (DEV LiveKit up for the run, down after) · dates **65/0** · date safety
**45/0** · discovery/match **64/0** · notifications **96/0** · safety resources **14/0** · entitlements
**11/0** · Flutter **587** (analyze: the 2 known infos) · Deno **72/0** · CI **9/9** · rollback PASS ·
admin browser check (stand-in) PASS.

**FAILED:** none.

**NOT EXECUTED (never counted as passes):**
- `venues_booking_e2e` — needs the DEV venue provider switched to `dev_fixture` (left on Google).
- Google Places suites (`places_e2e`, key restriction, quota, usage) — external quota; unchanged since M9-B.
- Device suites (Android calls/chat/notifications/date-safety pairs, real FCM) and **all iOS** — no device run this checkpoint; iOS needs the deferred Mac.
- Security review / penetration test, load test, CA/US latency validation, accessibility audit — M11-F scope, not started.
- Admin console against **hosted** DEV in a browser — signing in sends a password to an off-machine IdP (manual for you); every server behaviour behind it is hosted-proven.

## 3. Decisions (approved 2026-11-18)

1. Checkpoint **APPROVED** (frozen; the 81/81 result and its isolation guarantees preserved).
2. Order: **security / pen-test scope → load + CA/US latency → Android device QA.**
3. Venue fixture switch **APPROVED** — temporary, controlled, reversible (done, §4).
Admin browser verification against the stand-in accepted for that checkpoint; **hosted DEV operator
sign-in remains unverified.**

## 4. Second checkpoint — security (2026-11-18) — PASS (automated checkpoint; not beta clearance)

**Plan and findings:** `M11/M11F-Security-Plan.md` (risk ranking R1–R11, Tier A automated vs Tier B
independent assessor, coverage matrix, findings, not-executed list).

**Venue-booking regression under a controlled switch** — `tests/hosted/venue_fixture_run.py`:
recorded the original provider by **secret digest** (`google_places`; the Places key's digest held
and compared, never printed) and confirmed the deployed endpoint agreed → switched to `dev_fixture`
→ ran `venues_booking_e2e` → **restored in `finally`** → verified independently: provider digest back
to `google_places` **PASS**, Places key digest identical **PASS**, deployed endpoint reports
`google_places` **PASS**. Suite **32/0**. Evidence `hosted-evidence/m11f/venue_fixture_run-2026-11-18.txt`.

**Automated security tier** — `tests/hosted/security_probe_e2e.py` (new): **92 checks, 0 failures,
5 findings** (evidence `hosted-evidence/m11f/security_probe-2026-11-18.txt`, scanned: no credential).
Two first-run expectations of mine were wrong and are corrected with a note in the test (rule 58):
scheduler endpoints refuse with an opaque 200 by design; a report on an unknown id is a finding,
not a required control. One transport timeout → one retry; a second timeout is never a refusal.

**Findings:** F1 Medium — no general request throttling (chat-send, safety-report, discovery-feed
30/30) · F2 Medium — duplicate reports all stored · F3 Low — `safety-report` existence oracle (404 vs
200) · F4 Low — job secret compared with `!==` in three functions · F5 Info — inconsistent scheduler
refusal shape. **No Critical or High. Nothing patched** — F1–F3 change product behaviour (rule 2).

**PASSED:** security probes 92/0 · authorization 19/0 · venue booking 32/0 (with verified restore) ·
CI security gates 9/9.

**Decisions (2026-11-18):** PASS, findings into remediation · F1+F2 → one CR (**CR-051**) · F3 →
interaction context, one neutral answer · F4+F5 fix now · assessor selection begins now; the test runs
after the Mediums are fixed and load/latency is done.

## 5. Third checkpoint — remediation (2026-11-18) — PASS / FROZEN

**Approved 2026-11-18:** F1–F5 closed on DEV (112/112 automated checks, no remaining findings in that
suite) — **not** independent penetration-test clearance. Rate limits accepted **provisionally** (30
messages/min, 20 feed pages/min, 600 requests/min overall), to be revisited on 2027-05-18 against
observed beta traffic, never treated as capacity assumptions. Protected-path exemptions, duplicate-
report evidence, counts and audit records preserved; the security probes are permanent regressions.
Transaction pooler (6543) for tests; the session-pooler (5432) drops are an infrastructure item.

F1–F5 remediated and re-verified on DEV — detail and evidence in `M11F-Security-Plan.md` §7. Migration
**0087**; `_shared/ratelimit.ts`, `_shared/secret.ts` (+ tests); `serve()` third gate; `safety-report`,
`admin-moderation`, four secret-checked endpoints; app copy for a throttled send; admin console.
All 69 functions redeployed; gateway JWT settings verified. Assessor selection begun (criteria, scope,
C17 **X13** — no vendor contacted). Evidence: `hosted-evidence/m11f/`.

**PASSED:** security probes **112/0, 0 findings** · admin 21 · restriction 34 · support 36 · analytics 33 · connection+safety 67 · chat 123 · discovery 64 · game 81 · dates 65 · date safety 45 · notifications 96 · resources 14 · entitlements 11 · venue booking 32 (controlled switch, restore verified) · authorization 19 · calling 128 (LiveKit up, then down) · SQL 87 migrations / 0 failures / 336 assertions (410: 41 checks) · Flutter 588 · Deno 78 · CI 9/9 · rollback · admin browser (stand-in).
**FAILED:** none in the final runs. (First pass: admin, notifications, discovery, game — all test
environment or harness, explained in the plan §7, all re-run green.)
**NOT EXECUTED:** independent penetration test (selection only) · load + CA/US latency (next) · Android
device QA · APK/IPA review · operator MFA / admin console on hosted DEV · Auth config review · SCA ·
TLS/headers · Places suites · all iOS.

**FAILED:** none.
**NOT EXECUTED:** independent penetration test · APK/IPA binary review · operator MFA and the admin
console against hosted DEV · Auth configuration review · dependency/SCA scan · TLS/header review ·
LiveKit room isolation beyond M8-D · DoS/load · device push-token abuse · Places suites · all iOS.

## 6. Fourth checkpoint — load and Canada/US latency (2026-11-18) — DEV BASELINE ACCEPTED, remediation OPEN

Detail: `M11/M11F-Load-Latency.md`. Bounded, circuit-broken test of shared DEV (smallest compute,
60 Postgres connections); 10 connected pairs + real game rounds, chat, discovery, dates, call API,
safety screens. **Realistic 20 users: 29 req/s, p95 390 ms, 1.06% errors**; stress tripped the breaker
(7.5%). Bottleneck: **Postgres connections** — per-function, per-isolate pools (diagnostic: 4 functions
at ~88 req/s → zero errors). Rate limits held exactly under load; protected paths stayed open with one
person's general budget exhausted, but returned some 500s when the platform itself saturated. US
latency **modeled, not measured**.

**PASSED:** load harness stages warm / realistic-10 (0% errors) · rate limits under load · protected
access with an exhausted general budget · p95/p99 thresholds at realistic load.
**FAILED:** error rate < 1% at 20 users (1.06%) · no protected 5xx under saturation · stress stage
(breaker tripped).
**NOT EXECUTED:** real US / verified-Canadian probes · notification dispatch fan-out · call media ·
venue search · soak · production-sized environment · platform server logs · device-side latency.

## 7. Fifth checkpoint — performance remediation evaluation (2026-11-18) — CHANGES (pooler direction approved)

CR-052 evaluated (`M11F-Load-Latency.md` §8): root cause is **direct** per-isolate connections; the
transaction pooler removes every 5xx (protected paths included) but queues under stress — the next
limit is the pooler's pool size. DEV restored to direct. US runner: **proposal only, nothing
provisioned**. Pen-test vendor long-list (unverified, nobody contacted): security plan §6a.

**PASSED:** pooler scaling 4/12/24 functions 0 errors · pooled load warm/10/20 users 0% errors ·
rate limits exact under both modes · protected access with exhausted budget · security 112 · chat 123 ·
dates 65 · game 81 (second window) · switch restored twice, verified.
**FAILED:** pooled p99 at 20 users (3.3 s > 2 s) · pooled stress (p95 5.2 s, breaker) · direct-mode
protected-path 5xx (unchanged baseline) · game exit 1 in the first pooler window (unexplained).
**NOT EXECUTED:** pool-size tuning · real US East/West probes · Android device QA (next) · soak ·
production-sized environment.

## 8. Sixth checkpoint — CR-052 tuned and adopted on DEV; Android device QA (2026-11-18) — superseded by §9

**Performance** (`M11F-Load-Latency.md` §9): pool size 25 meets p95 ≤ 1 s, p99 ≤ 2 s, < 1% errors and
zero protected 5xx at 20 users **and under stress**, twice; the platform default (~15) does not.
Pooler adopted as DEV default at 25 with a verified rollback (`tests/hosted/pooler_mode.py`). Full
hosted regression green under it. Intermittent game failure reproduced (2 of 12 pooler runs), now
instrumented, **not explained**. US probes **not run** — `gcloud` needs the owner's re-authentication.

**Android device QA — EMULATOR (`emulator-5554`), not a physical device:**

| Journey | Result |
|---|---|
| Restriction handling (new `restriction_device.sh`): SF-09 with scope, date, category, still-available list, Appeal + Continue; connection still listed; Block/Report in reach; history reads; composer states the sender's restriction; lifted after, audited | **PASS** |
| Chat (`chat_device.sh`): thread, incoming message, reply typed and stored server-side | **PASS** |
| Calling (`calls_device.sh`): eligibility → token → room → two-way audio/video at the SFU → controls → end | **PASS** |
| Notifications (`notifications_device.sh`): timezone reported, quiet window stored, deferral in the device's zone, paired control | **PASS** |
| Onboarding → discovery → match (`new_user_journey.sh`): every screen through location PASS; **discoverability / match FAILED** — the emulator reports its cached Toronto position despite a Kenora fix, and Toronto partners' 20-candidate feeds are saturated by synthetic accounts | **FAIL (environment; not a product finding)** |
| Multiplayer game play on device; date planning on device | **NOT EXECUTED** — pair setups exist, no device scripts yet |
| Safety | Block/Report reachable (chat, restriction runs); safety resources not separately driven on device |

**Defects found by device QA:**
1. **FIXED — launch dead end.** The router rebuilt only on the session, not the profile; when readiness
   landed after the session at launch, the person sat on "That is everything." with no tabs and no
   way out (seen as a restricted user; not restriction-specific). Router now listens to both;
   `test/router_profile_race_test.dart` reproduces the ordering and was shown to FAIL without the fix.
   Flutter 589.
2. **OPEN — notification permission asked at launch.** `push_enabled` defaults true server-side and
   `NotificationsController.load()` calls `PushController.enable()` on every launch, so a new user gets
   Android's system permission dialog in the middle of onboarding — contrary to the controller's own
   "not at launch" contract. Needs a product decision on *when* to ask; not changed here.

**Harness defects found and fixed:** `mgmt_sql.py` returns JSON rows (a restriction was never applied
on the first device run); CRLF in pair-script ids; partner email not passed to the notification run;
a capture once caught another app (the emulator's Calendar, holding real account names) — **those
captures were deleted, and every device capture is now refused unless Twinnin is in front**.

**Environment hygiene:** 98 open probe reports closed via audited review (earlier); 310 due
notifications drained through the stub dispatcher; 346 location cells of today's synthetic accounts
removed (accounts and audit kept) — not enough to unsaturate Toronto, which holds older fixtures too.

**Pen-test vendor verification (nothing engaged):** CREST Marketplace confirms Packetlabs, Stingrai and
EliteSec (Penetration Testing, Canada); SecuredNet's page does not exist. Security plan §6b.

**PASSED:** pool-size tuning (25 meets all targets twice) · adoption + verified rollback · full hosted
regression under the pooler · game 83/83 ×5 + 81/81 ×3 · Android: restriction, chat, calling,
notifications · router race test (fails without fix) · Flutter 589.
**FAILED:** onboarding→match journey (emulator location + DEV saturation) · intermittent game failure
(2/12 under pooler; unexplained) · launch-time notification permission (product, open).
**NOT EXECUTED:** US East/West probes (`gcloud` re-auth) · device game play · device date planning ·
physical-device QA · iOS · soak · production-sized environment.

## 9. Seventh checkpoint — US probes, notification timing, device QA completed (2026-11-19) — CHANGES (closed by §10)

**US East/West — MEASURED** (`M11F-Load-Latency.md` §10): 540 requests, **0 errors**; p95 207–484 ms,
p99 338–1,299 ms across six endpoints in both regions — within the targets. Compute Engine API enabled
(approved); two e2-micro VMs, ≈ 3 min 50 s each, self-deleting (`max-run-duration`), deletion verified
independently (instances, disks, addresses empty; audit insert/delete pairs). **Charge < US$0.01.**
The §4 model is withdrawn: `*.supabase.co` terminates at a nearby edge (RTT 9–13 ms from the VMs).

**Notification-permission timing — DONE (approved: after the first mutual match, explanation + Not now,
never during onboarding).** `PushTokens.currentPermission()` (never asks); launch re-registration uses
it only; the toggle in You › Notifications still asks (the person's action). One-time offer
(informational interstitial; *Turn on notifications* / *Not now*; en + fr, fr pending review) when a
match moment closes **or** when the match list first holds a mutual match (a match the other person
completed shows this person no match moment), **never while a restriction is in force or before the
restriction status is known**, only while the platform is undecided and push is not switched off;
remembered per install (fails safe). Tests: push 5 new, notifications 1 new; Flutter **595**.
**Device proof:** onboarding → match with NOTHING pre-granted — no system dialog anywhere in onboarding;
the offer after the match; *Not now* leaves `POST_NOTIFICATIONS` ungranted.

**Toronto discovery cleanup (approved, narrow):** location cells removed for 447 generated synthetic
accounts (`newmatch.*`, `newuser.*` on `.invalid`); 879 accounts, all audit and the four named fixtures
kept; the partner's feed went from saturated (20) to 3.

**Intermittent `round_still_open` — cause found (most likely), not fixed:** the instrumented runs showed
`503 region_not_pinned` — our guard refusing a request the platform executed OUTSIDE `ca-central-1`
despite `x-region` (4 of ~1,200 requests in game runs; 0 of 600 in steady probes; cold starts of
less-used functions suspected). The guard held (nothing processed out of region). Raised as **CR-053**
(rule 61) — options, not implemented.

**Android device QA — EMULATOR `emulator-5554` (final build):**

| Journey | Result |
|---|---|
| Restriction (SF-09) | **PASS (rerun; first run FAILED on a one-shot assertion at 26 s, capture shows SF-09 correct)** |
| Chat | **PASS** |
| Notifications | **PASS** |
| Calling | **FAIL (flaky): run 1 the app could not reach DEV LiveKit; run 2 two-way, mute and camera PASS but A video not yet published at the ringing sample** |
| Onboarding to match + notification offer | **PASS (rerun after repeating the approved Toronto cleanup: 44 more generated cells; feed 20 to 5)** |
| Game play + date planning | **PASS** |
| Physical device | **NOT RUN** |

**Defects found and fixed during this checkpoint:** offer not reachable when the OTHER person
completed the match (now also on first match in the list); offer stacking on SF-09 for a restricted user
(now never while restricted). **QA finding, open (low):** the Play tab's invitation row is hard-coded
English and always reads "Chemistry Cards — accept", even for another game (rule 9; wrong game named).
**Environment:** the emulator degraded after 23.5 h (system ANR dialog in focus, load 6–11) — rebooted.
**Physical Android device: NOT RUN** — none attached.

## 10. Closing the seventh checkpoint's CHANGES (2026-11-19) — M11-F PASS / FROZEN

**Verdict on §9: CHANGES** — 1 approve after the calling rerun · 2 CR-053 approved · 3 fix the Play row now ·
4 physical device deferred to beta readiness (not an M11-F blocker) · 5 bounded wait + readiness approved.
The verdict's condition — "do not close M11-F until the calling rerun passes" — is met below.

**Calling harness (test-only, each documented in its file per rule 58).** `livekit_dev.sh up` now FAILS
unless LiveKit answers `/rtc/validate` on the device's LAN address within 30 s (it was a fixed sleep and an
unchecked curl); `android_qa.sh` reports a readiness failure as SETUP, never as a calling result. The
ringing check samples for up to 12 s inside the 45 s ring window; the assertion (A's audio AND video at the
SFU) is unchanged. **A third harness defect was found and fixed:** `device_ui.py dump()` never checked that
`uiautomator dump` succeeded and read whatever `ui.xml` held — on a live-video surface the dump often fails,
so the PREVIOUS screen's tree was asserted ("no Mute control" while the capture showed Mute). It now deletes
the file, requires success, retries four times, and otherwise exits 3 ("UI TREE UNREADABLE"); no assertion
was relaxed. This is the most likely cause of every earlier "flaky call surface" result.

**CR-053 (a) built** — `api_transport.dart` `regionRetrySafeEndpoints` (19 read-only + `games-round`,
`games-answer`, `games-ready`, `chat-send`), exact `503 region_not_pinned` only, at most 2 retries, everything
else fails closed; the server guard is unchanged. Tests: `test/region_retry_test.dart` 5,
`_shared/region_test.ts` 3 (incl. the guard runs before authentication, the database and the handler).
**(b)** the written question is drafted in `CHANGE-REQUESTS.md` CR-053 — **not sent** (it goes from the
product owner's Supabase account). C17 X3 annotated: placement is not guaranteed by the platform — open.

**Play invitation row** — localised (5 keys, en + fr; **fr pending human review**, rule 9) and bound to the
INVITATION's game through the shared `gameName()`; the sent row names its game too. Game titles themselves
are not translated: no approved fr-CA game names exist and none were invented.
`test/play_invitation_row_test.dart` 4 (Would You Rather named, Chemistry Cards as positive control, sent
row, fr-CA).

**Location-cell debt** — `tests/hosted/device_teardown.py`: after EVERY journey, pass or fail, the location
cells of the generated synthetic accounts created during that journey are removed (accounts, matches,
conversations and audit kept; named fixtures untouched; prints a count only). Game play + date planning now
run inside the orchestrator so they get it too. Each journey's app request log (endpoint, status, error
code, correlation id — what the app already logs) is kept beside its result.

**Final device run — emulator `emulator-5554`, final build, one uninterrupted run of all six:**

| Journey | Result |
|---|---|
| Restriction (SF-09) | **PASS** |
| Chat | **PASS** |
| Notifications | **PASS** |
| Calling (two-way video, mute, camera, end; device leaves the room) | **PASS** |
| Onboarding → match + notification offer (partner feed 5) | **PASS** |
| Game play + date planning | **PASS** |
| Physical Android device | **NOT RUN** — deferred to beta readiness (decision 4) |

Teardown removed 1–2 cells per journey. The run before this one failed restriction once (the app showed a
generic error instead of SF-09; the request log was not kept then, so the refusal behind it is
**unexplained**) and the call-surface reads (stale tree, above); restriction then passed alone and in this
run. Recorded, not hidden: if it recurs, the app log now names the refusal.

**Regression:** Flutter **604** passing (595 + 9), analyze = the 2 known infos · Deno `_shared` **81** ·
hosted game-session **83/83** (transaction pooler 6543) · CI gates harness_integrity, logging_rule,
migration_lint, flags_never_decide PASS · DEV LiveKit **down**.

**M11-F: PASS / FROZEN (2026-11-19)** on the verdict's stated condition. Carried forward, none required for
this checkpoint: physical Android QA (beta-readiness gate) · iOS (macOS + Apple account) · soak ·
production-sized environment · independent penetration test (no vendor engaged) · CR-053 (b) answer.

## 11. Remaining-scope run (2026-11-20) — RETURNED FOR REVIEW (M11-F OPEN)

Scope: `M11F-Remaining-Scope-Check.md` §4, run under the product owner's M11 execution direction (2026-11-20). DEV only;
no paid service, no external party, no production or beta infrastructure, no billing. Emulator runs and load runs were
never concurrent.

### 11.1 Defect found and fixed — concurrent round construction (0099)

`app.construct_game_round` took no lock on the session. `tests/hosted/game_round_race.py` makes both players request the
next round at the same instant. Before the fix, **22 of 30** simultaneous requests were correct. The failures were
`500` when both built the same round index, `409` refusals, and in one case two different rounds (0 and 1), which leaves
a session that can never complete. That is the `round_still_open` signature of the intermittent failure recorded in
§9.

Fix:
* **0099** takes the session row `FOR UPDATE`.
* `games-round` serves the round already open when construction finds one (rule 78). Only the "still open" refusal is
  converted; eligibility and ceiling refusals never are.

After: **45/45** across three runs, game suite **83/83**. **Permanent:**
* `e2e_game_session.sh` now runs the race probe on every game regression.
* `tests/ci/race_regression.sh` fails if the probe is unwired, made lenient, or the lock disappears. Proven to fail
  when unwired.

### 11.2 Android emulator journeys (`android_qa.sh`; emulator results are never a physical-device pass)

| Journey | Result |
|---|---|
| Restriction / safety (SF-09) | **PASS** |
| Chat | **PASS** |
| Notifications | **PASS** |
| Calls (two-way video, mute, camera, end) | **PASS** |
| Onboarding → discover → mutual match → notification offer | **PASS** (after a test-isolation fix, below) |
| Games + date planning | **PASS** |

* **Two earlier runs FAILED and are not counted:** emulator resource exhaustion. The AVD had been up 41 h at load
  average 23, with 2 GB RAM full and 590 MB in swap; apps took about 13 s to initialise. These are not product
  failures. The emulator was restarted with 4 GB.
* **Onboarding failed once, for an environmental reason.** The partner's feed was full (20 candidates) in central
  Toronto, where shared DEV accumulates synthetic accounts. Following the approved rule (isolation, never the product
  limit), the pair now moves north until the feed is not full, as `new_user_match_e2e` does. Documented in the
  script.
* **Privacy incident (screenshot, emulator):** one capture caught the notification shade over Twinnin, showing the
  owner's notifications. It was deleted immediately. The guard now also requires Twinnin to hold **window focus** and
  closes the shade before every capture (`android_qa.sh`).

### 11.3 Soak — bounded, 10 users, 30 min, circuit-broken (`load_latency.py --soak 30`)

| Run | Result |
|---|---|
| 1 | **FAIL — breaker tripped at about 22½ min** (16 errors in the last 100) |
| 2 | **PASS** |

**Run 1:**
* 8,792 requests; overall 0.25 % errors (status 0 transport errors and `503` with no error body, across every endpoint
  incl. protected `restriction-status`).
* p95 430 ms; Postgres active ≤ 4.
* Cause **not established**: the run kept no timestamps.

**Run 2:**
* **11,490 requests, 0 errors.**
* p50 217 · p95 406 · p99 644 ms; protected p95 381 ms; Postgres connections ≤ 33 of 60.
* The harness now records each error's time, endpoint and responder (`error_timeline`), so a recurrence can be placed.
* The 2,295 `429` responses are per-person rate limits doing their job under the harness's fast pace; they are not
  errors.

**OPEN:** run 1's burst may recur. The release blocker is protected-path 5xx under saturation; run 1 was not saturated,
but its burst included a protected path, so it is recorded, not dismissed.

### 11.4 Security and QA verification (DEV)

| Check | Result |
|---|---|
| Security probe, now with §9: jobs refuse consumer tokens, operator privacy actions refuse consumers, no `privacy` function client-executable, the M11-C/CR-055 workflow functions not client-executable, a ratchet on `authenticated` grants, the SQL-reachability checks | **137/137 PASS**, 1 informational finding |
| Probe corrections (rule 58, documented in the file) | Two M11-B job workers added to its designed lists; the throttle and protected-path checks moved inside the throttled window (they ran after a minute rollover) |
| Kill switch through the gateway (now ALL 23 restrictable endpoints) | **33/33 PASS** |
| Auth configuration review (read-only) | Recorded below; nothing changed |
| TLS / headers | TLS 1.0/1.1 refused · HTTP → HTTPS 301 · HSTS with preload · `nosniff` on all endpoints |
| APK review (debug build) | No service key, management token or provider credential · location coarse only · cleartext off · four exported components (launcher, FCM, url_launcher), all standard |
| Dependency advisories | Dart: 32 packages, none advisory/retracted/discontinued · npm (`postgres@3.4.5`, `supabase-js@2` → 2.119.2): **0 vulnerabilities** |

**Finding — grant hygiene (informational).** `authenticated` may EXECUTE 36 pre-M11 functions:

* 23 trigger functions: PostgreSQL refuses to call them directly.
* 8 invoker helpers: no added reach.
* **5 SECURITY DEFINER helpers DO answer about other people at the SQL level:** `is_interactive`, `is_participant`,
  `has_live_biometric_consent`, `policy.resolve`, `policy.pair_ceiling`. Measured in a rolled-back transaction as
  `authenticated`.

**No user-token path reaches SQL:**
* PostgREST refuses every domain schema (`PGRST106`), paired with the same call against `public` answering `PGRST202`;
* `anon` and `authenticated` are NOLOGIN;
* GraphQL is not enabled.

This is a permanent probe check (9e). **Proposal (needs a CR — RLS design):** make the five answer only for
`current_user_id()`, or move RLS onto invoker equivalents.

**Findings — Low (configuration; no change made):**
* `password_min_length` 6 (sign-in is OTP-only today);
* no CAPTCHA on sign-up;
* email OTP lifetime 1 h;
* `allowBackup` at the Android default. The session token is Keystore-encrypted and Keystore keys are never backed up,
  so it is not exported; still recommended off for release.
* DEV's test SMS-OTP numbers must never exist on a beta or production project (beta spec).

### 11.5 Hosted regressions (2026-11-20, after the soak)

| Suite | Passed | Failed |
|---|---|---|
| authorization | 19 | 0 |
| security probe | 137 | 0 |
| kill switch | 33 | 0 |
| restriction | 34 | 0 |
| admin | 21 | 0 |
| support | 36 | 0 |
| analytics | 33 | 0 |
| privacy entry | all | 0 |
| new user → match (M6 parity) | 80 | 0 |
| profile media | 36 | 0 |
| connection safety | 67 | 0 |
| chat | 123 | 0 |
| notifications | 96 | 0 |
| games + concurrent-round race | 83 + 15/15 | 0 |
| Guess Me | 96 | 0 |
| dates | 65 | 0 |
| date safety | 45 | 0 |
| venues / booking | 32 | 0 |
| safety resources | 14 | 0 |
| entitlements | 11 | 0 |
| calls (DEV LiveKit up for the run, then **down**) | 128 | 0 |

**Rerun, with the first attempt not counted:**
* **privacy entry:** my runner omitted its operators argument.
* **notifications:** 69+ stale test notifications from today's journeys and soak were in the queue. They were drained
  through the stub dispatcher, which sent nothing, then the suite was rerun.
* **venues/booking:** the suite refuses to run unless the venue provider is `dev_fixture`. The provider was switched for
  the run, restored to `google_places` on exit, and the restore was verified independently (the suite refuses again).

### 11.6 CI gates — every one, by name (2026-11-20)

| Gate | Result |
|---|---|
| `calling_privacy.sh` | PASS |
| `calling_privacy_selftest.sh` | PASS |
| `firebase_allowlist.sh` | PASS |
| `flags_never_decide.sh` | PASS |
| `fr_review.sh` | PASS |
| `harness_integrity.sh` | PASS |
| `logging_rule.sh` | PASS |
| `matching_coverage.sh` | PASS |
| `migration_lint.sh` | PASS |
| `notification_payload.sh` | PASS |
| `race_regression.sh` (new) | PASS |
| `rollback_recovery_container.sh` (runs `rollback_recovery.sh`) | PASS |
| `safety_never_paywalled.sh` | PASS |
| `schema_qualification.sh` | PASS |
| `sql_suites_container.sh` (99 migrations, 48 suites) | PASS |

Also: Flutter **677** · analyze = the 2 known infos · Deno **95**.

### 11.7 NOT RUN (never counted as passes)

* Physical Android device; iOS (needs a Mac and an Apple account).
* `places_e2e`: calls the paid Google Places API.
* Independent penetration test: no vendor engaged.
* Production-sized load.
* Release-mode APK review (a debug build was reviewed).
* LiveKit room isolation beyond the M8-D token-scope tests.
* CR-053 (b): the question is not sent.

### 11.8 DEV state afterwards

All 64 jurisdictions `dev` · 7 privacy switches OFF · notification queue drained · venue provider `google_places`
(verified) · DEV LiveKit **down** · emulator up (4 GB). No production infrastructure, billing or real-user beta.

### 11.9 Open, for review

1. Run 1's unexplained error burst (watch with the new timeline).
2. The definer-helper hardening CR (§11.4).
3. The Low configuration findings, for the beta environment spec.
4. SY-12 French at editorial approval.
5. The NOT RUN items in §11.7.

## 12. Product-owner decisions on §11, and the follow-up (2026-11-20 → 2026-11-24) — APPROVED (2026-11-24)

**Verdict on §11: CHANGES. The checkpoint is accepted; final closure of M11-F is pending.** Decisions:

1. The §11 testing checkpoint: **APPROVED**.
2. A narrow security CR for the five definer helpers: **APPROVED** → CR-056, built below.
3. Sign-up abuse protection, shorter OTP lifetime, Android backup restriction and no test OTP identities as **beta
   security requirements**: **APPROVED** → `M11E-Beta-Environment-Spec.md` §4 (S1–S5). Each is validated for usability
   and security before activation. Nothing is activated.
4. SY-12 French: **PENDING**. No approval recorded; the six pairs are listed in §12.4.

### 12.1 CR-056 — the five SECURITY DEFINER helpers answer only about the caller (0100)

**Investigated first:**
* Only RLS needs any of them as `authenticated`: `is_participant` in 6 policies and `is_interactive` in 1, always
  called with `app.current_user_id()`.
* `has_live_biometric_consent`, `policy.resolve` and `policy.pair_ceiling` are used by no policy.
* Edge Functions call them over the server connection, which this change does not affect.

**Change (0100):**
* Two caller-bound wrappers, `app.rls_caller_is_participant(conversation)` and `app.rls_caller_is_interactive()`,
  neither of which takes a user argument.
* The 7 policy expressions are switched with `ALTER POLICY`. Meaning unchanged; nothing dropped.
* EXECUTE on all five originals is **revoked** from `public`, `anon` and `authenticated`.

**Evidence — suite 490 (DEV 22/22, local PASS):**
* direct SQL as `authenticated` is refused for each original (A1–A5), with the server role still calling all five
  (A0, positive control);
* the wrappers answer only for the caller and take no user argument (B1–B5);
* RLS keeps its meaning: A sees and votes on its own plan and is refused on another pair's; a participant who is not
  interactive cannot vote (C1–C8);
* grants (D1–D3).

**Elsewhere:**
* Local SQL: all 49 suites pass.
* Security probe **138/138, 0 findings**: the §11 informational finding is closed, and the ratchet now covers 33
  grants (−5 originals, +2 wrappers).
* authorization 19/19.

**Unchanged (rule 76):** a caller with arbitrary SQL can still set the identity GUC. RLS remains defence in depth.

### 12.2 Soak investigation — run 1's burst

The harness now records, per stage:
* `error_timeline`: time, endpoint, endpoint class (protected or general), status, code and responder;
* `by_endpoint`: count, errors, throttled and p95 for every endpoint;
* `db_timeline`: Postgres connections and active backends every ~30 s.

**Repeat soak (10 users, 30 min, same breaker): PASS.**

| Measure | Result |
|---|---|
| Requests | 11,847 |
| Errors | **0** |
| Latency | p50 155 · p95 340 · p99 714 ms |
| Protected endpoints | p95 284 ms (`restriction-status` 266, `safety-resources` 303) |
| Postgres | 18–27 connections of 60, ≤ 4 active |

Throttling was the invitation limit catching the harness's frequent invites (2,330 of 2,420) and 50 rapid call starts.
These are rate limits doing their job, not errors.

**Conclusion, stated as far as the evidence goes:** run 1's burst has **not recurred** in two instrumented 30-minute
runs (11,490 and 11,847 requests, 0 errors). Its cause is **not established**. Run 1 was not saturated (≤ 4 active), and
its errors had no application error code, which points away from our functions. That is inference, not proof. It stays
OPEN, watched by the new timeline.

### 12.3 CI gates — every one, by name (2026-11-24)

| Gate | Result |
|---|---|
| `calling_privacy.sh` | PASS |
| `calling_privacy_selftest.sh` | PASS |
| `firebase_allowlist.sh` | PASS |
| `flags_never_decide.sh` | **FAIL, then PASS** — see below |
| `fr_review.sh` | PASS |
| `harness_integrity.sh` | PASS |
| `logging_rule.sh` | PASS |
| `matching_coverage.sh` | PASS |
| `migration_lint.sh` | PASS |
| `notification_payload.sh` | PASS |
| `race_regression.sh` | PASS |
| `rollback_recovery_container.sh` (runs `rollback_recovery.sh`) | PASS |
| `safety_never_paywalled.sh` | PASS |
| `schema_qualification.sh` | PASS |
| `sql_suites_container.sh` (100 migrations, 49 suites) | PASS |

`flags_never_decide.sh` failed first on a **gate defect**. It took any `function app.X(` text as a definition, so 0100's
`revoke … on function app.is_interactive(uuid)` made it go blind. It now matches only `create [or replace] function`,
documented in the file (rule 58). **Proven still to fail:** a temporary migration whose `is_interactive` calls a flag
made the gate FAIL; once removed, it passes.

### 12.4 SY-12 — the six pairs, for editorial approval (PENDING; nothing recorded in the ledger)

| Key | English | fr-CA (draft, unreviewed) |
|---|---|---|
| `regionUnavailableHeadline` | Not available where you are right now | Non disponible là où vous êtes pour le moment |
| `regionUnavailableBody` | Twinnin isn't available in your region at the moment, so new matches, messages, games, calls and date plans are on hold. Your conversations and history are kept. | Twinnin n'est pas offert dans votre région pour le moment : les nouveaux matchs, messages, jeux, appels et rendez-vous sont en pause. Vos conversations et votre historique sont conservés. |
| `regionUnavailableStillAvailable` | You can still read your conversations, block and report, use safety resources, contact Help & support, appeal a decision, and access, download or delete your data. | Vous pouvez encore lire vos conversations, bloquer et signaler, utiliser les ressources de sécurité, communiquer avec Aide et soutien, faire appel d'une décision, et accéder à vos données, les télécharger ou les supprimer. |
| `regionUnavailableHelp` | Help & support | Aide et soutien |
| `regionUnavailableSafety` | Safety resources | Ressources de sécurité |
| `regionUnavailableContinue` | Continue | Continuer |

### 12.5 Kept, and explicitly OPEN

**Kept:** the concurrent-round regression (in every game regression; `race_regression.sh`).

**OPEN — not run, never counted as passes:**
* physical Android device;
* iOS;
* independent penetration test (no vendor);
* release-mode APK review;
* production-sized load testing;
* `places_e2e` (paid API);
* CR-053 (b).

Also open:
* run 1's burst;
* SY-12 French approval;
* S1–S5 validation, at beta activation.

**DEV afterwards:**
* 0100 applied; all 64 jurisdictions `dev`; 7 privacy switches OFF; DEV LiveKit down;
* venue provider `google_places`;
* emulator not running.

No production infrastructure, billing or real-user beta. M11-G not started.

## 13. Final product-owner decisions on §12, and the close (2026-11-24) — M11-F ENGINEERING PASS / FROZEN

**Verdict on §12: CHANGES, then close.** Decisions:

1. CR-056 and the §12 security remediation: **APPROVED**. Accepted: probe 138/138, suite 490 22/22, the latest soak.
2. The six SY-12 French strings: **APPROVED with two edits**, applied exactly. The English rights sentence now offers a
   **request** for access, export or deletion, because those workflows are not active. All six pairs are recorded as
   **product-owner editorial approval, never linguistic certification**.
3. After these pass, M11-F **engineering closes as PASS**. **Beta-readiness stays OPEN** (§13.4).
4. Run 1's soak burst is a **monitored finding**. Its cause is **not known** and is not claimed.
5. All 15 CI gates are kept and reported by name.

### 13.1 SY-12, as approved

| Key | English | fr-CA |
|---|---|---|
| `regionUnavailableHeadline` | Not available where you are right now | **Non disponible dans votre région pour le moment** (edited) |
| `regionUnavailableBody` | Twinnin isn't available in your region at the moment, so new matches, messages, games, calls and date plans are on hold. Your conversations and history are kept. | Twinnin n'est pas offert dans votre région pour le moment : les nouveaux matchs, messages, jeux, appels et rendez-vous sont en pause. Vos conversations et votre historique sont conservés. |
| `regionUnavailableStillAvailable` | You can still read your conversations, block and report, use safety resources, contact Help & support, appeal a decision, and **request access to, export or deletion of your data**. (edited) | **Vous pouvez toujours consulter vos conversations, bloquer ou signaler une personne, utiliser les ressources de sécurité, communiquer avec l'aide et le soutien, faire appel d'une décision et demander l'accès à vos données, leur exportation ou leur suppression.** (edited) |
| `regionUnavailableHelp` | Help & support | Aide et soutien |
| `regionUnavailableSafety` | Safety resources | Ressources de sécurité |
| `regionUnavailableContinue` | Continue | Continuer |

**Ledger:** six entries, reviewer `product-owner-editorial`, approval kind `product_owner_editorial`, dated 2026-11-24.
Each is hashed over the exact English and French pair, so a later edit makes it STALE. The inventory reports **app:
0 unreviewed, 0 stale**.

### 13.2 Validation

| Check | Result |
|---|---|
| Placeholders, English vs French, all six | Match (none in either) |
| `region_unavailable_test.dart` | 8/8 PASS |
| Layout at 200%, en-CA and fr-CA | PASS, no overflow |
| Accessibility, both locales | PASS: Android tap target, labelled tap target, text contrast |
| Approved wording | Asserted present; the old "download or delete" wording asserted absent |
| `fr_layout_qa_test.dart` | PASS. SY-12 was **added** to the bilingual layout QA at 100% and 200%; no approved copy truncated |
| `restriction_test.dart` | PASS |
| Full Flutter suite | **681/681 PASS** |
| `flutter analyze` | No errors or warnings; 2 info-level deprecations in `picker_state_test.dart`, a file not touched |
| `fr_review.sh` | PASS |

**A harness defect found and fixed.** The first inventory rebuild ran without the DEV environment loaded.
`mgmt_sql.py` crashed, and `fr_review.py` read the empty output as "no rows", rewriting `inventory.json` without its
seven database surfaces (`fr_review.sh` then failed on 322 orphaned drafts). The inventory was rebuilt with the
environment, and all surfaces are back. `fr_review.py` now **fails closed**: a helper that did not succeed is a failed
read, and the inventory is not written. Proven by running it without the token: it stopped, and the inventory was
byte-identical afterwards. Documented in the file (rule 58).

**Noted, not changed:** the approved **SF-09** "still available" sentence (`restrictionStillAvailable`) still says
"access, download or delete your data", in both languages. The same reasoning as decision 2 applies to it, but it was
not part of this decision, so it is unchanged. It is listed for the owner.

### 13.3 CI gates — every one, by name (2026-11-24, after the SY-12 change)

| Gate | Result |
|---|---|
| `calling_privacy.sh` | PASS |
| `calling_privacy_selftest.sh` | PASS |
| `firebase_allowlist.sh` | PASS |
| `flags_never_decide.sh` | PASS |
| `fr_review.sh` | PASS |
| `harness_integrity.sh` | PASS |
| `logging_rule.sh` | PASS |
| `matching_coverage.sh` | PASS |
| `migration_lint.sh` | PASS |
| `notification_payload.sh` | PASS |
| `race_regression.sh` | PASS |
| `rollback_recovery_container.sh` | PASS |
| `safety_never_paywalled.sh` | PASS |
| `schema_qualification.sh` | PASS |
| `sql_suites_container.sh` | PASS |

### 13.4 Status

**M11-F ENGINEERING: PASS / FROZEN (2026-11-24).**

**M11-F beta-readiness: OPEN.** These are not run and are never counted as passes:
* physical Android device;
* iOS;
* independent penetration test;
* release-mode APK review;
* production-sized load;
* Google Places (`places_e2e`);
* CR-053 (b);
* beta security settings S1–S5.

**Monitored:** run 1's soak burst. The cause is not known.

**Next:** the M11-G scope and dependency review, `M11/M11G-Scope-Check.md`, at its approval gate. Nothing in it is
built or created.
