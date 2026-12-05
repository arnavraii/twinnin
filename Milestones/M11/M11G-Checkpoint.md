# M11-G — Closed beta: checkpoints (2026-11-24) — first and second APPROVED; third AT REVIEW (§11)

**DEV ONLY. Controlled preparation.**
* No beta or production environment exists.
* No production integration, no billing, no real participant.
* CR-049 stays a DRAFT, and its preconditions P1–P9 are unchanged.
* All M11-F carried requirements stay OPEN.
* **M11 OPEN. Real-user beta unauthorized.**

Scope and decisions: `M11G-Scope-Check.md` (APPROVED 2026-11-24). Change requests: CR-057, CR-058.

## 1. What was done

| Item | Result |
|---|---|
| Decisions 1–8 recorded | `M11G-Scope-Check.md` (decision table) |
| CR-057 and CR-058 raised, with exact scope | `CHANGE-REQUESTS.md` |
| CR-057 invite-only foundations | 0101 + 0103, suite 500, `account-provision`, hosted `beta_invitation_e2e.py` |
| CR-058 `closed_beta` gate foundations | 0102, suite 510 |
| Decision 8, SF-09 | `restrictionStillAvailable` corrected in en-CA and fr-CA; ledger entry (product-owner editorial) |
| Beta readiness, onboarding criteria and exit criteria | §4–§6, **for approval** |

## 2. CR-057 — invite-only, as built (DEV)

**Policy data decides when an invitation is required, never a state name:**
* `release_state_capabilities.invitation_required` is true for `closed_beta` only;
* the per-jurisdiction `invitation_only` lever can only tighten;
* `policy.invitation_required()` is the one decision.

**No jurisdiction is invite-only on DEV**, so nothing changes for anyone.

**`app.beta_invitations`:**
* only the token's SHA-256 is stored;
* each invitation is bound to one jurisdiction, expires, and can be revoked with a reason;
* it is consumed exactly once and bound to the account that redeemed it;
* issued fields are immutable, and redemption and revocation are final (trigger);
* account deletion sets `redeemed_by` NULL and the token stays spent.

**Issue and revoke** check `beta_invitations.issue` / `.revoke` server-side on every call. **No role holds either
permission**, and the product owner assigns one. The raw token is returned once. Every issue, revoke and redemption is
audited (sensitive event types).

**Redemption** happens inside provisioning, in the same transaction as the account it creates.
`app.provision_user_core` refuses a new account in an invite-only jurisdiction unless this transaction redeemed an
invitation for this user, so the old path cannot bypass the check. `account-provision` takes an optional
`invitation` field, and it is never logged.

**One refusal: `403 invitation_invalid`**, the same for every case:
* unknown or garbage token;
* token for another jurisdiction;
* expired;
* revoked;
* already used, or no token at all.

**Evidence:**

| Run | Result |
|---|---|
| Suite 500, local container | PASS |
| Suite 500, DEV (rolled back) | **46/46** |
| Hosted `beta_invitation_e2e.py`, through the deployed function | **22/22** |
| Existing `account_provisioning.sh` | 45 PASS · 0 FAIL |

The hosted run covers:
* the five refusals, indistinguishable from each other;
* the positive control;
* binding;
* idempotent retries;
* replay;
* **a two-account race for one token: exactly one wins**;
* the lever restored and read back;
* a post-restore positive control;
* cleanup.

**Found and fixed by the security probe:** 0101 left PostgreSQL's default PUBLIC EXECUTE on the trigger function
`app.beta_invitation_guard`. The grant ratchet (9d) failed on it. It was not exploitable, because a trigger function
does nothing when called directly. **0103** revokes it, suite 500 F4 covers it, and the probe passes **138/138, 0
findings**.

**Not built, by scope:**
* the client invitation-entry screen, which adds an onboarding step (rule 19) and needs a screen decision;
* the operator issue endpoint and admin UI;
* any real invitation.

