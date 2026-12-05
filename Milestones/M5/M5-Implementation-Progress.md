# M5 — Implementation Progress

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.0 | **IN PROGRESS — not an exit report** | 2026-10-15 | Product owner / Engineering |

Structured as the **fifteen M5 exit deliverables** you specified, so this document becomes
the exit report rather than being replaced by one. Each item says what exists, what is
verified, and what remains.

> **M5 is not complete and is not being presented as complete.** Roughly the first half of
> the approved build order is implemented and verified. Items 1–5, 7 and part of 8 of the
> build order are done; 6, 9–12 are not.

**Code lives in `Implementation/`.** It is not yet a git repository and no cloud project
exists.

---

## 1. Architecture actually implemented versus planned

| Planned (M5-Final-Architecture §7) | Status |
|---|---|
| 1. Repository, CI verify stage, Firebase allowlist, migration tooling | **Done** — CI defined, three gate scripts written and passing |
| 2. Domain-layer skeleton: auth middleware, error contract, deployment path | **Done** — `_shared/domain.ts` |
| 3. Jurisdiction policy tables, resolver, per-pair intersection, version stamping, cache invalidation | **Done and verified** |
| 4. Audit ledger, transactional write path, append-only enforcement | **Done and verified** |
| 5. Identity, profile, `verification_state`, endpoint-level enforcement, retention job | **Done and verified** |
| 6. Age-assurance abstraction with stub and non-biometric path | **Abstraction done**; one endpoint done; flow incomplete |
| 7. Three conversation scopes; date plan options + votes | **Done** (schema and confirmation logic) |
| 8. First location migration | **Done and verified** (cells, bands, no history) |
| 9. Release-state machinery and jurisdiction register | **Done and verified** |
| 10. Backup, PITR, recovery test | **Not started** — needs a provisioned environment |
| 11. Observability: segmented metrics, conversion guardrails, latency by country | **Not started** |
| 12. Written threat model; escalation timing-leak tests | **Not started** |

**Five deviations from plan**, all deliberate and all listed in §13. The one worth naming
here: **PostGIS is not enabled.** The approved minimization model means no persistent exact
user coordinate exists, so there is no user geometry to index. PostGIS moves to M9 for
venue search, if it is needed at all. The TDD anticipated it at M5; minimization removed
the need.

---

## 2. Schema and migration inventory

Nine forward-only migrations, applied in order. **All nine verified against PostgreSQL 15.**

| # | Migration | Contents |
|---|---|---|
| 0001 | `foundation` | Schemas `app`/`audit`/`policy`; enums; `current_user_id()`; append-only guard; `touch_updated_at` |
| 0002 | `audit_ledger` | `audit.events`, append-only triggers, `sensitive_event_types` registry, `app.audit_write()` |
| 0003 | `jurisdiction_policy` | Registry, release state, effective-dated `versions`, age/content, AV methods, locales, retention, cache token + bump triggers, `resolve()`, `pair_ceiling()`, `assert_non_biometric_path()` |
| 0004 | `identity_profile` | `users` (incl. `verification_state`), profiles, preferences, interest taxonomy, `set_verification_state()`, `is_interactive()`, `delete_abandoned_unverified()`, RLS |
| 0005 | `location_cells` | Configurable cell configs, quantised distance bands, `user_location_cells` (no history), `set_user_location()`, `distance_band_between()` |
| 0006 | `assurance` | Consents, **result-only** results, `record_assurance_result()`, `confirm_artefact_destroyed()`, overdue-destruction view |
| 0007 | `conversations_dates` | Three immutable scopes, participants, connections, date plans, options, votes, `try_confirm_date_plan()` |
| 0008 | `release_machinery` | Ten named gates, per-jurisdiction gate status, `set_release_state()`, **64 jurisdiction identifiers seeded** |
| 0009 | `policy_rls` | RLS on the policy schema; the single `jurisdiction_names` onboarding view |

