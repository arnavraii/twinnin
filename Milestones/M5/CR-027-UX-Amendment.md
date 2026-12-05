# CR-027 — UX Amendment to the M1 and M3 Baselines

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.0 | **APPROVED — amendment to frozen baselines, applied by reference** | 2026-10-31 | Product owner / Design |

CR-027 directs that affected specifications be updated **through amendments rather than
rewriting frozen baselines**. The M1 screen inventory and the M3 screen designs are
**not edited**. This document is the amendment, and it governs where it and the frozen
baselines disagree.

**Scope discipline:** only the nine screen families CR-027 named are touched. No unrelated
screen is redesigned.

---

## 1. The change in one line

The onboarding sequence no longer routes every user through a facial scan. It routes them
through a **declared date of birth, account verification, and a platform age signal where
one is available.**

**Previous:** account → profile → **age assurance (camera, consent, scan)** → discoverable
**Revised:** account → **DOB** → **account verification** → profile → **eligibility check**
→ discoverable

---

## 2. Screens amended

### 2.1 Onboarding sequence — AMENDED

| Step | Before | After |
|---|---|---|
| Jurisdiction resolve | Unchanged | Unchanged |
| Account creation | Unchanged | Unchanged |
| **Age** | Deferred to the assurance flow | **Declared DOB entry, early** |
| **Account verification** | Not in the critical path | **Phone or email, before eligibility** |
| Profile creation | Before assurance | Unchanged in position |
| **Eligibility check** | Camera + consent + scan | **Silent server evaluation.** No user-facing step unless it returns `additional_required` |
| Discoverable | On verification | **On eligibility** |

**Net effect on the approved baseline of 33 taps / 28 screens (rule 19): fewer taps.** The
camera-permission, biometric-consent and scan screens leave the standard path. **The new
count must be re-measured, not estimated** — rule 19 forbids treating structural validity
as acceptance, and the same discipline applies to an improvement.

### 2.2 "Let's confirm you're over 18" — REPURPOSED

| | |
|---|---|
| Was | A preamble explaining the forthcoming scan |
| Now | **The DOB entry screen itself** |
| Copy direction | States the 18+ requirement plainly and asks for a date. No mention of a scan, a camera or a face |
| Must not | Imply that entering a date proves anything, or that it is a formality |
| Surface class | Unchanged — Class C Workshop, light-biased (M3 Rule 1) |

### 2.3 Camera permission — REMOVED FROM STANDARD PATH

Retained in the design system for **step-up only**. A user who never triggers step-up never
sees it, and the standard onboarding must not pre-request camera permission "in case".

**This is the single largest friction reduction in the amendment**, and also the largest
privacy improvement: most users will never be asked for camera access at all.

### 2.4 Biometric consent — REMOVED FROM STANDARD PATH

Retained for step-up only, unchanged in content. Rule 12 still binds wherever it appears:
**consent is recorded before any capture, never alongside it.**

Note for design: because this screen is now rare, it must not assume the user has seen any
prior scan-related context. It needs to stand alone.

### 2.5 Alternate verification — PROMOTED

Was presented as the fallback for users who could not or would not scan. **It is now the
primary path**, so the framing must change: no "instead", no "alternatively", no implication
that the user has opted out of something better.

### 2.6 Verification-status UI — RESTRUCTURED, and this one matters

**The binding constraint: there is no single `verified` badge.** CR-027 forbids one generic
state standing for everything.

| Concept | Display | MVP |
|---|---|---|
| Age eligible | Not displayed as a badge at all. It is a **gate**, not an achievement | Yes |
| Account verified | May be shown to the owner. **Never to other users as a trust signal** | Yes |
| Photo verified | **Absent from MVP.** Not shown as "unverified" either — an unimplemented capability must not render as a negative | No |
| Identity verified | **Absent from MVP.** Same rule | No |
| Additional verification required | A blocking interstitial, in the existing family (D-UX-09) | Yes |

**The design risk to resist:** collapsing these into one tick mark because it looks cleaner.
A tick that means four different things is exactly what the CR prohibits, and in a dating
product a misleading trust signal is a safety problem, not a UI preference.

**Also binding: the platform age signal is never surfaced.** Not to the user, not to another
user, not as a badge, not as an explanation of why they were blocked.

### 2.7 Jurisdiction gating — UNCHANGED IN STRUCTURE

Same interstitial family and severity. Copy changes only: the blocking reason is now
expressed in terms of **eligibility requirements** rather than a verification step the user
failed to complete.

### 2.8 Profile discoverability gating — UNCHANGED IN EFFECT

Still inert and invisible until eligible. The only change is which server state decides it.
No screen change beyond wording.

### 2.9 "Additional verification required" — NEW

| | |
|---|---|
| Family | Existing blocking-interstitial family (D-UX-09), severity: blocking-but-resolvable |
| Trigger | Policy, a risk signal, or **a report of suspected underage use** |
| Must state | That interaction is paused, and what completes it |
| **Must not state** | **Why it was triggered**, where the trigger was a report. Disclosing that would identify the reporter and invite retaliation |
| Must not | Read as an accusation, or as punishment |

That last row is a safety requirement, not a copy preference. It is the same reasoning as
the M4 escalation beat: the *presence* of a difference can itself be the disclosure.

---

## 3. Copy that must change

| Where | Reason |
|---|---|
| Any onboarding copy promising a "quick scan" or "selfie check" | No longer the standard path |
| Any copy describing verification as a single step or single state | Five concepts, never one (FDD G2) |
| Any copy implying verification establishes who someone is | **Age eligibility does not establish identity** |
| Store listings or marketing claiming "verified users" | Would be a misleading trust claim in MVP |

Rule 34 still applies throughout: never hardcode a catalogue size in consumer copy.

---

## 4. What is NOT changed

Discover, Play, Connections, You; the five game renderers; chemistry surfaces; chat; date
planning; the Nocturne system; surface classes; motion; the accent-fill rule; the
interest taxonomy; localization layout. **None of these is touched.**

---

## 5. Obligations this creates

| # | Obligation | Owner | When |
|---|---|---|---|
| 1 | **Re-measure the onboarding tap and screen count** and record it against the M0 §6.3 guardrails | Design | Before the app shell's onboarding is built |
| 2 | Re-render the affected screens in fr-CA as designs, not string swaps (M0 8.4) | Design | With the screen work |
| 3 | Verification-status UI reviewed specifically against §2.6 | Design | Before implementation |
| 4 | Confirm the blocking-interstitial family absorbs the new variant without a new severity level | Design | With the screen work |

---

## 6. Status

Amendment approved and recorded. **The M1 and M3 frozen baselines are unedited**; this
document governs where they differ. Implemented in FDD G1–G2 and TDD G1–G4.
