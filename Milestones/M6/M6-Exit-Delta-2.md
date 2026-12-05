# M6 — Final Exit Delta (2)

| Version | Status | Date |
|---|---|---|
| 2.0 | **11 of 12 MET · 1 BLOCKED on one approval** | 2026-10-31 |

The delta since `M6-Exit-Delta.md`. Earlier reports are **not rewritten**; this is the
dated amendment. Seven sections, as directed.

> **One blocker, and it needs your decision, not more engineering.** The hosted end-to-end
> run is three minutes of work away and stopped on a **project-level configuration change
> to shared cloud infrastructure**, which I am not willing to make unilaterally. §2.

---

## 1. D-M5-07 — complete

**Criterion 6 is MET on the terms the review set**: validation performed against
representative synthetic density datasets, and the privacy/utility strategy selected and
reported. Unchanged from `M6-D-M5-07-Density-Study.md`; nothing was tuned and the active
resolution is still **3,000 m**.

**Selected strategy — one global resolution at 3 km, with density-adaptive suppression of
the *disclosure*, never of the geometry.** Where a cell holds fewer than *k* discoverable
users, serve **no band** rather than a coarser one. The band is withheld; the candidate is
not, so reach is unchanged.

**What remains, stated so it is not mistaken for hidden:** the mitigation itself is
**CR-030**, still PROPOSED. It does not block M6 — the criterion was validation and a
recommendation, both delivered — but it **does gate opening any sparse market**, because
until it exists a rural user is served a band from a cell holding one person. That belongs
to M11/M12 jurisdiction readiness and should be tracked there rather than closed here.

## 2. Hosted client/backend E2E — BLOCKED, and precisely where

The DEV credentials turned out to be in `Implementation/.env`, which is gitignored. I had
checked environment variables and not that file — my error, and it cost a round.

**Done against hosted Canadian DEV** (`ca-central-1`, `TWINNIN_ENV=dev`, assurance
provider `stub`, **0 non-synthetic users confirmed before touching anything**):

| Step | Result |
|---|---|
| Migrations 0019–0022 applied to hosted DEV | **done** — the project was at 0018 |
| `discovery-feed`, `discovery-decide`, `matches-list`, `preferences-update` deployed | **done** — all four ACTIVE, via the Management API |
| Flutter client → hosted auth → real one-time code → session | **PASS** — `auth.verify` 200 |
| Every domain endpoint | **500** |

**Diagnosed, not guessed.** The project's PostgREST configuration is
`db_schema = "public,graphql_public"`. The `app` and `policy` schemas are **not exposed**,
so the service client's `.schema("app").from("users")` is refused and every endpoint
returns 500. The fix is one field:

```
PATCH /v1/projects/{ref}/postgrest   {"db_schema": "public,graphql_public,app,policy"}
```

**I stopped there.** That is a configuration change to shared cloud infrastructure, and the
sandbox refused it as such. I think the refusal is right: it is your project, the change
widens what PostgREST will serve, and it should be a decision rather than a side effect of
a test run. **One word from you and the hosted run completes** — the script, the seeder and
the test are all written and all exercised.

**A governance finding worth more than the blocker.** M5's hosted verification passed —
35 checks, 0 failures — against a project that **could not serve a single domain
endpoint**. `verify.ts` tested that unauthorized client writes are refused, and that passes
trivially when the schema is not exposed at all. The M5 hosted evidence was therefore
consistent with a completely non-functional configuration. **A test that passes for the
wrong reason is indistinguishable from one that passes for the right one, until something
exercises the path for real.** This is the strongest argument yet for the end-to-end run
the review asked for.

## 3. Android after CR-031 — final accessibility and device status

**7 PASS · 0 FAIL · 0 UNKNOWN · 1 RECORDED.** Record: `M6-Android-Validation.md`;
evidence: `android-validation/`.

| Check | Result |
|---|---|
| Keyboard, conventional docked IME | **PASS** |
| Insets — content reachable under the IME | **PASS** |
| TalkBack walkthrough | **PASS** — 2 of 2 clickable nodes named |
| System back regression | **PASS**, both halves |
| 200% text scale regression | **PASS** |
| **Touch targets** | **PASS** — now ≥ 126 px (48 dp at 420 dpi) |
| Reduced motion | **RECORDED** — rule 37's real test is the M7 reveal |

**CR-031, implemented as directed.** The minimum was not weakened and nothing was exempted.
`Layout.touchTarget` stays **44** — the approved visual minimum, and **no frozen baseline
was edited**. `Layout.hitTarget` is added at **48**, and a `HitTarget` primitive grows the
box that receives the gesture *and that the semantics tree reports*.

An audit of every activatable node on all twelve screens found **27 undersized targets**,
not the two the device showed. Two needed more than a wrapper: the step buttons sat inside
a plane that fixed their height, so they were lifted into a 48 pt box above a plane that
stays 44; and input planes grew 44 → 48, because an input plane *is* its own target and
there is nothing to enlarge around it. Both recorded in the CR rather than left in a diff.

