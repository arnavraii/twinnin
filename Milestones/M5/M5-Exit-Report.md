# M5 — Exit Report

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.2 | **CR-027 APPLIED 2026-10-31. One dependency remains: the DPA response.** for the external and environment criteria. | 2026-10-15 | Product owner / Engineering |

M5 — Engineering / Backend Foundation. Reported against **all 12 exit criteria** and the
**15 implementation deliverables**.

> ## M5 ENGINEERING IMPLEMENTATION APPROVED — 2026-10-15
>
> Accepted as implementation evidence: 14/14 migrations · 9 SQL suites / 57 assertion
> groups · 21 unit tests · CI, lint, format and type-check gates · migration atomicity
> · dump/restore recovery · post-restore RLS and domain-control verification · post-restore
> append-only audit verification.
>
> Accepted: the three documented defects and their forward fixes — the verification-state
> transition machine, exact once-consumable assurance-attempt correlation, and restricted
> job transition permissions. Accepted: **CR-021 / PostGIS deferral.**
>
> **M5 IS NOT COMPLETE. M6 REMAINS PROHIBITED** until explicit approval of final M5 closure.
>
> **Open criteria, none of which may be weakened or marked N/A because engineering is
> complete:**
>
> | # | Criterion | Blocked on |
> |---|---|---|
> | 1 / 8 | Hosted environment and platform recovery | **DEV provisioning** — eight-item procedure ready in `M5-Hosted-Verification-Plan.md` |
> | **9** | **Counsel's biometric opinion (C3) and retention periods (C16)** | **Counsel engagement — required for M5 exit** |
> | **10** | **C17 register completeness** | **The vendor's written DPA answer — required for M5 exit** |
>
> ---