## 3. CR-058 — `closed_beta` gates, as built (DEV)

**Beta passes have their own register, `policy.beta_gate_status`.** It has the same write guard, appointed-approver
rule, evidence, validity, decision reference and staleness rule as public passes (`policy.pass_state`, shared). A beta
pass never counts toward public, and a public pass never stands in for a beta one.

**What each state requires is data: `policy.release_state_required_gates`.**
* `public`: all ten public passes, unchanged.
* `closed_beta`: **all ten beta passes** (conservative seed).
* `dev`, `internal`, `suspended`: none, so narrowing and the kill switch are never blocked.

`set_release_state` reads the requirement live and audits `required_gates` / `required_met`. **Nothing is passed,
nobody is appointed, and no state moved on DEV.**

**Evidence:**

| Run | Result |
|---|---|
| Suite 510, local container | PASS |
| Suite 510, DEV (rolled back, synthetic approvers never promoted) | **30/30** |
| Suites 460 and 480 on DEV | 33/33 and 65/65 — unchanged behaviour |

Suite 510 proves:
* `closed_beta` is refused at 0/10;
* `internal` and `suspended` are reachable without gates;
* ten beta passes open `closed_beta` but not `public`;
* ten public passes open `public` but not `closed_beta`, both with positive controls;
* one stale gate gives 9/10 and refuses;
* the guard, approver scope, evidence, validity, decision, staleness and revocation;
* a `closed_beta` jurisdiction requires an invitation (CR-057 and CR-058 together).

**Finding, recorded and not silently changed:**
* The shared guard copies the approver's NAME into each pass. `policy.beta_gate_status` is therefore classified as
  operator personal data.
* The public register `policy.jurisdiction_gate_status` does the same and is classified `not personal` by 0090.
  Reclassifying it is a privacy-inventory change for the owner.

## 4. Beta feature set (decision 4) — measured, for approval

| Decision | Today | Needed before the first participant |
|---|---|---|
| **Calls OFF** | **No switch exists.** With no provider configured, starting a call throws `ProviderNotConfigured`, and the client still offers the call button | A server-side **capability** (policy data, refused in `serve()` like any other capability) and the client hiding the call affordance on the server's word. It must never fail as a 5xx. **Proposed as R-1** |
| **Sample venues, clearly labelled** | The fixture provider works (`dev_fixture`), but **no surface says the venue is a sample** | A visible "Sample venue" label on every fixture venue, in the picker, the option row and the plan. It needs en-CA **and fr-CA** copy with product-owner editorial approval. **Proposed as R-2** |
| **Trusted-contact external delivery OFF** | Already **fails closed** (`TWINNIN_CONTACT_PROVIDER`); check-in, safety resources and the contact flow stay; nobody is told a contact "is told" | Re-verify in the beta environment (G-E6) |
| Safety and check-in preserved | Protected capabilities, never restricted or throttled (CR-047, CR-051) | Re-verify in the beta environment |
| Calls reassessed before public launch | — | Carried to the public-launch gate |

## 5. Participant onboarding criteria — proposed, for approval

**Before ANY invitation is issued**, every item must be true, with dated evidence:

1. **CR-049 approved:** P1–P9 each have a named owner and dated evidence.
2. **The beta project exists**, created by its own approved decision (separate project, `ca-central-1`, PITR), with
   nothing copied from DEV.
3. **Ontario's beta gates** are recorded in the beta register by **appointed** approvers. The state is moved to
   `closed_beta` through `set_release_state`, which CR-058 now enforces.
4. **Beta-environment verification (G-E6) all PASS against the beta project:**
   * authorization;
   * the security probe;
   * the kill-switch drill;
   * provisioning with invitations;
   * the game, matching and notification suites;
   * S1–S5;
   * the CR-044 release guard on the real beta build.
5. **The feature set is verified:** calls refused by capability (R-1), sample venues labelled (R-2), contact delivery
   fail-closed.
