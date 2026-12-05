# M6 — Onboarding Measurement Record

| Version | Status | Date |
|---|---|---|
| 1.0 | **RECORD — two measurements, not a comparison** | 2026-10-31 |

> **These two figures must not be presented as a before and after.** They measure
> different journeys. Saying "28 screens became 5" would be false, and it is the single
> thing this document exists to prevent.

---

## 1. The historical baseline — PRESERVED, NOT SUPERSEDED

**33 taps / 28 screens to first candidate.**

- Approved at M1, recorded for guardrail monitoring and **explicitly not accepted as
  adequate** (CLAUDE.md rule 19).
- It measures the **whole journey to a first candidate**, pre-CR-027: jurisdiction
  resolution, account creation, the **complete profile builder**, age assurance, and entry
  into discovery.
- It is **unchanged** by anything in M6. It remains the figure of record for the full
  journey, and it is the figure a change request must still argue against before a step is
  added to onboarding.

Where it lives: `M1/M1-Final-Exit-Report.md`, `M1/M1-Walkthrough.md`, `MILESTONE-TRACKER.md`.
None of those were edited.

## 2. The M6 measurement — the IMPLEMENTED ELIGIBILITY SEGMENT ONLY

**5 navigational screens / 4 taps / 5 typing interactions / 0 OS permission prompts.**

Measured by driving the real widget tree, not estimated from a design
(`app/test/onboarding_measurement_test.dart`; raw output `build/onboarding-measurement.txt`).

| Metric | Path A (standard) | Path B (fallback) | Path A-blocked |
|---|---|---|---|
| Navigational screens | 5 | 5 | 3 |
| Taps | 4 | 4 | 2 |
| Typing interactions | 5 | 5 | 1 |
| OS / platform permission prompts | 0 | 0 | 0 |
| External waits | 3 | 3 | 1 |
| Blocking states | 0 | 0 | 1 |
| Backtracks | 0 | 0 | 0 |
| Dead ends | 0 | 0 | 1 (by design, M0 §4.1) |

Route: `ON-02 Welcome → ON-08 Date of birth → ON-05 Account contact →
ON-06 Verification code → Discover`.

**Scope of this figure, stated so it cannot be misread:** it covers the eligibility
segment **as implemented in M6** — welcome, declared date of birth, account contact,
verification code. It does **not** include jurisdiction resolution, the profile builder,
photo upload, preferences setup, or anything else that stands between a verified account
and a first candidate. **The profile builder does not exist yet.**

**Why Path A and Path B are identical.** Under CR-027 the platform age signal is a silent
server-side input, not a step: a sufficient signal adds no screen, and an unavailable
signal is not a negative signal. The paths diverge only at a hard block, which is
**terminal rather than longer** — one deliberate dead end, counted rather than hidden.

## 3. What would make the two comparable

A like-for-like figure requires the full journey to a first candidate to exist. That means
at minimum the profile builder, preference setup and discovery entry — M7 and later. Until
then:

- the **33 / 28** figure stands as the measurement of the full journey;
- the **5 / 4** figure stands as the measurement of the implemented eligibility segment;
- **neither is evidence about the other**, and no reduction may be claimed or implied from
  the difference between them.

**Carried forward:** re-measure the full onboarding journey, by the same method, once the
complete profile-building journey exists. At that point this document gains a third
measurement and the comparison becomes legitimate — not before.