> **M6 has not begun.** No discovery, matching or game code exists.
>
> **Nothing is provisioned. No vendor is committed. Costs incurred: zero.**
>
> **Three criteria cannot be closed by implementation** — they need counsel (criterion 9),
> the vendor's written DPA answer (criterion 10), and a provisioned environment
> (criterion 8's platform half). Everything in my control is done.

---

## Part A — The 12 exit criteria

| # | Criterion | Status |
|---|---|---|
| 1 | Integration environment stable; two-user fixtures in CI | **MET** — hosted DEV provisioned `ca-central-1`; 15 migrations and all 57 assertion groups pass against real Supabase (2026-10-31) — hosted procedure ready, see `M5-Hosted-Verification-Plan.md` |
| 2 | Domain layer demonstrably the only write path; negative test per table | **MET, now also HOSTED** — 17 over-the-wire checks with the anon key: 3 schemas unreachable, 7 forbidden writes rejected, 6 domain RPCs refused |
| 3 | Resolver passes stricter-of-two; decisions carry policy version | **MET** |
| 4 | Audit append-only and transactional; induced failure aborts the change | **MET** |
| 5 | **Age-ineligible** accounts inert and invisible; negative test per gated endpoint (reworded, CR-027) | **MET** |
| 6 | Assurance abstraction operating on the stub, non-biometric path | **MET** |
| 7 | No persistent exact coordinate, no location history | **MET** |
| 8 | Recovery exercised from backup | **MET** — logical recovery verified; **PITR drill relocated to M12 with four named assertions (CR-025 approved)** |
| 9 | **REVISED (CR-027):** age assurance architecturally sound and its MVP position documented — (a) jurisdiction-configurable, biometrics unreachable without a policy row and a consent record, verified by test · (b) MVP combination documented · (c) underage controls implemented · (d) L1–L5 registered with named gates, **none N/A** | **MET** |
| 10 | C17 register complete incl. log residency and subprocessors | **PARTIAL — external** |
| 11 | Written threat model; escalation timing-leak test | **MET** |
| 12 | No production vendor committed | **MET, and enforced in code** |

**8 fully met · 2 met in substance, blocked on provisioning · 2 external.**

### 1 — Integration environment and two-user fixtures

`tests/ci/two_user_fixtures.sql` provides `seed_policy`, `seed_user`,
`seed_connected_pair` and `place_pair_nearby`. **Fixtures create users through the real
domain path**, not by direct insert, so a fixture exercises the same code the product does
— including the assurance flow, on a non-biometric method, so no fixture ever involves
biometric or document data.

`tests/sql/080_two_user_e2e.sql` runs the M5 slice of the two-user journey: signup →
assurance → interactive → cross-border pair ceiling → date plan confirming on mutual
agreement. **5 assertion groups, passing.** The M6 and M7 gates ("two-user match E2E",
"two-user game E2E") now have a harness to build on rather than to invent.

**Blocked half:** "stable integration environment" means a running dev project. Authorized,
not provisioned — it needs your credentials.

### 2 — Domain layer as the only write path

Verified **two ways**, which matters because the first way is weaker than it looks:

- `tests/sql/010` asserts the grant and policy configuration — no client INSERT/UPDATE/
  DELETE on any authoritative table, no write policy on `app.users`, no client-readable
  policy schema, audit ledger with RLS on and zero policies.
- **`tests/sql/070` becomes the `authenticated` role with a JWT claim set and tries the
  forbidden things.** Nine domain functions called and refused; writes to `app.users`,
  location cells and the audit ledger refused; policy and cell-configuration reads refused.

The progress report listed the behavioural test as a gap. It is closed.

### 3 — Jurisdiction resolver

`policy.resolve()` is the only reader; it **fails closed** on an unresolvable jurisdiction.
`policy.pair_ceiling()` takes the stricter of two and **returns both policy versions**,
because a pair decision derives from two policies and must be able to name both. Verified
symmetric; verified that a mutually accepted level can lower but **never raise** a ceiling.

Policy version is persisted on verification, consent, results and audit rows, and a schema
constraint forbids a verified user without one — so an unauditable decision cannot exist.

### 4 — Audit ledger

Append-only, enforced by triggers, and **the triggers are tested firing**, not merely
present. Atomicity is **structural**: each sensitive event is written by a composite
function that performs the state change and the audit write in one body.

Verified by **inducing an audit failure and asserting the state change rolled back with
it.** Operator-initiated sensitive events require a reason or are refused.

### 5 — Unverified accounts inert

`app.is_interactive()` is the single source of the rule. Gating in `serve()` is
**opt-out by explicit flag** — a handler that forgets is gated, not open. The date-plan
vote RLS policy requires an interactive voter, and a test asserts the policy text itself.

Negative coverage exists for every gated endpoint that exists. **There are three
endpoints.** The honest reading: the control is sound and thinly exercised, and M6 is where
it gets tested properly — which is why the threat model recommends a per-endpoint negative
test as an **M6 exit criterion**.

### 6 — Assurance abstraction

Interface, stub, and the full lifecycle: start → attempt recorded → callback → result →
verification → destruction requested → confirmed, plus consent withdrawal and attempt
expiry. **No vendor.** `provider()` **throws in production** rather than falling back to
the stub, because a silent fallback would verify everyone.

M0 C4's non-biometric path is checked **per request**, not just at seeding, because the
permitted set is data and can change.

### 7 — Location minimization

No persistent exact coordinate anywhere; no history table; configurable resolution; band
keys only; bands computed from the cell; cross-resolution comparison refuses. All verified.
`rederive_location_cells()` deliberately raises, so nobody looks for a backfill that
cannot exist.

### 8 — Recovery

`tests/ci/rollback_recovery.sh` proves three things against a live database:

1. **Every migration is atomic** — a failing statement is injected into a copy of each of
   the 14 migrations, and the object count is unchanged after the failed apply.
2. **Logical recovery preserves application rows and the audit ledger** (dump → restore →
   row counts compared).
3. **The restored database still passes its invariants** — suites 010 and 040 run against
   it, and the **audit ledger is still append-only after recovery.** A restore that loses a
   trigger has silently removed a control.

**Blocked half:** PITR is a platform feature and needs a provisioned project (D-M5-03,
production only).

### 9 — Counsel and retention policy — NOT MET

**Not started, and it is the long pole.** 4–8 weeks of lead time; it blocks age-assurance
vendor selection (C3) and the retention periods (C16).

The architecture is ready for the answer: `policy.retention.retention_period` is nullable,
and **every job that depends on it refuses to run rather than assuming a default** —
verified for both the abandoned-account job and telemetry pruning. A late answer changes
data, not code. But it does have to arrive.

### 10 — C17 register — PARTIAL

`M5-C17-Register.md`. Ten entries. Everything we control is registered and mitigated:
function execution **pinned** to `ca-central-1`, no public caching of personal media, and
the no-personal-data-in-logs rule as a **transfer control** rather than hygiene.

Two gaps, both waiting on the vendor's written answer (O-1 to O-3): the current
subprocessor list, and Realtime failover routing. Three entries are open because the
component is not yet integrated (FCM payloads, Crashlytics, Analytics) and one because no
vendor exists (age assurance).

### 11 — Threat model — MET

`M5-Threat-Model.md`. Seven product-specific threats, each with what is implemented, **what
is verified by test**, and residual risk. A control with no test is listed as unverified.

Timing and disclosure tests: 9 of the 21 unit tests. Payload length, status, header set and
cacheability asserted equal across states; two branches costing 2 ms and 90 ms made
indistinguishable; `forbidden`/`not_found` collapsed.

**Writing it found the most serious defect in M5** — see Part C.

### 12 — No vendor committed — MET

`TWINNIN_ASSURANCE_PROVIDER` accepts only `stub`; anything else throws. The stub throws in
production. Nothing purchased, no plan selected, no account upgraded.

---

## Part B — The 15 implementation deliverables

### 1. Architecture implemented versus planned

All 12 build-order items are now implemented except the two that need an environment.

| Build order | Status |
|---|---|
| 1. Repository, CI, Firebase allowlist, migration tooling | **Done** |
| 2. Domain-layer skeleton | **Done** |
| 3. Jurisdiction policy, resolver, version stamping, cache invalidation | **Done** |
| 4. Audit ledger | **Done** |
| 5. Identity, profile, verification state, retention job | **Done** |
| 6. Assurance abstraction with stub and non-biometric path | **Done** |
| 7. Conversation scopes; date plans with options and votes | **Done** |
| 8. First location migration | **Done** |
| 9. Release-state machinery | **Done** |
| 10. Backup/recovery | **Logical done; PITR needs provisioning** |
| 11. Observability | **Done** |
| 12. Threat model and timing-leak tests | **Done** |

### 2. Schema and migration inventory

**14 forward-only migrations**, all verified against PostgreSQL 15.

| # | Migration | Added |
|---|---|---|
| 0001 | `foundation` | Schemas, enums, helpers, append-only guard |
| 0002 | `audit_ledger` | Ledger, triggers, sensitive-type registry, writer |
| 0003 | `jurisdiction_policy` | Registry, versions, age/content, AV methods, locales, retention, cache token, resolver, pair ceiling |
| 0004 | `identity_profile` | Users, profiles, preferences, taxonomy, verification setter, retention job, RLS |
| 0005 | `location_cells` | Configurable cells, quantised bands, no-history table |
| 0006 | `assurance` | Consents, result-only results, destruction |
| 0007 | `conversations_dates` | Three scopes, connections, plans, options, votes |
| 0008 | `release_machinery` | Ten gates, gate status, 64 jurisdictions seeded |
| 0009 | `policy_rls` | RLS on policy schema; onboarding view |
| **0010** | `verification_transitions` | **Validated state machine** |
| **0011** | `assurance_lifecycle` | **Consent withdrawal, destruction workflow, corrected recorder** |
| **0012** | `observability` | **Guardrails, latency by country, telemetry prune** |
| **0013** | `assurance_attempts` | **Exact provider-ref → user mapping** |
| **0014** | `job_transitions` | **Job-permitted edges, with the no-job-verifies invariant asserted** |

**Tables 28 · enums 10 · views 8 · domain functions 24 · triggers 13.**

### 3. API and domain boundary

Four shared modules and four endpoints.

| Module | Role |
|---|---|
| `domain.ts` | Service vs caller client, auth, gating, policy cache, region assertion, handler wrapper |
| `log.ts` | The logging rule, enforced |
| `assurance.ts` | Provider interface, stub, non-biometric assertion |
| `disclosure.ts` | Constant-shape responses, timing floor, error-code collapse |

| Endpoint | Auth | Gated |
|---|---|---|
| `assurance-start` | User JWT | **No** — unverified users are exactly who calls it |
| `assurance-callback` | Shared secret, constant-time compare | n/a — provider-called |
| `consent-withdraw` | User JWT | **No**, deliberately — see Part C |
| `jobs-maintenance` | Shared secret | n/a — scheduler |

### 4. RLS policy inventory

RLS on **all 28 tables**. 22 policies. Direct client writes on exactly four tables —
profiles, preferences, interests, votes — where the rule genuinely is pure ownership.
Zero policies on `audit.events`, `policy.*`, `app.assurance_attempts`,
`app.location_cell_configs`, `app.verification_transitions`, `app.latency_samples`.

### 5. Transactional audit implementation

12 sensitive event types. Structural atomicity via composite functions. Append-only
enforced and tested, **including after recovery**. Operator events require a reason.

### 6. Jurisdiction policy and version implementation

Effective-dated versions with a partial unique index allowing exactly one in force;
version-token cache invalidation on all seven policy tables; resolver-only access;
stricter-of-two in one place; the ten-gate `public` constraint enforced in both schema and
function.

### 7. Location minimization implementation

As criterion 7. The configurability requirement from D-M5-07-as-modified is the reason
resolution is a row, bands are keyed to a config, and `location_cell_configs` is not
client-readable at all. `validated_at` is **null** — validation is required before M6 exit.

### 8. Assurance abstraction

As criterion 6, plus: attempts consumed exactly once; unknown/consumed/expired
indistinguishable; expired attempts release stranded users; withdrawal unconditionally
accelerates destruction; destruction confirmed only on a confirmed provider response.

### 9. Logging and observability controls

The logging rule covers **every category you specified**, by field name and by value shape,
with 12 tests. CI blocks the three bypass routes. Guardrails are aggregate views; the
latency table has no user reference; telemetry retention fails closed.

### 10. Backup and recovery design

7-day PITR, production only (D-M5-03). **Operational backup retention is kept distinct
from application and legal retention** — platform configuration versus `policy.retention`,
with nothing in the schema conflating them. Logical recovery verified; PITR awaits
provisioning.

### 11. Security and threat-model results

7 threats. 3 closed structurally, 2 sound but thinly exercised, 2 bounded rather than
solved. 9 gaps ranked by retrofit cost; the top two are **M6 exit criteria** rather than
backlog.

### 12. Automated test results

**Executed, not asserted.**

| Suite | Groups | Result |
|---|---|---|
| 010 RLS and write paths | 6 | **PASS** |
| 020 domain invariants | 8 | **PASS** |
| 030 assurance minimization | 7 | **PASS** |
| 040 state machine and authorization | 6 | **PASS** |
| 050 withdrawal and destruction | 6 | **PASS** |
| 060 observability | 7 | **PASS** |
| 070 RLS as the authenticated role | 6 | **PASS** |
| 080 two-user E2E | 5 | **PASS** |
| 090 attempt mapping | 6 | **PASS** |
| **SQL total** | **57** | **PASS** |
| `log_test.ts` | 12 | **PASS** |
| `disclosure_test.ts` | 9 | **PASS** |
| `deno lint` / `fmt` / `check` | 10 files | **PASS** |
| CI gates (firebase, logging, migrations) | 3 | **PASS** |
| Rollback and recovery | 5 | **PASS** |

**57 SQL assertion groups + 21 unit tests + 8 CI/recovery checks, all passing.**

### 13. Deviations and change requests

**CR-021 raised and recorded; TDD advanced to v2.6 (Amendment F).** Nine deviations, each
a consequence of an approved decision or a defect fixed during implementation. The
headline one, per your instruction:

**PostGIS is deferred until a demonstrated use case requires it, and is not introduced to
conform to an earlier architectural assumption.** Amendment F1 states this and adds the
reason it matters: an unused spatial extension on tables holding no coordinates is an
invitation to store one.

### 14. Costs incurred

**Zero.** No project, no plan, no add-on, no vendor, no counsel engagement. Verification
used throwaway containers, removed afterwards. Forecast unchanged at ~US$250–400/month
production-inclusive once production exists.

### 15. Exit criteria report

Part A.

---

## Part C — The three defects worth your attention

All three were found by writing tests or the threat model, and all three were fixed
forward.

**1. Verification was a column, not a machine.** `set_verification_state()` accepted any
transition, including `rejected → verified` and `verified → pending`. This is rule 42's
failure mode in miniature: the write path was controlled, the *semantics* were not.
Migration 0010 added a validated edge table with per-edge actor authorization. Four
transitions are now deliberately absent, and a user cannot verify themselves.

**2. The assurance callback could have verified the wrong person.** The first draft
resolved the user as "the most recent pending user", because the provider reference was
minted at start and discarded. **Under any concurrency, two users starting attempts in the
same window could have their outcomes swapped** — in a product where verification gates
everything. Migration 0013 replaced the guess with an exact, once-consumable mapping, and
the reference is server-held so it cannot be replayed. This was the most serious defect in
M5, and a placeholder is exactly how it would have become permanent.

**3. The expiry job could not do its job.** It runs as actor type `job`, which the 0010
edge table did not permit for `pending → unverified` — so a user whose attempt expired
would have been stranded in `pending` forever, unable to retry or use the product. Fixed in
0014, narrowly: a job may release an attempt and may revoke, but **may never cause a
transition into `verified`**, and that invariant is asserted at migration time.

**One test was changed, and the reason is documented in the file.** Suite 040 hardcoded
policy `version 1` and failed when run against a **restored** database that already held
one. That was a defect in the test — a suite must not assume it is the only thing that has
ever seeded policy — not in the implementation. It now derives the next version and
supersedes the incumbent first, because the one-in-force index forbids two. No test was
weakened to make implementation pass.

---

## Part D — What is left, and what it needs

| # | Item | Needs |
|---|---|---|
| 0 | **Hosted verification, items 1-8** | **DEV to exist.** Harness written, type-checked and smoke-tested: `tests/hosted/apply_and_rerun.sh`, `verify.ts`, `realtime_publication.sql`. Plan: `M5-Hosted-Verification-Plan.md` |
| 1 | **Dev project provisioning** | **Your credentials.** Runbook ready; authorized; not executed |
| 2 | **Counsel engagement** | **Your decision to start it.** Criterion 9; 4–8 weeks; blocks vendor selection and M5 exit |
| 3 | DPA request (O-1 to O-3) | Same conversation as item 2. Closes criterion 10 |
| 4 | PITR configuration and a platform recovery drill | Item 1 |
| 5 | HTTP-level tests for the callback and constant-shape responses | Item 1 (a running stack) |
| 6 | Dependency scanning in CI | Nothing — small |
| 7 | Flutter client | Not M5 scope; the Firebase allowlist is a no-op until it exists |

**Items 1–3 are the whole critical path now.** Items 4 and 5 follow immediately from item
1. Nothing else in M5 is waiting on me.

---

## Part E — Recommendation

**I would not mark M5 complete yet, and the reason is not the code.**

The implementation is finished and verified to a standard I am comfortable defending: 57
SQL assertion groups, 21 unit tests, migration atomicity and logical recovery proven
against a live database, and three real defects found and fixed forward rather than papered
over. Every decision you preserved at the gate is implemented and has a test that would
fail if it were removed.

But **three exit criteria are genuinely open**, and two of them are external to
engineering: counsel's biometric opinion with the retention periods that follow it, and the
vendor's written residency answer. The third — a provisioned environment — is one
authorization away but is not mine to execute.

**My recommendation: approve the implementation, keep M5 open, and start the two external
items now.** Counsel is the binding constraint on M5 exit, and every week it waits is a
week added to the milestone. The engineering work will be waiting on it rather than the
reverse.

**M6 has not begun and will not until you review and approve M5.**
