# TDD v2.7 — Amendment G (age eligibility, CR-027)

## Amendment G - Age Eligibility (v2.7)

> This amendment implements CR-027, approved 2026-10-31. Standard MVP onboarding no longer requires any biometric method. Age ELIGIBILITY replaces mandatory assurance as the interaction gate, and the method combination is selected by jurisdiction, platform and product policy. It is additive: requirements not named here are unchanged. The assurance architecture is preserved in full, not dismantled.

### G1. The age-eligibility gate (amends B13, E1, F4)

Interaction is gated on age eligibility, held as a dedicated state on the user record and resolved by a single function so the inert-and-invisible rule exists in exactly one place. The assurance-attempt state machine is retained and re-scoped to the step-up lifecycle; it is no longer the gate.

| State | Meaning |
|---|---|
| unknown | No determination yet. Inert and invisible |
| eligible | Satisfies the applicable age requirements |
| ineligible | Does not satisfy them. Inert and invisible |
| additional_required | A further required check must complete before interaction |

- Eligibility transitions are validated against an explicit table of legal edges, each naming the actor types permitted to cause it. A transition absent from the table is refused.
- Only the service may cause a transition INTO eligible. A user may never declare their own eligibility, and an unattended job may never grant it.
- There is no transition from ineligible directly to eligible. A block is cleared by passing a check, routed through additional-verification-required, never by fiat.
- Removing eligibility requires a stated reason, recorded in the audit ledger.
- An eligible user must name the policy identifier and version that judged them so. Enforced by a schema constraint.
### G2. Evaluation order (amends 7)

The evaluation function applies the following order. The hard block is checked FIRST, before any declaration is credited.

- 1. A trusted, available platform signal asserting the user does not meet the jurisdiction minimum results in ineligible.
- 2. A declared date of birth is required where policy requires it; its absence leaves the user unknown.
- 3. A declared age below the jurisdiction minimum results in ineligible.
- 4. A trusted signal that was available but returned no usable assertion results in additional-verification-required.
- 5. Missing account verification, where required, results in additional-verification-required.
- 6. A jurisdiction requiring universal step-up results in additional-verification-required.
- 7. Otherwise the configured combination is satisfied and the user is eligible.
- A jurisdiction with no configured requirement row FAILS CLOSED: the function raises and eligibility is not established.
### G3. Evidence and signal records (amends 12)

- Every evaluation writes append-only evidence rows naming the method class, whether it was satisfied, the jurisdiction, and the policy identifier and version. Detail is recorded as a code, never prose and never an age value.
- Every evaluation writes a platform-signal record carrying the source, type, availability, derived assertion, trust, evaluated jurisdiction, policy version, decision and timestamp - including when no signal was available, because absence is itself a fact that may be asked about.
- The returned age value or band is persisted ONLY where policy explicitly permits it. The default is not to persist it.
- Platform-signal records are not client-readable by any role, including the subject. No row-level security policy grants access and no product surface reads them.
- Three audit event classes are added and are atomic with their state change: age eligibility changed, age eligibility evaluated, and platform age signal recorded.
### G4. API boundary (amends 8, E1)

| Endpoint | Gate | Purpose |
|---|---|---|
| age-eligibility-submit | None - the caller is who needs it | Declared date of birth plus any platform signal. The SERVER evaluates; the client never does |
| age-eligibility-status | None | Returns the five concepts as named independent fields. Never a single verified boolean |
| assurance-start | None | STEP-UP ONLY. Refuses unless policy, risk or a report requires it |
| consent-withdraw | None | Withdrawal is never blocked |
| All other endpoints | Age eligible | Gating is opt-out by explicit flag, never by omission |

- Trust in a platform signal is DERIVED SERVER-SIDE from the named source and the reported availability. A client may report a signal; it may never assert that its signal is trusted.
- The client reports a declared date of birth as a date. It never pre-computes an age and never interprets a signal.
- Declared dates of birth and returned age bands are never logged (rule 50).
### G5. Preserved architecture

The following are retained unchanged and are verified by test to be present: the verification state machine, the provider abstraction, exact once-consumable provider-attempt correlation, jurisdiction policy configuration, consent records, policy-version recording, transactional audit, provider-held artefact architecture, artefact exclusion from the primary database and its backups, the destruction workflow, withdrawal and revocation handling, retention-policy configuration, fail-closed behaviour, and non-biometric method support.

- Non-biometric method support is promoted from fallback to default.
- No photo-verification column, table or workflow exists in MVP, verified by a test that scans for them.
