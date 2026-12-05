# M11-F — Security & penetration-test plan (risk-based), and the first automated run

**Status: F1–F5 REMEDIATED AND RE-VERIFIED ON DEV (CR-051 + hardening, §7) · independent pen test NOT
STARTED — vendor selection begun (§6) · 2026-11-18.** The checkpoint that found F1–F5 was approved as an
automated security checkpoint, **not** security clearance for beta.
*Earlier status:* PLAN DEFINED · AUTOMATED TIER RUN ON DEV.
Approved direction: M11-F decision 2 (security first, then load / CA-US latency, then Android QA).
This document separates **what we test ourselves** (automated, repeatable, on DEV with synthetic
`.invalid` accounts) from **what needs an independent assessor**. An automated pass is **never**
reported as a penetration test, and an unexecuted item is never a pass. Rules 73–82 and every
approved privacy/safety control are preserved; nothing here changed product behaviour.

## 1. Risk ranking (what an attacker would most want, and what it would cost a user)

| # | Asset / harm | Likely attacker | Rank |
|---|---|---|---|
| R1 | Another person's messages, photos, answers, date plans (cross-user isolation) | any account holder | **Critical** |
| R2 | Operator powers — reports, restrictions, appeals, diagnostics (privilege escalation) | account holder; compromised operator | **Critical** |
| R3 | Acting as someone else (authentication bypass, forged / replayed tokens) | anyone | **Critical** |
| R4 | Escaping a restriction or the eligibility gate (CR-047, rule 63) | restricted / ineligible user | High |
| R5 | Private photos outside the signed path; replacing a reviewed photo | account holder | High |
| R6 | Harassment at volume — message / report / invite floods, scraping the feed | account holder, script | High |
| R7 | Privacy side channels — existence, block, restriction or Keep Talking outcome inferred from responses or timing | counterparty, reporter | High |
| R8 | Client-asserted authority — eligibility, jurisdiction, sender, booking, entitlement in a body | account holder | High |
| R9 | Payments boundary — an entitlement or paywall reachable without the server | account holder | Medium (free beta: catalogue empty, store grants locked) |
| R10 | Scheduler / provider endpoints called without their secret | anyone | Medium |
| R11 | Input abuse — oversized / malformed bodies, injection, error detail leaks | anyone | Medium |

## 2. Two tiers

**Tier A — automated, ours, repeatable (runs on DEV every security checkpoint).**
`tests/hosted/security_probe_e2e.py` (new), `tests/hosted/authorization.sh`, the CI gates, plus the
existing domain suites that already prove parts of R1–R8 (restriction, chat, calls, games, dates,
support, admin, entitlements). Three synthetic users: A and B connected, C unrelated (the attacker).
Every refusal is paired with a positive control (rule 74).

**Tier B — independent penetration test (external assessor; NOT STARTED).** Needs a vendor, a
scope letter, rules of engagement, a C17 entry before any assessor touches the environment, and a
target environment — **DEV only, synthetic data only** until CR-049 is approved. Scope for the
assessor: authenticated grey-box API testing of R1–R8 with two consumer accounts and one account
per operator role; mobile binary review (APK; IPA when the Mac exists — secrets, cert handling,
deep links, local storage); admin web tool (session, CSRF/CORS, operator MFA and sign-in policy);
Supabase Auth configuration (password and OTP policy, session lifetime, refresh-token reuse);
LiveKit token scope and room isolation; business-logic abuse of games, Keep Talking privacy and
date confirmation. Deliverable: findings with severity, reproduction and retest.

## 3. Coverage matrix — what Tier A probes, by area

