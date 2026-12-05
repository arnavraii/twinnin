# FDD v2.6 — Amendment G (age eligibility, CR-027)

## Amendment G - Age Eligibility (v2.6)

> This amendment implements CR-027, approved 2026-10-31. Standard MVP onboarding no longer requires any biometric method. Age ELIGIBILITY replaces mandatory assurance as the interaction gate, and the method combination is selected by jurisdiction, platform and product policy. It is additive: requirements not named here are unchanged. The assurance architecture is preserved in full, not dismantled.

### G1. Age eligibility replaces mandatory assurance as the interaction gate (amends B1, 5.2)

PREVIOUS RULE: mandatory age assurance through a stronger verification flow before interaction. NEW RULE: mandatory age ELIGIBILITY before interaction, with the assurance method selected according to jurisdiction, platform and product policy. Biometric methods are not part of standard MVP onboarding.

The standard flow is: account creation, declared date of birth, account verification, profile creation, jurisdiction and platform age-eligibility checks, then eligible for interaction.

- A user must satisfy the applicable 18+ eligibility requirements before becoming discoverable or interacting with another user. An account that is not age eligible remains INERT AND INVISIBLE: no discoverability, likes, matching, Game Now, play, chat, calls or date plans. Enforced at the service boundary, never in the client.
- Eligibility is NEVER an unchecked self-declaration. It requires the combination configured for the jurisdiction, and where no combination is configured, eligibility cannot be established and the user stays inert.
- A declared date of birth alone never establishes eligibility.
### G2. Five distinct concepts, never one generic verified state

A single verified badge or state must not stand for all of the following. Each is independent, and none implies another.

| Concept | Meaning | MVP |
|---|---|---|
| Age eligible | Satisfies the currently applicable age-access requirements | Yes - the gate |
| Account verified | Phone or email verification completed | Yes |
| Photo verified | Optional profile or photo authenticity verification | NOT IN MVP |
| Identity verified | Stronger identity verification | NOT IN MVP |
| Additional age verification required | Cannot interact until a further required check completes | Yes |

- AGE ELIGIBILITY DOES NOT ESTABLISH IDENTITY, and must never be presented or modelled as though it does.
- Photo verification and identity verification are not implemented in MVP. They remain distinct concepts and are reported as named unimplemented capabilities rather than as false values, so that their absence cannot be mistaken for a negative result.
### G3. Permitted evidence for age eligibility

The combination required is configured per jurisdiction and per policy version. Permitted evidence classes:

- Declared date of birth.
- Account verification by phone or email.
- Platform age signals from Apple or Google, where available.
- Payment signals, as weak corroboration only and never sufficient alone.
- Fraud and risk signals, which may require a further check rather than establishing eligibility.
- Reports indicating possible underage use, which require a further check.
- Stronger assurance, including document and biometric methods, ONLY where jurisdiction policy, a platform requirement, a fraud or safety condition, or an approved product decision requires it.
### G4. Platform age signals are policy inputs, never compliance in themselves

Apple and Google provide age signals that return an age range or category rather than a date of birth. These are INPUTS TO THE POLICY ENGINE. Platform behaviour is not hardcoded into the domain model, and a platform signal is not evidence of statutory compliance. Apple states expressly that developers may have separate obligations to independently confirm that their users are adults.

- A trusted, available platform signal asserting that the user does NOT satisfy the jurisdiction minimum age makes the user interaction-ineligible. This is a HARD BLOCK.
- The hard block is NOT implemented as equality between a declared date of birth and a platform age value. Only the signal's own assertion about the jurisdiction minimum is consulted.
- A signal that is unavailable, unsupported or not requested is NOT a negative signal. Evaluation continues through the configured eligibility policy.
- A signal asserting a band at or above the minimum establishes age eligibility for dating. Separately age-restricted features, such as drinking-age gating, remain governed by their own rules.
- A platform age signal is NEVER exposed to another user, at any precision.
- Where the platform's terms prohibit long-term storage of age data, the returned value is not persisted. Only the derived assertion, the source, the availability, the evaluated jurisdiction, the policy version, the decision and the timestamp are retained.
### G5. Stronger assurance is configurable, never universal (amends 5.2)

The assurance architecture is retained in full. Its scope narrows from universal onboarding to step-up.

- Stronger assurance is not available on demand. It requires the user to be in the additional-verification-required state AND the method to be permitted by jurisdiction policy.
- A biometric method additionally requires a live prior consent record, and cannot be enabled in a jurisdiction without a policy row.
- ANY future activation of biometric processing requires the applicable legal and privacy review before it is enabled in that jurisdiction. This is a mandatory pre-activation gate, not a recommendation.
- A report of suspected underage use removes discoverability immediately and requires a further check.
### G6. What this amendment does not change

- Canada and all fifty US states plus DC as target availability, with per-jurisdiction release and readiness gating.
- The 18+ product requirement, with no jurisdictional variation in the floor.
- Jurisdiction policy rows, the waitlist capability, the privacy and data-minimization architecture, the Canadian primary data region, location minimization, and the moderation and safety requirements.