**Migration 0009 exists because a test failed.** `tests/sql/010` asserted RLS on every
`app` and `policy` table; the policy tables had their grants revoked but RLS was never
enabled. Revoked grants were sufficient *that day* and are the wrong thing to rely on — a
later migration adding a reporting grant would have silently exposed the jurisdiction
matrix. Fixed forward, as a new migration rather than an edit.

**Tables: 24. Enums: 8. Domain functions: 14. Triggers: 11.**

---

## 3. API and domain boundary

`supabase/functions/_shared/domain.ts`.

| Element | Behaviour |
|---|---|
| `serviceClient()` | Service role. The only writer of authoritative state. Never built from request input |
| `callerClient(jwt)` | Establishes identity **only** |
| `authenticate()` | Identity from the JWT; **state from the authoritative row.** A client never tells us its own verification state |
| `requireInteractive()` | Rule 14. Gating is **opt-out by explicit flag**, never by omission — a handler that forgets is gated, not open |
| `resolvePolicy()` | Cached 30 s, invalidated by the policy version token; **fails closed** |
| `pairCeiling()` | Delegates to the database so the stricter-of rule exists once |
| `serve()` | Wraps every handler: region assertion → authenticate → gate → handle → scrubbed log |
| `assertRegionPinned()` | D-M5-06. **Refuses to serve** from an unexpected region rather than running in the wrong country |

Endpoint implemented: **`assurance-start`** — one of the few an unverified user may call,
and it demonstrates consent-before-capture (rule 12).

**Discovery is deliberately absent.** It is M6 scope, and building it now would be working
ahead of the active milestone (rule 1).

---

## 4. RLS policy inventory

RLS is enabled on **every** table in `app`, `policy` and `audit`. It is defence in depth
and never the sole control over an authoritative mutation (rule 42).

| Table | Client access | Policies |
|---|---|---|
| `app.users` | **SELECT own only** | 1 — no INSERT/UPDATE/DELETE policy, and no write grant |
| `app.profiles` | select/insert/update own | 3 |
| `app.profile_preferences` | select/insert/update own | 3 |
| `app.profile_interests` | select/insert/delete own | 3 |
| `app.interest_tags` | SELECT active | 1 |
| `app.user_location_cells` | **SELECT own only** | 1 |
| `app.distance_bands` | SELECT | 1 |
| `app.location_cell_configs` | **none** — resolution is attack-relevant | 0 |
| `app.assurance_consents` | SELECT own | 1 |
| `app.assurance_results` | SELECT own, **column-restricted** | 1 |
| `app.conversations` / `participants` | SELECT if participant | 2 |
| `app.connections` | SELECT if party | 1 |
| `app.date_plans` / `options` | SELECT if participant | 2 |
| `app.date_plan_option_votes` | select/insert/delete own, **and only while the plan is open and the voter is verified** | 3 |
| `policy.*` (10 tables) | **none** | 0 |
| `policy.jurisdiction_names` (view) | SELECT — onboarding only, codes and names | — |
| `audit.events` | **none, RLS on, zero policies** | 0 |

**Direct client writes exist for exactly four tables** — profiles, preferences, interests,
votes — where the rule genuinely is pure ownership. Everything else goes through the
domain layer.

---

## 5. Transactional audit implementation

**The guarantee is structural, not procedural.** Each sensitive event is written by a
composite function that performs the state change and the audit write in one function
body, so they share a transaction by construction. A caller cannot make the change
without the audit row.

- `audit.events` — append-only, enforced by `BEFORE UPDATE` and `BEFORE DELETE` triggers,
  **and the triggers are tested firing**, not merely existing.
- 12 registered sensitive event types, each with a recorded rationale.
- Operator-initiated sensitive events **require a reason** or the write is refused.
- Every audit row can carry `policy_id` and `policy_version` (FDD E4).

