# CR-027 — Age Assurance Simplification: Impact Analysis

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.0 | **PROPOSED — impact analysis for approval. Nothing implemented.** | 2026-10-31 | Product owner |

Requested analysis before any implementation. Fifteen items as specified, in order.

> **Nothing has been changed.** No code, no schema, no spec, no frozen baseline. M6 not
> started. No vendor selected. No biometric processing enabled. No assurance
> infrastructure removed.

---

## Headline findings — read these first

**1. The platform research strongly supports this CR.** Both Apple and Google now ship
age-signal APIs that return an **age range, not a birthdate**, driven by the App Store
Accountability Acts. Google Play reaches **Canada by mid-August 2026** and global by end of
2026. These are exactly the "platform capabilities/signals" the CR anticipates, and they
did not exist when M0 was frozen.

**2. Removing biometrics does not remove the legal question — it changes it, and arguably
to a harder one.** The old question was *"is facial age estimation a biometric identifier
in Illinois?"* The new question is *"is declared DOB + account verification + platform
signal legally sufficient to meet 18+ obligations in each jurisdiction?"* The second
question has no single statute to read and **Google Play states explicitly that easily
circumvented age gates are insufficient.**

**3. Google Play has a directly applicable, mandatory requirement.** Its Age-Restricted
Content and Functionality policy requires **dating and matchmaking apps to use the
"Restrict Minor Access" feature**, and Social/Dating apps must **self-certify against Child
Safety Standards** in Play Console before publishing. This is a **platform** requirement,
independent of any statute, and it is non-optional for shipping on Android.

**4. A planned MVP concept may silently reintroduce biometrics.** "**Photo verified**"
(concept 3 in the CR) — if implemented as automated selfie-to-profile face comparison —
**is face geometry processing and would re-attach BIPA/CUBI**. See item 3. This needs an
explicit decision, or the CR's central benefit is lost by the back door.

**5. The risk being traded is not like-for-like.** This CR exchanges a *quantifiable,
insurable* BIPA exposure for an *unquantifiable* child-safety exposure in an adults-only
product containing intimate content. That is a legitimate trade and it is yours to make,
but it should be made with open eyes. See item 13.

---

## 1. Proposed CR number and title

**CR-027 — Age Assurance Simplification: age eligibility replaces mandatory biometric
assurance in standard onboarding.**

Related CRs that would be superseded or amended, not deleted:
- **CR-009** (progressive onboarding) — amended, not reversed
- **D-UX-02** — amended
- **M0 C3, C4** — C4 (non-biometric path) is *satisfied more strongly*; C3 (biometric
  evaluation before vendor selection) becomes conditional rather than blocking
- **CR-025** (PITR deferral) — unaffected, still pending your approval

---

## 2. Exact FDD sections affected

| Section | Current | Change |
|---|---|---|
| **FDD B1** (Amendment B) | Progressive onboarding; `verification_state`; unverified accounts inert and invisible; endpoint-level enforcement | **Restate in terms of AGE ELIGIBILITY.** The gating concept becomes "age eligible", not "verified". The inert-and-invisible rule is unchanged in effect |
| **FDD 5.2** | Age assurance functional area | **Rewrite the standard flow.** Declared DOB → account verification → jurisdiction/platform eligibility checks → eligible. Stronger assurance becomes policy-triggered |
| **FDD E1** (Amendment E) | Server authors authoritative state, incl. verification state | Extend to name the **five distinct states** the CR requires. No weakening |
| **FDD E4** | Every policy-derived decision records its policy version | **Unchanged, and now more load-bearing** — an eligibility decision must record which method combination satisfied it |
| **FDD E5** | Assurance artefacts never enter the datastore | **Unchanged.** Still correct, and still needed for step-up |
| **FDD A2 / A4** | Jurisdiction gating, per-pair rules | **Unchanged** |
| **NEW FDD G1** | — | Age eligibility model: five states, permitted evidence types, step-up triggers |
| **NEW FDD G2** | — | Platform age signals as **policy inputs**, with a prohibition on persisting platform-supplied age data |

