# Milestone Tracker

**M7 — Game Engine: APPROVED / COMPLETE / BASELINE FROZEN 2026-11-12.**
**The multiplayer game engine is implemented and verified. GAME DEVELOPMENT IS
PAUSED** — no further games, no redesign of the five approved renderers, no
invented chemistry scoring, no game-backend expansion, no filling of CR-036
slots, no polishing for its own sake. **Shared app changes must continue to run
the existing game regression suites.**

**M8 — Connection + Communication: APPROVED / COMPLETE / BASELINE FROZEN 2026-11-15.**
**M8-A PASS · M8-B PASS · M8-C PASS · M8-D PASS.** Accepted totals: SQL 258 · Flutter 412 ·
Deno 39 · hosted calling 128 · real FCM 33/33 per device · CI gates PASS.

**M8-C EVIDENCE BOUNDARY, to be quoted in full or not at all:**
**FCM application / provider behaviour — REAL DEV PROOF.**
**Production hosted sender runtime — PENDING.**
Local keyless service-account impersonation proves real FCM, provider and device behaviour.
It does **not** prove the future production sender runtime, and the first sentence is never
cited without the second when describing production readiness.

**M8-D PRESERVED PROPERTIES:** E2EE · short-lived room-scoped tokens · server-authoritative
call eligibility · recording OFF · transcription OFF · no call-content logging · a block
removing call eligibility · a call ending without destroying the connection or the chat.

**PRODUCTION DEPENDENCIES CARRIED FORWARD — never weakened, never marked complete:**
the production keyless FCM sender runtime · Google/FCM DPA and C17 production requirements ·
LiveKit's ten contractual questions · production LiveKit tier and Canadian region pinning ·
the Supabase DPA · outstanding human-reviewed fr-CA. **These are production-readiness
dependencies and do not invalidate M8's completed DEV and application evidence.**
**Do not purchase LiveKit Scale or deploy production Cloud Run merely because M8 closed.**

**THE COMPLETED CORE FLOW IS PRESERVED:** onboard -> profile -> discover -> match -> play ->
mutual Keep Talking -> persistent connection -> chat -> notifications -> encrypted
voice/video calling. **Completed M7/M8 functionality is not reopened** without a concrete
defect, an approved CR, or a later milestone's requirement.

**M9-A — core Date Planning: APPROVED / COMPLETE / BASELINE FROZEN 2026-11-15.**
Evidence: `Milestones/M9/M9A-Checkpoint.md`. SQL 271 over 62 migrations · hosted 65 ·
Flutter 434 · Deno 39 · all CI gates. Regressions: chat 123 · notifications 96 · M8-A 67 ·
M7 90.

**PRESERVED, and not to be regressed:** date type and alcohol classification stay
**separate** · `drinks` restricted by definition · `custom` requires a **structured
declaration** · an undeclared `custom` option is **refused** · **free text is never used to
classify** · a client **cannot downgrade** an applicable restriction · venue information
overrides a declaration **only within the approved scope** · confirmation **re-evaluates**
classification and policy.
**THE POLICY REPRESENTS BUYING OR DRINKING ALCOHOL, not being present at a venue that
serves it.** Never regress to gating coffee, dinner or an activity solely because the venue
has alcohol service.
**Approved copy preserved:** *"Will this involve alcohol? — Buying or drinking alcohol at
the venue. Local law sets a minimum age for that, and it applies to both of you."* plus the
venue-driven explanation. **Never disclose which participant caused a refusal.**

**M9-B: PASS · M9-B.1: PASS / FROZEN (product owner, 2026-11-18).** Accepted baseline: SQL
283/0 · Google E2E 52/0 · dates 65/0 · fixture 32/0 · auth 19/0 · key 2/0 · Flutter 491 · Deno
58 · CI 8/8. Production items carried (only these): PROD Google Cloud project · keyless Cloud
Run gateway, no production bearer key · Google contractual/data-processing review (incl. the
persisted per-option alcohol decision) · device → Google photo fetch / IP (C17 X12b).

**M9 — Date Planning: PASS / COMPLETE / BASELINE FROZEN (product owner, 2026-11-18).**
M9-A · M9-B · M9-B.1 · M9-C · M9-D all PASS.
**Decisions (product owner, 2026-11-18):** safety-resource rows stay `cited_unverified` until
reviewed by the designated **Trust & Safety / Compliance owner** — an official URL is never
enough to promote one. Verification order: **Canada first — ON → QC → BC → AB → remaining
provinces/territories; then US jurisdictions by actual launch/user priority.** Contact request
expiry **7 days** and **3 new contacts/day** ACCEPTED, kept as policy rows
(`contact_request_ttl`, `contact_request_daily_limit`). Trusted-contact production delivery and
the contact's confirmation web page stay gated on provider / C17 / Law 25 / consent work — **the
endpoint alone is not production-ready.** Carried production dependencies do not reopen M9.

**CR-061 (2026-11-27, product owner): server-side beta invitations REMOVED** — the closed beta is controlled by store
distribution (Play closed testing, TestFlight). 0116 switch + 0117 drop on DEV; `admin-invitations` deleted; the app's
invitation screen and links removed; suite 500 and `beta_invitation_e2e.py` retired (`tests/retired/README.md`). SQL 117
migrations, 0 suite failures; Flutter 780/780; hosted account_provisioning 44/44, calls_off_e2e 14/14, owner_e2e 18/18.

**ACTIVE — FUNCTIONAL COMPLETION (priority change, 2026-11-25): checkpoint 1 PASS WITH FOLLOW-UPS; checkpoints 2–3 PASS; final DEV-readiness
AT REVIEW (2026-11-26)** (`M11/M11H-Checkpoint.md` §9; all 151 M11-H fr-CA FINAL and frozen; inventory `M11/M11H-Functional-Gap-Inventory.md`).
* Checkpoint 2 built on DEV (0112–0113):
  * in-call games;
  * four text reactions;
  * the content-free Game Now push;
  * the admin invitations console (REMOVED 2026-11-27, CR-061);
  * the approved timings;
  * states-audit fixes and the game-room Safety fix.

  French: 151 pairs await batch approval; none is approved.
* Built on DEV (0107–0111):
  * comfort setting;
  * private bilateral escalation;
  * Game Now;
  * unmatch;
  * blocked accounts and unblock;
  * language and region;
  * edit profile, interests, photos and preferences after onboarding;
  * privacy and deletion REQUESTS;
  * sign-out;
  * game-room Report/Block;
  * verified invitation links (Android) (REMOVED 2026-11-27, CR-061);
  * admin data-rights controls and `admin-invitations` (the latter REMOVED 2026-11-27, CR-061).
* All 15 CI gates PASS. Hosted 56 + 40 + 44. Flutter 735. Emulator `m11h` 25/25.
* DEV build: `Implementation/builds/`.
* PENDING:
  * 94 app + 15 admin fr-CA strings;
  * four provisional timings;
  * decisions on reactions, turn-based mode, in-call games, waitlist and the player-found push.
* The pen test and monetization are on the later-work register.
* **M11 OPEN.**