**Corrected during implementation:** my first version tried to detect whether the caller
had opened an explicit transaction. That check was meaningless — in PostgreSQL every
statement already runs in a transaction, so it was always true. It was removed and
replaced with the structural guarantee above, plus a test that induces an audit failure
and asserts the state change rolled back with it. **That test passes.**

---

## 6. Jurisdiction policy and version implementation

| Requirement | Implementation | Verified |
|---|---|---|
| Effective-dated versions, not overwrites | `policy.versions` with `effective_from`/`effective_to`; partial unique index allows exactly one in force | ✓ |
| Single resolver | `policy.resolve()`; no other reader | ✓ |
| Fails closed | Raises on no policy in force | ✓ |
| Returns its version | `policy.resolved` carries `policy_version` | ✓ |
| Version persisted on decisions | `users.verification_policy_version`, consents, results, audit rows; **schema constraint** forbids a verified user without one | ✓ |
| Stricter-of-two per pair | `policy.pair_ceiling()`, returns **both** versions | ✓ symmetric, and the accepted level cannot raise the ceiling |
| Cache invalidation | `policy.cache_token` + statement triggers on all six policy tables; client-side TTL 30 s, token checked before trusting a cached entry | ✓ |
| Non-biometric path (M0 C4) | `assert_non_biometric_path()` + a TS-side check per request | ✓ |
| Ten gates + named approver for `public` | Schema constraint **and** function check | ✓ |

---

## 7. Location minimization implementation

| Decision | Implementation |
|---|---|
| D-M5-07 modified — **configurable** resolution | `app.location_cell_configs`, one active row, ~3 km seeded as `initial-test-3km`. Resolution is a data value; no schema or business rule assumes 3 km |
| D-M5-07 — **never expose raw cell identifiers** | No policy grants another user's row; `distance_band_between()` returns an i18n **band key** only |
| D-M5-07 — validate before M6 exit | `validated_at` / `validation_note` columns exist, **null**, with the requirement recorded. An unvalidated config is dev-only |
| D-M5-08 — **no history** | One row per user, replaced on update. No history table, and **no audit of ordinary movement** — an audit trail of position changes would reconstruct exactly the history the decision removes |
| Minimization | `quantise_to_cell()` is the only place a precise coordinate is handled, as a transient argument, discarded in the same statement |
| Quantised bands | `bands_lower_quantised` constraint; bands computed from the **cell**, never from a precise distance |

**Verified by test:** bands return keys not figures; unknown returns null rather than a
guess; no coordinate column exists; a user who moves from Toronto to Montreal still has
exactly one row.

`rederive_location_cells()` deliberately **raises**: cells cannot be re-derived after a
resolution change because no precise coordinate is retained. Stated in code so nobody
looks for a backfill that cannot exist.

---

## 8. Assurance abstraction

`_shared/assurance.ts`. **No vendor selected** (M0 C3).

- `AssuranceProvider` interface: `start`, `outcome`, `requestDestruction`.
- `NON_BIOMETRIC_METHODS` set; `assertNonBiometricPathAvailable()` checked **per request**,
  because the permitted set is data and can change.
- `StubProvider` for dev and staging, deterministic by `providerRef` tail so tests can
  reach each outcome branch.
- **`provider()` throws in production.** A silent fallback to the stub in production would
  verify everyone — the worst available failure.
- The outcome type deliberately carries **no** age estimate, confidence score, image,
  template or liveness capture.

**Remaining:** the callback/polling endpoint, destruction scheduling job, and the consent
withdrawal path.

---

## 9. Logging and observability controls

**The logging rule is enforced in code, not documentation** — `_shared/log.ts`.

- Deny-by-default on field **names** (11 pattern families covering every category you
  listed) plus **value-shape** checks for JWTs, platform keys, bearer tokens, PEM blocks,
  credential-bearing URLs and coordinate pairs.