**Not affected:** every other FDD section, including games, chemistry, prompts, dates,
localization, cross-border rules.

---

## 3. Exact TDD sections affected

| Section | Change |
|---|---|
| **TDD B13** | `users.verification_state` and endpoint-level enforcement → re-expressed over age eligibility plus separate verification flags |
| **TDD E1** | Authoritative mutation boundary — extend the list of guarded state to the new fields. No weakening |
| **TDD E5 / E7** | Artefact exclusion and destruction — **unchanged**; scope narrows to step-up only |
| **TDD F4** (Amendment F) | Verification state machine → **a second, separate machine** for age eligibility. The existing assurance-attempt machine is retained for step-up |
| **TDD F5** | Provider attempt correlation — **unchanged**, used by step-up |
| **NEW TDD G1** | Age-eligibility evidence model and the policy-configurable method combination |
| **NEW TDD G2** | Platform signal integration: **consume, decide, discard.** Platform age data is not persisted |
| **NEW TDD G3** | Step-up triggers: jurisdiction policy, risk signal, report of suspected underage use |

### 3.1 The biometric question, answered precisely

**Does any planned MVP feature still invoke biometric processing?**

| Feature | Biometric? | Verdict |
|---|---|---|
| Declared DOB | No | Clear |
| Phone/email account verification | No | Clear |
| Apple Declared Age Range / Play Age Signals | **No** — platform returns a range; no biometric data reaches us | Clear |
| Document check (if used for step-up) | Not inherently; **becomes biometric if liveness or face matching is added** | Configure document-only, no face match |
| **"Photo verified" (CR concept 3)** | **YES, if implemented as automated selfie-to-profile face comparison** | **DECISION REQUIRED — see below** |
| Facial age estimation | Yes | **Not in MVP** |
| Face-to-document match | Yes | **Not in MVP** |

**"Photo verified" is the one that matters.** Automated comparison of a selfie against
profile photos extracts and compares **face geometry** — which is squarely what BIPA and
CUBI regulate. Implementing it in MVP would reintroduce the exact exposure this CR removes,
while the counsel opinion sits deferred.

**Recommendation:** either (a) **exclude photo verification from MVP**, or (b) implement it
as **human moderator review of a pose-matched selfie with no automated face comparison and
no template extraction**, with the image deleted after review. Option (b) is how several
mainstream dating products do it and is materially lower risk — but it should still be
confirmed by counsel before enabling, because the analysis turns on whether a "biometric
identifier" is created at any point.

---

## 4. Milestone and exit-criteria changes

### 4.1 M5 exit criteria

| # | Current | Proposed |
|---|---|---|
| 5 | Unverified accounts inert and invisible; negative test per gated endpoint | **Reworded:** *age-ineligible* accounts inert and invisible. Same enforcement, same tests, corrected vocabulary |
| 6 | Assurance abstraction operating on the stub, non-biometric path | **Unchanged** — and now the default path rather than the fallback |
| **9** | Counsel's biometric opinion (C3) **and** retention periods (C16) populated | **REVISED — see §9 and §10.** Split into what MVP genuinely needs and what moves to jurisdiction readiness |
| 1–4, 7, 8, 11, 12 | | **Unchanged** |

### 4.2 M11 gains three named conditions

1. **Per-jurisdiction legal sufficiency determination** for the MVP method combination
2. **Platform policy compliance**: Google Play Restrict Minor Access configured; Child
   Safety Standards self-certification completed; Apple 18+ rating and any
   market-specific age verification satisfied
3. **Retention periods populated** per jurisdiction (C16), which the deletion jobs require
   before real users exist

### 4.3 M12

Unchanged, plus the PITR drill if CR-025 is approved.

---

## 5. Database and schema impact

**Expand/contract, forward-only. No applied migration is edited** (rule 53).

### 5.1 New method classes

`policy.av_method_class` gains:

| Value | Biometric? |
|---|---|
| `declared_dob` | No |
| `platform_age_signal` | No |
| `payment_signal` | No |

Existing values retained: `document`, `biometric_estimation`, `biometric_match`,
`credit_reference`, `mobile_network`, `vouching`.