| Area | Probe (Tier A) | Result |
|---|---|---|
| Authentication | 63 consumer endpoints × 4 bad bearers (none, publishable key, `alg:none` naming A, HS256 with a guessed secret) | **252/252 refused**, no stack/SQL in any refusal |
| | Deployed gateway config read back: only `assurance-callback`, `jobs-maintenance`, `jurisdiction-resolve` skip JWT verification; deployed set = source set (69) | PASS |
| | Token replay after global sign-out | **refused** (session revocation honoured) |
| Scheduler / provider | 4 shared-secret endpoints with a consumer bearer and no secret | refused (opaque by design) |
| Operator privileges | consumer bearer on `admin-moderation`, `admin-support`, `admin-analytics`; consumer `restrict` | refused; role separation also in `admin_e2e` (21) |
| Cross-user isolation | C on A-B's conversation (read, send), chemistry, reveal, call start, date plan, Help case (read, reply) | refused; nothing landed |
| Existence oracle | each of the above: foreign id vs nonexistent id | **identical** refusals |
| Mass assignment | `profile-upsert` with eligibility / jurisdiction / verification / ceiling / role / another user's id; `chat-send` naming B as sender; `restriction-status` / `entitlements-view` naming A | ignored — authoritative state unchanged |
| Replay | same `client_token` ×4 → one message; reviewed photo re-uploaded through its signed URL | idempotent; **replacement refused** |
| File access | A's photo by private and public path, without credential and as C; listing and writing A's folder; bucket private | refused; positive control reads it |
| Restricted accounts | `restriction_e2e` (34) incl. CR-050 parity; `requireNotRestricted` coverage test (Deno) | PASS (this checkpoint cycle) |
| Messaging / games | `chat_e2e` (123), `game_session_e2e` (81) incl. answer lock, Keep Talking non-attribution | PASS (this checkpoint cycle) |
| Payments boundary | `entitlements_e2e` (11), CI `safety_never_paywalled`; no purchase function deployed (deployed set checked) | PASS |
| Input abuse | malformed JSON, JSON array, 2 MB body, wrong method, malformed id, hostile text stored literally | 4xx, never 500, nothing leaked |
| API abuse | 30 back-to-back requests: `chat-send`, `safety-report`, `media-slot`, `discovery-feed`; `support-cases` limit as positive control | **findings F1, F2** |
| Side channels | `safety-report` unknown vs real id; `chat-messages` timing, foreign vs nonexistent (12 samples) | **finding F3**; timing within noise (≈ 270 vs 235 ms) |
| Static | CI gates: logging rule, notification payload, calling privacy, flags never decide, never paywalled, schema qualification, migration lint, harness integrity, Firebase allowlist | 9/9 PASS |

## 4. Findings (actual, from this run and from reading the code it exercised)

| ID | Severity | Finding | Evidence | Proposed remediation (not implemented — needs approval) |
|---|---|---|---|---|
| **F1** | **Medium** | **No general request throttling** on consumer endpoints. `chat-send`, `safety-report` and `discovery-feed` each accepted 30/30 back-to-back requests. Only `support-cases` (policy: 3 open, 5/day) and `media-slot` (slot cap → 409) limit anything. | probe §8 | A **policy-driven** per-user, per-capability rate limit in `serve()` (policy rows, never constants — rule 7), answering 429. **Must never throttle a `never_restricted` capability** (block, safety resources, check-in, trusted share, appeal, Help, data rights) — a report is deduplicated (F2), not refused. A CR (new policy table + wrapper behaviour). |
| **F2** | **Medium** | **Report flooding.** 30 identical reports from one reporter about one person were all stored. | probe §8; `app.user_reports` count | Collapse a repeat report from the same reporter about the same person **while one is open** into the existing one (same neutral acknowledgement; nothing refused, nothing disclosed). Same CR as F1 or its own. |
| **F3** | Low | **Existence oracle on `safety-report`:** 404 `not_found` for an id that does not exist, 200 for a real person the caller never interacted with — any account can test whether a known id exists or was deleted. Ids are random UUIDs (not enumerable), so it needs a leaked id. | probe §8 | Answer an unknown id with the same neutral acknowledgement (store nothing), or require a context the reporter actually had (match, conversation, session, feed impression). Product decision. |
| **F4** | Low | **Non-constant-time secret comparison** in `jobs-maintenance`, `checkins-dispatch`, `notifications-dispatch` (`presented !== JOB_SECRET`); `assurance-callback` already uses `constantTimeEquals`. Remote timing recovery over TLS is impractical, but the inconsistency is a defect. | code review (`*/index.ts`) | Move `constantTimeEquals` to `_shared` and use it in all four. No behaviour change; redeploy three functions. |
| F5 | Info | Scheduler refusals are inconsistent: three answer an opaque `200 {"error":"unavailable"}`, `notifications-dispatch` answers 401. Both refuse; neither runs the job. | probe §1b | Align on one shape when F4 is done. |

