# M11-E — Beta environment & production integrations: ENGINEERING COMPLETE (2026-11-20); M11-E OPEN

**Scope approved** (`M11E-Scope-Check.md`, verdict 2026-11-20). **Nothing provisioned, no production credential, no
external production integration activated, no subscription purchased, no real person's data.** CR-049 remains a DRAFT.

## Decisions recorded

* **Verdict 2026-11-20 (CHANGES):** E-2, E-3, the beta spec, the backup/restore runbook and the provider matrix
  **approved**; **CR-055 approved** for DEV; M11-E stays open until CR-055 is built and every kill-switch requirement
  PASSES (not merely recorded). CR-049 P1–P9 unchanged apart from the P7 amendment.

* **P7 amended in CR-049:** the product owner's **editorial approval** of fr-CA satisfies Twinnin's fr-CA review
  requirement for the closed beta. It is **not** independent linguistic certification and does **not** override any
  applicable Québec legal requirement; the official 9-8-8 French name, crisis-resource verification and the other
  specialist checks remain **separate mandatory gates**.

## E-2 — release-build guards (CR-044, implemented)

`AppConfig.resolve` (pure) replaces the silent fallback. Offline — fixtures that accept the test code `000000` — is
reachable **only** from a debug build with no target and no configuration. Refused with a named reason: missing
configuration in a release or targeted build · half a configuration · a release build with no `TWINNIN_BUILD_TARGET` ·
an unknown target · **production** (rule 3) · a non-https or host-less URL (http allowed only for a loopback DEV debug
build) · a secret key by prefix **or a service-role JWT once decoded** · a **beta** build pointing at the DEV project or
a local server · a review session in a beta build · any beta build while CR-049 is a draft. **18 tests**
(`test/release_guard_test.dart`) incl. positive controls (debug offline default; valid DEV; publishable JWT).

## E-3 — jurisdiction kill-switch drill: CR-055 built, every requirement PASSES

**First drill (superseded):** closing CA-ON as CR-049 §3.6 described refused registration but hid nobody and stopped no
interaction (findings K1–K4) → CR-055.

**CR-055 as built (0097, 0098, `serve()`):** a `suspended` release state whose capabilities are policy data
(`interaction_permitted = false`); `app.restricted_for` answers for a suspended jurisdiction after the protected check, so
every existing two-sided check covers both participants; `serve()` refuses the affected person's own request as
`jurisdiction_unavailable` **before** the restriction gate (never `account_restricted`, so no SF-09); `list_matches`
hides a suspended counterparty as it hides a restricted one; entering the state ends calls, abandons games and withdraws
invitations; one registration function. `is_interactive()` unchanged (rule 63).

**Drill rewritten as requirements** (`tests/sql/480`, rolled back; A, B, C in CA-ON suspended; X, Y in US-TX open). Every
negative has a positive control taken first (P1–P11).

| Requirement | Result |
|---|---|
| New registration refused; ONE decision (the lever cannot reopen it; `internal` now honoured; projection = provisioning) | **PASS** R1–R6 |
| Hidden from discovery and matching, both directions; open side still sees and matches | **PASS** D1–D6 |
| Chat, calls, game invitations and date writes refused for the affected person **and** the counterparty | **PASS** I1–I10 |
| Counterparty told only the CR-050 neutral `unavailable` — no jurisdiction, no reason | **PASS** I11 (gateway: `cannot_send`, `call_unavailable`, header `unavailable`) |
| Not a restriction: no account restriction, no SF-09; rule 63 untouched | **PASS** I12, I13 |
| Active call ended (`unavailable`, unattributed, key destroyed) | **PASS** T1 |
| Unfinished game abandoned (never completed, no Keep Talking) | **PASS** T2 |
| Pending invitation withdrawn | **PASS** T3 |
| Confirmed date preserved, and a check-in can still be set on it | **PASS** T4, S8 |
| Suspension audited with its effects (counts only) | **PASS** T5 |
| Block, report, safety resources, check-in, trusted share, Help, appeals, data rights, account access available | **PASS** S1–S9 |
| History and evidence preserved — nothing deleted | **PASS** H1–H4 |
| Reopening needs a stated reason; restores capability only; nothing ended, abandoned or withdrawn returns | **PASS** O1–O11 |