### 5.2 Separating the five concepts — the core schema change

`app.users` gains, rather than overloading one column:

| Column | Purpose |
|---|---|
| `age_eligibility_state` | **The gating state.** `unknown` · `eligible` · `ineligible` · `additional_required` |
| `age_eligible_at`, `age_eligibility_policy_id`, `age_eligibility_policy_version` | Which policy judged them eligible (FDD E4) |
| `account_verified_at` | Phone/email verification |
| `photo_verified_at` | Optional, nullable — see §3.1 |
| `identity_verified_at` | Optional, nullable |

`verification_state` is **retained** and re-scoped to the **assurance-attempt** machine
used by step-up. Expand/contract: add → backfill → switch code → drop nothing yet.

**`app.is_interactive()` is rewritten to test `age_eligibility_state = 'eligible'`** — one
function, so the gating rule still exists in exactly one place.

### 5.3 Eligibility evidence

New `app.age_eligibility_evidence`: user, method class, outcome, policy id and version,
`observed_at`. **Append-only.** Records *what made someone eligible*, which is what an
auditor or regulator will ask.

### 5.4 Platform signals — a hard minimization constraint

**Google Play's API documentation prohibits long-term storage of age data.** So:

- Store the **derived boolean** (`adult_band_asserted`), the **platform**, the **timestamp**
  and the **signal version**
- **Never** store the returned age range, bracket or any inferred birthdate
- Enforce by a test that scans for age-range-shaped columns, in the same style as the
  existing artefact-column scan

### 5.5 New policy table

`policy.age_assurance_requirements` (per policy version): the **required combination** —
which method classes, how many, whether a platform signal is mandatory where available,
and whether step-up is required. This is what makes the whole thing jurisdiction-configurable
rather than hardcoded.

### 5.6 Estimated migrations

**4 new migrations (0016–0019).** Nothing dropped.

---

## 6. API impact

| Endpoint | Change |
|---|---|
| **NEW** `age-eligibility-submit` | Declared DOB + optional platform signal → server computes eligibility against policy, records evidence, returns state. **The client never computes eligibility** |
| **NEW** `age-eligibility-status` | Returns the five states separately. **Never a single `verified` boolean** |
| `assurance-start` | **Re-scoped to step-up only.** Refuses unless policy, risk or a report requires it |
| `assurance-callback` | Unchanged |
| `consent-withdraw` | Unchanged |
| `jobs-maintenance` | Gains: expire stale eligibility where policy requires re-checks |
| `_shared/domain.ts` | `requireInteractive()` → `requireAgeEligible()`; add `requireAccountVerified()` as a separate guard |

**Client contract change:** the app must request the platform age signal (Apple Declared
Age Range / Play Age Signals) and pass it as an input. It must not interpret it.

---

## 7. UX screens affected

Via **amendment, not rewrite** of frozen baselines (M1 §9, M3 screen set).

| Screen family | Change |
|---|---|
| Onboarding sequence | Reorder: DOB → account verification → eligibility → profile |
| "Let's confirm you're over 18" | Becomes a **DOB entry** screen, not a scan preamble |
| Camera permission | **Removed from standard onboarding.** Retained for step-up only |
| Biometric consent | **Removed from standard onboarding.** Retained for step-up only |
| Alternate verification | **Becomes the primary path**, no longer an alternate |
| Verification status UI | **Must show the five concepts distinctly.** No single badge |
| Jurisdiction gating | Unchanged in structure; the blocking copy changes |
| Discoverability gating | Unchanged in effect; wording moves from "verified" to "eligible" |
| **NEW** | "Additional verification required" interstitial, in the existing blocking-interstitial family |

**Onboarding tap count will change**, which touches the approved **33-tap baseline (rule
19)**. Likely *fewer* taps — but it must be re-measured and recorded, not assumed.

**Not touched:** every other screen.

---

## 8. Tests requiring modification or addition