- Free text is bounded at 200 characters: logs carry ids, not prose.
- **Dev throws; production drops and annotates** with `logging_rule_dropped`, so a
  violation is visible rather than silent — losing a diagnostic line beats losing the
  request.
- `logError()` records a code and type, **never a thrown message**, which can contain a
  row value or a provider payload.
- **12 unit tests, all passing**, one per prohibited category.
- `tests/ci/logging_rule.sh` statically blocks the three ways around the scrubber: direct
  `console.*`, spreading or stringifying an object into a log call, and logging a raw
  error.

This is load-bearing rather than hygienic **because platform logs are stored outside
Canada** — a logged answer is also an international transfer of intimate personal data.

**Not started:** segmented metrics, the M0 §6.3 conversion guardrails, latency by user
country.

---

## 10. Backup and recovery design

**Designed, not implemented** — it needs a provisioned environment.

| Element | Decision |
|---|---|
| PITR | **7 days, production only** (D-M5-03). Cheapest *and* shortest deleted-data recoverability window |
| Dev | **No PITR**, free tier — per the authorization |
| Staging | No PITR; it holds no real personal data |
| **Operational vs legal retention** | **Kept distinct, as you directed.** PITR retention is an operational backup parameter and lives in platform configuration. Application and legal retention lives in `policy.retention`, per jurisdiction and data category. Nothing in the schema conflates them, and the retention job reads only the policy table |
| Assurance artefacts | **Outside this database entirely**, so destruction cannot be undone by a restore |
| Recovery test | Required in a non-production environment during M5 — **outstanding** |

---

## 11. Security and threat-model results

**Not started.** Of the five product-specific threats, the architectural three are already
addressed by construction:

| Threat | Status |
|---|---|
| 1. Client forges game state | **Closed structurally** — no client write path; verified per table by test |
| 2. Escalation answer leaked by timing | **Not yet** — M7 surface; TDD E2 mandates constant-shape responses and a test |
| 3. Location inference | **Closed** — minimization, banding, no history. Rate limiting is M6 |
| 4. Unverified user reaching gated surfaces | **Closed** — `requireInteractive` is opt-out-by-flag; `is_interactive()` tested |
| 5. Intimate content in logs/backups/crashes | **Closed for logs** (§9). Backups covered by artefact exclusion. Crashlytics not yet wired |

The **written** threat model remains a deliverable.

---

## 12. Automated test results

**Actually executed, against PostgreSQL 15 in a container, not asserted.**

| Suite | Assertions | Result |
|---|---|---|
| `010_rls_and_write_paths.sql` | 6 groups | **PASS** |
| `020_domain_invariants.sql` | 8 groups | **PASS** |
| `030_assurance_minimization.sql` | 7 groups | **PASS** |
| `log_test.ts` | 12 tests | **PASS — 12/12** |
| `deno lint` | 5 files | **PASS** |
| `deno check` | domain + function | **PASS** |
| `firebase_allowlist.sh` | — | **PASS** (no-op: no `pubspec.yaml` yet) |
| `logging_rule.sh` | 3 checks | **PASS** |
| `migration_lint.sh` | 5 checks | **PASS** |

**Three real failures were found and fixed**, which is the point of writing them:

1. **RLS missing on all ten policy tables** → migration 0009.
2. **The audit-atomicity test was broken**, not the code: a `check(false)` constraint
   cannot validate against existing ledger rows. Replaced with a trigger; the test then
   proved the rollback behaviour genuinely works.
3. **A stray fixture insert** in suite 030 violated a foreign key. Removed.

And one test was **tightened rather than loosened** when migration 0009 introduced the
`jurisdiction_names` view: instead of excusing the policy schema, the test now permits
exactly that one view **and asserts it exposes no policy value and no release state.**

**Not yet covered:** two-user E2E fixtures (M6/M7 exit criteria), negative tests driven
through PostgREST as the `authenticated` role rather than by inspecting grants, and
anything requiring a provisioned environment.

---