No Critical or High finding. *(At the time:)* nothing was patched; F1–F3 changed product behaviour
(rule 2). **All five are now remediated — §7.**

## 5. Not executed (never counted as passes)

Independent penetration test (Tier B — no assessor, no C17 entry) · mobile binary review (APK /
IPA) · operator MFA and the admin console against hosted DEV in a browser (sign-in is a manual
step) · Supabase Auth configuration review (password/OTP policy, refresh-token reuse detection) ·
dependency / software-composition scan (no SCA tool chosen) · TLS / security-header review ·
LiveKit room-isolation testing beyond M8-D's token-scope tests · denial-of-service and load (next
M11-F slice) · device-level push-token abuse.

## 6. Independent assessor — selection begun (decision 5, 2026-11-18)

**Status: criteria and scope written; no vendor contacted, engaged or given access.** The test runs
after the Medium findings are fixed (done — CR-051, §7) **and** load / CA-US latency testing is
complete. C17 entry **X13** is recorded before any engagement.

**Selection criteria (all required):** (1) independent of us and of every vendor in scope; (2)
testers holding a recognised offensive-security certification (e.g. OSCP / OSWE, CREST CRT/CCT) and
a named lead; (3) demonstrable mobile (Android + iOS) **and** API / Postgres-backed web testing,
ideally Supabase or PostgREST; (4) Canadian residency for testers and report storage, or a recorded
C17 basis; (5) a written methodology mapped to OWASP ASVS / MASVS; (6) a free retest of fixed
findings; (7) professional liability insurance and a standard NDA; (8) no subcontracting without
consent. **Preferred:** dating or trust-and-safety product experience; Quebec Law 25 familiarity.

**Request-for-proposal scope** (from §2 Tier B): grey-box, DEV only, synthetic accounts — two
consumer accounts per jurisdiction pair, one per operator role; API and business logic (R1–R8),
APK (IPA when the Mac exists), admin web tool, Auth configuration, LiveKit token and room scope.
Out of scope without separate written permission: provider infrastructure, denial of service,
social engineering. Deliverables: findings with severity, reproduction, remediation; retest letter.

**Before any engagement (each needs product-owner approval):** vendor choice · engagement letter
and rules of engagement · test window · accounts issued (and the list of who holds them) · whether
source access is granted.

## 7. Remediation (2026-11-18) — CR-051 and the F4/F5 hardening