### Modify
| Suite | Change |
|---|---|
| `030_assurance_minimization` | Biometric path becomes step-up-only; **add an assertion that standard onboarding never requires a biometric method** |
| `040_state_machine_authorization` | Add the age-eligibility machine's legal edges and actor rules |
| `070_rls_as_authenticated` | Add the new columns to the not-client-writable assertions |
| `080_two_user_e2e` | Fixtures become eligible via declared DOB + account verification |
| `log_test.ts` | Add age-range and DOB value shapes to the denied set |

### Add
| New suite | Asserts |
|---|---|
| `100_age_eligibility` | Eligibility requires the policy-configured combination; fails closed where unconfigured; under-18 DOB is refused; eligibility records its policy version |
| `110_concept_separation` | **Age eligibility never implies identity.** No code path sets `identity_verified_at` from an eligibility decision; the five states are independently settable |
| `120_platform_signal_minimization` | **No age-range or birthdate-shaped column exists** outside `profiles.birth_date`; only the derived boolean is stored |
| `130_step_up` | Step-up is refused unless policy/risk/report requires it; a biometric method cannot be invoked without a live consent record |

**Estimated: 5 modified, 4 new suites, ~25 new assertion groups.**

---

## 9. Legal/counsel criteria that REMAIN necessary

| # | Question | Why it survives this CR |
|---|---|---|
| **L1** | **Is the MVP method combination legally sufficient per jurisdiction?** Declared DOB + account verification + platform signal where available | **This is the new central question.** It replaces the biometric one and is not answerable from a single statute. Google Play already says easily circumvented gates are insufficient |
| **L2** | Do the US state age-verification statutes apply to an 18+ dating app with no pornographic content, and which methods do they accept? | Unchanged by this CR. Determines which states can open |
| **L3** | Retention periods per jurisdiction and category (C16) | Unchanged. The deletion jobs **refuse to run** without them |
| **L4** | Quebec Law 25 PIA; is Ontario hosting a transfer out of Quebec | Unchanged |
| **L5** | **If "photo verified" is implemented, does the chosen implementation create a biometric identifier?** | **New, and created by this CR.** See §3.1 |

**None of L1–L5 is needed before M5 exit.** All are needed before a jurisdiction reaches
`public`.

---

## 10. Legal criteria proposed for DEFERRAL, and to which gate

| # | Question | Proposed gate | Reasoning |
|---|---|---|---|
| **D1** | **BIPA/CUBI/WA biometric opinion** — the current M5 blocker | **Per-jurisdiction readiness gate, triggered only if biometric assurance is enabled in that jurisdiction** | **If no biometric processing occurs, BIPA does not attach.** The statute regulates collection of biometric identifiers; with facial estimation and face matching out of standard onboarding, there is nothing to opine on for MVP. This is a genuine change in the facts, not a reclassification of the same facts |
| **D2** | L1, L2, L4 above | **M11 jurisdiction readiness** | Needed before any jurisdiction goes public, not before the backend closes |
| **D3** | L3 retention periods | **M11**, before real users exist | Deletion jobs are inert without real users, and fail closed meanwhile |
| **D4** | L5 photo verification | **Before photo verification is implemented**, whenever that is | Trigger-based, not milestone-based |

**Not marked N/A.** Each is retained with a named gate and a stated trigger, per rule 62.

**The architectural guarantee that makes deferral safe:** biometric methods sit behind the
jurisdiction policy and provider abstraction, and **cannot be enabled without a policy row
and a consent record**. The system fails closed. Deferral is therefore safe *because* the
infrastructure was built and is being preserved.

---

## 11. Apple and Google requirements — researched 2026-10-31

**Separated as instructed. Confidence levels stated. Primary sources must be re-verified
before launch, because this area is moving fast.**

### 11.1 Platform requirements — Google Play (high confidence, first-party source)

| Requirement | Detail |
|---|---|
| **Restrict Minor Access** | Google's Age-Restricted Content and Functionality policy **requires dating and matchmaking apps to use the Restrict Minor Access feature** to keep under-18 users out. **Mandatory, not advisory** |
| **Easy-to-circumvent gates insufficient** | Google states simple age gates that can be bypassed do not satisfy the policy. **This is the strongest counterweight to a lower-friction approach** |
| **Child Safety Standards self-certification** | Social and Dating apps must self-certify in Play Console **before publishing** |
| **Play Age Signals API** (beta, V3) | Returns an **age range, a verification status and a supervision status**. Default brackets 0–12, 13–15, 16–17, 18+; upper band returned as null, so an app learns "adult" without a birthdate. **Prohibits long-term storage of age data.** Opt-in for developers |
| Rollout | Brazil 17 Mar 2026 · Texas (accounts created after 28 May 2026) · **Australia and Canada by mid-August 2026** · global by end of 2026 |