6. **The invitation permission is assigned** to a role by a recorded decision, and invitations are issued only to
   people who have agreed to the beta terms (P5, counsel).
7. **A named Safety Lead is on call** during beta hours, and support covers French (P8, gate 8).
8. **Store crash reporting is reachable** (decision 5): the Play Console account (B4) for the Android track.

**Android internal technical testing first (decision 7)** splits into two phases:

| Phase | What | May start |
|---|---|---|
| **7a** | A **DEV-target** build on physical Android devices against DEV, with **synthetic `.invalid` identities only** and the DEV test logins. This also closes the M11-F "physical Android" and "release APK review" items | **Now. No real data, no new environment** |
| **7b** | The beta build through a Play **internal testing** track, against the beta project | Only after 1–8. Its testers are real people with real data |

## 6. Beta exit criteria — proposed, for approval (thresholds are the owner's)

| # | Criterion | Measured from | Kind |
|---|---|---|---|
| X1 | No open P0 or safety defect | Defect log, M10-D cases | Binary. **A P0 definition is needed** |
| X2 | Every safety escalation acknowledged within the runbook target | M10-D escalation timestamps | Threshold (owner) |
| X3 | Support first-response target met | M10-D cases | Threshold (owner) |
| X4 | Crash-free sessions | Play vitals (then TestFlight) | Threshold (owner) |
| X5 | Latency SLOs, measured for CA **and** US participants | Load harness plus request timings (ids only) | Threshold (owner). DEV p95 340 ms is a **DEV** baseline, never a production one |
| X6 | Kill switch drilled in the beta project during the beta | `kill_switch_e2e.py` | Binary: PASS |
| X7 | Every data-rights request handled within the counsel-set deadline | Privacy cases | Per counsel (P5) |
| X8 | Invitation integrity: no account in an invite-only jurisdiction without a redeemed invitation | SQL check, beta project | Binary |
| X9 | No security-probe finding open | `security_probe_e2e.py`, beta project | Binary |
| X10 | Store and policy review readiness (RMA, CSS, age rating) | Store declarations | Accepted |

## 7. Verification (2026-11-24)

| Run | Result |
|---|---|
| SQL suites, local container (103 migrations, 51 suites) | **PASS** — 51/51 suites, 0 failures |
| DEV: 500 · 510 · 460 · 480 | 46/46 · 30/30 · 33/33 · 65/65 |
| Hosted: `beta_invitation_e2e` · `account_provisioning` · `authorization` · `security_probe` | 22/22 · 45/45 · 19/19 · 138/138, 0 findings |
| Flutter, full suite | **681/681 PASS** |
| Deno: check · lint · test | **PASS** (99 files) · PASS · 95/95 |
| Deno: fmt `--check` | **FAIL — pre-existing:** 27 files have CRLF line endings or formatting drift. `account-provision` is formatted. Not reformatted in this round, and listed for the owner |

**Also fixed (type-only, no runtime change):**
* the `serveUnprovisioned` identity type now names `contactConfirmed`, which the handler already read at runtime;
* `jurisdiction_token.ts` has a `BufferSource` cast for the newer TypeScript library.

**CI gates, every one by name:**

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

## 8. Decisions needed

1. Accept CR-057 and CR-058 as built on DEV?
2. Which operator role may **issue** and **revoke** invitations? Today none may.
3. `closed_beta` requirements: keep all ten — or, with counsel, name the gates a beta may omit? Legal review, age,
   privacy, retention and safety are never removable.
4. Approve **R-1** (calls-off capability) and **R-2** (sample-venue label, en + fr copy) for the next DEV round?
5. Approve the onboarding criteria (§5) and the exit criteria (§6)? Set X2–X5 thresholds and a P0 definition.
6. Start **7a** (physical Android, DEV-target build, synthetic identities) now?
7. The invitation-entry screen: approve designing it (an onboarding step, rule 19)?
8. Reclassify `policy.jurisdiction_gate_status` as operator personal data, to match the beta register?

