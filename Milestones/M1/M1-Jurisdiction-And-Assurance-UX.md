# M1 — Age Assurance & Jurisdiction Gating UX

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | For M1 final approval | 2026-10-15 | Product / Design / Engineering |

M1 scope item **9**. Governed by M0 v1.0 §4.1, §7 and C1–C4, and FDD v2.1 A1 and A3.

This is the highest-funnel-risk area in the product: 40 of 161 inventory entries, and 25 of the
71 P0 unique screens, sit before a user sees a single candidate — and age-assurance completion
rate by jurisdiction and method is an M0 §6.3 guardrail. Every decision here trades legal defensibility against completion, and the trade must
be made deliberately rather than inherited from a provider's default screens.

---

## 1. The gating sequence

Four gates, in order. A user passes all four or does not interact with another person.

| # | Gate | Screen | When | Failure |
|---|---|---|---|---|
| G2 | **Jurisdiction resolved** | ON-10 | **Before account creation** (defect D-2) | — (resolution always completes; the outcome varies) |
| G3 | **Jurisdiction is `public`** | ON-10 → ON-11 | Before account creation | Waitlist, ON-12 |
| G1 | **Declared age** | ON-08 | With account credentials | ON-09, terminal and final |
| G4 | **Age assurance satisfied for that jurisdiction** | ON-13…ON-21 | **After profile build** (D-UX-02) | Retry → escalate → appeal |

**Two changes from v1.0.** G2 and G3 now run before account creation — previously six taps of
credentials were spent before a non-public region was discovered (`M1-Walkthrough.md` §4 D-2).
And G4 now runs after profile build rather than before it, per approved decision D-UX-02.

**No interaction with another person occurs before G4 passes.** Under progressive onboarding a
user may hold an account and a complete profile while unverified; that account is invisible and
inert. Any gated action raises ON-22. See `M1-UX-Architecture.md` §5.1.

---

## 2. G1 — Declared age

- Date of birth entry, not an "are you 18?" checkbox. A checkbox is not a declaration the
  product can act on.
- Under-18 → **ON-09, terminal.** No retry, no corrected re-entry on the same attempt, no
  waitlist, no account held for future eligibility (M0 §4.1). The attempt is retained only as an
  abuse-control signal, and the screen does not say so.
- ON-09 copy is final and kind. It does not explain how to pass.

**Design obligation.** The DOB field must not teach the user the threshold before they answer.
No inline "must be 18+" hint adjacent to the input, no live validation that reveals the
boundary as they scroll a date picker.

---

## 3. G2 and G3 — Jurisdiction resolution and gating

### 3.1 Resolution is invisible and server-side

ON-10 is a short blocking interstitial. The user is never asked to select their region, never
shown the signals used, and never able to influence the outcome (FDD A3; TDD B1).

**What the user must never see:** the signal precedence, which signal won, that signals
conflicted, or that an account was flagged for review. Exposing any of it is an invitation to
spoof.

**What the user must be able to see, later:** AC-10 Region status — the jurisdiction currently
applied and what it affects (available content levels, date types, the verification method they
completed). This is a transparency obligation, not a control.

### 3.2 Non-public jurisdiction → waitlist

ON-11 is the product's first and most common refusal at launch, since most jurisdictions will be
non-`public` on day one (M0 §7.2).

| Requirement | Rationale |
|---|---|
| Frame as **"not yet here"**, never as rejection or error | A jurisdiction's state is a product roadmap fact, not a judgement about the user |
| Capture **locale and coarse region only** | M0 §7.2 permits nothing more, and collecting more from a user who cannot be served is indefensible |
| No account is created | Avoids an unverified account in a jurisdiction with unresolved obligations |
| No date estimate | Gates are compliance-driven; a missed estimate is worse than none |
| Offer notification on availability | The only onward route available |
| Available in **both locales** regardless of jurisdiction | A francophone in a non-public region still reads the refusal (M0 §8.1) |

### 3.3 Closed beta

A `closed_beta` jurisdiction behaves as `public` for invited users and as non-public for
everyone else. The uninvited user sees ON-11. **They are never told a beta exists** — that would
make the waitlist a queue to argue about.

---

## 4. G4 — Age assurance

### 4.1 Method-agnostic shell

The permitted methods and escalation threshold are jurisdiction policy (TDD B2). The UX is a
**fixed shell with a variable middle**:

```
ON-13  Explainer        ← same structure in every jurisdiction
   ├── [conditional] ON-14 Biometric consent
   ├── variable: ON-15 face check | ON-16 document | ON-17 alternative
ON-18  Pending          ← same in every jurisdiction
   ├── ON-19 retry  ├── ON-20 escalate  └── ON-21 appeal
```

The shell is identical everywhere so M2 designs one flow, and only the middle step varies. A
jurisdiction change alters which middle step runs — never the navigation shape
(M1-UX-Architecture §5).

### 4.2 ON-13 — the explainer

Carries most of the completion risk. Before any capture, it states in plain language:

- what will be checked, and that the purpose is confirming adulthood — not identity, not gender;
- what is captured and what is **not retained** (no raw government ID by default — FDD A3);
- roughly how long it takes;
- that an alternative method exists, with a visible route to it.

**The alternative is surfaced here, not after a failure.** M0 C4 makes the non-biometric path a
right. A user uncomfortable with a face scan must be able to decline before being scanned, not
after failing.

### 4.3 ON-14 — biometric consent

The single most legally consequential screen in the product (M0 C3).