### 11.2 Platform requirements — Apple (medium confidence; sources conflict)

| Requirement | Detail | Confidence |
|---|---|---|
| **Declared Age Range API** | iOS/iPadOS/macOS, beta from 24 Feb 2026. Returns age **categories**, plus signals for whether age-related regulatory requirements apply to that user | High |
| Jurisdiction coverage | Age categories shared on request for **new Apple Accounts in Utah from 6 May 2026 and Louisiana from 1 Jul 2026**. Texas reportedly from 4 Jun 2026 — **single secondary source, verify** | Mixed |
| 18+ download verification | Apple requires age verification "through reasonable methods" for 18+ apps in **Brazil, Singapore, Australia** | Medium |
| **Apple's own caveat** | **"Developers may have separate obligations to independently confirm that their users are adults."** | High — and decisive |
| Age rating tier for dating | Sources **conflict**: one says 17+ for apps with profiles/messaging, another describes an 18+ tier | **Low — must verify against the current App Review Guidelines** |

### 11.3 The three categories, kept separate

| Category | What it requires |
|---|---|
| **Platform requirement** | Google: Restrict Minor Access + Child Safety self-certification. Apple: correct age rating; market-specific 18+ verification. **Failure = app rejected or removed.** Independent of any statute |
| **Statutory requirement** | US state AV statutes (L2); App Store Accountability Acts (which bind the *stores*, not us directly); Law 25; PIPEDA; BIPA/CUBI **only if biometrics are used** |
| **Our own product/safety policy** | 18+ floor everywhere with no jurisdictional variation; inert-and-invisible until eligible; data minimization; non-punitive design |

**Critically: a platform signal is not legal compliance.** Apple says so explicitly. The
policy engine must treat platform signals as **corroborating inputs**, never as the sole
basis for eligibility where a statute imposes its own standard. That is exactly the
architecture the CR asks for.

### 11.4 Coverage gap worth planning around

Platform signals are **not universally available**. Apple returns ranges mainly where a law
compels it; Google is mid-rollout. So the policy engine must handle
**signal-present / signal-absent / signal-unavailable** per jurisdiction, and the MVP method
combination must stand up **without** a platform signal in most of the US today.

---

## 12. Should any existing M5 implementation be removed?

**No. Nothing should be removed.** Every preserved item has a role in the revised model:

| Component | Role after this CR |
|---|---|
| Verification state machine | Retained for the **assurance-attempt** lifecycle used by step-up; a **second** machine governs age eligibility |
| Provider abstraction | Retained — step-up needs it, and it still refuses any vendor in production |
| Once-consumable attempt correlation | Retained unchanged |
| Jurisdiction policy configuration | **More central than before** — it now selects the method combination |
| Consent records | Retained; required whenever step-up uses a biometric method |
| Policy-version recording | Retained; extended to eligibility decisions |
| Transactional audit | Retained; extended to eligibility and step-up |
| Provider-held artefacts, excluded from DB/backups | Retained unchanged |
| Destruction workflow | Retained; exercised less often, still required |
| Withdrawal/revocation | Retained; semantics need review — withdrawing consent for a step-up method should not necessarily revoke *eligibility* established by other evidence |
| Retention policy configuration | Retained |
| Fail-closed behaviour | Retained throughout |
| Non-biometric method support | **Promoted from fallback to default** |

**One genuine simplification available, and I recommend against it:** `assurance_attempts`
and the destruction workflow will be dormant in MVP. Deleting them would make step-up a
re-build later. They are already built, tested and verified — keep them.

---

## 13. Risks introduced by the lower-friction approach

Ranked by severity.