## 9. Carried, OPEN

* CR-049 P1–P6, P8, P9.
* CA-ON and CA-QC at 0/10 gates in both registers.
* Counsel: not engaged; the product owner is coordinating outreach.
* Owners unassigned.
* Provider agreements.
* M11-F beta-readiness items:
  * physical Android;
  * iOS;
  * pen test;
  * release APK;
  * production-sized load;
  * Google Places;
  * CR-053 (b);
  * S1–S5.
* Run 1's soak burst (monitored; cause not known).
* CR-046 measurements.


---

## 10. Second checkpoint — the decisions on §8, implemented on DEV (2026-11-24) — RETURNED FOR REVIEW

**Verdict on the first checkpoint: PASS.** CR-057 and CR-058 are **DEV PASS / FROZEN**.

Decisions:
1. Freeze CR-057 and CR-058.
2. A least-privilege **Beta Operations** role for invitations only, granted to nobody.
3. **All ten** closed-beta gates retained, with no waiver.
4. Build **R-1** and **R-2**.
5. Onboarding and exit criteria approved **in direction**, with the P0 definition below; X2–X5 to be defined
   exactly before any numbers.
6. Start physical Android QA (**7a**).
7. Build the **invitation-entry screen** (CR-059).
8. **Reclassify** the public gate register.

**Still not authorized:** a beta environment, any production integration, billing, real-user onboarding.

### 10.1 What was built and proven

| Decision | Built | Evidence |
|---|---|---|
| 2 — Beta Operations | 0104 adds `beta_operations`. 0105 grants it **only** `beta_invitations.issue` and `.revoke`, enforced by trigger **in both directions**: no other role may hold them, and the role may hold nothing else, by insert or update. **No operator has the role.** | Suite 520 A1–A8: positive control issues and revokes; refused `reports.read` and data-rights. Suite 500 B1 updated with the reason in the file (rule 58) |
| 3 — all ten gates | Unchanged; CR-058's conservative seed stands | Suite 510 A2/A3 |
| 4 — R-1 calls OFF | `policy.feature_availability` (0106), set only through `policy.set_feature_availability` (named approver, reason, audited); an unknown feature is unavailable. `calls-start`, `calls-accept` and `calls-token` return **403 `calls_unavailable`** (never a 5xx); **`calls-end` is never refused**. `connections-list` returns `calls_available`, and the client hides the action (absent field reads as false). **DEV keeps calls available**; the beta project sets them OFF at creation | Suite 520 B1–B7 · hosted `calls_off_e2e.py` **14/14** (OFF: three refusals, list says false, end not trapped; restored **and read back**; ON positive controls) · Flutter `beta_feature_set_test` |
| 4 — R-2 sample venues | Every non-provider venue carries **"Sample venue — check the details before you go"** / *"Lieu d'exemple — vérifiez les renseignements avant d'y aller"* (draft), in the picker (first, before anything listing-like), the options list and the confirmed plan. Decided from the server's `source`; an unknown source is labelled sample | Flutter tests (en and fr, 200%) · 12 date-planning goldens regenerated **and inspected** (label legible; French wraps cleanly at 180%) |
| 7 — CR-059 invitation screen | `jurisdiction-resolve` returns `invitation_required`. New onboarding step `invitation`, reached only on the server's word. One neutral, announced refusal; the code is normalised (spaces and case), held in memory, cleared on refusal; Back returns to choosing a place | Flutter `invitation_flow_test` **8/8**: routing, no-invitation path, refusal then recovery, back, the screen, 200% and a11y in both locales · hosted `beta_invitation_e2e.py` **24/24** (adds the resolve flag on and off and **recovery after five refusals**) · bilingual layout QA |
| 8 — reclassification | `policy.jurisdiction_gate_status` is now **operator personal data** (`pending_policy`), with an `excluded` export rule (0105) | Suite 420 **G1/G2**: any table referencing `policy.named_approvers` must be operator personal data. **Proven to catch it:** reverting the classification in a rolled-back transaction makes G1 name the table |