**Results:** suite 480 **65/65** locally and **65/65 hosted** (rolled back; CA-ON still `dev`).
`tests/hosted/kill_switch_e2e.py` **32/32** through the deployed functions with real Auth: US-TX (no other DEV account —
checked first) suspended, the suspended caller refused `jurisdiction_unavailable` on send, feed, profile edit, call and
date plan; history, connections, Help, a data-rights case, safety resources, report all answer; no restriction shown;
the Ontario counterparty refused neutrally; reopening without a reason refused, with a reason accepted; **US-TX restored
to `dev` in `finally` and verified.**

**Not covered and stated:** the client has no dedicated "not available in your region" screen. A suspended person's
refused action shows the generic refusal; SF-09 is never shown (Flutter test). A dedicated surface needs approved copy in
both locales, so it was **not** authored.

## Specifications and decision inputs

* `M11E-Beta-Environment-Spec.md` — the environment specification (separate project, Canadian region, switches OFF,
  secrets, client build target, operators, admin, logs, kill switch pending CR-055), the **backup/restore runbook** (7-day
  PITR verified by a marker-row restore into a separate target; erasure re-run after a restore) and the
  **incident-response draft** (roles; the Privacy Officer decides notification; counsel states the law).
* `M11E-Provider-Readiness.md` — Supabase, FCM, LiveKit, Google Places, trusted-contact delivery, operator SSO (with its
  requirements), age signals, Crashlytics/Analytics: DEV status, contract, residency, keyless design, rollback, open
  decisions. No vendor chosen; no cost assumed.

## CR-049 preconditions — actual status

| # | Status |
|---|---|
| P1 CR-047 enforcement in the beta env | Proven on DEV; no beta env |
| P2 C16 periods | 0 of 28 — with counsel |
| P3 Privacy assessment / Law 25 PIA | Not started — privacy leadership |
| P4 L1 per beta jurisdiction | Not started — counsel |
| P5 Notice, terms, data-rights flows | No notice or terms; flows built and **disabled** |
| P6 Supabase DPA, C17 current | DPA outstanding; C17 X1–X17 current |
| P7 fr-CA review | **Satisfied for the closed beta by product-owner editorial approval (amended)** — specialist checks separate |
| P8 Named on-call Safety Lead, support | Unassigned |
| P9 Operator SSO + hosting | Not built; requirements written |
| (§3.6) Kill switch | **Built and drilled on DEV (CR-055)**; to be re-drilled in the beta env |

## Verification (CR-055 round)

| Suite | Passed | Failed | Not executed |
|---|---|---|---|
| Local SQL, 98 migrations, all 48 suites | 48 | 0 | — |
| Suite 480 hosted (rolled back) | 65 | 0 | — |
| `kill_switch_e2e.py` (gateway, real Auth) | 32 | 0 | — |
| Hosted authorization (`authorization.sh`, via the pooler) | 19 | 0 | — |
| Restriction (`restriction_e2e.py`) | 34 | 0 | — |
| Messaging (`chat_e2e.py`) | 123 | 0 | — |
| Calling (`calls_e2e.py`, DEV LiveKit up for the run, then **down**) | 128 | 0 | — |
| Discovery → match (`new_user_match_e2e.py`) | 64 | 0 | — |
| Games (`e2e_game_session.sh`) | 83 | 0 | — |
| Dates (`dates_e2e.py`) | 65 | 0 | — |
| Safety: connection/block/report 67 · safety resources 14 · date safety/check-in 45 | 126 | 0 | — |
| Support (`support_e2e.py`; its 2 helper lines are the known US-NY no-policy setup, not suite checks) | 36 | 0 | — |
| Deno | 95 | 0 | — |
| Flutter (incl. `jurisdiction_unavailable` never raises SF-09) | 671 | 0 | — |
| CI gates: migration lint, logging, schema qualification, flags, safety-never-paywalled, fr-review, notification payload, firebase allowlist, harness integrity | 9 | **1** | — |

* **CI `calling_privacy.sh` FAILS — pre-existing, not CR-055.** It refuses the vendor name in migrations 0090–0092 (the
  M11-B privacy inventory names the provider as a data-holding processor). It has failed since 0090 was added and was
  NOT among the "CI gates 6/6" reported at the M11-B, M11-C and first M11-E checkpoints — that omission is corrected here. Fixing it needs a decision: either the inventory stops
  naming the vendor, or the gate scopes the rule to domain functions. **Not changed here.**