| # | Risk | Severity | Honest assessment |
|---|---|---|---|
| **1** | **Minors on an adults-only platform with intimate content** | **Critical** | A declared DOB is trivially falsifiable. This is the central risk and it is **not** reducible to a compliance question — it is a child-safety question in a product where adults discuss attraction. The harm is unbounded and uninsurable |
| **2** | **Google Play rejection or removal** | **High** | Google states easily circumvented age gates are insufficient and **mandates Restrict Minor Access for dating apps**. If our combination is judged a simple gate, Android distribution stops |
| **3** | **Apple's "separate obligations" caveat** | **High** | Apple explicitly disclaims that its signal discharges our duty. Relying on it alone is not defensible |
| **4** | Platform signal coverage gaps | Medium | Most US states and much of Canada may return no signal today. The stack must work without it |
| **5** | Regulatory divergence mid-build | Medium | AV statutes and app-store rules are changing quarterly. Jurisdiction-as-data absorbs this well |
| **6** | Reputational harm | **High** | One documented minor-harm incident on a dating product is existential in a way a BIPA class action is not |
| **7** | Step-up path untested in anger | Low–medium | Built and unit-tested, but dormant paths rot. Needs periodic exercise |

### 13.1 The trade, stated plainly

This CR **reduces a quantifiable, bounded, insurable legal exposure** (BIPA statutory
damages, which are large but calculable) and **increases an unquantifiable child-safety
exposure**.

That can be entirely the right call — mainstream dating apps operate this way, friction
kills conversion, and forcing every user through a face scan has its own serious privacy
cost. But the two risks are **not comparable in kind**, and the mitigation burden shifts
from *legal review* to *product controls*. Item 14 is therefore the most important section
of this analysis.

---

## 14. Proposed controls against underage users

Layered, because no single control is sufficient. All are policy-configurable.

### 14.1 At account creation
| Control | Detail |
|---|---|
| **Hard DOB gate** | Under-18 declared DOB is refused outright, and the refusal is recorded so retry-with-a-different-date is detectable |
| **DOB immutability** | DOB cannot be freely edited after eligibility. A change request becomes a step-up trigger |
| **Account verification required** | Phone or email, before eligibility. Raises the cost of disposable accounts |
| **Platform age signal, where available** | Requested on every launch; a **contradiction** between platform signal and declared DOB is a hard block plus step-up |
| **Device and velocity signals** | Multiple accounts per device, rapid re-registration after refusal, known-minor device associations |

### 14.2 Continuous
| Control | Detail |
|---|---|
| **Report-driven escalation** | A report of suspected underage use **immediately removes discoverability** and requires step-up. This is where stronger assurance earns its place — per-case, with consent, legally cleaner than universal collection |
| **Photo moderation for apparent minors** | Human review on upload; a flag triggers step-up. **Human judgement, not automated face analysis** (§3.1) |
| **Behavioural signals** | School-year references, age-inconsistent content, patterns correlated with minors |
| **Payment signal** | A successful adult-tier payment is weak corroboration. Never sufficient alone |
| **Periodic re-assertion** | Policy may require re-confirmation after a configured interval |

### 14.3 Structural
| Control | Detail |
|---|---|
| **Fail closed** | No eligibility decision without a configured method combination. Unknown → not eligible → inert and invisible |
| **Step-up always available** | Policy, risk or report can demand stronger assurance per user, per jurisdiction, without a release |
| **Full audit** | Every eligibility decision records its evidence and policy version — the defensibility record if challenged |
| **Jurisdiction gating unchanged** | A jurisdiction whose requirements we cannot meet simply does not open |

### 14.4 The control I would argue hardest for

**Make a platform-signal contradiction a hard block.** If Apple or Google indicates the
account holder is a minor and the user declared 18+, that is the single highest-quality
underage signal available, and it is free. Treating it as advisory would waste the best
control this CR gains.

---

## 15. Recommendation — can M5 close after hosted DEV verification?

**Yes for the biometric opinion. No for criterion 9 as currently written.**