Earlier: **M11-G third round ACCEPTED (2026-11-25)**, at review from 2026-11-24 (`M11/M11G-Checkpoint.md` §11). §10 APPROVED (R-1, R-2,
Beta Operations, reclassification, CR-059). X2–X5 approved provisionally; PASS needs meaningful samples, staffed
coverage and evidence. Physical devices DEFERRED to project end (emulator only). 64-char invitation token KEPT;
token-leak controls built (log name and value rules, analytics test). Emulator QA `android_qa.sh m11g` PASS. A
harness privacy incident (another app's labels in a local log) contained and the harness fixed. PENDING: six fr-CA
strings; the deep-link design (A verified links on an owned domain vs paste-only). All 15 CI gates PASS (harness_integrity failed once on a teardown-pattern gap, fixed). **M11 OPEN.**

Earlier: **M11-G second checkpoint RETURNED FOR REVIEW (2026-11-24)** (`M11/M11G-Checkpoint.md` §10).
CR-057 / CR-058 DEV PASS / FROZEN; all ten beta gates retained. Built on DEV: least-privilege `beta_operations` role
(held by nobody), R-1 calls-off switch (server 403 `calls_unavailable`, client hides the action), R-2 sample-venue label,
CR-059 invitation-entry screen, public gate register reclassified as operator personal data (suite 420 G1). Hosted:
beta_invitation_e2e 24/24, calls_off_e2e 14/14, probe 138/138. Deno fmt fixed (27 files, layout only). X2–X5 defined
with recommended thresholds. Physical Android 7a NOT RUN (no device). Six new fr-CA strings PENDING approval.
All 15 CI gates PASS. **M11 OPEN.**

Earlier: **M11-G first checkpoint RETURNED FOR REVIEW (2026-11-24)** (`M11/M11G-Checkpoint.md`). M11-G scope APPROVED
(G-0–G-6, controlled preparation only). CR-057 (invite-only, server-side) and CR-058 (`closed_beta` gates, distinct from
public) built on DEV: 0101–0103, suites 500 (46/46 DEV) and 510 (30/30 DEV), hosted `beta_invitation_e2e` 22/22; probe
138/138. SF-09 now offers a REQUEST for access/export/deletion (en + fr, editorial). Beta feature set measured: calls-off
switch (R-1) and sample-venue label (R-2) proposed, not built. Onboarding and exit criteria proposed, thresholds the
owner's. All 15 CI gates PASS. No beta environment, no billing, no real participant. **M11 OPEN.**

Earlier: **M11-G scope and dependency review AT THE APPROVAL GATE (2026-11-24)** (`M11/M11G-Scope-Check.md`).
Nothing in M11-G is built or created: no beta environment, no billing, no production integration, no real user.
**M11-F ENGINEERING PASS / FROZEN (2026-11-24)** (`M11/M11F-Checkpoint.md` §13): CR-056 and §12 approved; SY-12
fr-CA approved with two edits as PRODUCT-OWNER EDITORIAL approval (6 ledger entries); English rights sentence now offers
a REQUEST for access, export or deletion. All 15 CI gates PASS. **M11-F beta-readiness OPEN:** physical Android, iOS,
independent pen test, release APK, production-sized load, Google Places, CR-053 (b), S1–S5. Run 1's soak burst
monitored, cause not known. **M11 remains OPEN. Real-user beta remains unauthorized.**

Earlier: **M11-F §12 follow-up RETURNED FOR REVIEW (2026-11-24); M11-F OPEN** (`M11/M11F-Checkpoint.md` §12).
§11 checkpoint APPROVED. CR-056 built (0100): the five definer helpers answer only about the caller; client roles hold no
EXECUTE on them; RLS unchanged in meaning (suite 490 22/22; probe 138/138, 0 findings). Beta security requirements S1–S5
recorded (not activated). Repeat soak PASS (11,847 req, 0 errors); run 1's burst not recurred, cause not established.
All 15 CI gates PASS (flags_never_decide gate defect fixed, proven to still fail). SY-12 French PENDING.

Earlier: **M11-F remaining-scope run RETURNED FOR REVIEW (2026-11-20); M11-F OPEN** (`M11/M11F-Checkpoint.md` §11).
Defect fixed: concurrent round construction (0099 + `games-round`), 22/30 → 45/45, made permanent (race probe in the game
regression + `race_regression.sh`). Emulator journeys 6/6 PASS (two earlier runs = emulator exhaustion, not counted).
Soak: run 1 FAIL (breaker at ~22½ min, unexplained burst), run 2 PASS (11,490 req, 0 errors, p95 406 ms). Security probe
137/137; 21 hosted suites PASS; all 15 CI gates PASS by name. Findings: 5 SECURITY DEFINER helpers answer about others at
SQL level (no user-token path reaches SQL; hardening needs a CR) + Low config items. Nothing provisioned; no billing.

Earlier: **M11-E ENGINEERING COMPLETE (2026-11-20); M11-E OPEN; M11-F remaining-scope review returned for approval**
(`M11/M11E-Checkpoint.md` §Close, `M11/M11F-Remaining-Scope-Check.md`). **CR-055 PASS / FROZEN.** `calling_privacy`
narrowed to code + listed register literals, with a self-test (10/10 injected violations caught); `e2e_matching.sh`
retired after its M6 requirements were added to `new_user_match_e2e.py` (80/80) and held by a CI coverage gate; SY-12
built (severity 2, never SF-09; six fr-CA strings at editorial review); historical "6/6" CI reporting corrected. All 13
CI gates PASS. M11-E stays OPEN for CR-049 P1–P6/P8/P9, provider readiness and beta-env verification. M11-G NOT started.
**Monetization direction (2026-11-20):** one monthly subscription + optional paid Profile Boosts, for a SEPARATE
milestone after M11 readiness; prices UNAPPROVED; no billing; M11 scope unchanged.

Earlier: **M11-E CR-055 CHECKPOINT (2026-11-20)**
(`M11/M11E-Checkpoint.md`). E-2/E-3/spec/runbook/provider matrix APPROVED. **CR-055 APPROVED and BUILT on DEV** (0097,
0098, `serve()` jurisdiction gate): suspending a jurisdiction refuses registration, hides its people, refuses every
non-protected interaction for both participants, ends calls / abandons games / withdraws invitations, keeps history,
evidence and protected paths; reopening needs a reason and restores capability only. Kill-switch drill **65/65** (local
and hosted) + gateway drill **32/32**; hosted regressions green. M11-E stays open pending approval. Nothing provisioned.

Earlier: **M11-E ENGINEERING CHECKPOINT (2026-11-20)**
(`M11/M11E-Checkpoint.md`). E-2 release guards built (CR-044; 18 tests). E-3 kill-switch drill: registration refused and
protected paths open, but closing does NOT hide accounts or stop interactions — CR-055 raised (not built). P7 amended
(editorial approval, not certification). Beta spec, PITR runbook, incident draft and provider matrix written. Nothing
provisioned or activated.

Earlier: **M11-E SCOPE CHECK (2026-11-20)**
(`M11/M11E-Scope-Check.md`). Scope only: nothing provisioned, no production credential, no external production
integration activated; CR-049 DRAFT. Measured: P1 proven on DEV only; P2–P6 open with counsel; P7 needs a decision
(editorial approval vs "human review"); P8 roles unassigned; P9 not built. FCM sender, LiveKit tier/pinning, Places
gateway, operator IdP all not built or decided.

**M11-C Jurisdiction & Legal Readiness: ENGINEERING COMPLETE — C-E1–C-E4 PASS / FROZEN (2026-11-20); M11-C stays OPEN**
until authoritative legal values, named approvers, verifications and all ten gates. ON and QC NOT COMPLIANT (live
matrix). Counsel handoff READY — NOT SENT.

Earlier: **M11-C C-E4 CHECKPOINT (2026-11-20)** — the
compliance matrix (0096): fixtures never pass; both candidates NOT COMPLIANT (ON 14 blocked / 4 fixture_only; QC 18
blocked); synthetic transaction-scoped positive control is compliant; expired/revoked/superseded approvals regress.
Consolidated counsel handoff (M11-B + M11-C) ready. C-E1–C-E3 PASS / FROZEN.

Earlier: **M11-C ENGINEERING CHECKPOINT (2026-11-20)**
(`M11/M11C-Checkpoint.md`). C-E1 readiness report (live, `M11C-Readiness-Report.md`), C-E2 gate integrity (missing /
forged / unauthorized / stale closed; public needs ten VALID gates), C-E3 verification workflows (named reviewer +
authoritative source + dates; new versions only); policy provenance separates fixtures from legal values (0095).
Approvers EMPTY; nothing passed or verified; ON/QC `dev`. Fact sheets for counsel prepared.

Earlier: **M11-C SCOPE CHECK (2026-11-20)**
(`M11/M11C-Scope-Check.md`). Nothing implemented. ON and QC are first-wave CANDIDATES, not approved launch
jurisdictions. Measured: 64 jurisdictions `dev`, 0/10 gates; only CA-ON has a policy version (QC none); safety
resources national only and unverified (9-8-8 French name empty); 64 drinking-age rows all fixtures; no terms of
service or privacy notice exist.

**M11-B Privacy & Retention: ENGINEERING COMPLETE — phases 1–4 PASS / FROZEN (2026-11-20); M11-B stays OPEN** for
counsel decisions (C16, dispositions, export lifetimes/contents, DPAs, Law 25 PIA) and controlled activation. D-5/D-6
decided (Safety Lead only; ungranted). All 7 switches OFF. Counsel handoff package FINAL.

Earlier: **M11-B PHASE 4 CHECKPOINT (2026-11-20)** — the export service
(one core, operator door built, self-service ready to add), redaction as data (own rows only, isolation tested both
ways), disabled three ways with lifetimes undefined (0093; jobs and admin-support deployed); D-5 enforced (Safety Lead
only, ungranted). Hosted 420/430/440/450 pass; 13/13 HTTP checks. Nothing deleted or exported. Phases 1–3 PASS / FROZEN.

Earlier: **M11-B PHASE 3 CHECKPOINT (2026-11-19)** — Storage cleanup
(explicit audited tasks; a failed removal blocks deletion; idempotent retries) and the operator entry point
(switch + server-side permission held by no role + own data_rights case + recorded verification), both DISABLED
(0092; job and admin-support deployed). Suites 420/430/440 pass hosted; final counsel register with all 28
categories. Nothing deleted. Phases 1–2 PASS / FROZEN.

Earlier: **M11-B PHASE 2 CHECKPOINT (2026-11-19)** — deletion lifecycle
and retention job built FAIL-CLOSED and DISABLED (0091; switches off; dispositions, targets and periods empty);
suite 430 33/33 hosted (rollback-only, own users); CR-054's 28 names enforced; counsel engagement package with a
decision register. Nothing deleted. Phase 1 PASS / FROZEN.

Earlier: **M11-B PHASE 1 CHECKPOINT (2026-11-19)**
(`M11/M11B-Checkpoint.md`). Inventory as data (0090, 111 tables classified, CI suite 420 tests the schema);
3 attribution deletion blockers removed (0089, SET NULL); append-only evidence still refuses deletion
(destruction disabled); cascades into shared and safety data recorded, not changed; C17 X15–X17; counsel fact
pack; export design; CR-054 names only. No period set, nothing deleted (all probes rolled back).

Earlier: **M11-B SCOPE CHECK (2026-11-19)** (`M11/M11B-Scope-Check.md`).
Nothing implemented. Findings: `policy.retention` empty (10-category vocabulary from M5); ~42 personal tables, 18
with no retention statement; data-rights flows not built (intake only); account deletion would be REFUSED by 3
NO ACTION foreign keys (date plans); erasure-vs-audit and shared-history conflicts need decisions; privacy officer,
counsel and the Law 25 PIA not started. Order approved by the product owner: B, then C, before E.

**M11-D — Localization: PASS / FROZEN (2026-11-19)** (`M11/M11D-Checkpoint.md` §11) — product-owner editorial approval (not linguistic certification); 1,100 approvals; fr gap 0; Play tab fully catalogued. CARRIED as mandatory gates: Canadian 9-8-8 official French name + crisis-resource source verification (M11-C pre-beta); Indigenous terminology and trusted-contact privacy/legal review (before public jurisdictions). **M11 OPEN. M11-E not started (needs CR-049 + vendor answers + its own approval); B, C, G untouched; no real-user beta.** Earlier: **M11-D FINAL CHECKPOINT (2026-11-19)** — the 21 Play-tab strings catalogued with product-owner editorial French; Play notices typed; emulator pass PASS. Open: `ca-988` official French name (separate verification) and 3 newly found Play notices awaiting approved French. M11-E not started. §10. Earlier: **M11-D IMPLEMENTATION CHECKPOINT (2026-11-19)** — product-owner editorial approval imported (1,076 items; 263 values; migration 0088); fr catalogue gap 0 (ratchet 150→0); SF-09, chips, CN-01 and jurisdiction-name fixes; BLOCKED: `ca-988` French name (source unconfirmed) and 21 hard-coded Play-tab strings awaiting approved French. Specialist checks open. §9. Earlier: **M11-D CHANGES applied (2026-11-19)** — 237 unreviewed pre-drafts in the workbook only; 510 fixture prompts excluded from the exit gate; exit gate NOT MET (1,077 in scope, 0 reviewers). §8 of the checkpoint. Earlier: **M11-D first checkpoint (2026-11-19)**
(`M11/M11D-Checkpoint.md`). fr-CA review inventory (1,587 items across app, admin, notifications, safety,
interests, jurisdictions, game prompts), a SHA-pinned review ledger with a CI honesty gate and an exit gate
(NOT MET: 0 named reviewers, 0 reviewed), bilingual layout QA mode (fr-CA/en-CA at 100% and 200%: 0
overflows after fixing CN-01's fixed-height row). **D cannot close without a named fr-CA reviewer.**
M11-E blocked until D completes and CR-049/vendor answers are ready. M11-B, C, G untouched.

**M11-F — Security / QA: PASS / FROZEN (2026-11-19)** (`M11/M11F-Checkpoint.md` §10). Calling rerun PASSES
with the LiveKit readiness probe and bounded wait; all six emulator journeys PASS on the final build; CR-053
client retry built (safe endpoints only; Supabase question drafted, not sent); Play invitation row localised
and names the real game; device runs tear down their own location cells. Physical device deferred to beta
readiness. **M11 OPEN. M11-B, C, G NOT started; D and E await a decision; real-user beta, pen-test vendor and
pen test untouched.**

*Earlier record:* **M11-F seventh checkpoint: RETURNED FOR APPROVAL (2026-11-19).** Real US East/West measured
(540 requests, 0 errors, within targets; VMs deleted and verified; < US$0.01). Notification permission now
offered after the first mutual match, never in onboarding (device-proven). Device QA on the emulator
(game play and date planning added). Intermittent game failure traced to `region_not_pinned` refusals —
CR-053 raised. Physical device not attached. **M11 OPEN; B/C/G not started; real-user beta unauthorized.**

*Earlier record:* **ACTIVE — M11-F sixth checkpoint: pooler tuned (size 25) and ADOPTED on DEV with verified rollback;
Android emulator QA (4 journeys PASS, onboarding→match FAIL on environment); RETURNED FOR APPROVAL
(2026-11-18).** Router launch dead end FIXED; launch-time notification permission OPEN; intermittent
game failure reproduced, unexplained; US probes blocked on `gcloud` re-auth.

**M11-F fifth checkpoint — CHANGES (pooler direction approved).** *Earlier record:*
**ACTIVE — M11-F performance remediation: CR-052 EVALUATED, at approval (2026-11-18).** Direct
per-isolate connections are the cause; the transaction pooler removes all 5xx (protected included) but
queues under stress (pool size next). DEV restored to direct. US runner proposed, not provisioned.

**M11-F load/latency — DEV BASELINE ACCEPTED, remediation OPEN (2026-11-18).** *Earlier record:*
**ACTIVE — M11-F load + Canada/US latency: RETURNED FOR APPROVAL (2026-11-18).** `M11/M11F-Load-Latency.md`.
DEV sustains ~20 very active users (29 req/s, p95 390 ms) at 1.06% errors; the ceiling is Postgres
connections (per-function pools), stress tripped the breaker. Rate limits held under load; protected
paths exempt from our limiter but not from platform saturation. US latency modeled only. Options
listed, none implemented. **M11 OPEN; B/C/G not started; real-user beta unauthorized.**

**M11-F third checkpoint (F1–F5 remediation) — PASS / FROZEN (2026-11-18).** Not pen-test clearance. *Earlier record:*
**ACTIVE — M11-F, third checkpoint (F1–F5 remediation): RETURNED FOR APPROVAL (2026-11-18).**
CR-051 (0087) throttling + report dedup + report context, F4/F5 hardening — all re-verified: security
probes **112/0, 0 findings**; full hosted regression green; SQL 336; Flutter 588; Deno 78. Deploy-tool
JWT defect found and fixed. Pen-test assessor selection begun (C17 X13), nothing engaged. Next: load +
CA/US latency. **M11 OPEN; B/C/G not started; real-user beta unauthorized.**

**M11-F security checkpoint — PASS (automated; not beta clearance).** *Earlier record:*
**ACTIVE — M11-F SECURITY & QA, second checkpoint (security): RETURNED FOR APPROVAL (2026-11-18).**
`Milestones/M11/M11F-Security-Plan.md` + `M11F-Checkpoint.md` §4. Venue booking 32/0 under a
controlled `dev_fixture` switch, Google restored and verified three ways. Automated security tier:
**92 checks / 0 failures / 5 findings** (F1 no general throttling, F2 duplicate reports stored — both
Medium; F3 report existence oracle, F4 non-constant-time job secret — Low; F5 Info). No Critical/High;
nothing patched. Independent pen test NOT started. **M11 OPEN; B/C/G not started; CR-049 draft only.**

**M11-F first checkpoint — PASS / FROZEN (2026-11-18).** *Earlier record:*
**ACTIVE — M11-F SECURITY & QA, first checkpoint: RETURNED FOR APPROVAL (2026-11-18).**
`Milestones/M11/M11F-Checkpoint.md`. Hosted game-session suite isolated (own catalogue by locale
coverage + fresh pair per run; selection and validation unchanged) — **81/81**. M11-A follow-ups:
**CR-050** disclosure parity (0086), SF-09 on refusal with protected surfaces, admin enforcement /
appeal controls browser-verified. All executed suites PASS; **none failed**; venue-booking, Places,
device/iOS, security, load, latency and accessibility **NOT EXECUTED** (listed, never passes).
**M11 OPEN. M11-B/C/G not started. CR-049 draft only.**

**M11-A — PASS / FROZEN (2026-11-18).** *Earlier record:*
**ACTIVE — M11-A ACCOUNT RESTRICTIONS: IMPLEMENTED ON DEV — RETURNED FOR APPROVAL (2026-11-18).**
`Milestones/M11/M11A-Checkpoint.md`. CR-047 as approved: separate gate beside eligibility (rule 63
untouched), the 14-row matrix as policy data on a separate enforcement catalogue, behaviour A on
both sides with history preserved, SF-09 with stated routes, in-app appeal to an independent safety
lead, neutral reporter acknowledgement. **No HMAC re-registration.** SQL 330 / 85 migrations ·
hosted restriction 31 · auth 19 · admin 21 · chat 123 · calling 128 · connection/safety 67 · support
36 · date safety 45 · resources 14 · notifications 96 · discovery 64 · dates 65 · Flutter 584 · Deno 72
· CI 9/9. **CR-049 (beta environment) DRAFTED ONLY — no real-user environment.** **M11-B–G not
started. Real-user beta blocked.**

**M11 scope APPROVED (2026-11-18)** — `Milestones/M11/M11-Scope-Check.md` (decisions recorded there).
*Earlier header:* **ACTIVE — M11 SCOPE CHECK ONLY (2026-11-18): `Milestones/M11/M11-Scope-Check.md`. Nothing is
implemented; stops at the M11 scope approval gate.**

**M10 — Premium + Operations: PASS / FROZEN (DEV scope, 2026-11-18).** M10-A/B/C/D PASS / FROZEN.
**Outstanding, never marked complete:** CR-047 enforcement — **a mandatory pre-beta safety gate**,
scheduled in M11 (HMAC re-registration gated on C16 + privacy assessment); **pricing/packaging/
storefront** — unimplemented, separate product decision. DEV cleanup of 4 synthetic accounts done
(`M10-Exit-Report.md` §5). **Hosted game-session suite: 16 PASS · 1 FAIL — not passing** (test
isolation, §6). Venue, calling and device suites not rerun — never counted as passes.
*Earlier record:* **M10 — EXIT GATE RUN (2026-11-18) — RETURNED FOR FINAL APPROVAL.**
`Milestones/M10/M10-Exit-Report.md`. M10-A/B/C/D **PASS / FROZEN**; CR-048 implemented. SQL 321 / 83
migrations · hosted M10: entitlements 11 · admin 21 · analytics 33 · support 36 · auth 19 ·
regressions: notifications 96 · discovery 64 · connection/safety 67 · chat 123 · dates 65 · date
safety 45 · resources 14 · Flutter 576 · Deno 69 · CI 9/9 · rollback PASS. **NOT DONE, stated
exactly:** CR-047 enforcement **approved, not implemented** (HMAC re-registration gated on C16 +
privacy assessment); **pricing/packaging/storefront gate not opened**. Hosted game suite not rerun
(4 pre-existing non-`.invalid` DEV accounts trip its guard). **M11 not started.**

**M10-D — PASS / FROZEN (2026-11-18).** *Earlier record:*
**M10-D — support tooling + escalation runbooks: IMPLEMENTED ON DEV — RETURNED FOR APPROVAL
(2026-11-18).** `Milestones/M10/M10D-Checkpoint.md`, `M10D-Support-Runbooks.md`. Support cases as a
validated state machine; `support_agent` role; safety leads own escalations; privacy-safe
diagnostics (states and counts, audited with purpose); no search; help never gated
(`account.support` protected); consumer AC-13 Help & support. Also 0079 (M10-C condition) and the
harness isolation fix (feed limit unchanged). SQL 321 / 81 migrations · hosted support 34 ·
analytics 33 · admin 21 · discovery 64 · auth 19 · entitlements 11 · Flutter 576 · Deno 69 · CI 9/9.
**M11 not started. CR-047 approved in principle, NOT implemented** (matrix + incoming behaviour
await approval).

**M10-C — PASS / FROZEN (2026-11-18).** Minimum cell 5 (provisional); suppressed cells not
recoverable through totals or overlapping filters (0079). Flag exclusions preserved. *Earlier record:*
**M10-C — product analytics + experiment flags: IMPLEMENTED ON DEV — RETURNED FOR APPROVAL
(2026-11-18).** `Milestones/M10/M10C-Checkpoint.md`. Metric catalogue (unknown/derived metrics
refused), core-flow metrics derived from authoritative state for closed days, small-cell
suppression (min 5, provisional), flags as versioned append-only policy data that can never touch
a protected area (trigger + CI gate), deterministic assignment stored nowhere, control for anyone
not interactive. No vendor, no SDK, no C17 entry. SQL 315 / 78 migrations · hosted analytics 30 ·
admin 21 · auth 19 · entitlements 11 · Flutter 567 · Deno 69 · CI 9/9. **M10-D not started.**
**CR-047 (account restriction, separate gate) RAISED — not implemented.**

**M10-B — PASS / FROZEN (2026-11-18).** Operator/consumer separation and server-authoritative
moderator/safety-lead permissions preserved. Enforcement → CR-047 (decision 2 = A: a separate
gate, never `is_interactive()`). Production admin hosting + operator SSO and C16 moderation
retention are production-readiness gates. *Earlier record:*
**M10-B — moderation review + internal admin tool: IMPLEMENTED ON DEV — RETURNED FOR APPROVAL
(2026-11-18).** `Milestones/M10/M10B-Checkpoint.md`. Operators (subject + issuer, never a consumer),
role permissions as policy data, audited reads and decisions, separate admin web tool, no
enforcement (rule 63 — decision raised). SQL 308 / 76 migrations · hosted admin 21 · auth 19 ·
Flutter 561 · Deno 69 · CI 8/8. **M10-C not started.**

**M10-A — entitlement foundations: PASS / FROZEN (2026-11-18).** Entitlement catalogue and
capability map stay EMPTY. *Earlier record:* IMPLEMENTED ON DEV — RETURNED FOR APPROVAL (2026-11-18).
`Milestones/M10/M10A-Checkpoint.md`. Protected capabilities can never be gated (trigger);
entitlement catalogue ships EMPTY; `store` source locked; server-only resolver; audited grants.
SQL 303 / 75 migrations · hosted entitlements 11 · auth 19 · Flutter 560 · Deno 69 · CI 8/8.
**M10-B/C/D not started.**

**ACTIVE — M10 — Premium + Operations. Begin with M10-A: provider-independent entitlement
foundations ONLY, in a fresh session. No SKUs, packages, CAD/USD prices, App Store / Play
billing integration or paywall decisions until their separate gate.**

*M9-D record:*
M9-D (per-jurisdiction safety resources, M0 C10; trusted-contact one-time confirmation) built
and verified: `Milestones/M9/M9D-Checkpoint.md`. SQL 299 / 74 migrations · hosted date safety
45 · safety resources 14 · Google 52 · dates 65 · notifications 96 · fixture 32 · auth 19 · key 2
· Flutter 556 · Deno 69 · CI 8/8 · device 8 captures.

**M10 — Premium + Operations: SCOPE APPROVED (2026-11-18).** All four parts approved: entitlements,
moderation/admin, analytics + experiments, support tooling. Safety, block, report and
account-access essentials are never paywalled. **Admin is an internal restricted WEB tool —
no in-app admin role, no privileged capability in the consumer binary.** Entitlements start
**provider-independent**; **no SKUs, packages or prices are invented**; pricing/packaging is a
separate gate before any storefront integration. `Milestones/M10/M10-Scope-Check.md`.

*Superseded header:* **ACTIVE — M10 SCOPE CHECK ONLY (2026-11-18): `Milestones/M10/M10-Scope-Check.md`. M10
implementation is NOT authorized until the scope check is approved.**

**M9-C: PASS / FROZEN (product owner, 2026-11-18).** Decisions: contact delivery — evaluate
Twilio SMS + SendGrid email (`M9/M9C-Contact-Provider-Evaluation.md`, evaluation only, no
account); provisional timings ACCEPTED and now served from one policy source (0072, the client
holds no copy); production escalation stays **fail-closed** until provider + C17 approval; the
DEV outbox is evidence only; the 63 M9-C fr-CA strings and fr templates go to **human review**
(no machine translation).
**M9 OVERALL: COMPLETE EXCEPT ONE ITEM — M0 C10 per-jurisdiction safety resources** (assigned
to M9 in the jurisdiction table below, not built). Not marked complete, waived or moved
(rule 62): put to the product owner.

*M9-C checkpoint record:* **M9-C: calendar, trusted-contact share, safety check-in, post-date feedback.
IMPLEMENTED ON DEV — RETURNED FOR APPROVAL (2026-11-18).** Evidence:
`Milestones/M9/M9C-Checkpoint.md`. SQL 289 / 71 migrations (330: 53/0) · date safety 36/0 ·
Google 52/0 · dates 65/0 · notifications 96/0 · fixture 32/0 · auth 19/0 · key 2/0 · Flutter
522 · Deno 67 · CI 8/8 · device 12 captures. **Open:** a delivery provider (and C17 entry) for
the trusted-contact alert — production escalation fails closed until then; fr-CA M9-C copy
pending human review; provisional timings. **M10 is not begun.**

*Earlier record:* **ACTIVE MILESTONE — M9-B: venue discovery, booking-state abstraction and external
deep-link behaviour. M9-B.1 PRODUCTION HARDENING COMPLETE (2026-11-18) — RETURNED FOR
APPROVAL.** M9-B.1: jurisdiction and currency from the Twinnin AREA (Google can refuse, never
set); Google types transient (deferred commit guard, confirmation floor); attribution before
results; marked area/kind; screen readers no longer read rows and buttons twice; corrected cost
model; production gateway designed, not built. SQL 283 / 69 migrations · Google E2E 52/0 ·
dates 65/0 · fixture 32/0 · auth 19/0 · key 2/0 · Flutter 491 · Deno 58 · CI 8/8.
*Earlier record:* **GOOGLE PLACES LIVE ON DEV — FINAL CHECKPOINT RETURNED FOR APPROVAL
(2026-11-17).** Evidence: `Milestones/M9/M9B-Checkpoint.md` (supersedes the 2026-11-16
interim). SQL 283 over 68 migrations · hosted Google E2E 47/0 · dates 65/0 · fixture venues
32/0 (fixture mode) · authorization 19/0 · key restriction 2/0 · Flutter 480 · Deno 56 · all
8 CI gates. **Five defects found and fixed forward** — one by the first real Google run
(classification from `primaryType` missed a bar; 0068) and **four only on the device**,
including that **no external link had ever opened in the real app** and that **choosing a
venue was silently dropped** (pre-existing since M9-A's flow). DEV key restricted to Places
(New) only, proven by behaviour; per-minute caps set and every unused method capped at 0.
DEV volume 70 requests, $0. **Open for production:** device photo fetch (C17 X12b), text
attribution, persistent derived alcohol classification, Google data-processing terms, a
separate production key, and the bearer-key risk. **M9-C is not begun.**

*Interim record, 2026-11-16 (DEV fixtures only), kept for the audit trail:*
SQL 278 over 66 migrations · hosted 32 · Flutter 450 · Deno 39 · all CI gates.

**Search takes a USER-CHOSEN AREA and never a location.** Proven at the gateway: a request
carrying `lat`, `lng` and `radius_m` returns **exactly** what the area alone returns. There
is no coordinate column on areas or venues, and **no table in which a search could be
recorded** — both asserted by pattern, so a later `lat` or `search_log` is a failing test.
**Booking state is separate from plan state by construction**: its own table, no booking
column on `app.date_plans`, and **`confirmed` requires a provider reference enforced by a
table constraint** — refused through the function, on a blank reference, and by direct
`UPDATE`. With no partner contracts, **`confirmed` is unreachable today**, which is correct
rather than a gap. **Every external URL is validated before launch** — https only, no
credentials in the authority — and the host is named before leaving.
**M3 §2.6 REVISITED:** the architecture is in place (`photo_ref` is a provider reference,
never bytes) and the media band is **deferred with its dependency recorded** — it is blocked
on the Places **attribution** question, which is unanswered. **No placeholder photography
was invented.**

**NO GOOGLE PLACES CREDENTIAL EXISTS.** The provider gate is
`Milestones/M9/M9B-Places-Provider-Gate.md` and awaits approval. Two findings from it:
**provider rows may not store display fields** (only the place ID is exempt from Google's
caching limits — that change is NOT built), and **attribution is unknown and not guessed**.

**M9-C is NOT begun.**

**Superseded header:** M9-A: core Date Planning. IMPLEMENTED, at the checkpoint
(2026-11-15). Evidence: `Milestones/M9/M9A-Checkpoint.md`. SQL 271 assertions over 62
migrations · hosted two-user E2E 65 checks · Flutter 434 · Deno 39 · all CI gates.
**Confirmation is computed server-side from distinct votes; there is no `confirmed`
parameter anywhere in the stack.** Drinking-age gating is **versioned policy data**, applied
to **both** participants against the **venue's** jurisdiction, re-evaluated at confirmation,
with the policy version and minimum age retained per option. The cross-border notice blocks
confirmation until **both** acknowledge and gives **no** admissibility advice — checked in
both locales by a test over the copy itself.
**ALL 64 LIVE DRINKING-AGE ROWS ARE `dev_fixture` AND NOT LEGALLY VERIFIED.** The Canadian
values rest on secondary sources; the thirteen provincial and territorial statutes are
uncited. `policy.drinking_age_verified()` answers this mechanically.
**THE `custom` BYPASS IS FIXED.** A date type is a label; the legal rule is about buying or
drinking alcohol at a venue, and the two are now separate. Classification has **three inputs,
strictest wins** — the type (`drinks` always, undisableable), the **venue** where the server
knows it serves, and one **structured declaration** for `custom` only. **No keyword matching,
no classifier, and the free-text note is never read.** An undeclared `custom` option is
**refused**, not assumed. A client declaration can only **raise** the classification, never
lower one. Confirmation **re-classifies**, so a venue that later becomes known to serve
alcohol stops a plan confirming. **The venue override applies only where a declaration is the
basis** — a coffee at a licensed venue is NOT gated, because the rule covers buying alcohol
and not being present where it is sold.

**M9-B (venue/booking) and M9-C (calendar/safety/check-in) are NOT begun.**
**M9-B cannot close without revisiting the M3 §2.6 emphasised-option media band**, deferred
here because it needs venue photography that does not exist yet.

**Superseded line:** Scope check approved 2026-11-15.
**M9-B (venue/booking) and M9-C (calendar/safety/check-in) are NOT authorized** and begin
only at their own checkpoints.

**D-M9-01 — Venue source: DECIDED.** DEV uses **controlled manual seed venues** covering the
edge cases deliberately (CA 18, CA 19, US 21, a cross-border pair, a venue with no hours, a
different currency). **Production MVP target: Google Places (New)**, subject to later C17,
privacy and cost approval. **Fallback: Foursquare OS Places.** **No Google account, key or
dependency during M9-A** — a venue provider is a C17 entry before it is a dependency.

**D-M9-02 — Drinking age: DECIDED.** `policy.drinking_age` is **versioned, append-only
policy data, never application branching** (rule 7). Every gated option retains **the policy
version and the minimum age applied**, so a confirmed plan stays explainable after the law
changes; unconfirmed plans re-evaluate **at confirmation**. Terminology names the **actual
legal restriction** — the US value is a purchase and public-possession age, not a general
consumption age. **DEV fixtures are clearly marked as such. Canadian provincial and
territorial values are NOT legally verified**: the available sources are secondary (CCSA
2017, an archived 2006 Health Canada page), and primary statutes must be cited and signed
off before production. **Secondary-source values are never represented as verified.**

**D-M9-03 — Safety check-in: DECIDED, Option B** (due -> reminder -> user-set grace,
default 30 minutes -> trusted-contact notification). Opt-in, per plan, **never paywalled**,
**no automatic police or emergency-services contact**, **no persistent or live exact location
sharing**, minimum approved information only, **never the counterparty's identity or profile**.
Neutral wording: *"[Name] asked Twinnin to check in after a planned date and hasn't checked
in yet."* — never implying an emergency. False alarms are cancellable with a resolution
notice. **Implementation belongs to M9-C.**

**Superseded header, kept for the record:**

**M8 FINAL STATUS — RECORDED 2026-11-15. M8 IS NOT CLOSED.**

| Sub-milestone | Status |
|---|---|
| **M8-A** — Connection + Safety | **PASS** |
| **M8-B** — Chat | **PASS** |
| **M8-C** — Notifications | **PASS** — real FCM delivery proven on devices 2026-11-15; **hosted sender runtime pending** |
| **M8-D** — Calling | **PASS** — engineering, and two-client E2EE video proven 2026-11-15 |

**M8-D engineering is APPROVED (2026-11-15) with one device item open.** The approved
properties are preserved and none may be relaxed: provider-independent Twinnin eligibility;
short-lived server-minted tokens scoped to one room and one participant; active connection +
persistent conversation + both participants interaction-eligible; a block terminating the
application call state; eligibility re-checked for every grant and every status read; the
collapsed `unavailable` behaviour; server-derived end reasons; recording OFF; transcription
OFF; egress OFF; screen share unavailable; no call-content logging; the privacy CI gate; and
the real-SFU expired-token and wrong-room negative controls.

**BOTH M8 EVIDENCE ITEMS HAVE PASSED.**

1. **Two-Twinnin-client E2EE video render — PASSED 2026-11-15.** Both directions, physical
   handset plus emulator, E2EE enabled throughout. Evidence:
   `Milestones/M8/M8D-Checkpoint.md` §9 and
   `Implementation/hosted-evidence/m8d-two-client/RESULTS.md`.
2. **Real Android FCM push — PASSED 2026-11-15.** `TWINNIN_PUSH_PROVIDER=fcm`, Firebase
   project `twinnin-513703`, notifications delivered to a physical Redmi Note 7 Pro and an
   Android 16 emulator, evidenced by **FCM's own message ids** and by the posted notification
   read back out of Android. The approved copy `New message from {name}` with **no body**;
   quiet hours deferred **in the recipient's stored timezone**; revocation, block and stale
   deep links all refused; every negative paired with a positive. **NO SERVICE-ACCOUNT KEY
   EXISTS** — the sender impersonates `twinnin-fcm-sender` for a token that expires in about
   an hour, and `iam.managed.disableServiceAccountKeyCreation` was never weakened. Evidence:
   `Milestones/M8/M8C-Checkpoint.md` and C17 entry X5 / X5a.

**The status line, in the terms it must always be reported in:**
**FCM application / provider behaviour — REAL DEV PROOF. Production hosted sender
runtime — PENDING.** A report giving the first without the second is wrong even though
every word in it is true.

**ONE PRODUCTION-READINESS DEPENDENCY IS CARRIED, and it is not an M8 engineering gap:**
the **hosted sender runtime**. Supabase Edge Functions have no Google-attested identity, so
there is no keyless path from them; the DEV proof ran the deployed sender code **locally**
against the hosted database and real devices. **Local execution is not hosted execution**
(rule 60) and is never to be reported as such. The production target is a keyless **Cloud Run
sender in Montréal** running as the same service account — approved in direction only,
awaiting billing and infrastructure approval.


**The self-hosted DEV LiveKit container is stopped and removed when not actively testing.**
**LiveKit Scale is not purchased.** The ten contractual and production questions are **OPEN**
and **must not be inferred from self-hosted testing**.

**M9 IS NOT BEGUN**, and must not begin until both remaining M8 evidence items pass, unless a
new explicit governance exception is approved. When both are complete, the report is the
concise M8 final-exit delta only: real FCM result · two-client E2EE video result · final
communication E2E · final test totals · unresolved production contractual gates · M8 PASS or
the remaining blocker.

**Superseded header, kept for the record:** ACTIVE MILESTONE — M8-D: Calling. LiveKit SELECTED (2026-11-15), development integration
BUILT, at the M8-D checkpoint.** Fallback **Daily**. Twilio is not selected, and the reason
on record is **Canadian media residency and Flutter/architecture fit — NOT end of life**:
Twilio Video is active, supported and open to new customers, and the December 2026 EOL was
reversed in October 2024.

**What exists:** the call lifecycle (0053/0054), six `calls-*` endpoints, server-side
short-lived token minting scoped to one room and one participant, E2EE with a per-call key
the provider never receives, and the Flutter calling client. **Evidence:**
`Milestones/M8/M8D-Checkpoint.md`.

**What does NOT exist, and must not be reported as existing:** no LiveKit account, **no Scale
tier purchased, no Canadian region pinning configured** (pinning is a Scale feature), and no
production calling. Development ran against a **self-hosted LiveKit server**, so no call data
has reached LiveKit Cloud. **The ten contractual questions are OPEN and none may be reported
as answered until written vendor evidence exists.**

**Residency terminology is BINDING.** Never document LiveKit as "all data stays in Canada".
**Realtime media and signalling** → production target: a Canada-pinned region. **Project,
session-analytics, observability and metadata** → separate controls, **US or EU only,
immutable at project creation; Canadian storage is NOT established.** Preserved as five
separate entries in C17 (X11a–X11e).

**M8-C — Notifications: ENGINEERING APPROVED**, recorded as
**"Engineering complete · production push integration pending FCM / C17 / DPA setup"**.
**Real push delivery is NOT claimed.** The six-step FCM external gate is outstanding and must
not be bypassed; the stub continues refusing production use.
**Symmetric archive access is APPROVED.** Account-deletion E2E stays with the authoritative
deletion milestone.
**M9 is not begun.**

**Superseded header, kept for the record:** ACTIVE MILESTONE — M8-C: Notifications,
authorized 2026-11-14.
**M8-B — Chat is APPROVED** and its thirteen named properties are preserved.
**CR-046 is DECIDED and CARRIED**: polling stands for MVP, `app.messages` is never exposed on
the Data API, `app.request_user_id()` is not built for it, and four measurements are a
**required chat-delivery decision before M11 / public beta**.
**Blocked history is REVERSED by decision**: a blocker may read it, implemented symmetrically
so the read path discloses nothing, via a separate archive surface. Nothing is deleted.
**Plan a date stays ABSENT until M9's date-plan domain exists.**
**M8-C is IMPLEMENTED and at its hosted / device checkpoint** —
`Milestones/M8/M8C-Checkpoint.md`. SQL 249 · Flutter 366 · edge units 36 · hosted
notifications 96 · chat 123 · M8-A 67 · M7 90 · seven CI gates · three device frames.
**NO PUSH ACTUALLY SENDS**: `TWINNIN_PUSH_PROVIDER=stub` and **C17 entry X5 (FCM) is OPEN** —
a Firebase project, its credentials and the subprocessor review are outstanding.
**Do not begin M8-D calling or M9.**

**Superseded header, kept for the record:** ACTIVE MILESTONE — M8-B: Chat, authorized
2026-11-14.
**M8-A — Connection + Safety is APPROVED and its nine named properties are PRESERVED**
(`Milestones/M8/M8A-Checkpoint.md`; the approval and the preserved list are in
`CHANGE-REQUESTS.md`). **Unblock is DECIDED OUT of MVP: a block is final.** The four
nonconforming DEV accounts are recorded for a later controlled cleanup and **their deletion
is not part of M8-B**. fr-CA strings stay **pending human review** — an M11 gate, not an
M8-B blocker.
**M8-B is IMPLEMENTED and at its hosted / device checkpoint** —
`Milestones/M8/M8B-Checkpoint.md`. SQL 241 · Flutter 347 · edge units 34 · hosted chat 123 ·
M8-A regression 67 · M7 regression 90 · six CI gates · five device frames · ten new goldens.
**Realtime PUSH delivery is raised as CR-046 and NOT built**: opening that access path needs
an approved CR under rules 73 and 76. Delivery is a poll.
**Do not begin M8-C notifications, M8-D calling, or M9.**

**Superseded header, kept for the record:** ACTIVE MILESTONE — M8-A: Connection + Safety,
authorized by the product owner 2026-11-14 at the M8 decision gate. **M8 executes in four parts (CR-045): M8-A Connection +
Safety · M8-B Chat · M8-C Notifications · M8-D Calling.** Proceed in dependency order —
**connection creation -> block/report -> persistent conversation** — and **STOP at the M8-A
hosted two-user / device checkpoint before beginning M8-B.**
**Calling-provider integration is NOT begun** and its sub-gate must be passed first; calling
is **not removed from MVP**, so M8 cannot receive final completion while M8-D is incomplete.
**M9 is not begun.**

**Superseded header, kept for the record:** NO ACTIVE MILESTONE. M8 is NOT authorized,
pending review of the post-M7 remaining-app map.

**M7 (superseded header, kept for the record): ACTIVE MILESTONE — Game Engine**
**M6 APPROVED / COMPLETE / BASELINE FROZEN 2026-10-31.**
**M7 scope check recorded 2026-10-31 and ACKNOWLEDGED by the product owner 2026-11-01.**
**CR-033 RESOLVED 2026-11-01 (approved with modification). M7 IMPLEMENTATION IS AUTHORIZED.**
**M8 has not begun and is not authorized.**

**M5 — Engineering / Backend Foundation: ELEVEN OF TWELVE EXIT CRITERIA MET.
ADMINISTRATIVELY OPEN. No engineering work is outstanding.**
The one remaining dependency is the **written Supabase DPA response (criterion 10)**, a
vendor contractual statement rather than engineering work. **It is NOT complete, waived or
N/A and must never be reported as such.** 18 migrations, 6 endpoints, 77 SQL assertion
groups + 22 unit tests + CI/recovery gates, all passing **locally AND against hosted
Supabase**; 35 hosted checks, 0 failures.
**Five real defects found and fixed forward — see exit report Part C — accepted.**
**CR-021 / PostGIS deferral and CR-025 / PITR deferral accepted. CR-027 applied.**

> **CR-028 — the exception and its limits.** M6 engineering proceeds while M5 stays open
> solely for the DPA response. This does **not** permit an unresolved engineering or
> security requirement to be carried forward in any future milestone. **If the DPA response
> reveals a material conflict with the approved architecture, affected work stops and a CR
> is raised.** **M7 was prohibited under this exception and is now the APPROVED ACTIVE
> MILESTONE (2026-10-31), following M6's approval.** Production infrastructure, biometric
> vendor integration, and production users or data **remain prohibited**.

> **Correction recorded with the same decision.** **L1** is the **non-biometric** legal
> sufficiency question — is declared DOB + account verification + applicable trusted
> platform age signals and controls sufficient for a given jurisdiction? It **remains a
> mandatory M11 jurisdiction-public-readiness requirement**. **D1** is the **biometric**
> opinion and **remains deferred** unless biometric verification is proposed for activation.
> CR-027 decision E conflated the two; this supersedes that premise.

**M6 review cadence is directed, not optional.** The milestone is not to be built invisibly
and shown at the end. Work stops at the **first running visual-fidelity checkpoint** — the
Flutter foundation plus the first representative approved screens — for review against M3.
That checkpoint is an implementation-fidelity review, **not** a new design milestone, and it
does not reopen M1–M4.

**CHECKPOINT APPROVED 2026-10-31 — `M6/M6-Visual-Fidelity-Checkpoint.md`.**
**M6 ENGINEERING COMPLETE. STOPPED AT THE M6 APPROVAL GATE —
`M6/M6-Exit-Report.md`. 10 of 12 exit criteria met.**
The **two-user match E2E gate PASSES**. 21 migrations · 13 SQL suites · **111 assertion
groups** · 10 endpoints · **75 client tests** · 37 rendered screens · Android APK built,
installed and validated on API 36. **Two criteria remain open and are NOT closed:**
**(6) the D-M5-07 location-resolution validation FAILS on current data** — the mechanism is
built and measures both halves, and a singleton cell is a real privacy failure, so it needs
a run against a populated environment (rule 51 requires validation before M6 exit); and
**(12) the client still runs on fixtures** — no HTTP client is written.
**Six defects were found and fixed, four of them only visible on a real device:** system
back exited the app mid-onboarding; every string was double-scaled, so 200% rendered at
400%; two overflows at 200%; the accent-fill counter watched only one component while a
screen carried two ember fills; and pills rendered as rounded rectangles.
**Onboarding re-measured from the running implementation** (§3 of the exit report):
**Path A and Path B are identical — 5 screens, 4 taps, 0 OS permissions** — because under
CR-027 the platform signal is a silent server input. **The 33 taps / 28 screens figure
remains the historical pre-CR-027 baseline and is NOT overwritten**, and the two are **not
comparable** until the profile builder exists.
**M7 HAS NOT BEGUN.**

**GATE REVIEW ROUND 2 COMPLETED 2026-10-31 — `M6/M6-Exit-Delta.md`.**
The review's four directives are discharged. **The count did not improve, and that is the
validation working:** deeper checks found two defects and one requirement conflict.

* **D-M5-07** — `M6/M6-D-M5-07-Density-Study.md`, evidence in `M6/density-evidence/`.
  **35 measurements**, seven representative densities × five candidate resolutions.
  **Nothing was tuned: the resolution is still 3,000 m.** 3 km passes both dense metros and
  is near the knee; **no resolution makes a rural scenario pass**; the metro-passing and
  suburban-passing sets are **disjoint**; a per-jurisdiction knob cannot work because the
  3,000× density split is **within CA-ON**. Recommendation: keep one global 3 km
  resolution and suppress the **disclosure** where the anonymity set is below k —
  **CR-030, PROPOSED. D-M5-07 stays OPEN.**
* **Client ↔ backend** — `M6/e2e-evidence/`. The **ten required steps PASS** through the
  real client classes against real GoTrue, real PostgREST, the real function source and
  real domain SQL, including the same-transaction audit evidence and idempotency.
  `domainClientFor()` is no longer a throwing boundary. **This is NOT a hosted pass**
  (rule 60): the session holds no DEV credentials. `tests/hosted/e2e_matching.sh` runs the
  same test file against hosted DEV when they are available.
* **Android** — `M6/M6-Android-Validation.md`, evidence in `M6/android-validation/`.
  **6 PASS · 1 FAIL · 1 RECORDED.** Keyboard/insets, TalkBack, system back and 200% text
  all pass. **Touch targets FAIL at 44.2 dp against Android's 48 dp minimum** — the
  approved 44 pt token is the iOS figure, and both platforms ship (rule 72).
  **CR-031, PROPOSED. Criterion 8 is REOPENED.**
* **Onboarding measurement** — `M6/M6-Onboarding-Measurement.md`. The **33 taps / 28
  screens** baseline is **preserved and unedited**; the **5 screens / 4 taps** figure is
  recorded specifically as the **implemented eligibility segment**. **The two are not a
  before-and-after and must never be presented as one.**

**Two defects fixed, both invisible to every prior test.** Every M6 endpoint called the
**wrong schema** — `supabase-js` defaults to `public` while every object is in `app`, so
all six calls would have failed identically on hosted DEV; now gated by
`tests/ci/schema_qualification.sh`. And the **keyboard inset was never applied**, leaving
the primary action on ON-08 unreachable by any gesture under a docked IME.

**Two findings recorded, not built, as outside M6's authoritative scope:** no endpoint
creates an `app.users` row, and **`app.mark_account_verified` has no caller**. Both sit in
M5's closed identity surface. The E2E therefore proves the **matching** path end to end
and **does not prove onboarding end to end**.

`BACKEND 22 migrations · 14 SQL suites · 126 assertion groups · 0 failures · 22 Deno tests`
`CLIENT analyze clean · 86 tests · 0 failures · APK + web built`
`E2E 7 tests covering the 10 required steps · 0 failures`

**Remaining blockers: CR-030, CR-031, DEV credentials for the hosted leg, and the Supabase
DPA response — which is still not complete, not waived and not N/A (CR-028).**

**GATE REVIEW ROUND 3 COMPLETED 2026-10-31 — `M6/M6-Exit-Delta-2.md`. 11/12 MET.**

* **CR-031 RESOLVED** as directed: the minimum was not weakened and nothing was exempted.
  `Layout.touchTarget` stays **44** (**no frozen baseline edited**) and `Layout.hitTarget`
  is added at **48**, grown through a `HitTarget` primitive around the gesture **and the
  semantics node**. An audit of every activatable node found **27** undersized targets, not
  the 2 the device showed. **Android re-validated: 7 PASS · 0 FAIL · 0 UNKNOWN.**
* **D-M5-07 / criterion 6 MET** — validation against representative densities and the
  selected strategy delivered. **CR-030 remains the mitigation and gates sparse-market
  readiness, not M6.**
* **HARNESS FROZEN** — `M6/M6-Harness-Integrity.md`, 16 checks, 0 failures, now a CI job.
  Nine verification defects were recorded **as verification defects**, against six product
  defects. CI gained `schema-qualification`, `rollback-recovery`, **`client`** and
  `harness-integrity` jobs — **no Flutter client job existed at all** before this.
* **CRITERION 12 BLOCKED on one approval.** Hosted DEV now has migrations 0019–0022 and all
  four M6 functions deployed, and the client authenticates against it. Every domain endpoint
  returns 500 because the project exposes only `public,graphql_public` to PostgREST —
  `app` and `policy` are not exposed. **The decision needed is to expose them.**
  **Finding: M5's hosted verification passed 35/35 against a project that could not serve a
  single domain endpoint**, because "unauthorized writes are refused" passes trivially when
  the schema is not exposed at all.

`BACKEND 22 migrations · 14 suites · 126 groups · 22 Deno tests · 6 gates · all PASS`
`CLIENT analyze clean · 100 tests · 0 failures`
`E2E local 7 tests / 10 steps PASS · hosted blocked on config`

**M7 HAS NOT BEGUN.** The Supabase DPA response remains M5's sole open criterion and is
**not complete, not waived and not N/A.**

**GATE REVIEW ROUND 4 COMPLETED 2026-10-31 — `M6/M6-Exit-Delta-3.md`. 12/12 MET.**

* **The schema question resolved the blocker by removing it.** `db_schema` is
  **UNCHANGED at `public,graphql_public`**; neither `app` nor `policy` is exposed. The
  domain layer stopped using the client-facing Data API to reach its own database and now
  uses a **direct, server-only connection** (`_shared/db.ts`).
* **Why not expose.** Exposing was required by the **client library**, not the
  architecture. It would have given `authenticated` direct REST writes to
  `profile_preferences` and `profiles`, bypassing the domain validation — RLS checks whose
  row it is, never whether a transition is legal (rule 42). And `policy` is internal.
  **It would not even have worked:** `service_role` holds **no** EXECUTE on the domain
  functions, no SELECT on `app.users` and no USAGE on `policy` on the hosted project.
* **HOSTED TWO-USER E2E PASSES — all ten steps**, including the same canonical match id
  from two sessions, `connected = false`, the transactionally-present audit row (shared
  `xmin`) and idempotent retries.
* **Hosted authorization re-verified with PAIRED controls: 18 pass, 0 fail.** Every
  negative has a positive counterpart, and the authorization negatives run **as the
  `authenticated` role with the schema in hand**, so none can pass by unreachability — the
  defect that made the old 35/35 result insufficient.
* **New findings:** the local stack was **more permissive than hosted** (blanket
  `service_role` grant — removed) and ran PostgREST with legacy GUCs **off** while hosted
  has them **on** (aligned). **CR-033** records that `app.current_user_id()` depends on the
  legacy GUC, so every RLS own-row policy would **silently deny** if the platform stopped
  emitting it — latent today, to be fixed before the first direct client read.
  **CR-032** records four M5 assurance/maintenance functions deliberately left on the Data
  API path; **M7 must not assume they work hosted.**

`BACKEND 22 migrations · 14 suites · 126 groups · 22 Deno tests · 6 gates · all PASS`
`CLIENT analyze clean · 100 tests · 0 failures`
`E2E local 10/10 · hosted 10/10 · hosted authorization 18/18`
`ANDROID 7 PASS · 0 FAIL · 0 UNKNOWN`

**M6 APPROVED AND FROZEN 2026-10-31. ACTIVE MILESTONE IS NOW M7.**

## M6 — APPROVED / COMPLETE / BASELINE FROZEN

Approved at the M6 final gate, 2026-10-31. `M6/` is a **frozen baseline**: it records what
was approved and is not edited. Corrections go in a dated delta, as M6 itself did
(`M6-Exit-Delta.md` → `-2` → `-3`).

**Approved and preserved:** 22 migrations · the backend SQL/domain suites · 100 Flutter
tests · corrected CI coverage · rollback/recovery verification · Android accessibility and
device validation · **CR-031 touch-target remediation** (`touchTarget` 44, `hitTarget` 48,
27 corrected targets) · real hosted authentication and domain verification · canonical
two-user match behaviour · transactional audit behaviour · idempotency · `connected = false`
after matching · fixture teardown controls · the **frozen verification harness**.

**Hosted architecture, approved as rules 73 and 74.** The authoritative access path is
**Flutter → authenticated domain/API layer → direct server-side PostgreSQL access**.
`app` and `policy` are **not** exposed through the client-facing Data API to support domain
operations; **`policy` remains internal**; the Flutter client acquires **no direct
alternative write path** around the authoritative domain layer. Any future proposal to
expose these schemas requires a CR with explicit security evidence.

**Superseding hosted authorization evidence — read this instead of the M5 result.**
`M5/M5-Hosted-Verification-Record.md` carries a dated amendment: its 35/35 Data API
authorization result is **insufficient evidence**, because negative tests passed while the
schema was unreachable. The superseding evidence is
**`Implementation/tests/hosted/authorization.sh`**, recorded in
**`M6/hosted-verification/authorization.txt`** and summarised in **`M6/M6-Exit-Delta-3.md`
§§3–4** — **19 paired controls, 0 failures**, authorization negatives run as the
`authenticated` role **with the schema in hand**.

**Hosted fixture policy, as approved:** synthetic probe fixtures clean themselves up; the
retained `alice.e2e@` / `bob.e2e@` users and their canonical match remain as explicit
hosted verification evidence; **audit rows are append-only and are never deleted to tidy a
test.**

**CR-030 APPROVED.** Real density / k-anonymity validation moves to the **closed-beta /
jurisdiction-readiness gate**. Every location-minimization control is preserved — no
persistent exact coordinate, no location history, configurable coarse cell resolution, no
raw cell identifier exposed to a user, banded distance presentation, anti-trilateration
controls, and density validation **before a market becomes public**. **A market that cannot
meet the threshold is gated rather than served with a weakened location model.**

**Open, and not closed by M6 completion:**

* **The Supabase DPA response** — M5's administrative dependency under CR-028.
  **Not waived, not closed, not N/A.**
* **CR-033 — RESOLVED 2026-11-01, approved with modification. CLOSED.** The proposed
  rewrite of `app.current_user_id()` is **REJECTED and was never implemented**; its
  semantics are preserved and the ~30 RLS call sites are untouched. Delivered instead:
  `0023_identity_primitive_hardening.sql` (**`search_path` pinned, body byte-for-byte
  unchanged**) and `tests/sql/150_identity_context.sql` (**13 checks, all PASS**) covering
  twelve identity contexts with a documented fail-closed contract. The suite was
  **negative-controlled**: installed against the rejected body it fails at the first
  affected case. **`app.request_user_id()` is approved in direction only and is NOT
  built** — it arrives when a milestone requires the request-identity path. The identity
  **trust boundary is recorded as rule 76**.
* **CR-034 — APPROVED 2026-11-01 with the artwork treatment. CLOSED.** Copy and
  artwork are separated: the strings carry **no pictograph**, rule 29 stands unamended,
  and the sparkle and spark concepts become **approved brand artwork** — never a text
  emoji, never the sole carrier of meaning, reduced-motion aware, no casino/confetti on
  the positive outcome, nothing punitive on the disclosed ending. The copy guard is
  **retained**, and a codepoint scan now also fails if a glyph returns to the catalogue.
* **CR-032** — four M5 assurance/maintenance functions remain on the Data API path.
  **M7 must not assume they work hosted.**

---

## M7 — ACTIVE. SCOPE CHECK RECORDED 2026-10-31

Read from this tracker, not from conversational memory. **Implementation has not started.**

**Milestone:** M7 — **Game Engine**. Revised duration **5-8 weeks**.

**Exit gate, verbatim from the sequence table:**
> **Two-user game E2E for all five renderers AND implemented production treatment AND
> four-axis distinction pass (CR-018)**

**Requirements the tracker assigns to M7:**

| Requirement | Source |
|---|---|
| Every new pairing starts at Icebreaker; `reachable_ceiling` enforcement | FDD B2, TDD B14 |
| Chemistry relevance model + server-side presentation gate (numeric / qualitative / unavailable) — **blocking** | FDD C1, TDD B18 |
| Prompt servability join evaluated **at round construction** — **blocking** | FDD D1, TDD B20 |
| **Exit requires implemented production treatment for all five renderers + four-axis distinction pass** | CR-018 |
| Prompt parity; translation-gated prompt versioning | M0 8.3 |
| Turn-based as a primary mode, **not a degradation path** | M0 7.6 |

**Carried dependencies the tracker records as open at M7 start:**

* **D-M4-12** — chemistry scoring rules, retained as an open M7 dependency at the M4 gate.
* **Four renderers remain at placeholder art** — Would You Rather, Red/Green Flag, Guess Me,
  Who Is More Likely. **Their effort must not be inferred from Chemistry Cards** (rule 41).
* **CR-034 is SETTLED (approved 2026-11-01).** The mutual-outcome screen renders the
  approved copy with **no pictograph in the string**; the sparkle and spark marks are
  **brand artwork** under the constraints in `CHANGE-REQUESTS.md`. The copy guard
  stays until the legitimate rendering states exist, and comes off only together with
  the negative test proving the disclosed string cannot render for a private Keep
  Talking result.
* **CR-032** — the four unmigrated M5 functions must not be assumed to work hosted.

### M7 progress — 2026-11-01

Both **blocking** requirements are built, with evidence. Nothing renders yet; these are the
server-side foundations the five renderers sit on.

| Deliverable | Evidence |
|---|---|
| `0024_prompt_catalogue.sql` — locale-independent sources, per-locale renderings, option keys, per-prompt relevance, servability at round construction | `tests/sql/160_prompt_catalogue.sql` — **9 checks** |
| `0025_game_sessions_chemistry.sql` — sessions, rounds, answers, evidence model, **server-side presentation gate** | `tests/sql/170_chemistry_presentation.sql` — **8 checks** |

**Accepted as binding invariants** (product owner, 2026-11-01): locale-independent source
records · no source-language text on `prompt_sources` · renderings stored separately ·
option identity as stable keys · version history stays interpretable · mixed-locale parity
at round construction · missing parity makes a prompt unservable · **no locale fallback
mid-round** · pending fr-CA does not block sessions whose participants' locales are
satisfied · relevance is prompt-specific · **absence of evidence is absence, never a
zero-weight row** · catalogue tables RLS-closed unless deliberately opened. Recorded as
**rule 77**.

The historical-rendering FK correction is accepted as an implementation correction that
preserves the approved M4 model; **no product CR was required**.

**D-M4-12 remains OPEN.** `app.chemistry_rules` and `app.chemistry_dimension_bands` ship
**empty**, so every dimension resolves to `unavailable` with reason `no_approved_rule`. The
canonical five-round Would You Rather regression is in place: **lifestyle and dating intent
return `unavailable` / `insufficient_evidence`** with no value of any kind, while humour and
communication are evidence-eligible. The inverse case is covered too — a lifestyle-tagged
WYR prompt moves **only** lifestyle evidence.

**Round construction, answer submission and reveal — added 2026-11-01.**
`0026_round_construction.sql` with `tests/sql/180_round_construction.sql` (**7 checks**).
The client never chooses its own prompt: `app.construct_game_round()` has **no prompt
parameter** and `app.submit_answer()` has **no score, relevance or reveal parameter**, so
both are properties of the signature rather than validations that can be forgotten.
Submission is **idempotent** (a retry of the same key creates nothing) and an answer
**locks on commit** (a different key is refused, never upserted). The reveal invariant is
held in three independent places — no grant on `app.game_answers` with an own-row policy
behind it, a counterparty key that is null until both answers are committed, an **identical
response shape either way**, and **no counterparty timestamp**, which would leak answer
order (rule 29). A mismatch carries no verdict, score or failure field (rule 24).

**Session lifecycle, API endpoints and the HOSTED two-user E2E — added 2026-11-01.**

`0027_game_session_lifecycle.sql` with `tests/sql/190_session_lifecycle.sql` (**10 checks**)
closed the gap that 0026 left: a round needs a session, and nothing created one. The chain
is now **invite -> accept -> session -> both ready -> round -> both answer -> reveal ->
complete -> Keep Talking**. Acceptance creates the session, never the invitation, and it
starts at **Icebreaker** with no parameter to say otherwise (rule 15). Construction gained
two validations: **both participants ready**, and **both still age eligible** — eligibility
can be removed mid-session, and rule 14 makes an ineligible account inert. It is
deliberately **not** added to `submit_answer`, which would deadlock a round the other
participant could then never close.

**Keep Talking** is recorded as a private mutual-consent decision: `mutual` only on an
authoritative both-said-yes, and one indistinguishable **`closed`** for *they declined*,
*both declined*, *I declined* and *they have not decided yet*. No `pending` value, no
counterparty field, no timestamp. A mutual outcome **creates no connection** — M8. Recorded
as **rule 78**.

Nine Edge Functions over the domain functions, all `verify_jwt = true`, all through
`_shared/db.ts` and none through `serviceClient()`: `games-invite`,
`games-invitation-respond`, `games-ready`, `games-round`, `games-answer`, `games-reveal`,
`games-complete`, `games-keep-talking`, `games-abandon`, `chemistry-summary` — ten. **`db_schema` is unchanged**
(`public,graphql_public`); neither `app` nor `policy` is on the client-facing Data API.
Error classification reads the session's **state**, never a database message: a reworded
`raise` cannot change an API contract, and a message built from row values cannot reach a
response.

**Hosted DEV E2E: 79/79 checks** (`tests/hosted/e2e_game_session.sh`, evidence in
`Implementation/hosted-evidence/m7-game-e2e.txt`). Three synthetic `.invalid` users, real
hosted JWTs, every call over HTTP to the deployed functions. Scenario A (en-CA/en-CA) walks
the whole chain including the presentation gate and the Keep Talking boundary; Scenario B
(en-CA/fr-CA) proves **same source, same version, different reviewed renderings, identical
option keys**, and that answers given through different localized labels compare as the same
key; Scenario C removes fr-CA review and proves the mixed session is **refused with no
fallback** while the **same prompts** stay servable to an English-only pair, then restores
it. Scenario D proves the stranded-round dead end and its exit. Eight answer-privacy negatives,
each **paired with a positive control** so that no refusal is the M5 failure mode of a
target that was simply unreachable (rule 74).

**Two defects found, both fixed forward:**
* **`no_data_found` in PL/pgSQL is SQLSTATE `P0002`, not `02000`.** Every endpoint mapped
  only `02000`, so a nonexistent round and an exhausted catalogue returned **500** instead
  of 404/409. The local suites could not catch it — they call the functions directly and
  never see an HTTP status. Caught by the hosted run; both codes are now mapped and
  `_shared/game_test.ts` asserts it.
* **The logging rule had a hole the M7 answer path walked straight through.** `option_key`
  was not a denied field name — it is neither "answer" nor "option_label", and `option_id`
  is even allowlisted — so an answer could have been logged, and platform logs are stored
  outside Canada. `option_key`, `keep` and `keep_talking` are now denied by name, with
  tests and a negative control proving opaque ids stay loggable.

**HOSTED API AND TWO-USER E2E APPROVED, 2026-11-01.** The 69/69 hosted evidence, the real
Auth JWTs, the nine deployed functions, migrations through 0027, the unchanged `db_schema`,
the authoritative API path, mixed-locale parity, answer privacy, Keep Talking privacy and
the full lifecycle are accepted. The `P0002` mapping correction is preserved, and HTTP error
classification is tested **independently** of the direct domain-function tests. The
logging-rule correction is accepted and broadened: fields are classified by **meaning**, not
by naming convention, and the negative control proving opaque operational identifiers stay
loggable is permanent.

**The backend foundation is accepted and CLOSED to speculative expansion.** Backend
behaviour changes from here only as a renderer requires it.

**RESOLVED — the stranded round, 2026-11-01.** The dead end was real: all game endpoints
are gated on age eligibility (rule 14), so a participant who loses it with a round open
cannot answer; `complete_game_session` refuses an open round, correctly, because recording
an unfinished session as `complete` would be a lie in the data; so the session stayed
`active` for ever and blocked the pair from ever playing again. The same trap closed on a
dropped ceiling.

`0028_abandon_unplayable_session.sql` is the exit, chosen by the product owner as the narrow
path: the still-eligible participant closes the session as **`abandoned`, never
`complete`**, so it reaches **no Keep Talking decision** — an inert account is exactly what
rule 14 forbids connecting to. The half-answered round is **left untouched** and was never
evidence, because a round counts only when both answered (rule 77). Two refinements beyond
the brief, both stated where they are enforced: the permitting condition is **"this session
cannot continue"**, covering a lost eligibility *and* a dropped ceiling, so success is not
a test of a counterparty's eligibility state (rule 64); and a session that **can** be played
is refused, because leaving a playable game is a separate product decision with its own
rules about a half-answered round. Known accepted limit: if **both** participants are inert
nobody can call it — and nobody is blocked, because neither may play.

Covered by `tests/sql/190` §J and hosted scenario D, each with the positive control that a
playable session cannot be abandoned.

**CHEMISTRY CARDS — VISUAL / DEVICE CHECKPOINT, 2026-11-01.** The first of the five
renderers, built in Flutter against the **real hosted M7 lifecycle** and stopped here for
review as directed. Evidence: `Implementation/hosted-evidence/m7-cards/` (14 Android
screenshots, Pixel-class emulator, 1080×2400 @ 420 dpi, Android 16).

The device plays as **alice** with a real hosted JWT; **bob is a second synthetic account
driven from the host** against the same deployed endpoints (`tests/hosted/partner.py`), so
every state on screen is real two-user server state and not a local simulation.

Beats shown, in order: **deal → prompt → turn → choice → pass → waiting → partner answer →
reveal → match / mismatch → next card**, plus **Icebreaker and Flirty**, **Reduced Motion**,
and **180% text**. The waiting beat carries no spinner, no bar and no timestamp; the
mismatch is two equal face-up cards with no red, no cross and no failure language.

Shared infrastructure is in place for the remaining four: `features/play/stage/` holds the
surround, light pool, vignette, chrome, prompt typography, the six named beats and their
timings, and the intensity system. **The four axes stay per-renderer** — composition,
gesture, material and reveal path are entirely inside
`features/play/chemistry_cards/`.

Two decisions taken during the build and stated where they are enforced:
* **The stage is dark whatever the system appearance says.** D-M2-38 makes daylight
  first-class and names theatre surfaces as the exception; a game stage on a bone ground is
  not a lighter version of the design, it is the absence of it. Asserted in
  `test/chemistry_cards_test.dart`.
* **The 36-character fr-CA option budget sets the card's type size**, not the other way
  round. At the prototype's 19.5 px a single long word was wider than the card face and
  clipped; the face is 18 px.

One client affordance was added and is **dev-only by construction**: DEV accounts live on
`.invalid`, which has no mailbox, so the sign-in screen's one-time code can never arrive. A
review build may be handed a **real auth-service token** at build time
(`TWINNIN_REVIEW_ACCESS_TOKEN`); a build without it has no such path, and the app **refuses
to start** if one is ever compiled into a non-dev build.

One backend addition, renderer-driven under rule 78: **`games-state`**, read-only. An
invitee is never told their invitation's id and a returning participant cannot learn the
session it is already in, so without it the renderer is unreachable. It returns no answers,
no readiness or decision timestamps and no Keep Talking state.

**CHEMISTRY CARDS — INTERACTION REVISION, 2026-11-01.** The checkpoint was returned:
the pass-to-centre gesture had no legible destination, because both option cards already
sat in the middle of the stage. Rebuilt and re-rendered on Android —
`Implementation/hosted-evidence/m7-cards-v2/` (13 screenshots, same hosted two-user path).

**Choice and pass are now two acts**, and the stage is three bands: the prompt at the top,
a **destination** at mid-height, and the **hand** low on the stage. Tapping a card makes it
yours — it rises, squares up and holds the hand alone while the other recedes — and nothing
is committed until it is passed.

**The destination is made of light**, never a drop zone: a concentration of the stage's own
pool plus a shallow floor ellipse, drawn to exactly the capture radius so what is seen is
what captures. `destination_light.dart` contains no `drawRRect`, no `Border` and no
`BoxDecoration`, and a test asserts it. Inside the threshold the card is drawn in by a
magnet, lifts (its contact shadow spreading, which is occlusion and not elevation), the
light tightens, and a single haptic tick marks capture. Releasing outside returns the card.

**The drag has an accessible equivalent.** A `Pass card` control and a named screen-reader
action both call the same `_pass`, which is the only place `onAnswer` is reached — asserted
by counting its call sites. Reduced Motion uses the same path: screenshots 09–13 complete a
round with **no drag at all**.

**Material:** warmer stock (`0xFFE0D3B9`, well below white — ink contrast 11.9:1), fibre
flecks over the grain, 4 pt thickness with a lit lip, harder tonal falloff, a printed
lattice on the back, and a deck in **perspective** with its stacked edges lit. The
decorative index mark is **gone from the card face** — the cards are not suited, ranked or
identified, so it communicated no game function; the glyph stays on the back, where a
printed card back is a real thing.

**One defect found by the device run, not by the tests:** the capture test was
`_pull >= 0.999`, which means dead centre rather than inside the threshold — so a card could
be visibly captured, lit and magnetised, and releasing did nothing. Fixed, and the test now
asserts the condition tested is the one being shown.

**CHEMISTRY CARDS APPROVED as the first production-quality M7 renderer, 2026-11-01.**
The interaction sequence — choice → ownership → hand → pass → centre capture → waiting →
reveal — the material, the Theatre destination and the accessibility equivalents are
preserved as binding, and recorded as **rule 79**. The one-hour DEV review-token expiry is
recorded as an implementation observation and **carried to the authentication/session-resume
validation gate**, not solved speculatively here.

**WOULD YOU RATHER — in build, 2026-11-01.** Its own four axes, sharing the stage and
nothing else: a **full-height vertical diptych** with a 2 pt dark seam, **two opposed hard
light sources** with a short falloff (no object, no card, no container, no radius anywhere
in it), **tap a side or swipe across the seam**, and a reveal that **converges inward
horizontally** — the seam dissolves on a match, and re-forms as a hairline on a mismatch
with both halves lit equally.

`test/renderer_distinction_test.dart` makes the four-axis test mechanical: it fails if
either renderer imports the other, if Would You Rather acquires a deck, a hand, a
destination, a capture threshold, a pan gesture, card stock, a radius, a border or a
rotation, or if either renderer gains a second `onAnswer` call site. The silhouette half runs
on a device through **`TWINNIN_SILHOUETTE`**, a dev-only build flag that renders the stage in
greyscale with every text layer invisible.

**Two defects found during the build:** the lobby named every session "Chemistry Cards"
because the title was a literal rather than the session's game; and the harness answered
with a hard-coded option key, which silently failed against the prompt tranche that uses
different keys — it now resolves the key from the round the server served.

**Known gap, stated rather than papered over:** the game renderers' own caption strings are
English literals and are not yet in the l10n bundle. The **prompt and option text is fully
localised** — that is what parity is about and it is served per participant — but the
captions are not, and they will not be machine-translated (rule 9).

**Would You Rather evidence: 14 Android captures** in
`Implementation/hosted-evidence/m7-wyr/`, against the hosted two-user lifecycle with bob
driven from the host. Initial prompt · both choices · active choice (seam pulled, other half
at 44%, ember hairline **and** check glyph) · locked · waiting · match reveal (seam dissolved
into one continuous scene) · mismatch reveal (**hairline seam, both halves lit equally**, each
marked "You" / the partner's name at the same weight) · Icebreaker · Flirty · Reduced Motion ·
180% text · fr-CA · the non-gesture path · and the **silhouette**: greyscale, every text layer
invisible, identifiable as two lit planes and a full-height seam.

**One behaviour changed deliberately during the build:** before the reveal the unchosen half
sits at 44%, because the dimming means *this is the one you picked*; **after** the reveal both
halves return to equal light and equal type weight. Leaving the other side dimmed would have
made one answer read as the result and the other as the deviation, which is a verdict
(rule 24).

**WOULD YOU RATHER — PRODUCTION TREATMENT, 2026-11-01.** The structural checkpoint passed;
the renderer was returned for production scene treatment, and each half is now an
**environmental world**: atmosphere, a high horizon, forms receding in three depth layers, a
ground plane, volumetric light raking in from the outer edge, and particulate in the air.
The whole half is the choice surface — no card, tile, panel, radius or border anywhere in it.

**What the worlds are, stated rather than implied.** Six **environmental archetypes** — open
horizon, hills, treeline, city, water, interior — chosen **deterministically from the
prompt's own source id**, so an option is always the same world on both devices and after a
reconnect, and the two halves of a round are never the same world. They are **not
illustrations of the option text**: that would need bespoke art per prompt, which is a
content pipeline with a cost per catalogue entry and a product-owner decision, not a
renderer's. If per-prompt art is later approved it replaces the archetype and nothing else
changes — composition, gesture, seam and reveal are independent of what fills each half.

**Match reveal.** Two different worlds cannot merge into one picture, so "the two halves
become one continuous scene" (M4 §3.1) is implemented as **the agreed world taking the whole
stage** while the other gives way.

**Seam:** treated, not thickened. A band of shadow falling away on both sides of the existing
2 pt line, so the boundary gains presence from light and stays subordinate to the worlds.

**Chrome over artwork:** `scrim.top` behind the chrome, because once a world is painted
behind them the back and safety controls can no longer rely on the stage being dark where
they happen to sit. A gradient, not a bar — neither control acquires a container.

**LOCALIZATION — the renderers' copy is now in the bundle.** 40 keys added across the shared
chrome, Chemistry Cards and Would You Rather, including every **screen-reader
announcement**, which were the last English literals and are the strings a blind user
actually hears. Each outcome is **one key with placeholders**, never a sentence assembled
from fragments — a fragment cannot be given correct grammar in another language. **fr-CA is
recorded as pending human review** (42 keys in `l10n-untranslated.json`) and is **not
machine-translated** (rules 9, 39). `test/renderer_copy_test.dart` fails if any of them
returns to the source as a literal.

**WOULD YOU RATHER — PRODUCTION-ART REFINEMENTS, 2026-11-01.** Direction accepted; three
refinements applied.

**Prompt safe area.** A maximum measure of 420 dp (26–30 characters of `display.m`, which is
what the type was sized for), a horizontal gutter wider than the stage's, and a band of 34%
of the stage height. The prompt **wraps** — no `maxLines`, no ellipsis, because a truncated
question is not a question — and sits at the TOP of its band rather than centred in it. There
is **one documented step down at 0.82**, never free scaling: the 90-character fr-CA authoring
budget means it never fires at normal size, and it exists for a reader at 180% text, where
even a short prompt needs more room than the band has. Asserted in
`test/renderer_distinction_test.dart`, which also fails on a `FittedBox` or an ellipsis.

**Locked choice.** The chosen world **gains** light (1.12) and settles; the other recedes
into its own air at **0.58**, not M4 §3.1's 0.44 — at 44% with atmosphere thickening over it
as well it read as switched off, and *receding* and *unavailable* are different states while
the answer can still be changed (M2 §3.1). The option label stays at 0.78 rather than 0.44
for the same reason.

**The generic check glyph is removed**, and so is the painter that drew it. Commitment is
carried by the renderer's own vocabulary: the seam moves toward the chosen side, **its lit lip
becomes asymmetric** (brighter and wider on the chosen side), the chosen world's light gains,
the other recedes, the caption says so, and the screen-reader label says "chosen" in words.
**None of those is colour alone**, which is the constraint M2 §3.1's check glyph existed to
satisfy — recorded here because this is a deliberate departure from the letter of that
clause, taken on the product owner's direction.

**Representative long prompts seeded** at the top of the budget — 88 characters en-CA, 79
fr-CA, 24-character fr-CA options — so the safe area is evidenced against a real stress case.

**WOULD YOU RATHER — FINAL EVIDENCE CAPTURE, AND TWO HARNESS FAILURES, 2026-11-01.**
The thirteen final captures are in `Implementation/hosted-evidence/m7-wyr-final/`. Two of
them were **wrong and have been replaced**; they are recorded here rather than quietly
overwritten, because the failure mode is the dangerous one.

**These were evidence-harness failures, not application defects.** In both cases the app
behaved correctly and the harness photographed the wrong thing.

* `05-match-reveal.png` was **a mismatch presented as a match**. The capture script tapped
  "Choose again" at **x=601**, which is a DISPLAYED coordinate; on the device that control
  spans `[188,2148][524,2274]` and **601 is inside "Lock it in"** at `[556,2148][892,2274]`.
  The run therefore committed the left side at the moment it meant to revise it, and every
  later tap was inert against an answer that an answer locks on commit (rule 78). Replaced:
  the capture now shows both players on "One unforgettable evening" with "You · Bob" at equal
  weight and the agreed world taking the whole stage.
* `12-silhouette.png` **was the Discover tab**. The tap reached the right place — the Play
  constant was correct — but it was issued before the screen existed, and a screenshot was
  taken anyway. Replaced: greyscale, every text layer invisible, two environmental worlds and
  a full-height seam, unmistakably not Chemistry Cards.
* `06-mismatch-reveal.png` was **also invalid** and is replaced. It showed "Waiting for Bob",
  because the partner's answer had returned **503 `region_not_pinned`** and the round never
  revealed — see the residency note below.

**Why three captures in one milestone:** the displayed screenshot is 900x2000 and the device
is 1080x2400, and **`adb` reports success for a tap that lands anywhere, including nowhere**.
A screenshot taken after a tap command is not evidence that the tap did anything. Nothing in
the old harness could tell the difference between a state reached and a state missed.

**Harness hardening — `Implementation/tests/hosted/device_ui.py` and `wyr_evidence.sh`.**
Controls are now resolved by their **semantic label** from the device's accessibility tree,
whose bounds are already device pixels, so no scale factor is involved at all and the harness
acts on the same thing an accessible user acts on. The named device constants are **kept and
checked** against the live bounds before any capture, so a drifted constant fails loudly
instead of mistapping — all five verified on device: halves, `CHOOSE_AGAIN_X=355`,
`LOCK_X=721`, `CTRL_Y=2212`, and `NEXT_X=539` proven to overlap **neither** footer control.
And `shot()` **asserts the expected state and refuses to write the file** when it is absent.
A refused capture is recoverable; a mislabelled one is not. **No production UI was changed to
make the harness easier to drive.**

**One latent coordinate hazard found in the audit and left documented:** the old scripts
selected Would You Rather in Bob's group at `y=1640`, which is only correct when the lobby has
**no IN PROGRESS section**; with one present that y is inside Bob's **Chemistry Cards** row.
It never misfired because those runs abandoned the active session first. The hardened harness
taps that row by label.

**RULE 15 — POSITIVE DATABASE EVIDENCE.** The capture script tried to set the session to
`intensity_level='chemistry'` for the higher-intensity state, **and the database refused the
write**: `game_sessions_within_ceiling` rejected it because `chemistry` is above this pair's
reachable ceiling. The ceiling held against a **direct SQL write**, not merely against the
client — comfort is a ceiling, and `reachable_ceiling = min(both comforts, both jurisdiction
ceilings)`. **`flirty` is this pair's actual reachable ceiling**, so the capture is named
`08-higher-intensity-flirty.png`, so the file cannot later be read as a chemistry
capture. The constraint was **not weakened, bypassed
or modified to manufacture a `chemistry` screenshot** (rule 58).

**RESIDENCY OBSERVATION — `region_not_pinned` seen in the wild.** A `games-answer` call
returned **503 `region_not_pinned`**: the platform booted that function instance outside
`ca-central-1` and `assertRegionPinned()` **refused to process personal data in the wrong
country** (D-M5-06, rule 47). That is the control working, and it is the first time it has
fired outside the test that forces it. It is recorded as an **availability** observation: a
legitimate answer failed, the round stayed open, and only a retry completed it. The harness
now retries and lets the assertion decide. **No accommodation was made in the architecture**
(rule 61) — whether a user-facing retry is required is a question for the milestone that owns
interactive resilience, alongside the review-token expiry already carried to the
authentication/session-resume gate (rule 79).

**A third capture was invalid and is replaced.** The first `08-higher-intensity.png` was
taken during the fr-CA phase, in cool Icebreaker light, and was **indistinguishable from the
Icebreaker capture** — it evidenced nothing about intensity. The replacement asserts the
stage's own semantic label reads **"Round 3. Flirty."** before the shutter, and the warm
ember light is unmistakable against `07-icebreaker.png` at the same composition.

**And a fourth.** `09-reduced-motion.png` was the *initial* beat, which under reduced motion
looks identical to normal motion in a still — it proved nothing. Rule 37 says copy inherits
the job motion was doing, and the beat where that is visible is the **reveal**. The
replacement is a reduced-motion reveal with the result stated in words.

**Two visual observations recorded, not fixed in this pass** (the product owner directed no
unrelated visual changes during the recapture): in `02-left-choice-active.png` the narrow
unchosen half breaks **"unforgettable" mid-word without a hyphen**; and the `interior`
scene archetype draws nested rectangles that, in `06-mismatch-reveal.png`, read as a
**bordered container** rather than a room, which is close to what rule 22 forbids.

**WOULD YOU RATHER — EVIDENCE-CLOSURE PASS, 2026-11-01.** The four remaining gaps were
worked to a determination. **Two are closed, one is an accepted limitation, and one turned
out to be an implementation defect.** The set stays OPEN.

**1. 180% text at the worst-case prompt — CLOSED, PASS.** The catalogue was temporarily
narrowed to the stress source so the round could not be anything else, and restored
afterwards. `10-text-scale-180-en-stress.png` (88-character en-CA) and
`10-text-scale-180-fr-stress.png` (79-character fr-CA, 24-character option) both pass on
device at 180%: the prompt wraps to five and four lines inside its band, **no clipping, no
ellipsis, no overflow**, no collision with the option labels or the footer, and the device's
own semantics tree reports **both options present with their full labels**, so neither choice
is hidden or inoperable. The prompt crosses the seam, which is correct — the prompt is a
stage-level element above both halves, not a per-half one — and the seam is a hairline, so
nothing is obscured. The documented 0.82 step is doing exactly the job it was kept for.

**2. Mid-word wrapping — ACCEPTED LIMITATION, not a defect.** Reproduced and traced: the
label is a plain `Text` with `maxLines: 4` and default soft wrap, so this is **Flutter's
standard UAX #14 fallback** when a single word exceeds the line box. It is not an explicit
renderer decision and there is no setting asking for it. Against the governing language it is
**compliant**: M2 forbids **truncation** and **ellipsis** (`M2-Accessibility-Localization-Platform.md`
§3, AP-21), and a broken word is the opposite of truncation — every character renders. Nothing
in M0, M2 or M4 requires hyphenation or forbids a mid-word break. The cause is the **0.42
unchosen half width** meeting an option budget (D-M4-02, 28 characters fr-CA) that was set
against an **equal** split; "One unforgettable evening" sets intact at the chosen and resolved
widths and only breaks while that half is receded. **Recorded, not fixed** — and if it is ever
to be eliminated, the cheaper lever is the authoring budget, not the renderer.

**3. Interior archetype and the border rule — NOT an AP-2 violation, but a departure from the
environmental-world directive. Fix proposed, NOT implemented.** AP-2's test is that *every
border must be named as a real edge*; a wall opening is a real edge, and this geometry groups
no content, so the border census passes. What fails is the **rendered result** against the
product owner's own WYR directive — each half an intentional visual world, *not* a card,
bordered container, image tile or rounded rectangle. In `06`, `10-text-scale-180-en-stress`
and `10-text-scale-180-fr-stress` it reads as a **translucent bordered panel**, and four
specific things in `ScenePainter._forms`' `SceneArchetype.interior` case cause that reading:
the opening is a **plain `addRect`** with perfectly axis-aligned edges and **no perspective**;
layers 0 and 1 each draw a frame at a **constant inset**, so two concentric uniform-width
frames stack into what looks like a border plus an outline; the near wall is **barely darker
than the opening**, so it reads as a stroke rather than an occluding surface; and the opening
**floats above the ground plane** (its bottom at `_horizon + 0.02`) instead of meeting a floor.
**Proposed smallest correction**, confined to that one `case` and touching no other archetype
and nothing in composition, gesture, seam or reveal: taper the opening into a trapezoid so the
jamb has depth; drop one of the two concentric frames; darken the near wall so it occludes;
and land the opening on the ground plane. **Awaiting the product owner's decision before any
code changes.**

**4. Bright-scene chrome — REACHABLE, AND CURRENTLY FAILING. Implementation defect, fix
proposed, NOT implemented.** The condition did not need manufacturing. Measured analytically
across all sixteen captures, sampling the background in strips **immediately beside** each
chrome element so no antialiased glyph pixel can be mistaken for the background, against the
chrome ink `Inks.mid` dark `#B3ACA4`:

* **24 of 48 element/state combinations fall below the applicable floor** — 3.0:1 for the two
  glyphs as non-text UI (WCAG 1.4.11) and 4.5:1 for the round title as small text (1.4.3).
* Worst cases: **back glyph 1.49:1** and **round title 3.65:1** in `06-mismatch-reveal.png`;
  the back and safety glyphs sit at **2.3–2.9:1 in most states**.
* **Root cause, which the numbers point at directly:** the scene's horizontal atmosphere
  gradient lights each half **from its own outer edge** at up to 0.34 alpha, top to bottom —
  and the back and safety controls sit at **exactly those two outer edges**. The centre-set
  round title mostly passes; the two edge controls mostly fail. `Scrims.top` ramps from 48% to
  zero over the top 18%, which leaves roughly 29% alpha where the controls actually sit, and
  that is not enough against a lit sky. The mismatch reveal is the worst state because both
  halves return to equal light, so neither edge is dim.
* **Proposed smallest correction:** a `_chromeShade()` in `ScenePainter`, exactly parallel to
  the existing `_labelShade()` — a wide, heavily blurred dark band painted **into the world**
  across the top of each half. The precedent is in the same file and was adopted for the same
  reason: a scrim added as a widget read as a dark box, and shading the world did not. This
  keeps the accepted gradient-not-a-bar character and **adds no container to either control**.
  Target: the worst case to **4.5:1 or better for all three elements in every state**.
  **Awaiting the product owner's decision before any code changes.**

**5. RULE 47 RESIDENCY EVENT — recorded separately, and not solved by relaxing residency.**

| Field | Record |
|---|---|
| Event | `games-answer` returned **503 `region_not_pinned`** during the WYR capture run |
| Expected behaviour | Refuse to process personal data outside `ca-central-1` (D-M5-06, rule 47) |
| Observed behaviour | Request rejected; `assertRegionPinned()` fired on a function instance the platform booted outside the pinned region |
| Security / residency result | **PASS** — first time the guard has fired outside the test that forces it |
| Availability result | **A legitimate interaction temporarily failed.** The round stayed open and only a retry completed it |
| Follow-up owner | The milestone that owns **interactive resilience**, alongside the review-token expiry already carried to the authentication/session-resume gate (rule 79) |
| Explicitly not done | Residency enforcement is **not** weakened, and no accommodation was made in the architecture (rule 61) |

**WOULD YOU RATHER — BOTH BLOCKERS FIXED, EVIDENCE SET CLOSED, 2026-11-01.**
The product owner approved both scoped corrections. **Two production files changed:
`scene.dart` and `diptych.dart`. Nothing else.**

**Chrome contrast.** `paintChromeShade()` — a vertical falloff over the top quarter of the
stage, painted into the world, with no edge anywhere and **no plate, panel, pill, border or
blur pane behind either control**. The sky is simply darker at the zenith.
**It is not inside `ScenePainter`, and that detail is the whole fix.** The first attempt was,
and the mismatch reveal still measured **2.71:1** — because the diptych lays a hard radial
source and a **`BlendMode.plus` warm key** over each half *after* the scene finishes
painting, and the mismatch reveal is the one state where **both** halves are at full light so
**both** outer edges are hot. A shade that something later paints over is not a shade. It is
now the diptych's last act, on **both** exit paths — the ordinary two-half path and the
match's full-bleed world.

| Element | Floor | Before (min) | After (min) | Where the minimum falls |
|---|---|---|---|---|
| Back | 3.0:1 (WCAG 1.4.11, non-text UI) | **1.49:1** | **4.72:1** | `06-mismatch-reveal.png` |
| Round title | 4.5:1 (WCAG 1.4.3, small text) | **3.65:1** | **5.95:1** | `06-mismatch-reveal.png` |
| Safety | 3.0:1 (WCAG 1.4.11) | 2.84:1 | **4.96:1** | `06-mismatch-reveal.png` |

**0 of 48** element/state combinations now fall below the **4.5:1** target, which is held for
all three rather than only for the title — margin, not the minimum that compliance allows.
Measured by `Implementation/tests/hosted/chrome_contrast.py`, which is **re-runnable and
exits non-zero**, so this is not a claim resting on anyone having looked at the screenshots.

**Interior archetype.** The `interior` branch of `ScenePainter._forms` only; no other
archetype touched, and nothing in composition, gesture, seam or reveal. The opening is now a
**quadrilateral** whose lintel falls away and whose sill rises toward the far jamb, so it has
perspective instead of parallel sides; there is **one wall** rather than two concentric
constant-inset frames; the near wall is **darkened 55% toward `#05050A`** so it occludes
rather than outlines; and the sill runs **below the horizon**, so the ground plane painted
after it meets the wall instead of leaving the opening floating. `12-silhouette.png` is the
clearest evidence: with every text layer invisible and all colour removed it reads
immediately as **a doorway with a raking lintel**, which is what the test is for.

**Regression results.** Analyzer clean · **130 Flutter tests pass** (two added) · **6 of 6 CI
gates accounted for**: 5 PASS, and `rollback_recovery.sh` needs a local `psql` on PATH that
this machine does not have — a pre-existing environment dependency, unrelated to this change
and **not** reported as a pass. Semantics and hit targets are **byte-identical** before and
after: `Leave [53,105][179,231]`, `Safety [901,105][1028,231]`, halves `[0,1173][540,2232]`
and `[540,1173][1080,2232]`, footer constants all still inside their controls. Match reveal,
mismatch reveal (rule 24 — no red, no glyph, both names at equal weight), reduced motion at
the reveal, 180% at both worst-case prompts, fr-CA and the silhouette all re-verified.

**One more harness defect, caught by our own CI rather than by us.**
`tests/ci/harness_integrity.sh` failed the new `wyr_evidence.sh`: it ran without `set -e`,
counted failures in a lowercase variable and **returned 0 even after refusing to write an
evidence file**. That is precisely the silence this whole pass existed to remove. The script
now counts in `FAILURES` and exits non-zero. **The gate was not weakened** (rule 58).

**All fourteen captures in `Implementation/hosted-evidence/m7-wyr-final/` are regenerated
against this build.** The Would You Rather evidence set is **COMPLETE**.

**SIGN-IN — DEFECT FOUND AND FIXED, PHONE VERIFICATION ENABLED WITHOUT A THIRD PARTY,
2026-11-03.** Directed by the product owner ahead of Who Is More Likely. **This is onboarding
work, not M7**, and is recorded here because it corrects already-delivered behaviour rather
than building anything new (rule 1's exception is not claimed — the product owner directed it).

**The defect: email sign-in could not be completed on a device, by anyone.**
`AccountCodeScreen` required **exactly six digits** — `LengthLimitingTextInputFormatter(6)`
and `text.length == 6` — while the hosted project issues **eight**
(`mailer_otp_length = 8`, read from the Management API). The field physically refused the last
two characters of every real code and the Confirm control never enabled. **No suite caught it
and no hosted run caught it**, because the harness mints its tokens through the service-role
`admin/generate_link` path and never types a code into the screen. The client now accepts the
whole range Supabase permits (6-10) rather than hardcoding a server fact it does not own
(rules 6, 71), covered by `test/sign_in_code_test.dart` — 6 cases, which fail against the old
formatter.

**Phone verification now works with NO third party.** Supabase's `sms_test_otp` takes fixed
number-to-code pairs that **bypass the SMS provider entirely**. Enabled on DEV via the
Management API: `external_phone_enabled = true`, three numbers in the **NANP 555-01xx range
reserved for fiction** — the phone equivalent of `.invalid`, so rule 59 holds and no SMS is
ever sent anywhere. Proven against the hosted project with a **paired negative control**
(rule 74): request a code **200**, wrong code **403 `otp_expired`**, right code **200** with
an access token and `phone_confirmed_at` set.

**What still needs a third party, stated plainly rather than engineered around:**
* **Real users' phones** — delivering an SMS to an arbitrary number needs a carrier gateway.
  An SMS vendor is unavoidable for production, is paid, and is a **new subprocessor requiring
  a C17 register entry BEFORE it becomes a dependency** (rule 13, M0 C17).
* **Real emails** — Supabase's built-in sender caps at roughly two per hour and rejects
  `.invalid` and `example.com` addresses outright, so the fixture domain cannot receive one.
  A production SMTP provider is a second subprocessor.
* **"Sign in with Google"** — Google *is* the third party; there is no version without it. It
  costs nothing and carries no contract, but it is an identity-provider subprocessor and needs
  a register entry, a Google Cloud OAuth client, and Android redirect handling. **Not built.**

**Not proven on device.** The emulator's DNS died mid-session — `ping: unknown host` for the
API host, while the same host resolves and answers in 0.87 s from the workstation. A Wi-Fi
cycle, an airplane-mode cycle and a soft reboot did not restore it; it needs relaunching with
an explicit `-dns-server`. The app's own log shows the request firing and failing as
`api.failed {error_code: timeout}`, which is the transport behaving correctly against a
nameserver that is gone. **Recorded as an environment failure, not reported as a pass**, and
the on-device confirmation of the code screen is still outstanding.

**One harness lesson, carried forward.** Several taps "succeeded" and did nothing because the
**soft keyboard was covering the control** while `uiautomator` reported its layout bounds as
visible and `enabled="true"`. Dismissing the IME before tapping is now part of driving any
screen with a text field — the same class of silent failure as the device/displayed coordinate
bug, and the same answer: assert the state, never trust the tap.

**Still to build in M7:** **production visual and material treatment for all five
renderers** — **Chemistry Cards is now at production treatment and at the visual
checkpoint**; Would You Rather, Who Is More Likely, Guess Me and Red/Green Flag remain at
placeholder art and their effort is **not** inferred from Chemistry Cards (rule 41) · the
four-axis distinction pass · the end-of-session surfaces (chemistry presentation, Keep
Talking), which are deliberately unbuilt so the approved branded copy is not forced into a
screen before its domain state exists (rule 75).

**Not in M7 per this tracker:** the prompt authoring tool (M10), persistent conversation
carrying its originating level (M8), drinking-age pre-filter (M9).

**Still prohibited:** production infrastructure, age-assurance vendor selection, biometric
processing, production users or data.

**Scope check ACKNOWLEDGED by the product owner 2026-11-01**, with the exit gate
restated as conjunctive: two-user E2E for all five renderers **AND** implemented production
visual/material treatment for all five **AND** all five passing the four-axis distinction
test. The carried dependencies stand, and **the remaining four renderers' art effort is not
inferred from Chemistry Cards** (rule 41).

**M7 IMPLEMENTATION IS AUTHORIZED, 2026-11-01.** CR-033 is resolved: the identity
regression coverage is added and passing (13 checks), the hardening is applied without any
change to identity semantics, and the governance record and trust boundary (rule 76) are
written. `app.request_user_id()` was deliberately **not** built, because M7 does not
require the request-identity path and the direction is approved only for the milestone that
does.

**Carried into M7 unchanged:** the conjunctive exit gate, **D-M4-12**, and the four
renderers still at placeholder art — **whose effort is not inferred from Chemistry Cards**
(rule 41).

**Not authorized:** M8, production infrastructure, age-assurance vendor selection,
biometric processing, production users or data. **The Supabase DPA remains the separate
open M5 administrative dependency under CR-028 — not complete, not waived, not N/A.**

**Superseded, kept for the audit trail:**
Flutter client at `Implementation/app/`: foundation complete, **nine screens** of the
identity/profile/eligibility entry path running, **24 rendered screens** in both modes, three
in fr-CA and one at 200% text, in `Implementation/app/test/goldens/`. `flutter analyze` clean;
**21 behavioural tests + 24 goldens, 0 failures**; web build succeeds. **Discovery and matching
— M6's own surfaces — are NOT built and begin on approval of this checkpoint. M7 remains
prohibited.** Raised for decision: **CR-029** (M2 §5 and M3 rule 1 disagree on the severity-3
ground; built per M3) and the **re-measurement of the onboarding tap/screen count** against the
M0 §6.3 guardrails, which CR-027 obligation 1 requires and which is now possible.

**THE ONE OPEN M5 CRITERION (NOT to be weakened or marked N/A because engineering is
complete):** **criterion 10 — C17 register completeness, pending the vendor's written DPA
answer.** Criterion 1/8 is MET (DEV provisioned and hosted-verified, see below); criterion 9
was revised and MET under CR-027. **The DPA work remains required for M5 exit**, and
**L1 remains a mandatory M11 jurisdiction-public-readiness requirement** (CR-028).
**All D-M5 decisions settled; D-M5-07 approved AS MODIFIED (configurable cell resolution,
never expose raw cell ids, validate before M6 exit).**

**DEV PROVISIONED AND VERIFIED 2026-10-31** — project `xzscnstibtjcdgsygqlt`,
**region `ca-central-1` confirmed three ways** (dashboard, Cloudflare YYZ edge, DNS
resolving to `elb.ca-central-1.amazonaws.com`), free tier, no PITR, synthetic data only.
**15/15 migrations applied to hosted; all 57 assertion groups pass against real Supabase**
— hosted parity proven, not assumed. Hosted checks: **23 pass, 0 fail.**
See `M5/M5-Hosted-Verification-Record.md`. **No deviation found; no CR required.**
**Still open: function pinning (item 4) pending deployment; criteria 9 (counsel) and 10
(DPA answer) unaffected by provisioning.**

(superseded) **DEV PROVISIONING AUTHORIZED but NOT YET EXECUTED** — it needs the product owner's
credentials (`M5/M5-Dev-Provisioning-Runbook.md`). Nothing is provisioned; no cost incurred.

**STILL PROHIBITED: production provisioning, and AGE-ASSURANCE VENDOR SELECTION** — blocked by
M0 C3 until counsel's biometric opinion lands. **Counsel is not yet engaged, and it is M5 exit
criterion 9 with 4-8 weeks of lead time: it is the long pole.**

**Do not begin M6 until M5 is reviewed and approved.**

> **STATUS CHECK 2026-10-31 — 16 days elapsed since approval, nothing has moved on the three
> blocking items.** DEV is not provisioned. Counsel is not engaged, and the "engage within two
> weeks" recommendation (by ~2026-10-29) has **passed**: engaging today puts findings at
> **late Nov to late Dec 2026**, and it gates M5 exit. The DPA request (O-1 to O-3) is unsent.
> The prompt-catalogue workstream was opened on 2026-10-15 specifically to buy elapsed time on
> the single-threaded fr-CA review queue; **16 days of that are spent with no authoring begun.**
> **Nothing in this list is waiting on engineering.**

M0, M1, M2, M3 and M4 are COMPLETE and their baselines are FROZEN (all approved 2026-10-15).
None changes without an approved change request.

**Parallel content workstream, live now:** Prompt Catalogue Authoring
(`WORKSTREAM-Prompt-Catalogue.md`). It follows the approved versioned catalogue model, must not
block M5 engineering, and **no prompt reaches `reviewed` without human review** — AI may assist
drafting only.

**Open M7 dependencies, explicitly not resolved by M4:** D-M4-12 chemistry scoring rules ·
production-art passes for the four remaining renderers · the prompt catalogue itself.


This table is the single authority for milestone numbering and for which milestone is active.
Where it and the .docx disagree, this table governs.

## Controlling documents

| Document | Role |
|---|---|
| `Dating_Chemistry_App_Design_Milestones_v2.3.docx` | **Sequence.** M1/M2 order corrected (CR-008); **M7 exit gate amended (CR-018)** |
| `Dating_Chemistry_App_FDD_v2.6.docx` / `TDD_v2.7.docx` / `Design_Milestones_v2.4.docx` | **CURRENT SPECS.** Amendment G / D — age eligibility (CR-027) |
| `Dating_Chemistry_App_FDD_v2.4.docx` | Superseded |
| `Dating_Chemistry_App_TDD_v2.4.docx` | Superseded by v2.5 |
| `M0-Product-Scope-Lock.md` **v1.0** | **Approved, frozen baseline.** Scope, jurisdiction strategy, localization, taxonomy |
| `M1/` | Active milestone deliverables — 8 documents |
| Low-fi prototype (M1) | https://claude.ai/artifact/2ghVaYkoiA2KyLriqY1qMS — 17 linked screens + flow map |
| `M2/` | Active milestone deliverables — 9 documents |
| Visual system (M2) | https://claude.ai/artifact/E841nTafzxEL7rTgCiPLXQ — 17 boards: 3 directions, tokens, 4 screens, 5 games, intensity, anti-patterns |
| `M3/` | Active milestone deliverables — 4 documents |
| Hi-fi screens (M3) | https://claude.ai/artifact/7D6i6oBKJ1hf9T4LRdtUGv — 17 boards: luminance map, 8 Workshop, 4 Gallery, 2 Theatre, 2 fr-CA |
| `M4/` | M4 deliverables — 6 documents, frozen |
| `M5/M5-Architecture-Decision-Gate.md` | The gate, 12 items. **Conditionally approved 2026-10-15**; §13.5 superseded |
| `M5/M5-Gate-Resolution.md` | **Gate closure.** Six conflicts resolved, D-M5 register, implementation-readiness answer |
| `M5/M5-Canadian-Region-Verification.md` | **Eight capabilities, written evidence.** 6 PASS, 1 PARTIAL, 1 FAIL |
| `M5/M5-Location-Data-Minimization.md` | **§13.5 as modified.** Per-purpose precision/retention + 4-threat model. **Blocks the first location migration** |
| `M5/M5-Final-Architecture.md` | **The document an implementer builds from** |
| `M5/M5-Exit-Report.md` | **THE M5 EXIT REPORT** — 12 criteria + 15 deliverables. Implementation **APPROVED** |
| `M5/CR-027-Impact-Analysis.md` | CR-027 impact analysis — 15 items, incl. Apple/Google platform research |
| `M5/CR-027-UX-Amendment.md` | **BINDING** — the 9 amended screen families. M1/M3 baselines unedited |
| `M5/M5-Counsel-Engagement-Brief.md` / `M5-DPA-Request.md` | Ready to send. **DPA request still required** |
| `M5/M5-Hosted-Verification-Record.md` | **THE EVIDENCE.** 7 of 8 items complete; raw output in `Implementation/hosted-evidence/` |
| `M5/M5-Hosted-Verification-Plan.md` | **EXECUTED 2026-10-31** — the eight post-provisioning items, mapped to scripts and evidence |
| `M5/M5-Threat-Model.md` | 7 product-specific threats, verified controls, 9 ranked gaps |
| `M5/M5-C17-Register.md` | Subprocessor / cross-border register. **PARTIAL**, pending the DPA answer |
| `Dating_Chemistry_App_TDD_v2.6.docx` | **Current TDD.** Amendment F — implemented deviations (CR-021) |
| `SCHEDULE-REFORECAST.md` | **CR-006 closed.** Remaining critical path 31-44 wk |
| `WORKSTREAM-Prompt-Catalogue.md` | **Active parallel content workstream** |
| Game prototype (M4) | https://claude.ai/artifact/JcFznmS9qmXBhPeSisKzHm — 16 boards, **5 playable renderers** |
| `M0-Signoff-Decisions.md` v1.1 | The seven §15.1 decisions and their recorded outcomes |
| `Milestones-v2.3-Amendments.md` / `FDD-v2.5-Amendments.md` / `TDD-v2.5-Amendments.md` | Amendment text, Markdown form (earlier versions retained) |

v2.0 to v2.4 .docx files are retained unmodified as superseded baselines. **Use v2.5 (FDD/TDD)
and v2.3 (Milestones).**

## Sequence

M0–M13 structure maintained. M1/M2 swapped per CR-001 (approved 2026-10-15). Durations are
revised for Canada + USA scope; see `Milestones-v2.2-Amendments.md` C2.

| ID | Milestone | v2.0 | Revised | Exit Gate | Status |
|---|---|---|---|---|---|
| M0 | Product & Scope Lock | 1 wk | 2 wk | Approved product baseline | **COMPLETE / APPROVED 2026-10-15** |
| M1 | UX Architecture | 1-2 wk | 2-3 wk | Clickable low-fi flow approved | **COMPLETE / APPROVED 2026-10-15** |
| M2 | Brand + Design System | 1-2 wk | 1.5-2.5 wk | Design system approved | **COMPLETE / APPROVED 2026-10-15** |
| M3 | High-Fidelity Core Screens | 2-3 wk | 3-4 wk | Hi-fi mobile prototype approved | **COMPLETE / APPROVED 2026-10-15** |
| M4 | Game Experience Prototype | 2-3 wk | 4-6 wk | >=1 fully polished playable prototype approved | **COMPLETE / APPROVED 2026-10-15** |
| — | **APPROVAL GATE — no application code before this point** | — | — | M0-M4 all approved | — |
| M5 | Backend Foundation (incl. identity, age assurance, jurisdiction engine) | 2-3 wk | **6-8 wk** | Integration environment stable | **11/12 MET — administratively open for the DPA response only** |
| M6 | Discovery + Matching (**and the Flutter client foundation**) | 2-3 wk | **3.5-5 wk** | Two-user match E2E passes | **COMPLETE / APPROVED 2026-10-31 — BASELINE FROZEN** |
| M7 | Game Engine | 3-5 wk | **5-8 wk** | **Two-user game E2E for all five renderers AND implemented production treatment AND four-axis distinction pass (CR-018)** | **ACTIVE — backend COMPLETE and closed (0027-0028, 11 endpoints, 79/79 hosted); renderers 2 of 5 (Chemistry Cards approved, Would You Rather at final evidence); four-axis pass and end-of-session surfaces outstanding** |
| M8 | Connection + Communication (**A Connection+Safety · B Chat · C Notifications · D Calling**, CR-045) | 2-3 wk | **3-4 wk** | Connection E2E passes **AND the M8-D calling sub-gate passed** | **M8-A ACTIVE from 2026-11-14** |
| M9 | Date Planning | 2-3 wk | **3.5-5 wk** | Date plan E2E passes | Not started |
| M10 | Premium + Operations | 1-2 wk | **2-3 wk** | Ops readiness | Not started |
| M11 | Security / QA / Closed Beta | 2-4 wk | **5-7 wk** | Beta exit criteria met | Not started |
| M12 | Launch (first jurisdiction wave) | 1-2 wk | **2.5-3.5 wk** | Production launch | Not started |
| M13 | Scale & Optimize | Ongoing | Ongoing | SLO/capacity driven | Not started |

**PLANNING RANGE ONLY — not a commitment or a tracking baseline (D-g, CR-006).**

**ACCEPTED 2026-10-15 at the M5 gate as a planning range, explicitly dependent on engineering,
content, art, localization and legal work proceeding in parallel. NOT a committed delivery date.**

**REFORECAST 2026-10-15 — `SCHEDULE-REFORECAST.md`, CR-006 now CLOSED.** Remaining critical path
**31-44 weeks** from 2026-10-15 to first public jurisdiction launch (M5-M12 reforecast to
30.5-43.5 wk, from 25.5-36). Derived from transferable M1-M4 velocity evidence: a **100% gate
revision rate** (5 of 5 gates) and **17 CRs at 0.6 scope-adding per milestone**. The revised
durations in the table above are the reforecast figures.

**The reforecast is conditional on resourcing, not on estimation.** If content and art do not run
in parallel with engineering, the remaining path is closer to **50-65 weeks**. Scope is unchanged;
no requirement was cut, deferred or added by the reforecast.

## Decisions carried from M0

| Decision | Value |
|---|---|
| Working name | **Twinnin** (CR-022, 2026-10-31). Internal wordmark only; **final logo, splash and store assets remain blocked pending CIPO + USPTO clearance** (D-M2-37). Frozen M0-M4 baselines still read "Narrate" and are not edited |
| Milestone numbering | M0-M13 maintained, M1/M2 swapped (CR-001) |
| Geography | Canada + USA, nationwide, jurisdiction-gated release |
| Availability model | Technical availability national; release per-jurisdiction behind 10 gates |
| Age floor | 18+ both countries, no jurisdictional variation |
| Locales | en-CA, en-US, fr-CA (French is MVP, not deferrable) |
| Cross-border matching | Supported; per-user rules per user, per-pair rules take the stricter |
| Gender taxonomy | Separate identity / preference fields, broad identity options (D-a, ratified) |
| Data residency | Canadian primary region, subject to platform capability verification (D-b, CR-004). No infrastructure before M5 |
| Subprocessors | Documented independently of primary region (C17). Canadian storage never represented as eliminating privacy assessments (C8a) |
| Spicy level | Retained in the domain model; no S4 content authored or shipped at initial launch (D-c) |
| First-wave sequencing | Criteria locked; jurisdictions chosen later on readiness and density. Cross-border metro pair NOT a hard requirement (D-d, CR-005) |
| Counsel / translation | Scope and book counsel for findings before the M5 gate; paid translation sample before bulk (D-e, D-f). Neither approached yet |
| Platforms | iOS + Android only, one Flutter codebase, one Supabase backend. **iOS SHIPS FIRST; Android deferred to a later wave, not cancelled (CR-023)** |
| Geography | **UNCHANGED by CR-023.** Canada + USA both MVP, nationwide. fr-CA still MVP and non-deferrable; Canadian primary region stands. iOS-first is launch ORDER, not scope |
| iOS prerequisites | **A macOS machine is required** — Xcode is macOS-only and the dev machine is Windows. Apple Developer Program US$99/yr moves from M11 to now and **needs purchase approval**. **App Store review becomes the launch gate** and is a material risk for an 18+ dating product |

## Jurisdiction release register

Populated from M5 onward. No jurisdiction reaches `public` without all ten gates and a named
approver (`Milestones-v2.2-Amendments.md` C4).

| Jurisdiction | State | Gates passed | Approver | Date |
|---|---|---|---|---|
| — | — | — | — | None yet. First-wave list is an M11 decision. |

## Requirements injected into later milestones by M0

| Milestone | Added requirement | Source |
|---|---|---|
| M1 | Bilingual layout constraints; 15-25% French text expansion | M0 8.4 |
| M1 | Game Now empty / low-availability states as first-class surfaces | M0 7.6 |
| M1 | Waitlist flow for non-public jurisdictions | M0 7.2 |
| M1 | `self_describe` identity paired with a hidden matching category | M0 10.1 |
| M1 | Interest taxonomy final list | M0 10.6 |
| M2 | Type scale sized for French expansion | M0 8.4 |
| M3 | French variants reviewed as designs, not string swaps | M0 8.4 |
| M3 | Cross-border date notice surface | M0 9.3 |
| M4 | Bilingual authoring, 5 games x 4 levels | M0 C9 |
| M4 | Per-prompt moderation rubric, both languages, cleared independently | M0 4.2 |
| M5 | Jurisdiction policy engine + resolution service | M0 7.4, 7.5 |
| M5 | Biometric evaluation **before** vendor selection — blocking | M0 C3 |
| M5 | Non-biometric assurance method — blocking | M0 C4 |
| M5 | US state AV matrix — blocking | M0 C1 |
| M5 | Quebec Law 25 PIA + PIPEDA + US state rights — blocking | M0 C5-C7 |
| M5 | Multi-regime retention/deletion policy — blocking | M0 C16 |
| M5 | Release-state machinery | M0 7.2 |
| M5 | `users.verification_state`; endpoint-level unverified enforcement | FDD B1, TDD B13 |
| M5 | Policy-driven abandoned-unverified-account deletion job | FDD B1, TDD B13 |
| M5 | Three immutable conversation scopes | FDD B3, TDD B15 |
| M5 | `date_plan_options` + `date_plan_option_votes` + `selected_option_id` | FDD B4, TDD B16 |
| M7 | Every new pairing starts at Icebreaker; `reachable_ceiling` enforcement | FDD B2, TDD B14 |
| M7 | Chemistry relevance model + server-side presentation gate (numeric / qualitative / unavailable) — blocking | FDD C1, TDD B18 |
| M7 | Prompt servability join evaluated at round construction — blocking | FDD D1, TDD B20 |
| M10 | Prompt authoring tool (relationships exceed a spreadsheet) | D-M4-20 |
| M8 | Persistent conversation reads its originating session and carried level | FDD C3 |
| M9 | Drinking-age pre-filter at type selection | FDD B6, CR-010 |
| M5 | Canadian region capability verification before infrastructure commitment — blocking | M0 C8, CR-004 |
| M5 | Subprocessor / cross-border processing register — blocking. **Must include the out-of-Canada log/telemetry processing found at the M5 gate** | M0 C17 |
| M5 | Domain layer as sole writer of authoritative state; negative test per table | FDD E1, TDD E1, CR-019 |
| M5 | Location minimization: no exact user coordinate, no history, banded distance from the cell | FDD E2, TDD E4, CR-019 |
| M5 | Audit ledger: durable, append-only, transactional with the named sensitive changes | FDD E3, TDD E5, CR-019 |
| M5 | Policy version persisted on every policy-derived decision | FDD E4, TDD E6, CR-019 |
| M5 | Assurance artefacts excluded from the primary DB and its backup/PITR set | FDD E5, TDD E7, CR-019 |
| M5 | Functions pinned to `ca-central-1`; no read replicas; signed non-cached personal media | TDD E3, M5 verification |
| M5 | Escalation-timing leak test; written product threat model | TDD E2 |
| M6 | "Hide my distance entirely" control — decision deferred here | D-M5-10 |
| M7 | **Exit requires implemented production treatment for all five renderers + four-axis distinction pass** | CR-018 |
| M11 | Latency measured and validated separately for Canadian and US users | TDD E3, D-M5-02 |
| M11 | Latency SLO validation for US users served from a Canadian region | TDD B6 |
| M4 | Schedule reforecast at exit | M0 D-g, CR-006 |
| M6 | Cross-border eligibility + per-pair ceiling intersection | M0 9.2 |
| M6 | Jurisdiction- and locale-segmented analytics | M0 6.1 |
| M7 | Prompt parity; translation-gated prompt versioning | M0 8.3 |
| M7 | Turn-based as a primary mode, not a degradation path | M0 7.6 |
| M8 | Timezone-correct notifications with quiet hours | M0 C13 |
| M9 | Drinking-age gating by venue jurisdiction, both users | M0 4.1, C11 |
| M9 | Cross-border travel notice | M0 9.3 |
| M9 | Per-jurisdiction safety resources | M0 C10 |
| M10 | Dual CAD/USD SKUs, tax and banking both storefronts | M0 C12 |
| M11 | Per-jurisdiction compliance matrix testing; bilingual QA | M0 7.3 |
| M11 | Metro-concentrated beta; cross-border functionality tested pre-release | M0 7.6, CR-005 |
| M11 | First-wave jurisdiction list and order | M0 13 |
| M12 | Staged rollout is geographic, by jurisdiction | M0 7.2 |

## Early engagements authorised at conditional sign-off

Scoping only. **Neither has been approached. No production vendor is selected and nothing is
purchased.** Full engagement in both cases is a separate, later authorisation.

| Engagement | Authorised scope | Why now | Not authorised |
|---|---|---|---|
| External counsel — US multi-state AV survey + biometric opinion | Scope and book, sized so findings land **before the M5 decision gate** | Engagement lead time, not the findings themselves; the architecture already holds jurisdictional difference as data, so a late answer changes data, not code | Full engagement now |
| fr-CA translation — provider and register validation | Small paid sample to validate provider capability and Québécois register | Register capability for flirty/romantic content is a real capability question; discovering a gap at M4 is the expensive failure | Bulk localization, which occurs when strings and content stabilise |

Correction to the earlier rationale: fr-CA work was previously listed as needed at M1 because
"UI strings are needed at M1". That holds for the sample and the provider relationship, not for
the translation work itself — there are no final strings at M1, and translating draft copy would
be rework.

## M1 deliverables

| # | Deliverable | Scope items |
|---|---|---|
| 1 | `M1/M1-UX-Architecture.md` | 1 IA · 4 navigation · 5 mode transitions |
| 2 | `M1/M1-Screen-Inventory.md` | 3 screen inventory — 161 entries, 10 areas |
| 3 | `M1/M1-User-Journeys.md` | 2 journeys · 6 Discover + Game Now · 7 match-to-date |
| 4 | `M1/M1-State-Model.md` | 8 empty/loading/error/offline/safety/permission |
| 5 | `M1/M1-Jurisdiction-And-Assurance-UX.md` | 9 age assurance + jurisdiction gating |
| 6 | `M1/M1-Localization-Layout.md` | 10 localization affecting layout |
| 7 | `M1/M1-FDD-Traceability.md` | 11 screen/flow to FDD mapping |
| 8 | `M1/M1-Open-Decisions.md` | 12 decisions — **all nine decided 2026-10-15** |
| 9 | `M1/M1-Screen-Classification.md` | P0/P1/P2 + unique vs variant; **71 P0 unique screens** |
| 10 | `M1/M1-Interest-Taxonomy.md` | 84 controlled tags in 8 categories |
| 11 | `M1/M1-Walkthrough.md` | 10 journeys; taps, screens, blockers, backtracks, dead ends |
| 12 | `M1/M1-Final-Exit-Report.md` | M1 exit report |
| — | Low-fi clickable prototype (artifact) | Exit gate artefact |

**All nine M1 UX decisions approved** (D-UX-01 to 09; D-UX-02 modified to progressive onboarding).
**Raised and closed in M1:** CR-007 approved (four FDD resolutions, now FDD/TDD Amendment B),
CR-008 resolved (docx body corrected in place), CR-009 approved (progressive onboarding),
CR-010 approved (drinking-age pre-filter).

### Approved onboarding baseline

| Measure | Value |
|---|---|
| J1 taps to first candidate | **33** |
| J1 screens traversed | **28** |

Monitored against M0 §6.3 (verified-and-discoverable rate per signup; age-assurance completion
rate by jurisdiction and method). **Structural validity is not acceptance** — reviewed at M11
against observed per-step drop-off. Remaining levers F3, F4, F7 stay available.

### Design workload after classification

| | Count |
|---|---|
| Inventory entries | 157 |
| **P0 unique screens** | **71** |
| M3 owns | 61 |
| M4 owns (incl. 5 irreducible game renderers) | 10 |
| P0 sheets | 17 |
| P0 states / variants | 54 |
| Blocking-interstitial family | 1 family, 14 variants |
| P1 deferred | 2 |

## M2 deliverables

| # | Deliverable | Required items |
|---|---|---|
| 1 | `M2/M2-Brand-And-Directions.md` | 1 personality · 2 visual directions + recommendation |
| 2 | `M2/M2-Design-Tokens.md` | 3 colour · 4 type · 5 spacing · 6 shape/elevation/material · 7 icons · 8 photography |
| 3 | `M2/M2-Motion-Haptics-Sound.md` | 9 motion · 10 haptics/sound · 18 named beats |
| 4 | `M2/M2-Game-Visual-Language.md` | 15 game language · 16 intensity · 17 five identities |
| 5 | `M2/M2-Surface-Language.md` | 11 profile · 12 Discover · 13 chat · 14 dates · 19 interstitial severity |
| 6 | `M2/M2-Accessibility-Localization-Platform.md` | 20 accessibility · 21 fr-CA expansion · 22 platform |
| 7 | `M2/M2-Component-Spec.md` | 23 components and tokens for M3 — 31 components |
| 8 | `M2/M2-Anti-Patterns.md` | 24 anti-patterns — AP-1 to AP-22 |
| 9 | `M2/M2-Exit-Report.md` | M2 exit report |
| — | Visual system canvas (artifact) | Exit gate artefact — 17 boards |

**24 of 24 required deliverables met.** 38 decisions (D-M2-01 to D-M2-38), all approved.
**Nothing blocks M3.** Naming is unblocked via a temporary internal wordmark; final logo, splash
branding and store assets remain blocked pending CIPO + USPTO clearance.

## M3 deliverables

| # | Deliverable | Covers |
|---|---|---|
| 1 | `M3/M3-Surface-Luminance-Strategy.md` | D-M2-38 operationalised — 3 classes, 2 rules, 8 levers, luminance map |
| 2 | `M3/M3-Screen-Designs.md` | 17 boards with per-screen decisions and the rule audit |
| 3 | `M3/M3-Bilingual-And-Platform.md` | fr-CA review as design; 12 platform differences |
| 4 | `M3/M3-Exit-Report.md` | M3 exit report (first pass) |
| 5 | `M3/M3-Final-Exit-Report.md` | **M3 final exit report** — after the four review revisions |
| — | Hi-fi screens canvas (artifact) | Exit gate artefact |

**Surface classes:** A Theatre (always `ground.0`, ~6% of surfaces) · B Gallery (media-led,
mode-responsive) · C Workshop (light-biased). **Rule 1:** `ground.0` is Theatre-only.
**Rule 2:** at most one accent fill per screen.

**20 decisions raised (D-M3-01 to D-M3-20).** One open finding: the dark-mode tab bar uses
`ground.0` on a Class B surface — **D-M3-08** proposes amending Rule 1 to exempt chrome.

**Four revisions applied at review**, all approved: CR-011 chemistry scoring must not fabricate
precision (binding, FDD C1 / TDD B18) · CR-012 date options as an editorial list · CR-013 chat
preserves context without becoming a game surface · CR-014 no catalogue size in consumer copy.
Specs advanced to **v2.3**. **Nothing blocks M4.**

## M4 deliverables

| # | Deliverable | Covers |
|---|---|---|
| 1 | `M4/M4-Game-Specifications.md` | 16 aspects × 5 renderers; four-axis shipping test; screen-reader behaviour |
| 2 | `M4/M4-Chemistry-Rule-Framework.md` | Relevance model, minimum evidence, presentation bands |
| 3 | `M4/M4-Exit-Report.md` | M4 exit report (first pass) |
| 4 | `M4/M4-Prompt-Catalogue-Model.md` | Locale-independent source records + renderings (FDD D1 / TDD B20) |
| 5 | `M4/M4-Decision-Register.md` | D-M4-01 to D-M4-20, seven dimensions each |
| 6 | `M4/M4-Final-Exit-Report.md` | **M4 final exit report** |
| — | Game prototype canvas (artifact) | **5 playable renderers** + distinction test + 11-state matrix + 14-step sequence |

**Distinction test: PASS** — five silhouettes distinguishable in monochrome with text removed.
Thinnest pair flagged: Would You Rather / Guess Me (separate on axis and lighting symmetry).

**20 decisions (D-M4-01 to D-M4-20), all recommended option 1. Nothing blocks M5; D-M4-12 blocks
M7.** Chemistry fail-safe honoured: scoring rules, band boundaries and the session rule remain
**deliberately unauthored**, and **no session numeral ships at MVP** unless a separately
documented and validated rule is approved. Low band renamed **"Different takes"** (neutral).
All thresholds **explicitly provisional** pending M11.

**Review revisions:** CR-015 prompt catalogue model · CR-016 chemistry band neutrality,
provisional thresholds, no session numeral · CR-017 contact shadow is light occlusion, not UI
elevation. Specs advanced to **v2.4**. **Reduced Motion** is a live toggle on Would You Rather,
Chemistry Cards and Who Is More Likely.

**Largest remaining risk:** the prompt catalogue is unwritten — 5 games × 4 levels × 2 languages
against a 28-character fr-CA option budget. On the critical path to M7.

## M5 deliverables

**M5 is ACTIVE and stopped at its architecture & infrastructure decision gate.**

| # | Deliverable | Status |
|---|---|---|
| 1 | `M5/M5-Architecture-Decision-Gate.md` | **CONDITIONALLY APPROVED 2026-10-15.** §13.5 superseded |
| 2 | `M5/M5-Canadian-Region-Verification.md` | **COMPLETE** — 8 capabilities, written evidence. 6 PASS, 1 PARTIAL, 1 FAIL |
| 3 | `M5/M5-Location-Data-Minimization.md` | **FOR APPROVAL** — blocks the first location migration |
| 4 | `M5/M5-Gate-Resolution.md` | **FOR APPROVAL** — 6 conflicts resolved, D-M5 register, readiness answer |
| 5 | `M5/M5-Final-Architecture.md` | **FOR APPROVAL** — the implementer's document |
| 6 | `M5/M5-Dev-Provisioning-Runbook.md` | **AUTHORIZED, NOT EXECUTED** — needs the product owner's credentials |
| 7 | `M5/M5-Implementation-Progress.md` | **IN PROGRESS** — the 15 exit deliverables; becomes the exit report |
| 8 | `Implementation/` — **14 migrations, 4 shared modules, 4 endpoints, 9 SQL suites** | **COMPLETE and VERIFIED** — 57 SQL assertion groups + 21 unit tests + 8 CI/recovery checks |
| 9 | `M5/M5-Threat-Model.md` | **COMPLETE** — exit criterion 11 |
| 10 | `M5/M5-C17-Register.md` | **PARTIAL** — exit criterion 10; awaiting the vendor's written subprocessor list |
| 11 | `M5/M5-Exit-Report.md` | **IMPLEMENTATION APPROVED 2026-10-15** |
| 12 | `M5/M5-Hosted-Verification-Plan.md` + `Implementation/tests/hosted/` | **READY, BLOCKED on DEV provisioning** |

**Six TDD conflicts — ALL RESOLVED IN THE SPECS** (FDD/TDD v2.5 Amendment E, CR-019):
13.2 domain-layer mandate · 13.3 Canadian primary, no US replication without a CR · 13.4 Realtime
as transport only · **13.5 modified to data minimization first** · 13.6 audit ledger as durable
transactional records · 13.7 assurance artefacts outside the primary DB and its backup set ·
13.8 policy version stamped on every decision.

**D-M5 register: 18 decisions. 7 settled, 11 await approval, 1 deferred to M6.**
**Four of the eleven block specific work:** D-M5-03 PITR window (backup design) · **D-M5-07 cell
size and D-M5-08 no location history (first location migration)** · D-M5-14 artefact location
(assurance schema).

**Region verification findings:** database, Auth, storage **and backups** are all in
`ca-central-1` — **D-b satisfied, no CR required.** But: **PITR is a priced add-on (~US$100-400/mo)
not a plan inclusion**, so the realistic production floor is **~US$250-400/month**, not under
$250; **operational logs are stored outside Canada** (EU), which is a C17 register item and makes
the no-personal-data-in-logs rule load-bearing; **a US read replica could not have served game
traffic at all** (no auth, storage or realtime), confirming §13.3 from the platform's own limits;
and **functions deploy globally by default** and must be pinned to `ca-central-1`.

**Open, non-blocking:** V-1 written vendor confirmation of database **and backup** residency
stated separately · V-2 Realtime capacity/failover routing · subprocessor list for C17.

**Most time-critical action, unchanged:** engage external counsel **within two weeks.** At 4-8
weeks elapsed, the biometric opinion (C3) is on the critical path to M5 exit because it must
precede any age-assurance vendor selection.

## Parallel content workstream — Prompt Catalogue Authoring

**ACTIVE from 2026-10-15.** `WORKSTREAM-Prompt-Catalogue.md`.

| | Value |
|---|---|
| Readiness | **Coverage and quality, never a count (CR-020).** ~400-600 is a planning estimate only; the minimum is set from the first WYR tranche |
| Quality metric | **Inter-reviewer agreement** on independently reviewed samples — intensity, safety class, dimension relevance (W-01) |
| Forecast, English | 6-10 wk with two writers |
| fr-CA translation + Quebecois review | 5-8 wk trailing English; **the reviewer is the bottleneck by design** |
| Authoring order | **Would You Rather first**, against the 28-char fr-CA option budget (D-M4-02) |
| Thresholds | T1 engine-testable by M7 start · T2 chemistry-authorable before D-M4-12 · T3 launch-ready by M11 |

**Does not block M5.** If it ever appears as an M5 blocker, the dependency is wrong.
**No prompt reaches `reviewed` without a named human reviewer**; `machine_draft` can never be
promoted automatically. Heightened scrutiny: all fr-CA, and `flirty`/`chemistry` levels.

## Gate log

| Milestone | Approved by | Date | Notes |
|---|---|---|---|
| **M5 — Architecture & Infrastructure Decision Gate** | Product owner | **2026-10-15** | **Conditional approval.** §13.2, §13.3, §13.6, §13.7, §13.8 approved as recommended; **§13.5 modified to data-minimization-first with a per-purpose precision/retention determination and a four-threat model.** Six TDD conflicts to be resolved formally before implementation — done, FDD/TDD v2.5 Amendment E (CR-019). **CR-018 approved: M7 cannot exit on placeholder renderers.** **CR-020 approved: catalogue readiness is coverage and quality, not a count; inter-reviewer agreement metric added.** CR-006's 31-44 wk range accepted as a planning range, **not a committed delivery date.** Canadian-region verification required with written evidence for all eight capabilities including database and backup residency separately — complete. **Production infrastructure and age-assurance vendor still withheld.** |
| **M5 — Engineering implementation** | Product owner | **2026-10-15** | **APPROVED. M5 remains OPEN and is not complete; M6 remains prohibited.** Accepted as evidence: 14/14 migrations, 9 suites / 57 assertion groups, 21 unit tests, CI/lint/format/type-check gates, migration atomicity, dump/restore recovery, post-restore RLS/domain verification, post-restore append-only audit verification. Three defects and forward fixes accepted. CR-021 / PostGIS deferral accepted. **Once DEV is provisioned: eight hosted verification items, recording ACTUAL configuration rather than assuming local parity, and any deviation raised as a CR rather than silently adapting the architecture.** **Counsel and DPA work remain required for M5 exit and must not be weakened or marked N/A because engineering is complete.** |
| **M5 — Implementation progress (interim)** | Product owner | **2026-10-15** | Progress accepted; M5 remains active and not approved. Executed test results and the three discovered/fixed defects accepted as implementation evidence. Twelve preserved decisions reaffirmed. **PostGIS deferred until a demonstrated use case requires it** — recorded as TDD Amendment F1 (CR-021). Continuation scope: 12 named items. **Do not weaken tests to make implementation pass; fix forward; document why before changing an incorrect test.** No real personal information, biometric data or production credentials in development. |
| **M5 — Architecture Gate (final)** | Product owner | **2026-10-15** | **APPROVED; implementation authorized.** All D-M5 decisions approved as recommended **except D-M5-07, modified**: ~3 km cells are an initial TEST configuration, resolution must be **configurable not encoded**, raw cell ids **never exposed to another user**, privacy/utility **validated before M6 exit**. D-M5-03 7-day production PITR, **operational backup policy kept distinct from legal retention policy**. D-M5-08 no location history. D-M5-14 provider-held artefacts preferred, application DB result-only. Logging rule adopted as binding (rule 50). **CR-018 M7 exit gate** and **CR-020 catalogue readiness** approved. **Dev provisioning authorized** (ca-central-1, synthetic only, free tier, no PITR); **production provisioning and age-assurance vendor selection prohibited.** Counsel engagement to proceed. 15 exit deliverables specified. |
| **M4 — Game Experience Prototype** | Product owner | **2026-10-15** | D-M4-01 to D-M4-20 accepted as recorded; **D-M4-12 retained as an open M7 dependency.** Chemistry Cards accepted as the near-production playable proof; **the four remaining renderers still require production-art passes and their effort must not be inferred from Cards.** Haptic and final sound validation deferred to device implementation. CR-015, CR-016, CR-017 approved. Specs at v2.4. |
| **M3 — High-Fidelity Core Screens** | Product owner | **2026-10-15** | Four review revisions accepted: editorial date voting, contextual non-gamified chat, "Games built for two", evidence-based chemistry with server-enforced basis. **D-M3-08 resolved by rejecting the chrome exception** — `ground.0` stays exclusive to Class A; Class B chrome uses the Class B mode surface; tab bar corrected to `ground.2`. Chemistry fail-safe preserved. Specs at v2.3. |
| **M2 — Brand + Visual Design System** | Product owner | **2026-10-15** | Nocturne approved as primary direction. Warm Analog retained as secondary reference/fallback only. **Luminous Depth rejected.** Binding principle added: Nocturne ≠ dark everywhere (D-M2-38). D-M2-37 modified — naming does not block M3 product design; temporary internal wordmark permitted; final logo, splash and store assets still blocked pending clearance. 24 of 24 deliverables met. |
| **M1 — UX Architecture** | Product owner | **2026-10-15** | 12 deliverables approved. All nine UX decisions approved, D-UX-02 modified to progressive onboarding. F1, F6, F8 approved and applied; F2 and F5 explicitly not implemented. Astrology outside MVP. Onboarding baseline 33 taps / 28 screens recorded for guardrail monitoring, not accepted as adequate. CR-007 approved, CR-008 resolved, CR-009 and CR-010 approved. Frozen M0 not edited for historical filenames. |
| **M0 — Product & Scope Lock** | Product owner | **2026-10-15** | Sections 1, 3, 4, 5, 6, 11, 13, 14 accepted as written. Decisions D-a to D-g approved as recorded in M0 v1.0 §15.1. Baseline frozen. D-b carries a standing condition: if feature parity cannot be achieved in the Canadian primary region, no workaround and no silent region change — raise a change request (C8, CR-004). |

---

## 2026-11-04 — Google sign-in built natively; a pre-existing account-provisioning gap found

**Scope:** the product owner asked for Gmail and phone sign-in with code verification before
Who Is More Likely proceeds. Phone and email code verification were completed on 2026-11-03.
This entry covers Google sign-in and what proving it on a device exposed.

### What was built

Google OAuth, with **no new package dependencies**. The client carries exactly one network
dependency (`http`) and `supabase_flutter` was rejected at M6 for its surface area; adding
`url_launcher` plus `app_links` to open a browser and catch one URL would have been the same
trade in a smaller coat. The hand-off is ~60 lines of Kotlin in the existing `MainActivity`
plus a manifest intent-filter.

| Layer | Change |
|---|---|
| `android/.../MainActivity.kt` | `ca.twinnin/oauth` MethodChannel: `start`, `ping`, `takePending` |
| `android/.../AndroidManifest.xml` | `ca.twinnin.twinnin://auth-callback` intent-filter |
| `lib/domain/oauth_channel.dart` | new — the only file that talks to the platform |
| `lib/domain/api_transport.dart` | `providerAuthorizeUri()`, `authUser()`, GET support |
| `lib/domain/client.dart` | `providerSignInAvailable()`, `signInWithGoogle()` + fixture |
| `lib/domain/http_client.dart` | the flow; fragment parsing; failure mapping |
| `lib/app/session.dart`, `router.dart`, `main.dart` | wiring |
| `lib/features/onboarding/account_screen.dart` | the affordance |
| `test/google_sign_in_test.dart` | new — 8 tests |

Server configuration, via the Management API: `external_google_enabled`, client id and secret,
and `uri_allow_list = ca.twinnin.twinnin://auth-callback`. The allow list had been **empty**,
which would have silently discarded every callback.

### Decisions worth preserving

* **The token is read from the URI fragment, never the query** — a redirect puts a credential
  after the `#` precisely so it is never transmitted to a server. A parser reading the query
  finds nothing and fails open; `test/google_sign_in_test.dart` asserts a query-only callback
  is refused.
* **A Google account establishes concept 2 and nothing else** (rule 64). Google asserting an
  email address is real is not Google asserting its owner is 18. The status is read back from
  the server, and a test asserts a signed-in Google user with `age_eligibility: unknown` is
  still `canInteract == false`. The screen says so to the user before they tap.
* **No wordmark is drawn.** Google's brand assets carry their own usage terms, and the logo
  question belongs with the blocked branding work (D-M2-37), not here. The control is an
  outlined pill — the screen already has its one accent-filled element (rule 22).
* **Rule 50.** The callback URL is a credential. Nothing in the Kotlin or the Dart logs it,
  the `no_browser` exception is swallowed rather than reported because its message can carry
  the URL, and a test greps the log output for the token, `auth-callback` and `access_token`.
* **The support probe was separated from the consume.** `isSupported` first called
  `takePending`, which would have discarded a cold-start callback to find out whether the
  channel existed. It now calls `ping`, and a test asserts `takePending` is not called.
* **Disclosure parity.** A refusal at Google, a denied scope and a cancelled consent all map
  to one `provider_denied`; the callback's own error prose is unlocalised (rule 9) and is read
  only to be discarded. A closed browser is `provider_cancelled` and is **not** shown as an
  error — the user closed it, so they already know.

### Device evidence

Emulator DNS was dead from the 2026-11-03 session; relaunching with `-dns-server 8.8.8.8`
restored it. A detached `Start-Process` launch was required — a backgrounded shell child died
with its shell.

| Leg | Method | Result |
|---|---|---|
| Google accepts the client | authorize endpoint from host | **ACCEPTED** (was `invalid_client`, then `redirect_uri_mismatch`) |
| App → browser | tapped the control; `dumpsys` | **Chrome foreground** |
| Supabase → Google | `am start` the authorize URL; read the omnibox | **`accounts.google.com/v3/signin/accountchooser?client_id=202723689404-…`** |
| Browser → app | real minted token fired at the deep link | **`auth.user` 200** — intent-filter routed, Dart parsed the fragment, token verified server-side |
| App → domain | the status call that follows | **401 `unauthenticated`** — see below |

`adb exec-out screencap` and `adb shell screencap` both returned **stale frames** throughout
this session while the accessibility tree was correct. The tree was treated as authoritative,
as in the Would You Rather pass. Two screenshots were discarded for showing a screen that was
demonstrably not on the device.

### BLOCKER — no path in the product creates an `app.users` row

Proved, not inferred:

```
auth_match=1  app_match=0        the Google-callback user
email   stranded=3  provisioned=5
phone   stranded=2  provisioned=0
```

`_shared/domain.ts::authenticate()` resolves identity from the JWT and then **requires a row
in `app.users`**, throwing `unauthenticated` when there is none. No migration carries a trigger
on `auth.users`, no deployed function inserts into `app.users`, and `age-eligibility-submit`
cannot be the provisioning step because it takes a `Caller` and so authenticates first.

**Every account created through the app's own sign-in is therefore inert in a way rule 14 does
not describe** — not "unverified and invisible", but unable to reach any domain endpoint at
all. The five provisioned rows are harness fixtures created directly in SQL; all five accounts
created through a sign-in flow are stranded.

This is **pre-existing and method-independent**. It is not caused by the Google work and it
affects email and phone identically. It was invisible until now because every prior device run
used a review build holding a harness-minted token for a pre-provisioned fixture.

It is also **not fixed here**. `app.users.jurisdiction_code` is `not null` with a FK to
`policy.jurisdictions`, and D-UX-02 / FDD B1 require jurisdiction to resolve **before** account
creation. There is no jurisdiction-resolution endpoint. Choosing where that resolution happens,
what it does when it cannot resolve, and which actor type may create the row is an FDD/TDD
question, so rule 2 applies: **recorded and raised, not implemented.**

### Status

* Analyzer clean; **144 Flutter tests pass** (was 136).
* `logging_rule.sh`, `migration_lint.sh`, `harness_integrity.sh` all PASS.
* Would You Rather untouched; no renderer, migration or game-path file changed.
* **Google sign-in is complete up to the account-provisioning boundary**, where all three
  methods stop together.

---

## 2026-11-10 — CR-035 account provisioning: M6 defect repair, complete and verified

**Approved by the product owner as an M6 defect repair**, not deferred to M8. Renderer work
stayed paused for the duration. Full detail in `Milestones/CHANGE-REQUESTS.md`, CR-035.

An authenticated user could not enter the domain, because nothing created the `app.users`
row `authenticate()` requires. The repair is a dedicated authoritative endpoint — explicitly
**not** an `auth.users` trigger, which would have had no actor type, no jurisdiction input
and an audit row that was a consequence rather than a precondition.

### Result

| | |
|---|---|
| Local, clean database | 29 migrations · 20 suites · **129 PASS** · 0 failures |
| `tests/hosted/account_provisioning.sh` | **44 PASS · 0 FAIL** |
| Flutter | **150 pass** (was 136 at the start of the Google work), analyzer clean |
| CI gates | logging-rule · migration-lint · harness-integrity (18 checks) — all PASS |
| Device, fresh phone identity | the whole lifecycle at 200, landing on date-of-birth |

### Why the hosted regression is shaped the way it is

Every suite before it seeds `app.users` directly in SQL, and every device run used a review
token for a pre-provisioned fixture. Both bypass account creation, which is why a defect that
made every real sign-in useless passed 69/69 hosted checks. So the new suite **never seeds
the row**, starts each method from a genuinely fresh Auth identity, and **asserts the absence
first** — `auth.users` present, `app.users` absent — because a regression that pre-provisions
would otherwise pass in silence.

### Two further defects, found only by the device

Both were invisible to 41/41 hosted checks and 149 client tests.

* **The correlation id was not a UUID.** Sixteen hex characters from the client, passed into
  a `uuid` parameter by several domain functions. A **500** on the first real device sign-in;
  curl never sent the header, so no suite could see it. `age-eligibility-submit` carried the
  same latent defect. Fixed at both ends and regression-covered by a hosted control that
  sends the exact broken value.
* **`app.mark_account_verified` had no caller but fixtures** since 0018 — `tests/e2e/seed.sh`
  documents the workaround in its header. A user who had just entered a correct code was
  routed back to the contact screen they had completed. Now recorded from the Auth service's
  own confirmation timestamps, as concept 2 and nothing else.

### Recorded, not fixed

* **Suite 190 failed once** during this pass, on two databases, with "the stranded round
  contributed chemistry evidence" — **identically with and without 0029**, so not caused by
  this change. It passes on a clean database in the final run. Order- or state-dependent;
  noted rather than chased, since nothing here touched the game path.
* **The jurisdiction screen does not exist.** The server side of D-UX-02 is complete and
  enforced; the client declares `CA-ON` by default via `TWINNIN_DECLARED_JURISDICTION`. A
  device reports a country, never a province. Asking the user is onboarding design, which
  CR-035 explicitly does not authorize. The declaration is never trusted.
* **Historical evidence is amended additively, not rewritten.** The 2026-11-03 Google, email
  and phone entries established **Auth-layer** success and are accurate as written. They did
  not prove domain provisioning, because no suite then reached it.

### Still outstanding

M7 resumes: Who Is More Likely, Guess Me and Red/Green Flag production treatment; the
four-axis distinction pass for all five; end-of-session surfaces; D-M4-12. The Supabase DPA
response remains required for M5 exit and is **not** complete, waived or N/A (rule 69).

### CR-035 CLOSED by the product owner, 2026-11-10 — conditions of record

* The implemented lifecycle is **approved**, with every listed property preserved: no
  `auth.users` trigger · no client-supplied authoritative user id · identity derived
  structurally from authenticated server context · server-verifiable jurisdiction
  resolution · registry validation · `service` acting `on_behalf_of` · transactional
  provisioning and audit · idempotence · `abandoned_unverified_account` ·
  interaction unavailable until eligibility is satisfied.
* **`mark_account_verified` is accepted as part of CR-035**, not split out. The required
  outcome was a genuinely new user progressing through the real boundary, and a flow that
  created `app.users` but looped because the domain never reflected Auth verification
  would not have closed the defect. Contact verification and age eligibility stay
  distinct: **a confirmed email or phone must never imply age eligibility.**
* **Correlation ids.** The UUID correction is accepted. Coverage proving the client's ids
  are valid wherever a boundary expects PostgreSQL UUID semantics is to be preserved, and
  **no endpoint may generate its own incompatible format** — `correlationIdFrom()` is the
  single normalisation point and `newCorrelationId()` the single generator.
* **Jurisdiction UI.** `TWINNIN_DECLARED_JURISDICTION` is a **DEV-ONLY mechanism**. It
  must not become the production jurisdiction source merely because it allowed device
  verification; production jurisdiction UX remains subject to its own authoritative
  onboarding/design requirement. The server continues to refuse a client declaration as
  evidence in itself.
* **Synthetic DEV accounts: NOT deleted.** Recorded here as **DEV fixture residue** — 12
  unprovisioned Auth identities on `.invalid` / `.test` / the 555-01xx fiction range,
  accumulated before the hosted suite gained its teardown. A later cleanup happens only
  from an explicit reviewed inventory and scope. **Audit-ledger records are never deleted
  as part of fixture cleanup** (the ledger is append-only, FDD E3).
* **Suite 190 — WATCH ITEM.** One order-dependent/intermittent failure observed
  2026-11-10 ("the stranded round contributed chemistry evidence"), identical with and
  without 0029, not reproducing on a clean database. **M7 is not blocked on it.** If the
  same chemistry-evidence failure occurs again it stops being incidental: investigate the
  ordering/state contamination before milestone closure. **The chemistry invariant is
  never weakened to make it pass** (rules 58, 77).
* Historical evidence keeps its additive amendments; the 2026-11-03 reports are not
  rewritten.

**M7 renderer work resumes. M8 is not begun.**

---

## 2026-11-10 — M7 · G5 Who Is More Likely: production renderer at the visual checkpoint

Five specification decisions approved, recorded in
`Milestones/M7/M7-G5-Who-Is-More-Likely-Decisions.md`, and implemented. **Stopping at
the production visual checkpoint. Guess Me is not begun. M8 is not begun.**

| | |
|---|---|
| Local, clean database | 30 migrations · 21 suites · **133 PASS** · 0 failures |
| Flutter | **173 tests pass** (was 150), analyzer clean |
| CI gates | logging-rule · migration-lint · harness-integrity — all PASS |
| Device evidence | **14 items**, `hosted-evidence/m7-wiml/`, harness FAILURES: 0 |

### The design, in one line

A beam on a fulcrum with a weighted token per participant. You push your own weight onto
one side and set it down; the beam tilts under your torque alone. At the reveal the
counterparty's weight **descends onto the beam** and both torques sum: same side tips it
decisively, opposite sides cancel and **the beam returns level**.

**The privacy model is the physics.** A weight exerts torque only while resting, and
theirs does not rest until the server reveals — until then it hovers, present at 60% and
carrying nothing. A hovering weight cannot tilt a beam, so there is no path by which
their answer reaches the screen early. That is the shared-object invariant, and this is
the only renderer that needs one.

### Three findings the build produced

1. **Agreement is INVERTED for this game.** `self`/`counterparty` are relative to the
   answerer, so two people who name the same person answer with *different* keys.
   `Reveal.matched` would have celebrated disagreement and levelled the beam on
   agreement. Replaced by `Reveal.agreedIn(GameType)`, which requires the game and has
   no form that can be called without it. Truth table in the decisions document.
2. **Who Is More Likely and Red/Green Flag could never have served a round.**
   `servable_prompt_sources()` demanded option labels that `enforce_rendering_budget()`
   refuses for a game with a null `option_budget`. Latent since 0024; repaired in
   **0030** by scoping option parity to games whose options carry text. Prompt parity is
   untouched and still absolute. Covered by `tests/sql/210`, with positive controls.
3. **The accessible route did not exist.** The stage collapsed into three accessibility
   nodes, two of which were Leave and Safety, and it looked perfect in every screenshot.
   `GameStage` now sets `explicitChildNodes: true` — a **shared-stage change**, declared
   rather than slipped in: no visual change, and an improvement for the other two
   renderers on the same grounds. Two smaller findings alongside it: `TwinninText`
   asserts a `SurfaceScope` a Theatre stage does not declare, so the beam reading
   silently never rendered; and an awaited haptic gated a state change, which is why the
   accessible route was untestable. Both fixed in this renderer; the haptic pattern is
   shared with the other two and is **recorded, not changed**.

### Two captures rejected and redone

The silhouette was first saved showing the **Discover tab** — the assertion matched the
"You" tab label rather than the game's "More likely: You". Deleted rather than kept, and
the assertion made game-specific. The first valid silhouette then still showed the beam
reading and both footer verbs, because the stage hides its own text under the flag and a
renderer's copy is its own responsibility. Both now hidden, monograms included.

### Deferred, recorded rather than dropped

* **Sound.** M4 §3.5's `settle` is deferred on the same footing as the other two
  renderers' sound requirements. No audio dependency was added for one game.
* **The real prompt catalogue.** Ten DEV fixtures labelled `m7-wiml-fixture` make the
  renderer reachable; authoring remains the parallel workstream's and rule 39's human
  review is not bypassed by a verification fixture.

### Still outstanding for M7

Guess Me and Red/Green Flag production treatment; the four-axis pass for all five
together; end-of-session surfaces; D-M4-12. The Supabase DPA response remains required
for M5 exit and is **not** complete, waived or N/A (rule 69).

---

## M7 · G3 — Guess Me: five specification decisions APPROVED (2026-11-11)

Who Is More Likely was approved and frozen on 2026-11-10 as the third production renderer.
The Guess Me specification check found five questions M4 §3.3 did not settle; all five
were decided by the product owner on 2026-11-11 and are recorded, with the refinements,
in **`M7/M7-G3-Guess-Me-Decisions.md`** — the controlling document for this renderer.

| # | Question | Decision |
|---|---|---|
| 1 | Round subject | One authoritative **subject** per round, assigned **server-side**, alternating; `subject_user_id` on the round; one answer per user per round preserved |
| 2 | Answer semantics | Ordinary option keys; subject key = truthful answer, predictor key = prediction. **`prompt_option_slots.is_correct_for` removed** as a rule-78 renderer-required correction, after recorded proof of non-use |
| 3 | Chemistry evidence | **Provenance only** — a prediction is never the predictor's own preference. No weights, bands or formulas. **D-M4-12 remains OPEN** |
| 4 | Mirror orientation | **Horizontal** axis: YOU lit above, THEM in shadow below, prediction crosses downward. Never a side-by-side split |
| 5 | Mismatch reveal | M4 governs: the subject's answer rises **beside** the prediction. M2's "beneath" wording is superseded for the mismatch state |

Also binding: privacy before reveal; full option-rendering parity (0030's exception does
**not** apply); an accessible non-drag route on the same authoritative path; role-aware
agreement on `Reveal`.

**Status: implementation in progress. Work stops at the Guess Me production visual/device
checkpoint (16 Android evidence items). Red / Green Flag does not begin until Guess Me is
approved. M8 has not begun and is not authorized.**

---

## CR-036 — game backdrops become supplied art (2026-11-11)

The product owner, reviewing the Guess Me device captures: **"Let's not design the
background of games, add a placeholder where I can upload images."** Each game gets its
own slot; the form is an asset slot in the repository. Recorded in full as **CR-036** in
`CHANGE-REQUESTS.md`.

Drop a file at `Implementation/app/assets/backdrops/<game>.png` — `chemistry_cards`,
`would_you_rather`, `who_is_more_likely`, `guess_me`, `red_green_flag` — and rebuild.
Until a file is there, that game's stage shows a plainly marked empty slot naming the
path.

**Nothing visible changed today.** Every slot ships empty, so all five renderers paint
what they painted before: 234 Flutter tests pass, analyzer clean. When art lands, that
renderer's painted **scenery** steps aside; its **geometry** — the mirror axis, the
diptych seam, the beam, the light — is painted either way, because the gesture is aimed
at it.

**Tracked consequence:** a supplied backdrop changes a game's silhouette, so the
silhouette capture for any game whose art is dropped in must be **re-taken** before that
game can be said to pass the four-axis test (rule 48, CR-018).

---

## 2026-11-12 — Guess Me: the commit lifecycle diagnosis, and CR-037

**Guess Me remains OPEN and is not approved.** Red / Green Flag has not begun. M8 has not
begun.

The product owner withheld the checkpoint and directed a full timing diagnosis before any
patch. Recorded in `M7/M7-G3-Guess-Me-Decisions.md`; the client change is **CR-037**.

**Root cause: the environment.** `C:` on the review machine reached 100% full. The
emulator's `screencap` returned zero bytes, `logcat` came back empty, `uiautomator` hung,
and the emulator refused to start — *"not enough disk space to run avd"*. The AVD was
moved to `D:` at the product owner's direction (56 GB freed). On the healthy device,
`tests/hosted/commit_timeline.sh` walked one commit end to end from **both** chairs and
every boundary held. **The failure does not reproduce.** It is not claimed as
proven-environmental; it is claimed as not reproducible, with the correlation stated.

**What it exposed was real and is fixed.** A server-refused answer returned the choice to
merely *placed* in silence, because the only failure notice lived in the Play lobby — a
screen the player is not on. A stage now surfaces its own recoverable failure; see CR-037
for the treatment, the `AnswerCommit` distinction, forward reconciliation of an answer the
server already holds, and idempotent retry through the single `onAnswer` call site.

**Two gates corrected, both of which had been reported honestly as not-passes and are now
real passes:**

* **Rollback / recovery RUN AND PASSED** in a throwaway `postgres:15` container —
  atomicity across all 32 migrations, logical restore, invariants on the restored
  database, audit ledger still append-only. `tests/ci/rollback_recovery_container.sh`.
* **Destructive-migration authorization is now per migration** in
  `supabase/migrations/DESTRUCTIVE-APPROVALS.md`, not a job-wide flag. CI had been
  **failing** migration-lint, since the workflow set no flag; it passes now without one.

**D-M4-12 stays OPEN.** No scoring rule, band or percentage was invented.

---

## 2026-11-12 — M7 · G3 Guess Me: PRODUCTION RENDERER APPROVED

**Guess Me is approved as the fourth production M7 renderer** (product owner,
2026-11-12). Controlling record: `M7/M7-G3-Guess-Me-Decisions.md`.

| | |
|---|---|
| Local SQL | 32 migrations · 22 suites · **142 PASS**, 0 failures |
| Hosted two-user E2E | **96 checks, 0 failures**, Canadian DEV, real Auth JWTs |
| Flutter | **241 tests pass**, analyzer clean |
| CI gates | all six accounted for and **passing**, rollback/recovery included |
| Device evidence | `hosted-evidence/m7-guessme/`, **18 items**, harness FAILURES: 0 across the capture, the silhouette pass and the recovery proof |

**Four-axis distinction — PASS, and the thin pair M4 flagged is resolved.** The
text-hidden monochrome silhouettes read as two different games: Would You Rather is a
**vertical** seam between opposing environmental worlds under raking outer-edge light;
Guess Me is a **horizontal** mirror axis, lit upper/local region against shadowed
lower/subject region, with asymmetric participant presence and a cross-mirror prediction.
Both must stay distinguishable with text hidden and colour removed.

### M7 renderer status

| Game | Status |
|---|---|
| Chemistry Cards | **APPROVED** |
| Would You Rather | **APPROVED** |
| Who Is More Likely | **APPROVED** |
| Guess Me | **APPROVED** |
| Red / Green Flag | **NEXT — authorized for specification check. Not started** |

**Four of five production renderers are approved.**

### M7 exit remains conjunctive

M7 cannot close until **all five** satisfy: hosted two-user E2E · production
visual/material treatment · four-axis renderer-distinction pass. **D-M4-12 remains OPEN**
— no scoring formula, percentage or unsupported band is approved by any renderer
decision. **M8 has not begun and is not authorized.**

---

## M7 · G2 — Red / Green Flag: five specification decisions APPROVED (2026-11-12)

Guess Me was approved the same day as the fourth production renderer. The Red / Green
Flag specification check found five questions M4 §3.2 did not settle; all five were
decided by the product owner on 2026-11-12 and are recorded, with the clarifications, in
**`M7/M7-G2-Red-Green-Flag-Decisions.md`** — the controlling document for this renderer.

| # | Question | Decision |
|---|---|---|
| 1 | Option semantics | Two fixed semantic keys `red_flag` / `green_flag`; no textual option slots; `option_budget = null` stays; agreement is **ordinary key equality**, never role-aware or inverted |
| 2 | Scenario perspective | **General** relationship scenarios. Never a judgement of the participant you are playing with |
| 3 | Flag colour | Dedicated **game-material** tokens — never `state.danger` / `state.success`. Hierarchy is **shape → glyph → colour**; fully playable in greyscale |
| 4 | Opponent presence | An **abstract** figure at ~40%, neutral before reveal. No profile photography. Must not collapse into Guess Me |
| 5 | Fabric | Flutter-native `CustomPainter`. **No new animation runtime**, and backdrop art is not a substitute — but **"no new dependency" is not permission to lower the production-art bar** |

Also binding: the drag-and-release-upward gesture (never two coloured buttons); a fully
playable non-gesture path on the same authoritative answer call; nothing about the
counterparty before the authoritative reveal; equal weight on disagreement with no
punitive treatment; intensity never making red "dangerous" or green "correct"; an
intentional Reduced Motion equivalent; no audio dependency; fr-CA never machine-authored.

**Status: implementation in progress. Work stops at the production visual/device
checkpoint (18 Android evidence items, including a direct five-renderer silhouette
comparison).**

**Approving the fifth renderer does NOT close M7.** The full exit validation then runs
across all five against all three gates — hosted two-user E2E, production
visual/material treatment, four-axis distinction. **D-M4-12 remains OPEN. M8 has not
begun and is not authorized.**

---

## 2026-11-12 — M7 exit validation run. **M7 is OPEN, one approval away.**

Red / Green Flag is built and at its production visual/device checkpoint with
**18/18 evidence items, FAILURES 0**. The full five-renderer exit validation was
then run. Report: **`M7/M7-Exit-Report.md`**.

| Gate | Result |
|---|---|
| Hosted two-user E2E, all five | **90 checks · 0 failures** (`tests/hosted/m7_exit_e2e.py`) |
| Four-axis distinction, all five | **PASS** — one side-by-side silhouette artefact, `hosted-evidence/m7-rgf/18-five-renderer-silhouettes.png` |
| Production visual/material | four approved; **Red / Green Flag awaiting approval** |
| Flutter | **248 pass**, analyzer clean |
| SQL | 32 migrations · 22 suites · **142 assertions** · 0 failures, containerised |
| CI gates | all five **PASS**; rollback/recovery **PASSED** in container |

**The only thing outstanding is the product owner's approval of Red / Green
Flag.** M7 cannot be declared complete by its builder, and the fifth renderer
does not close the milestone by itself (CR-018).

Carried forward, unchanged: the **Supabase DPA response** is still required for
M5 exit and is not complete, waived or N/A; **D-M4-12 remains OPEN**; fr-CA
renderer strings are unauthored pending human review; CR-036 backdrop slots ship
empty and re-open a game's silhouette capture when filled.

**M8 has not begun and is not authorized.**

---

## 2026-11-12 — M7 APPROVED / COMPLETE / BASELINE FROZEN

Red / Green Flag's production treatment was approved; the heavier, felt-like
cloth is accepted and **no animation dependency is to be added solely to lighten
it**. All three conjunctive gates pass for all five MVP games.

| Game | Status |
|---|---|
| Chemistry Cards | **COMPLETE** |
| Would You Rather | **COMPLETE** |
| Who Is More Likely | **COMPLETE** |
| Guess Me | **COMPLETE** |
| Red / Green Flag | **COMPLETE** |

**Game development is PAUSED.** See `M7/M7-Exit-Report.md` §8 for what the
approval preserves and what it does not close.

**Not closed by this approval, each at its own gate:** the Supabase DPA
response · D-M4-12 · human-reviewed fr-CA renderer strings · the production
prompt catalogue · CR-036 artwork slots · production auth/session-refresh
behaviour · deferred sound. None reopens M7 unless later work causes an actual
M7 regression.

---

## 2026-11-13 — POST-M7 PREREQUISITES: Steps 0-2, and four defects found by starting from nothing

Authorized post-M7 prerequisite work (Step 0 session resume, Step 1 profile
prerequisites, Step 2 discovery completion). **M8 has not begun.**

### What the new-user path turned out to be

Building two accounts from nothing, through the client's own endpoints, found
that the onboarding path a real user takes had **never been exercised end to
end**. The fixtures supplied a location cell, a real birth date and a
preferences row directly, so each missing step was invisible to every suite that
existed. Four change requests, all applied:

| CR | What was wrong | Effect |
|---|---|---|
| **CR-040** | `app.set_user_location` had **no caller** outside the fixtures | A new account could appear in **no** feed. Every discovery result to date, including the "new user journey", inserted the cell with harness SQL |
| **CR-041** | Cell distance used a grid that is not uniform in longitude | Distance **overstated** (Toronto-Ottawa 522 km vs 352). Never understated, so nothing read as nearer than it is and no position leaked |
| **CR-042** | The declared DOB was discarded, so every new profile stored `1900-01-01` | Age 125 is outside every permitted range: **every new account was silently excluded from every feed** while readiness reported it discoverable |
| **CR-043** | A new account had no preferences row; `preferences-update` was a bare `UPDATE` | The account's **own** feed was empty forever, and the one action that could fix it returned 200 having changed nothing. Separately every candidate was served `age: null` |

### What was built

**Location capture (CR-040, product owner decision 2026-11-13).** Device coarse
location with permission, explained as finding matches near them.
`ACCESS_FINE_LOCATION` is deliberately absent from the manifest so it cannot be
widened in Kotlin. The screen states the purpose **and** the precision as a fact.
Declining is an answer: no error treatment, no re-prompt, the account stays
usable.

**A feed that widens instead of emptying.** The user's own distance first,
always; only on finding nobody does it step through a configurable ladder to a
ceiling. **Widening relaxes distance and nothing else.** A widened candidate
carries `beyond_preference` and is labelled, including when the candidate hides
their band — the case that would otherwise render a cross-country match as next
door.

### Evidence

| | |
|---|---|
| Flutter | **291 pass**, analyzer clean |
| SQL | 42 migrations · 25 suites · **222 assertions** · 0 failures, containerised |
| Hosted | **188 checks** · 0 failures (36 profile/media + 90 M7 exit regression + 62 new-user-to-mutual-match) |
| CI gates | logging rule, migration lint **PASS** |
| Functions | 33 deployed, `ca-central-1` |

### Open, and not closed by this work

* **The device new-user journey is not yet proven.** A harness defect (wrong OTP
  token type, and a field that was never cleared) spent two of the DEV project's
  two-per-hour email allowance reporting "that code didn't match" for a token
  that verified over HTTP. Fixed and instrumented; it needs an hour with zero
  attempts, because a **refused** send also consumes the allowance.
* **`rate_limit_email_sent` cannot be raised**: the platform requires custom
  SMTP, which would be a new subprocessor and a C17 register entry before it is
  a dependency. Not done for a test fixture.
* **`media-review`'s own authorization is uncovered hosted** —
  `TWINNIN_REVIEWER_SECRET` is unset, so it refuses everyone; approvals ran
  through `app.review_media`, still attributable to a named reviewer.
* **ESCALATED, not decided:** rule 14 (D-UX-02) puts **profile before age
  assurance**; the implementation does the reverse, and that inversion is the
  root cause of CR-042. Correcting it changes a frozen M1 screen sequence and
  the CR-039 step count, so it is the product owner's call. Until then the
  declared DOB is authoritative on the account row and the profile's copy is
  derived — a recorded consequence, not a design preference.
* **A hard distance limit is no longer expressible** once the feed widens.
  Recorded in CR-040 for the discovery milestone.
* New **fr-CA strings need human review** (rules 9, 39).

Carried forward, unchanged and **not** complete, waived or N/A: the **Supabase
DPA response** · **D-M4-12 OPEN** · the production prompt catalogue · CR-036
backdrop slots · deferred sound.

**M8 has not begun and is not authorized.**

### 2026-11-14 — addendum: the device journey passes, and what it took

`tests/hosted/new_user_journey.sh` now runs **0 failures**, end to end, on a
device: welcome → jurisdiction → account → date of birth → profile → interests
→ photos → location → discoverable → discover → like → **server-confirmed
mutual match**. `tests/hosted/session_resume.sh` also re-runs at 0 failures.

**The one step a harness cannot drive, stated plainly.** The sign-up code is
emailed, stored hashed, and every fixture address is on `.invalid`, which has
no mailbox. A code minted through the admin path does not substitute for the
one the app asked for, Supabase's test-OTP facility does not create an account,
and the built-in mailer allows two sends an hour while counting refused sends
against the allowance. Reading a real inbox would mean an SMTP provider — a new
subprocessor and a C17 entry before it is a dependency. So the journey drives
every screen and creates the **account** over HTTP through the app's own
endpoints, and says so. The code-entry screen itself is covered by
`test/harness_geometry_test.dart` and by a captured frame.

**What the chase actually found, in order:**

* **The app was running OFFLINE.** `AppConfig.fromEnvironment` falls back to the
  offline environment when the API defines are absent, and the offline fixture
  client accepts exactly one code, `000000`. Three runs reported "that code
  didn't match" for perfectly good server-issued codes. The journey now builds
  its own dev APKs rather than trusting whatever is installed.
* **Text fields had no accessibility labels.** A field with no label is read out
  as "edit box", and three unlabelled cells sit in a row on the date-of-birth
  screen. The harness had been aiming at a fraction of the gap between the
  label above and the control below — and **no fraction works**: on the
  verification-code screen the field occupies roughly 30%–46% of that gap. The
  contact, code and date fields now carry labels (and the contact field's label
  follows the Email/Phone segment, which it did not), the caption that repeats
  the code field's words is excluded from semantics so it is not announced
  twice, and the harness finds fields by name.
* **A missed tap was silent.** `tap()` swallowed failures, so three taps landing
  on category headings looked like a broken counter. Misses are reported now,
  and interest selection re-reads the screen before every tap and reads the
  counter back after it.
* **Fixtures had decayed.** Bob had no interests and no approved photo, so 0036
  correctly hid him; Alice's photo is removed by the media test, so the resume
  test found an incomplete profile and never reached the root shell. Both tests
  now establish their preconditions instead of assuming them, and the
  assertions did not move (rule 58).

**Evidence, final:** Flutter **293 pass**, analyzer clean · SQL **222
assertions**, 0 failures, 42 migrations · hosted **189 checks**, 0 failures (36
profile/media + 63 new-user-to-mutual-match + 90 M7 exit regression) · device:
two journeys at 0 failures · logging rule and migration lint PASS.

Everything in "Open, and not closed by this work" above still stands, minus the
device journey. **M8 has not begun and is not authorized.**

---

## Post-M7 prerequisite work — ACCEPTED by the product owner, 2026-11-14

**The fresh-user product path is accepted as proven**, on the device journey ending in a
**server-confirmed canonical match**: welcome -> jurisdiction -> account -> date of birth ->
profile -> interests -> photos -> location -> discoverable -> discovery -> like -> mutual
match. **Session refresh/resume is accepted.** `tests/hosted/new_user_journey.sh` and
`tests/hosted/new_user_match_e2e.py` are **preserved as permanent regressions** and are not
to be reduced to fixture replays.

**Preserved deliberately** (each exists because it failed once, not hypothetically): explicit
DEV build configuration inside the device harnesses; accessibility labels on the contact,
code and date-of-birth inputs; the contact field's label following the Email/Phone segment;
suppression of the duplicated semantic caption; tap and navigation failure detection;
fixture precondition setup; the controlled-geography exact discovery tests
(`tests/sql/240_discovery_expansion.sql`) **and** the shared-DEV discovery invariant tests
(`tests/hosted/new_user_match_e2e.py`) — the pair, not either alone.

**No SMTP provider is to be added** to automate the `.invalid` OTP fixture limitation.
**Real email delivery of the one-time code is recorded as a PRE-PRODUCTION VALIDATION
REQUIREMENT** (M11), not as a harness gap.

**Not closed, and not to be reported as closed:** the Supabase DPA response (M5, CR-028) ·
**D-M4-12** · `media-review` hosted authorization · fr-CA human review of the new strings ·
the production prompt catalogue · CR-036 · deferred sound.

**M8 remains NOT AUTHORIZED**, pending the CR-040 and CR-042 decisions and the
calling-provider decision recorded below.

---

## M8-A — Connection + Safety: IMPLEMENTED, at the checkpoint (2026-11-14)

**Read `Milestones/M8/M8A-Checkpoint.md`.** Built in the authorized dependency order:
connection creation -> block/report -> persistent conversation.

**Backend:** migrations **0043-0046**. A mutual Keep Talking creates the connection and a
**new** persistent conversation in the same transaction, never mutating a temporary one
(rule 16); block and report, with the block ending the connection, closing its conversation
and ending the match in one transaction; `connected` on `list_matches` stops being a
hardcoded false (CN-03); and **M8-D's provider-independent call eligibility boundary**, which
mints nothing and names no provider.

**Endpoints:** `connections-list`, `safety-block`, `safety-report`, deployed and pinned to
`ca-central-1`. **No entitlement check exists on the safety path**, and
`tests/ci/safety_never_paywalled.sh` fails the build if paywall vocabulary reaches it.

**Client:** the Connections tab with both kinds of row, the connection surface carrying the
two named safety controls, the report flow with stable reason keys and an optional narrative,
and the block confirmation at interstitial severity 2.

**Evidence:** SQL **232 assertions / 0 failures** across 46 migrations · Flutter **301 tests**,
analyzer clean · edge-function units **32** · hosted **67 checks / 0 failures**
(`tests/hosted/connection_safety_e2e.py`) · M7 hosted exit regression **90 / 0** · logging
rule, migration lint and the new paywall gate PASS · **six device frames** in
`hosted-evidence/m8a-connection/`, including a block made through the UI and confirmed in the
database.

**Two tests were changed with their reasons written into the files** (rule 58): 190 and the
hosted game suite both asserted that a mutual outcome created no connection — correct at M7,
wrong once M8-A was authorized. Both are **inverted, not deleted**.

**NOT begun: M8-B Chat · M8-C Notifications · M8-D Calling** (no provider compared, contacted
or named; no C17 entry; no SDK). **M9 not begun.** Rule 75's branded copy is still bound to no
widget. **Open for decision:** unblocking (a block is currently final); the four non-`.invalid`
DEV accounts that block `e2e_game_session.sh`'s own guard, which was **not** weakened; and
human review of 29 new fr-CA strings.