| Rule | Source |
|---|---|
| **Full screen, never a sheet** | M1-UX-Architecture §3.3 — a dismissible surface is not a consent |
| Rendered **only** where jurisdiction policy requires it | TDD B2 |
| **Before capture**, never after, never concurrent | M0 C3 |
| States purpose, what is captured, retention period, destruction schedule, and that it is never sold | M0 C3 |
| Affirmative action required — no pre-ticked box, no continue-implies-consent | M0 C3 |
| Decline is a **first-class button**, equal in prominence, routing to ON-17 | M0 C4 |
| Retention period rendered **from policy**, never hardcoded in copy | TDD B4 — the period is not fixed ahead of the legal evaluation |
| Legally-reviewed translation in every required locale | M0 §8.5 |
| Consent recorded against the policy version in force, visible later at AC-09 with revocation | TDD B9 |

**Copy constraint for M2:** this screen cannot be optimised for conversion. Dark patterns here —
a de-emphasised decline, a pre-scrolled acceptance, consent bundled with terms — convert a
compliance control into a liability. It is the one screen where friction is the feature.

### 4.4 ON-17 — the alternative path

- Reachable from ON-13 and from ON-14's decline.
- Never labelled as lesser, slower or a fallback. Neutral framing: "Choose how to verify."
- Available in every jurisdiction, including those not requiring biometric consent — a user who
  simply does not want a face scan is entitled to it.
- Also the **accessibility path**: a user who cannot complete a face capture (camera denial,
  motor or visual impairment, no front camera) reaches it without having failed first (M1-State-Model §6).

### 4.5 ON-18 to ON-21 — pending, retry, escalation, appeal

| Screen | Rules |
|---|---|
| ON-18 Pending | Backgroundable; notifies on completion; states what is happening; never an unbounded silent spinner |
| ON-19 Retry | States that the check did not complete — **never that the user looks underage**. Offers retry and the alternative method |
| ON-20 Escalation | Triggered by the jurisdiction threshold. Framed as an additional step, not a suspicion |
| ON-21 Appeal | **Mandatory.** An automated age decision with no human route is both a product failure and a regulatory exposure. Reachable from ON-19 and ON-20 |

Retry attempts are bounded; the bound is policy, not copy. Exhausting retries routes to ON-21,
never to a dead end.

---

## 5. Re-resolution and the suspended state

A strong-signal jurisdiction change (new billing region, sustained new geolocation) triggers
re-resolution (FDD A3). If the new jurisdiction's requirement is unmet:

```
AC-11 Re-verification needed   [interstitial]
        │
SUSPENDED
  reachable:     CN-01 read-only · AC-* · SF-* · help · legal · data rights · delete
  not reachable: DS-* · PL-* · new messages · calls · new date plans
  preserved:     connections · chat history · confirmed plans (view-only) · consent records
        │
ON-13 → ON-18  re-assurance ──► restored
```

Three design obligations:

1. **Visually and tonally distinct from SF-09 account restriction.** A restriction is something
   the user did; a suspension is something the world did. Conflating them reads as an accusation
   (M1-State-Model §7).
2. **The preserved-state inventory is shown, not merely true.** AC-11 should say what is kept.
   A user who fears they have lost their connections by moving will not re-verify.
3. **Confirmed date plans remain visible.** A suspended user may have a date tomorrow with a
   person they can no longer message. Hiding the plan is the worse failure; DT-13 stays
   reachable read-only, with safety resources intact.

---

## 6. Jurisdiction's effect on the rest of the product

Jurisdiction changes content and availability, never navigation (M1-UX-Architecture §5).

| Surface | Jurisdiction-conditional behaviour |
|---|---|
| PL-23/24 escalation | Available levels capped by the **lower** of the two jurisdictions' ceilings, composed with the consent ceiling (FDD A4) |
| DT-02/03 date types | Alcohol types gated on the **venue's** jurisdiction drinking age, applied to **both** users (M0 §4.1) |
| DT-08 cross-border notice | Rendered when the venue is in the other country; blocking, both users |
| DS-01 eligibility | Candidates only from `public` jurisdictions (FDD A1) |
| SF-07 resources | Per-jurisdiction crisis lines and support; 911 needs no branching |
| AC-08 data rights | Flows driven by the user's `data_rights_regime` (TDD B10) |
| AC-12 premium | CAD or USD by store region (M0 C12) |

**None of these adds or removes a screen.** Each is a state of an existing surface — which is
what keeps the inventory at 156 rather than at 156 × jurisdictions.

---

## 7. Funnel instrumentation

Required at every gate, segmented by jurisdiction, method and locale (M0 §6.1, §6.2):

`signup_started` · `jurisdiction_resolved` · waitlist captured · `assurance_method_selected` ·
biometric consent shown / accepted / declined · capture started / completed / failed ·
`assurance_escalated` · appeal opened · `age_verified` · abandonment at each step.

The guardrail is **age-assurance completion rate by jurisdiction and method** (M0 §6.3). A method
that performs acceptably in one jurisdiction and badly in another is the expected failure mode,
and only per-jurisdiction segmentation will show it.

---

## 8. Resolved since v1.0

**D-UX-02 is decided: progressive onboarding.** Account and profile are built before age
assurance; assurance is required before discoverability or any interaction. The rationale
accepted was that placing the highest-friction step before any product value maximises
abandonment, and that the data-handling objection to a partial unverified profile is answerable
with a retention and deletion policy rather than by reordering the flow.

The retention obligation that follows is recorded as a condition, not a number: an abandoned
unverified account is deleted on a schedule set by the M0 C16 multi-regime reconciliation. No
period is hardcoded in design or copy ahead of that work.

---

## 9. Status

M1 deliverable 5. No M2 work, no scaffolding, no application code, no infrastructure. No
age-assurance vendor has been approached or selected.