**The biometric opinion is genuinely no longer an M5 blocker**, and this is a change in
facts rather than a reclassification. BIPA and CUBI regulate the **collection of biometric
identifiers**. With facial age estimation and face-to-document matching removed from
standard onboarding, and biometric methods unable to be enabled without a policy row and a
consent record, **MVP collects no biometric identifier**. There is nothing to opine on.
Deferring the opinion to the jurisdiction-readiness gate, triggered only on activation, is
sound.

**But criterion 9 should be revised rather than satisfied.** The legal question did not
disappear; it moved. *"Is our method combination sufficient?"* (L1) now sits where the
biometric question sat — and it is harder, because there is no single statute and Google
Play has already stated a view about weak age gates.

### Proposed revised criterion 9

> **9. Age assurance is architecturally sound and its MVP position is documented.**
> **(a)** The assurance architecture supports jurisdiction-configurable method combinations,
> including biometric methods, which **cannot be enabled without a policy row and a consent
> record** — verified by test.
> **(b)** The MVP method combination is **documented with a reasoned position**, stating what
> it relies on and what it does not.
> **(c)** The layered underage controls in §14 are implemented or explicitly scheduled.
> **(d)** The legal questions L1–L5 are **registered with named gates** (§10), none marked N/A.
>
> **Legal validation of the MVP combination per jurisdiction moves to M11 jurisdiction
> readiness**, where it joins platform-policy compliance and the retention schedule.

**Net effect: M5 can close roughly 4–8 weeks earlier**, because its last blocker becomes
engineering work rather than someone else's calendar. The legal work is not avoided — it is
relocated to where it is actually needed, with the trigger named.

### What I would still do now, cheaply

**Send the DPA request today** (unaffected by this CR, five minutes, closes criterion 10),
and **commission a narrow opinion on L1 only** — *"is declared DOB + account verification +
platform signal sufficient in Canada and the US for an 18+ dating app?"* That is a much
smaller, faster and cheaper engagement than the four-deliverable brief, it starts the
clock on the question that now matters most, and it is the one answer that could change the
product design rather than merely document it.

---

## Approval requested

| Decision | Options |
|---|---|
| **A** | Approve CR-027 as analysed, with the revised criterion 9 in §15 |
| **B** | Approve CR-027 but **keep criterion 9 as written** (M5 stays blocked on counsel) |
| **C** | Decide **"photo verified"** — exclude from MVP, or human-review-only (§3.1) |
| **D** | Decide whether a **platform-signal contradiction is a hard block** (§14.4) |
| **E** | Approve the narrow **L1 opinion** engagement now |
| **F** | **CR-025** PITR deferral — still outstanding from before |

**Nothing is implemented until A is decided.** C and D change the schema, so they are
needed before the migrations are written.

---

## Sources

- [Apple — Age requirements for apps distributed in Brazil, Australia, Singapore, Utah, and Louisiana](https://developer.apple.com/news/?id=f5zj08ey)
- [Apple updates Declared Age Range API for national, state-level age assurance laws](https://www.biometricupdate.com/202602/apple-updates-declared-age-range-api-for-national-state-level-age-assurance-laws)
- [Apple rolls out age verification tools worldwide](https://techcrunch.com/2026/02/24/apple-rolls-out-age-verification-tools-worldwide-to-comply-with-growing-web-of-child-safety-laws/)
- [Android Developers — Understand age signals responses](https://developer.android.com/google/play/age-signals/understand-age-signals-responses)
- [Android Developers — Use Play Age Signals API (beta) V3](https://developer.android.com/google/play/age-signals/v3/use-age-signals-api)
- [Google Play Console Help — Requirements for apps with incidental dating or matchmaking features](https://support.google.com/googleplay/android-developer/answer/16838200?hl=en)
- [Google brings its age-assurance technology to Android developers worldwide](https://techcrunch.com/2026/07/29/google-is-rolling-out-its-age-assurance-tech-for-apps-worldwide-by-year-end/)
- [Countdown to Jan. 1, 2026: Mobile Developers Must Adopt Apple, Google APIs](https://technologylaw.fkks.com/post/102lxsp/countdown-to-jan-1-2026-mobile-developers-must-adopt-apple-google-apis-to-com)