**Invitation lifecycle validated** (decision NEXT list):

| Behaviour | Where proven |
|---|---|
| Redemption | Suites 500 C7–C11 · hosted 24/24 |
| Revocation | Suite 500 D1–D4 · suite 520 A6 · the hosted revoked-token refusal |
| Concurrent redemption | Hosted two-account race: exactly one wins |
| Onboarding recovery | Hosted recovery after five refusals · client refusal → next code → date of birth |

### 10.2 P0 (decision 5, recorded verbatim)

**P0 = a release-blocking critical security, privacy, safety, data-loss or essential-journey failure.**

### 10.3 X2–X5 — exact definitions, with RECOMMENDED thresholds (for approval)

The definitions come first; the recommendations are labelled as such, and none applies until approved.

| # | Exact definition | Data source | Recommended threshold |
|---|---|---|---|
| **X2** Safety-escalation acknowledgement | For **every** support case escalated to the safety lead during the beta, the time from the **escalation event** to the **first acknowledgement by a `safety_lead` operator** (audited case transition). No exclusions; the clock runs outside staffed hours. Reported as % within target, plus the maximum | M10-D case transitions in `audit.events` (ids and timestamps only) | **100% within 1 hour** in staffed beta hours; **100% within 4 hours** outside them. Any miss is a P0 review. Immediate danger is never a support-case wait: crisis resources are always one tap away |
| **X3** Support first response | For every support case **opened by a participant**, the time from **case opened** to **first operator reply** (`support.reply`). Calendar time. Reported as % within target and the median | M10-D cases | **90% within 24 hours; 100% within 72 hours** |
| **X4** Crash-free | Google Play Console Android vitals for the beta build: **user-perceived crash rate** and **user-perceived ANR rate** (share of daily users with at least one crash or ANR they could see), rolling 28 days. With a small cohort Play may show no rate, so **every crash is also triaged individually** | Play Console (decision 5: store reporting, no SDK) | Crash rate **≤ 0.5%**; ANR rate **≤ 0.47%**. **Any crash on a safety, report, block or data-rights path is a P0.** *The 0.47% figure is recalled as Google's published "bad behaviour" ANR threshold and must be confirmed against the current Play Console documentation before approval* |
| **X5** Latency | Server time from request receipt to response at the Edge function, per **endpoint class** (protected safety endpoints · interactive · background), p95 and p99 over rolling 7 days, **split by participant country (CA / US)**. Plus the 5xx rate per class | Function timings and status codes (ids only, rule 50) | Protected **p95 ≤ 500 ms**, interactive **p95 ≤ 800 ms**, all classes **p99 ≤ 2 s**, **5xx < 0.5%**, and **zero protected-path 5xx** (already a release blocker). The DEV baseline (p95 340 ms, protected 284 ms) informs these and is **not** a production measurement; US figures must be **measured**, never modelled |

### 10.4 Physical Android QA (7a) — NOT RUN, blocked on hardware

No physical Android device was connected (`adb devices` listed none). **Nothing was run on an emulator in its place**:
the decision is a physical device. When one is connected with USB debugging enabled, 7a runs against DEV with
synthetic `.invalid` identities and the DEV test logins only, and also closes the M11-F "physical Android" item.

### 10.5 Deno formatting — reported separately, fixed without churn

**Before:** `deno fmt --check` **FAILED** on **27** files. All 27 had real formatting drift; 16 also had CRLF line
endings. This predated M11-G. It was a CI failure the 15 `tests/ci` gates do not cover.

**Fix:**
* Exactly those 27 files were formatted, and no other file was touched.
* The originals are backed up to the session scratchpad.
* Each file was compared before and after with whitespace and trailing commas ignored:
  * 22 are identical;
  * 5 differ only in behaviour-neutral ways — sorted import names, one type-literal semicolon, braces around
    single-statement `if` bodies.