| ID | Fix | Verified by |
|---|---|---|
| F1 | `policy.rate_limits` (12 provisional, review-dated buckets, versioned) + `app.rate_counters` (opaque per-person window counts, pruned as windows end) + `app.rate_limit_take`, called by `serve()` **after** eligibility and restriction; `_shared/ratelimit.ts` classifies all 63 consumer endpoints (unlisted = refused; Deno coverage test). Protected and leaving paths draw on no bucket. 429 `rate_limited`; the app keeps the message and says "Sending too quickly…" (en + fr, fr pending review) | SQL 410 A–B; probe: chat-send 30 served / 5 refused, feed 20 / 5; while throttled, safety resources, the restriction notice, Help and reads still served |
| F2 | Same reporter, subject, reason and context while open → **merged**: `repeat_count`, `last_repeated_at`, narrative kept in `app.user_report_additions`; every submission audited (`merged: true`). New reason / new context / reviewed earlier → new report. Moderators see count and statements (audited read; admin console, en + fr) | SQL 410 D, F; probe: 30 identical → 1 report × 30, 30 audit rows, all acknowledged identically; admin browser (stand-in) with markup rendered as text |
| F3 | `app.report_context_exists`: connection (incl. ended), shared conversation (any scope, incl. historical), game session or invitation, match, or the reporter's own discovery decision. A supplied conversation/session must contain both. One refusal `403 report_context_required` — identical for a stranger and a nonexistent id | SQL 410 C, E; probe: stranger = nonexistent id, someone else's conversation refused, nothing stored, the real counterparty accepted |
| F4 | `_shared/secret.ts`: SHA-256 both values, fixed 32-byte comparison; used by all four secret-checked endpoints | Deno `secret_test` (incl. a source scan forbidding a plain comparison) |
| F5 | One scheduled-job refusal, `200 {"error":"unavailable"}` (M5's approved shape); `assurance-callback` keeps its own approved constant-length contract | probe §1b (one shape across three jobs); `notifications_e2e` re-pinned with a dated note |

**Found on the way and fixed:** `deploy_function.py` hard-coded `verify_jwt: True`, so redeploying
`jobs-maintenance` or `assurance-callback` turned on gateway JWT checks (scheduler and provider
locked out; stricter, not an exposure). Caught by probe §1c within ~2 minutes on DEV; the tool now
reads `config.toml`; the gateway is back to the three designed endpoints, verified on the live API.

**Test-environment notes:** the first regression pass failed four suites — none for a product
reason: admin (its setup report had no interaction context — CR-051 — and then the DEV queue was
saturated by 98 open reports my own pre-CR-051 probe runs had filed; they were closed through the
**audited review path**, never deleted, and the probe now closes its own reports the same way);
notifications (pinned the old 401 — F5); discovery (transport timeout, rerun); game (the DEV
**session pooler, port 5432, now drops connections** from this machine; run through the transaction
pooler, 6543). All re-ran green.

### 6a. Candidate long-list (desk research, 2026-11-18) — UNVERIFIED, nobody contacted

Sourced from public web pages, most of them **vendor-written or vendor-ranked** (commercial interest),
so every claim below is to be confirmed on the CREST Marketplace (filter: Canada, Penetration Testing)
and by asking for tester certificates — **not** a recommendation:

| Firm | Location (claimed) | Claimed relevant to criteria | Source |
|---|---|---|---|
| Packetlabs | Toronto | CREST-accredited (marketplace listing); OSCP-minimum testers; web, API, mobile | marketplace.crest.org/packetlabs |
| Stingrai | Toronto | Firm-level CREST accreditation (its own blog); OSCP; mobile, API | stingrai.io (vendor) |
| SecuredNet | Calgary | Listed as CREST-accredited in a competitor's table | stingrai.io (competitor) |
| EliteSec | Waterloo | Listed as CREST-accredited in a competitor's table | stingrai.io (competitor) |
| Security Compass · Software Secured · DarkPoint · AppSecure | Canada | Mobile/API testing; **CREST not confirmed** | directory / vendor pages |

**Next (no engagement):** verify accreditation on the marketplace; check Canadian residency of testers
and report storage (C17 X13); request methodology and sample report under NDA only after approval.

### 6b. Marketplace verification (2026-11-18) — read on marketplace.crest.org, nobody contacted

| Firm | CREST Marketplace page | Location shown | Disciplines listed | Status |
|---|---|---|---|---|
| Packetlabs | /packetlabs | Canada, North America · 4 yrs membership · 50–99 staff | Penetration Testing; AI-Enabled Penetration Testing (also lists US SOC 2 Type 2) | **CREST listing confirmed** |
| Stingrai Inc | /stingrai | Canada, Europe, North America · 1 yr · < 10 staff | Penetration Testing; AI-Enabled Penetration Testing | **CREST listing confirmed** |
| EliteSec | /elitesec | Canada, North America · 2 yrs · < 10 staff | Penetration Testing (also lists ISO 27001) | **CREST listing confirmed** |
| SecuredNet | /securednet | — | — | **Not found (404)** — claim unconfirmed |

None of the three pages lists a mobile- or web-specific CREST discipline (e.g. OVS), and none shows
accreditation dates. **Still to establish before any shortlist decision:** tester residency and report
storage (C17 X13), mobile (Android/iOS) depth and sample methodology, capacity for a single-tester vs
team engagement (two listings show < 10 staff). Nothing requested from any firm.