## 13. Deviations and change requests

**No CR is required for any of these.** Each is an implementation choice within the
approved architecture, or a consequence of an approved decision.

| # | Deviation | Reason |
|---|---|---|
| 1 | **PostGIS not enabled** | Minimization removed the need: no persistent exact user coordinate means no user geometry. Moves to M9 for venue search if needed. The TDD anticipated it at M5 |
| 2 | **Migration 0009 added** | A test found RLS missing on the policy schema. Fixed forward |
| 3 | **`policy.jurisdiction_names` view** | Onboarding needs jurisdiction names before a user row exists. Exposes codes and names only — no release state, no policy values |
| 4 | Audit atomicity is structural, not a runtime check | The runtime check I first wrote was meaningless (§5). The composite-function approach is stronger and testable |
| 5 | No audit trail of ordinary location changes | An audit of position changes would reconstruct the history D-M5-08 removes. Deliberate asymmetry, recorded here so it reads as a decision rather than an omission |
| 6 | Deno/TypeScript Edge Functions as the domain layer | Follows from your own approval wording ("Edge Function invocations explicitly pinned to Canada") |

---

## 14. Costs incurred

**Zero. Nothing has been provisioned and nothing has been purchased.**

| Item | Incurred |
|---|---|
| Cloud project | **None — not created.** Dev provisioning is authorized but needs your credentials (see the runbook) |
| Paid plan / add-ons | None |
| Age-assurance vendor | None — prohibited |
| External counsel | None yet — **this is the one that should start now** |
| Local verification | A throwaway `postgres:15` container and the `denoland/deno` image, both removed. No cost |

**Forecast unchanged:** ~US$250–400/month production-inclusive once production exists, of
which 7-day PITR is ~US$100.

---

## 15. M5 exit criteria report

| # | Criterion | Status |
|---|---|---|
| 1 | Integration environment stable; two-user fixtures in CI | **Not met** — needs the dev project and two-user fixtures |
| 2 | Domain layer demonstrably the only write path, **negative test per table** | **Met for the schema**, by assertion over grants and policies. **Not met** for request-level negative tests through PostgREST |
| 3 | Resolver passes stricter-of-two; decisions carry policy version | **Met and verified** |
| 4 | Audit append-only and transactional; induced failure aborts the change | **Met and verified** |
| 5 | Unverified accounts inert and invisible; negative test per gated endpoint | **Partially met** — `is_interactive()` verified and gating is opt-out-by-flag, but there is one endpoint so far |
| 6 | Assurance abstraction operating on the stub, non-biometric path | **Partially met** — abstraction and one endpoint done |
| 7 | No persistent exact coordinate, no location history | **Met and verified** |
| 8 | Recovery exercised from backup | **Not met** — needs an environment |
| 9 | **Counsel's biometric opinion (C3)** and retention policy (C16) populated | **Not met — not started.** The long pole |
| 10 | C17 register complete incl. log residency and subprocessors | **Not met** — findings recorded, register not written |
| 11 | Written threat model; escalation timing-leak test | **Not met** |
| 12 | No production vendor committed | **Met** — and enforced in code |

**4 of 12 fully met, 3 partially, 5 not started.**

---

## 16. What I need from you, and what happens next

**Two things only you can do:**

1. **Provision the dev project** — `M5-Dev-Provisioning-Runbook.md`. I cannot: it needs
   your credentials and billing identity.
2. **Start the counsel engagement.** It is exit criterion 9, it has 4–8 weeks of lead
   time, and it blocks M5 exit. Every week it waits is a week added to M5.

**Next on my side, in order:** complete the assurance flow (callback, destruction job,
consent withdrawal), the observability controls (§9 remainder), the written threat model
and timing-leak tests, two-user CI fixtures, and the C17 register from the verification
findings. None of those needs a provisioned environment except the last mile of testing.

**M6 will not begin until M5 is reviewed and approved.**