**After:** `deno fmt --check` **PASS** (0 of 100), `deno lint` PASS, `deno check` PASS (all files), `deno test`
**95/95**. Formatting changes no behaviour, so the deployed functions were not redeployed for it.

### 10.6 Verification (2026-11-24, second round)

| Run | Result |
|---|---|
| SQL suites, local container (106 migrations, 52 suites) | **PASS** — 52/52 suites |
| DEV suites: 420 · 500 · 520 | 20/20 · 46/46 · 18/18 |
| Hosted: `beta_invitation_e2e` · `calls_off_e2e` · `account_provisioning` · `authorization` · `security_probe` | 24/24 · 14/14 · 45/45 · 19/19 · 138/138, 0 findings |
| Flutter, full suite | **698/698 PASS** |
| Deno: fmt · lint · check · test | PASS · PASS · PASS · 95/95 |
| `fr_review` | PASS. The 6 new strings are **unreviewed drafts** awaiting approval; none recorded |

**NOT RUN:**
* physical Android QA, 7a (no device);
* the hosted **calling** suite. DEV LiveKit stays down, and R-1's guard is proven by `calls_off_e2e` and the
  positive control instead.
* Still open: iOS, pen test, release APK, production-sized load, Google Places, CR-053 (b), S1–S5.

**CI gates, every one by name:**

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

### 10.7 Decisions needed

1. Accept R-1, R-2, Beta Operations, the reclassification and CR-059 as built on DEV?
2. Approve or correct the **six new French strings** (`l10n/fr-review/Twinnin-frCA-m11g-approval.xlsx`): the
   sample-venue label and the five invitation-screen strings.
3. Approve the X2–X5 thresholds as recommended, or set your own? Confirm the Play ANR figure first.
4. Connect a physical Android device for 7a, or name when one will be available?
5. Invitation code format: keep the 64-character token for link/paste delivery, or design a shorter, typable code
   (a CR-057 change)?


---

## 11. Third round — decisions on §10, emulator QA, invitation-token protection (2026-11-24) — STOPPED for French and one security decision

**Verdict on §10: PASS, with localization approval pending.** Decisions, recorded:

1. **APPROVED as implemented on DEV:**
   * R-1 calls-off control;
   * R-2 sample-venue labelling;
   * the Beta Operations role;
   * the approver-data reclassification;
   * the CR-059 invitation screen.
2. **SY-12 is already approved.** The **six new M11-G French strings stay PENDING**, with the exact pairs in §11.5.
   Nothing is recorded as approved.
3. **X2–X5 APPROVED, provisionally:**

   | # | Threshold |
   |---|---|
   | X2 | Safety acknowledgement ≤ 1 h staffed / ≤ 4 h outside staffed hours |
   | X3 | 90% of support first responses ≤ 24 h; all ≤ 72 h |
   | X4 | Crash rate ≤ 0.5%; user-perceived ANR **strictly below 0.47%**; per-device thresholds monitored |
   | X5 | p95 ≤ 500 ms (safety), ≤ 800 ms (other); p99 ≤ 2 s; Canada and US measured separately |

   **No criterion is claimed PASS without a meaningful sample, staffed coverage and evidence.**
4. **Physical-device testing is DEFERRED** to the end of the project. Development uses the Android **emulator only**,
   and no phone or USB debugging is requested (recorded in memory as a standing instruction).
5. **The 64-character invitation token is KEPT, not shortened.** Prefer secure invitation deep links with paste
   fallback. Never leak a token through logs, analytics or URL referrers.

### 11.1 Invitation tokens never leak (decision 5) — built and tested