* **Legacy `e2e_matching.sh` (M6) FAILS 3 of its steps on today's DEV — a harness isolation defect, not CR-055.** It
  counts every live match in the database (expects 1; DEV holds 260) and expects its fixture in a 20-candidate feed that
  now holds other synthetic people. Its isolated successor `new_user_match_e2e.py` passes 64/64. Its seeder's Auth lookup
  only read page one of a paged listing (DEV has 1,051 accounts); that harness defect was fixed (`tests/e2e/seed.sh`,
  documented in the file). The harness's assertions were **not** changed.
* 71 Edge Functions redeployed to `ca-central-1` (each bundles `domain.ts`). The deploy command was issued twice by
  mistake; the second run only advanced version numbers.
* DEV state after the run: all 64 jurisdictions `dev`; CA-ON and US-TX policies unchanged; DEV LiveKit down; seven
  M11-B switches OFF.

## Earlier verification (first M11-E round)


Flutter **671** passing (18 new), analyze = the 2 known infos · local SQL (96 migrations) all suites pass · hosted 480
**10/10** · CI gates 6/6. Irreversible operations: none.

## Close (2026-11-20) — CR-055 frozen; the two pre-existing failures resolved; SY-12

**Verdict (CHANGES):** CR-055 **APPROVED / PASS / FROZEN**. Decisions: (2) narrow `calling_privacy.sh` to the
calling-domain code and keep the provider's name in the privacy inventory; (3) retire `e2e_matching.sh` once its
replacement covers the M6 requirements and stays in CI; (4) a dedicated bilingual region-unavailable screen before beta.
Close M11-E engineering when everything passes; M11-E stays OPEN.

**`calling_privacy.sh` narrowed — and proven to still fail.** In SQL the vendor name may never appear in **code**
(literals are removed before searching, in every migration, calling functions included). Inside a string literal it is
allowed **only** where that exact literal in that exact file is listed in `REGISTER_LITERALS` with its reason: the C17
row X11 (0090) and the deletion planner's provider-side blocker (0091, 0092). **Why the name is permitted there:** a
privacy register must name the processor that holds call data — that is disclosure to counsel and to the person, not a
dependency; removing it would make the register wrong. A stale entry fails; TypeScript is unchanged.
`tests/ci/calling_privacy_selftest.sh` runs the gate on a copy of the tree: clean copy **passes**; **10/10 injected
violations FAIL it** (vendor in SQL code of a calling function · in an unlisted literal · a listed literal copied to
another file · a stale allowance · in an Edge Function · an egress API · a transcription API in the client · the grant
allowing recording · a mint outside the grant helper · a client credential). Both run in CI (`verify.yml`).

**`e2e_matching.sh` retired** (moved to `tests/retired/hosted/`, unedited, with the coverage map in
`tests/retired/README.md`). `new_user_match_e2e.py` gained the M6 requirements it lacked, **scoped to its own pair**:
no match row after one like · exactly one canonical row · one shared match id · each sees the other by name · not a
connection · one pair ceiling · audited once with its policy · **same transaction (xmin)** · ledger refuses an update ·
repeats inert (same id, no second audit row) · client cannot insert a match (with a positive control). Hosted
**80/80**. `tests/ci/matching_coverage.sh` (in CI) fails if any of those checks disappears or the retired runner returns
— proven by removing one check (FAIL) and restoring it (PASS). The hosted suite itself needs DEV, so it runs at each
checkpoint, not in automated CI; that is stated, not implied. The Dart test stays for the LOCAL stack, where its counts
are valid.