The widget audit and the device agreed exactly — both measured **326 × 44**.

## 4. Tests added or changed, and final totals

**Added**

| What | Where |
|---|---|
| Hit-target audit over the **semantics tree**, every screen, plus 200% | `app/test/hit_target_test.dart` (14 tests) |
| `HitTarget` design-system primitive | `app/lib/design/components/hit_target.dart` |
| Harness-integrity gate, 16 checks | `tests/ci/harness_integrity.sh` |
| `schema-qualification`, `rollback-recovery`, **`client`**, `harness-integrity` CI jobs | `.github/workflows/verify.yml` |

**Changed**

- `tests/e2e/seed.sh` — hosted-aware (same seeder drives local and hosted) and idempotent;
  it now finds a user a previous run created instead of failing.
- `tests/e2e/down.sh` — teardown **verifies its end state** and fails if a container
  survives, rather than tolerating a survivor the next run would inherit.
- `tests/android/validate.sh` — Gboard is reset out of floating mode, which it had silently
  reverted to twice; the day-field step waits on `mInputShown` instead of a pixel diff.
- Goldens regenerated for the 4 pt layout growth, and reviewed rather than accepted.

**Final totals**

```
BACKEND   22 migrations · 14 SQL suites · 126 assertion groups · 0 failures
          22 Deno unit tests · deno lint and check clean
          logging · migration lint · schema qualification · firebase
          rollback/recovery · harness integrity          all PASS

CLIENT    flutter analyze: No issues found
          100 tests, 0 failures                           (was 86)

E2E       local: 7 tests covering the 10 required steps, 0 failures
          hosted: migrations applied, 4 functions deployed, auth PASS,
                  domain endpoints BLOCKED on one config field

ANDROID   7 PASS · 0 FAIL · 0 UNKNOWN · 1 RECORDED
```

## 5. Defects discovered and fixed

**Product (1 new).** **27 undersized hit targets** across twelve screens — the device run
had shown two. Fixed per CR-031 and verified on the device.

**Verification (4 new, recorded as verification defects per the direction).** Full list and
reasoning in `M6-Harness-Integrity.md` §1:

- **No Flutter client job existed in CI at all.** 100 client tests, the goldens and the
  hit-target audit were enforced nowhere.
- **`schema_qualification.sh` and `rollback_recovery.sh` were invoked by nothing** — two
  gates that passed and enforced nothing.
- **Gboard reverted to floating mode a second time**, which exercises no insets. Now reset
  deterministically rather than assumed.
- **Teardown never verified it succeeded**, so a surviving container would have been
  inherited silently by the next run.

Two more were defects in the integrity checker itself and are recorded there: one flagged
prose for repeating a verdict word, and one **matched the very line performing the
search**.

## 6. Deviations and change requests

| CR | Subject | Status |
|---|---|---|
| **CR-030** | Suppress the band where the anonymity set is too small; keep 3 km | **PROPOSED** — gates sparse-market readiness, not M6 |
| **CR-031** | Touch target fails Android's 48 dp minimum | **RESOLVED** — implemented as directed, device-verified, no frozen baseline edited |

**Hosted changes made, listed plainly:** four migrations applied and four functions deployed
to the Canadian DEV project, after confirming it holds no non-synthetic users. **No
configuration was changed** — that is the blocker in §2.

**No frozen baseline was edited. M7 has not begun.** Production infrastructure, biometric
vendor selection and production users or data remain untouched.

## 7. Final status

| # | Criterion | Status |
|---|---|---|
| 1 | Two-user match E2E passes | **MET** |
| 2 | Discovery implemented, eligibility-gated both ways | **MET** |
| 3 | M0 9.2 + stricter-of-two pair ceiling | **MET** |
| 4 | M0 6.1 segmented analytics | **MET** |
| 5 | D-M5-10 decided and implemented | **MET** |
| 6 | **D-M5-07 validated** | **MET** — validation and selected strategy delivered; CR-030 is the mitigation and gates market readiness |
| 7 | Error, empty and offline states | **MET** |
| 8 | **Accessibility on every surface** | **MET** — CR-031 implemented and device-verified |
| 9 | fr-CA complete | **MET** |
| 10 | Android runs and is validated | **MET** — 7 PASS, 0 FAIL, 0 UNKNOWN |
| 11 | Visual fidelity to M1–M3 | **MET** — goldens regenerated and reviewed |
| 12 | Backend integration from the client | **BLOCKED** — §2 |

### The one decision needed

**Approve exposing the `app` and `policy` schemas to PostgREST on the Canadian DEV
project.** It is the configuration the approved architecture already assumes — the domain
layer reaches those schemas through PostgREST by design — and the local stack has run that
way throughout. On approval the hosted run completes and criterion 12 closes.

### Still outstanding, unchanged

- **The Supabase DPA response** — M5's sole remaining criterion. **Not complete, not
  waived, not N/A** (CR-028).
- **CR-030** — before any sparse market opens.
- Account creation and the `mark_account_verified` caller — M5 identity surface, outside
  M6's scope, recorded in the previous delta.