| Path | Control | Evidence |
|---|---|---|
| **Server logs** (they leave Canada, X1) | `_shared/log.ts` denies by **name** (`invitation`, `invite`, `*_invite_code`, `*_invitation_token`) and by **value**: any bare 64-hex string in any field, and `invitation=` / `invite=` / `code=` in a query or fragment. An invitation's own UUID stays loggable (positive control) | Deno `log_test`: 2 new tests → **97/97**. Deployed to the invitation path (`account-provision`, `jurisdiction-resolve`) and re-proven: hosted **24/24** |
| **Client analytics** | Only the step name is recorded; the code is never a property | Flutter `invitation_flow_test`: a recording analytics sink sees events (positive control) and **none** carries a valid or refused code → **9/9** |
| **Client memory** | The code is held only for the provisioning call, cleared on success **and** on refusal, never persisted | `invitation_flow_test` (recovery) |
| **Database** | Only the SHA-256 is stored; the audit carries neither token nor hash | Suite 500 B3/B4 |
| **URL referrers** | **No deep link exists yet**, so no URL carries a token today. The design needs one decision (§11.4) | — |

### 11.2 Emulator QA (decision 4: emulator only) — `android_qa.sh m11g` → **PASS, 0 failures**

| Check | Result |
|---|---|
| R-1: calls **OFF** — the connection surface (proven first: Block, Report, Safety resources) has **no** call rows | PASS |
| R-1: calls **ON** — Voice call and Video call return (positive control) | PASS |
| R-2: a sample-venue option on the plan reads "Sample venue — check the details before you go" | PASS |
| CR-059: Ontario invite-only for the run; real phone sign-in with the reserved DEV test login (no SMS, no email) → **the invitation step appears** | PASS |
| A bad code → **the one neutral refusal**, naming no reason | PASS |
| **Recovery:** a valid code on the same screen → the date of birth; the server redeemed exactly that invitation | PASS |
| **Restored and read back:** calls on, Ontario not invite-only, synthetic invitation removed, reserved test account removed | PASS |

All six frames were inspected. Each shows only Twinnin, in the intended state. **These are EMULATOR results, never a
physical-device pass.**

### 11.3 A privacy incident during the first emulator attempt — contained, and the harness fixed

**What happened:**
1. The first attempt's email sign-in did not advance.
2. The script carried on, and a `tap "Continue"` matched **"Continue with Google"** by substring.
3. That opened **Chrome's Google account chooser** on the emulator.
4. `device_ui.py`'s failure diagnostics then printed that screen's labels into the local run log. Those labels
   included **the device owner's real account names and email addresses**.

**What did not happen:**
* **No screenshot was taken**: the capture guard refused it.
* Nothing was sent anywhere.

**Containment:**
* Chrome was closed.
* The 11 affected lines were removed from the run log, and no file under the QA directory contains them.
* The labels did appear in the session's tool output, which cannot be retracted. This is reported here rather than
  left out.

**Fixes (harness only, no product change):**

| Fix | What it does |
|---|---|
| **`device_ui.py` focus guard** | Nothing is read, asserted, tapped or printed unless Twinnin holds window focus. A refusal names no other app's contents |
| The one exception | `dismiss-anr` acts only on the system "isn't responding" dialog, presses only Wait or Close app, and prints nothing |
| **Stop at the first miss** | The script asserts the expected screen before every tap and stops when a screen did not advance. It never taps blind |
| **No email** | Sign-in uses the reserved DEV phone test login (fixed code, no SMS), read from `DEV-TEST-LOGINS.md` and never printed |
| **Rule 74** | "No call rows" is asserted only after the connection surface is proven, because it is also true on the wrong screen. The first draft would have passed vacuously |
| Windows line endings | Python's output carries `\r`, which made the device reject the typed code; every value is now stripped |

### 11.4 Decision needed — how invitation deep links are made secure

Decision 5 prefers deep links with paste fallback. Building one needs a choice, and the choice affects security and
infrastructure:

| Option | Security | Needs |
|---|---|---|
| **A. Verified Android App Links / iOS Universal Links** (`https://<your domain>/invite#<token>`) | Only Twinnin can claim the link: the OS verifies the domain. The token sits in the **fragment**, which a browser never sends to a server or puts in a referrer | **A domain you control**, serving `assetlinks.json` and `apple-app-site-association`. That is new hosting and a new C17 entry. Not authorized today: no production infrastructure |
| B. Custom scheme (`twinnin://invite#<token>`) | **Any app can register the same scheme** and receive the token, so it can be intercepted | Nothing external |
| C. Paste only (today) | No URL ever carries the token | Nothing |

**Recommendation: A for the beta, with C as the fallback, and B rejected.** Until the domain decision is taken (it
belongs with CR-049), **C stands**. It is already built and accessible.

### 11.5 The six NEW M11-G strings, for editorial approval (PENDING — nothing recorded)

Sheet: `l10n/fr-review/Twinnin-frCA-m11g-approval.xlsx`

| Key | English | fr-CA (draft, unreviewed) |
|---|---|---|
| `dateSampleVenue` | Sample venue — check the details before you go | Lieu d'exemple — vérifiez les renseignements avant d'y aller |
| `invitationHeadline` | Enter your invitation | Entrez votre invitation |
| `invitationBody` | Twinnin is open by invitation here for now. Enter the code from your invitation to continue. | Pour l'instant, Twinnin est offert sur invitation ici. Entrez le code de votre invitation pour continuer. |
| `invitationLabel` | Invitation code | Code d'invitation |
| `invitationSubmit` | Continue | Continuer |
| `invitationInvalid` | This invitation can't be used. Check the code, or ask for a new invitation. | Cette invitation ne peut pas être utilisée. Vérifiez le code ou demandez une nouvelle invitation. |

### 11.6 Verification (2026-11-24, third round)

| Run | Result |
|---|---|
| Emulator: `android_qa.sh m11g` | **PASS** (0 failures; emulator, not physical) |
| Hosted: `beta_invitation_e2e` | 24/24 (after the log-rule deploy) |
| Flutter, `invitation_flow_test` | 9/9 |
| Deno tests | 97/97 |

**NOT RUN:**
* physical Android and iOS — **deferred by decision 4**, not pending;
* pen test, release APK, production-sized load, Google Places, CR-053 (b), S1–S5 — unchanged.

**Noted, not changed:** several pre-existing `tests/ci` shell scripts have CRLF line endings, as do many workspace
files. They run here. Converting them would be unrelated churn, so this is listed for the owner rather than done.

**CI gates, every one by name:**

| Gate | Result |
|---|---|
| `calling_privacy.sh` | PASS |
| `calling_privacy_selftest.sh` | PASS |
| `firebase_allowlist.sh` | PASS |
| `flags_never_decide.sh` | PASS |
| `fr_review.sh` | PASS |
| `harness_integrity.sh` | **FAIL, then PASS** — see note |
| `logging_rule.sh` | PASS |
| `matching_coverage.sh` | PASS |
| `migration_lint.sh` | PASS |
| `notification_payload.sh` | PASS |
| `race_regression.sh` | PASS |
| `rollback_recovery_container.sh` | PASS |
| `safety_never_paywalled.sh` | PASS |
| `schema_qualification.sh` | PASS |
| `sql_suites_container.sh` | PASS |

**`harness_integrity.sh` note.** It failed first, correctly:
* `m11g_device.sh` deleted its synthetic Auth users through Python helpers the gate cannot see;
* the gate requires the recognised `DELETE "$SUPABASE_URL/auth/v1/admin/users/…"` teardown form.

The script now uses that form (and the helper file is removed). The gate passes **19/19**, and the emulator journey
was **re-run after the change: PASS**, with the reserved test account confirmed removed.

### 11.7 Decisions needed

1. Approve or correct the **six French strings** (§11.5).
2. **Invitation deep links:** A (verified App/Universal Links on a domain you control, token in the fragment, paste
   fallback), or stay paste-only for now? B is not recommended.