**SY-12 "Not available where you are right now"** (`lib/features/safety/region_unavailable_screen.dart`). The approved
M1/M2 surface for this exact state: **severity 2** (D-M2-24), deliberately not SF-09 — different glyph, dismissable, no
appeal (there is no decision about the person). Neutral copy: what is on hold, that conversations and history are kept,
and what still works (read conversations, block and report, safety resources, Help, appeals, data rights); never why,
never "restricted"/"suspended"/legal detail. Routes: **Help & support**, **Safety resources**, **Continue**. A
`ProtectedSurface`: SF-09 never stacks on it and it never stacks on Help, safety resources or the notice. Signalled on
its own channel (`jurisdictionUnavailableRefusals`), so a restriction never shows SY-12 and a suspension never shows
SF-09. **French:** six strings drafted (vous, epicene, reusing approved terms) and **UNREVIEWED** — in
`l10n/fr-review/Twinnin-frCA-region-unavailable-approval.xlsx` for product-owner **editorial** approval (the M11-D
process; M11-D not reopened). Until approved, the screen is built and tested but its French is not approved for beta.
Tests (`test/region_unavailable_test.dart`, 6): own channel in both directions · en + fr present and different · no
enforcement wording in either language · severity 2, routes, protected surface · unwired routes absent · fr-CA renders
and fits at 200 % · the shell shows SY-12 once, never SF-09, dismissable, returns on the next refusal.

**Historical CI reporting corrected.** "CI gates 6/6" at M11-B, M11-C and the first M11-E round meant
`harness_integrity`, `logging_rule`, `migration_lint`, `flags_never_decide`, `fr_review`, `schema_qualification`.
`calling_privacy` was failing then and `notification_payload`, `safety_never_paywalled`, `firebase_allowlist` were not
run; a dated correction is appended to `M11B-Checkpoint.md` and `M11C-Checkpoint.md` (their approved text unedited).

**One test correction (rule 58, documented in the file):** `kill_switch_e2e.py`'s precondition counted every US-TX
account, so it refused to run a second time because of its OWN earlier synthetic account. It now excludes only its own
`.invalid` accounts and additionally requires nothing in flight in US-TX.

### Final verification (2026-11-20)

| Suite | Passed | Failed | Not executed |
|---|---|---|---|
| **All 13 CI gates** (`tests/ci`): calling_privacy · calling_privacy_selftest (clean + 10 injected) · firebase_allowlist · flags_never_decide · fr_review · harness_integrity (18) · logging_rule · matching_coverage · migration_lint · notification_payload · safety_never_paywalled · schema_qualification · rollback/recovery (container) | 13 | 0 | — |
| Local SQL, 98 migrations, 48 suites | 48 | 0 | — |
| Flutter (incl. SY-12, 6 new) | 677 | 0 | — |
| Deno | 95 | 0 | — |
| Hosted `new_user_match_e2e.py` (with M6 parity) | 80 | 0 | — |
| Hosted `kill_switch_e2e.py` (rerun) | 33 | 0 | — |
| Hosted regressions of the CR-055 round (server unchanged since): authorization 19 · restriction 34 · chat 123 · calling 128 · games 83 · dates 65 · safety 126 · support 36 · suite 480 65 | all | 0 | — |
| Physical device / iOS / any beta or production activity | — | — | **NOT EXECUTED** (by design / M11-F carry) |

`flutter analyze`: the 2 known infos. DEV afterwards: all jurisdictions `dev`; DEV LiveKit down; seven M11-B switches OFF;
no production credential, integration or environment touched.

### Status

**M11-E ENGINEERING COMPLETE (2026-11-20).** **M11-E stays OPEN** for: CR-049 P1–P6, P8, P9 · provider readiness
(contracts, residency, keyless production designs — none activated) · beta-environment verification (PITR restore drill,
the kill switch re-drilled in the beta env) · editorial approval of the six SY-12 French strings. Next: the M11-F
remaining security/QA scope review (`M11F-Remaining-Scope-Check.md`) — **not** M11-G.

## Monetization direction recorded (product owner, 2026-11-20)

Twinnin will launch commercially with **one monthly subscription** and **optional paid Profile Boosts**. Recorded as an
**approved monetization direction for a separate milestone after M11 readiness work**. Previously proposed prices remain
**UNAPPROVED** until explicitly confirmed. No billing integration, no SKU, no store product and no change to M11's scope;
the pricing/packaging gate is still not opened, and safety, eligibility and protected capabilities are never sold (M10-A).

## Decisions needed

1. Approve the M11-E close (engineering complete; M11-E open for CR-049, provider readiness, beta-env verification)?
2. The six SY-12 French strings: approve, or correct, in `Twinnin-frCA-region-unavailable-approval.xlsx`?
3. The M11-F remaining scope review (`M11F-Remaining-Scope-Check.md`): which DEV items to authorize?

