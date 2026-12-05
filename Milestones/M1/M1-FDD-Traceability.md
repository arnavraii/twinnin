# M1 — FDD Traceability

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.5 | Updated for FDD v2.6 Amendment G (CR-027) | 2026-10-31 | Product / Design / Engineering |

M1 scope item **11**: every screen and flow mapped back to the FDD requirement it satisfies.
Source: **FDD v2.4** (v2.0 baseline + Amendments A, B, C and D). Screen IDs from `M1-Screen-Inventory.md`.

Two directions are recorded: **forward** (requirement → screens), which proves coverage, and
**reverse** (screens with no requirement), which catches invention.

---

## 1. Forward — FDD requirement to screens

### FDD v2.0 core

| FDD | Requirement | Screens | Flow |
|---|---|---|---|
| 5.1 | Authentication & age assurance | ON-01…ON-21, AC-11, SY-11 | J1 |
| 5.2 | Profile & photos, 2–6, moderated | PB-02…PB-05, PB-17, AC-02, AC-03, DS-02 | J2 |
| 5.3 | Preferences & discovery; no exact location | PB-09…PB-12, PB-16, DS-01…DS-03, DS-09, DS-10, AC-04 | J3 |
| 5.4 | Matching; Play primary on match | DS-05, CN-03, CN-13, CN-14 | J3 → J4 |
| 5.5 | Game Now | PL-04…PL-07 | J8 |
| 5.6 | Invitations & lobby; live starts on both ready | PL-08…PL-12 | J4 |
| 5.7 | Game engine & catalog; distinct renderer per game | PL-02, PL-03, PL-13…PL-21 | J4 |
| 5.8 | In-game communication; temporary, not persistent | PL-22 | J4 |
| 5.9 | Intensity & consent; private, bilateral, no penalty | PL-23, PL-24, PB-14, AC-05 | J4 |
| 5.10 | Chemistry & results; private Keep Talking | PL-26, PL-27, PL-28 | J5 |
| 5.11 | Persistent chat & calls; mutual request only | CN-04…CN-11, PL-29 | J6 |
| 5.12 | Date planning & booking | DT-01…DT-19, BK-01…BK-04 | J7 |
| 5.13 | Safety & moderation | SF-01…SF-09, DS-08, CN-06, DT-16 | all |
| 5.14 | Notifications | PB-15, AC-06, SY-09 | all |
| 5.15 | Premium & entitlements; safety never paywalled | AC-12 | — |
| 6 | UX & visual design system | Deferred to M2 — M1 defines structure, not visual language | — |
| 7 | Core business rules | §2 below | — |
| 8 | Analytics | `M1-Jurisdiction-And-Assurance-UX.md` §7; M0 §6.2 | all |
| 9 | MVP acceptance criteria | §3 below | — |

### FDD v2.1 Amendment A

| FDD | Requirement | Screens | Flow |
|---|---|---|---|
| A1 | Jurisdictional scope & release gating | ON-10, ON-11, ON-12, AC-10 | J1 |
| A2 | Localization | AC-07, all surfaces via `M1-Localization-Layout.md` | all |
| A2.1 | Prompt parity | PL-14…PL-20 (constraint, not a screen) | J4 |
| A3 | Configurable age assurance; server-side resolution | ON-10, ON-13…ON-21, AC-11, SY-12 | J1, J9 |
| A4 | Cross-border matching; per-user vs per-pair rules | DS-01, PL-23, PL-24, DT-02, DT-03 | J3, J4, J7 |
| A5 | Date planning amendments | DT-03, DT-05, DT-08, DT-14, DT-15, SF-07 | J7 |
| A6 | Premium; CAD and USD | AC-12 | — |
| A7 | Notifications; recipient-local timezone | AC-06, DT-17 | J7 |
| A8 | New business rules | §2 | — |
| A9 | Analytics additions | As 8 above | — |
| A10 | Acceptance criteria additions | §3 |

### FDD v2.2 Amendment B — M1 resolutions

| FDD | Requirement | Screens | Flow |
|---|---|---|---|
| B1 | Progressive onboarding; unverified account is inert and invisible | ON-10 (moved before account), ON-22, PB-18, DS-11, AC-15 | J1, J2 |
| B2 | Comfort is a ceiling; every new pairing starts at Icebreaker | PB-14, AC-05, PL-12, PL-23, PL-24 | J4 |
| B3 | Temporary match conversation, explicitly modelled | DS-05, CN-03, CN-15 | J3 |
| B4 | Date options and per-user voting | DT-04, DT-20, DT-07, DT-12 | J7 |
| B5 | Game Now with no available player; explicit availability with expiry | PL-04, PL-05, PL-07 | J8 |
| B6 | Drinking-age pre-filter at type selection | DT-02, DT-03, DT-04 | J7 |

### FDD v2.3 Amendment C — M3 revisions

| FDD | Requirement | Screens | Flow |
|---|---|---|---|
| C1 | **Chemistry scoring must not fabricate precision** — documented rule plus sufficient relevant responses, else qualitative or unavailable | PL-26; `A2-Chemistry` | J4, J5 |
| C2 | Date options as an editorial list, not stacked containers | DT-04, DT-20; `C7-DateOptions` | J7 |
| C3 | Persistent chat preserves originating game and carried level; restrained contextual actions; not a game surface | CN-04, CN-15; `B4-ChatDark` | J6 |
| C4 | Consumer copy never states catalogue size | ON-02; `C1-Welcome`; store listings | J1 |

### FDD v2.4 Amendment D — M4 resolutions

| FDD | Requirement | Screens | Flow |
|---|---|---|---|
| D1 | **Prompt catalogue as locale-independent versioned source records with localized renderings**; option keys, relevance and safety tagged once; servability at round construction | PL-14…PL-18 (engine constraint); `G1`–`G5` | J4 |
| D2 | Neutral chemistry bands ("Different takes"); thresholds explicitly provisional; **no session numeral at MVP**; fail-safe preserved | PL-26; `Chemistry` board | J5 | — |

### FDD v2.5 Amendment E — M5 architecture gate resolutions

Amendment E is predominantly **architectural**, so most requirements trace to an enforcing
boundary rather than to a screen. That is the correct trace: a requirement whose whole purpose is
that **no** surface can violate it has no single screen. Recorded explicitly so the coverage
result is not read as a gap.

| FDD | Requirement | Surface / boundary | Flow |
|---|---|---|---|
| E1 | **Authoritative state authored only by the server**; RLS is defence in depth; no client write path | Service boundary — every game, matching, chemistry, consent and verification mutation. Expressed on `G1`–`G5`, PL-14…PL-18, PL-26 as the absence of any client-authored outcome | J4, J5 |
| E2 | **Location minimization by purpose**; no persistent exact user coordinate; no location history; banded distance served | DS-01…DS-04 (Discover distance display), PL-02 (Game Now availability), DT-03 (venue search), onboarding jurisdiction resolve | J1, J2, J6 |
| E3 | **Audited events are durable records**, transactional with the change; logs are not the ledger | Verification state change, consent capture, policy edit, release-state promotion, deletion execution. No user-facing surface by design | — |
| E4 | **Every policy-derived decision records its policy version** | Age-assurance outcome, session ceiling, reachable ceiling, discovery eligibility, drinking-age gating, release-state check, retention class | J1, J3, J6 |
| E5 | **Assurance artefacts outside the application datastore**; minimum verification result only | AV-01…AV-08 (age assurance); the artefact never reaches a product surface, which is the requirement | J1 |
| E6 | Data location is a control, never a compliance claim; out-of-region processing documented independently | Privacy notice and consent surfaces; C17 register (not a product surface) | J1 |

---

### FDD v2.6 Amendment G — age eligibility (CR-027)

Amendment G changes the **gate**, so most requirements trace to the onboarding sequence and
to the service boundary. The screens affected are amended by
`M5/CR-027-UX-Amendment.md`; the M1 and M3 baselines are **not edited**.

| FDD | Requirement | Surface / boundary | Flow |
|---|---|---|---|
| G1 | **Age eligibility replaces mandatory assurance as the interaction gate** | Onboarding sequence (AV-01…AV-08 repurposed), DS-01…DS-04 discoverability gating, and the service boundary via `app.is_interactive()` | J1, J2 |
| G2 | **Five distinct concepts; never one generic `verified` state** | Verification-status UI (UX amendment §2.6); `age-eligibility-status` returns named independent fields | J1, J7 |
| G3 | Permitted evidence for eligibility | DOB entry ("Let's confirm you're over 18", repurposed); account verification; `age-eligibility-submit` | J1 |
| G4 | **Platform age signals are policy inputs, never compliance** — hard block on a trusted contradiction | **No product surface by design.** Client requests the signal and reports it; the server decides and never surfaces it | J1 |
| G5 | Stronger assurance is configurable, never universal | Camera permission and biometric consent, **retained for step-up only**; new "Additional verification required" interstitial | J1 |
| G6 | Scope unchanged (geography, 18+ floor, residency, minimization) | **No product surface by design** — a statement of non-change | — |

---

## 2. Business rules to enforcing surfaces

FDD 7 and A8. Every rule has a surface that enforces or expresses it.

| Rule | Surface |
|---|---|
| Only age-verified eligible adults interact | ON-08…ON-21 gate every root tab |
| 2 ≤ photos ≤ 6 for discoverability | PB-02, PB-04 |
| Block overrides discovery, game, chat, call, date | SF-04, enforced across DS/PL/CN/DT |
| No persistent chat from a one-sided Keep Talking | PL-27, PL-28, PL-30 |
| No escalation from one-sided approval | PL-23, PL-24 |
| No call without recipient acceptance | CN-07, CN-08 |
| No date Confirmed without both on the current version | DT-10, DT-11, DT-12 |
| No booking Confirmed without provider confirmation | BK-02, BK-04 |
| No interaction before jurisdiction resolved | ON-10 |
| No registration in a non-public jurisdiction | ON-11 |
| No biometric capture without prior consent | ON-14 |
| Effective intensity = min(both ceilings, accepted) | PL-23, PL-24 |
| No alcohol date type below the applicable drinking age | DT-03 |
| No prompt served without reviewed translations | PL-14…PL-18 (engine constraint) |
| No cross-jurisdiction pairing unless both public | DS-01, PL-05 |
| No unverified account is discoverable or may interact with another user (B1) | ON-22, DS-11, AC-15; enforced at every interaction endpoint |
| Every new pairing starts at Icebreaker, whatever the ceilings (B2) | PL-12, PL-23 |
| A temporary match conversation never becomes persistent except via connection (B3) | CN-15, PL-29 |
| A plan is Confirmed only when both users have voted for the same option (B4) | DT-20, DT-12 |
| No alcohol date type is offered where either user is below either home jurisdiction's drinking age (B6) | DT-02, DT-03, DT-04 |
| **No numeric chemistry dimension is displayed without a documented rule and sufficient relevant responses (C1)** | PL-26; enforced server-side — the API returns no value in the unavailable state |
| No consumer-facing copy states the catalogue size (C4) | ON-02, store listings, notifications |
| Chat carries no stage, light pool, game material, score or game chrome (C3) | CN-04 |
| **No prompt version is served unless a reviewed rendering exists for every required locale, checked at round construction (D1)** | PL-14…PL-18; enforced by the servability join |
| Scoring compares option keys, never rendered strings (D1) | Engine constraint |
| No chemistry band is worded as a deficit or styled as an error (D2) | PL-26 |
| No numeric session-level chemistry value is returned while no approved session rule exists (D2) | PL-26; enforced server-side |

---

## 3. MVP acceptance criteria to flows

FDD 9 and A10.

| Criterion | Flow | Prototype path |
|---|---|---|
| Verified user completes onboarding with 2–6 moderated photos, enters discovery | J1 + J2 | Yes |
| Two users match or use Game Now; complete one live and one turn-based path | J3, J8, J4 | Yes |
| Distinct interaction and rendering per game | J4 | Structure only — visual is M4 |
| Mutual consent gates intensity, connection, calls | J4, J5, J6 | Yes |
| Create, counter, confirm, cancel, calendar a date | J7 | Yes |
| Booking optional; state model and deep-link fallback exist | J7 | Yes |
| Block/report immediately prevents prohibited paths | all | Partial — entry points only |
| iOS and Android share the system, respect platform conventions | M1-UX-Architecture §3.1 | N/A |
| Correct assurance method per jurisdiction; non-public blocked and waitlisted | J1 | Yes |
| Full path completes in fr-CA with no untranslated string or layout break | all | Partial — layout rules defined, strings are M3 |
| Mismatched-locale session serves one prompt version in two languages | J4 | Constraint documented, not prototyped |
| Cross-border pair receives the notice before confirming | J7 | Yes |
| User moving jurisdictions is re-resolved and suspended if unmet | J9 | Yes |
| Biometric consent recorded before capture; destruction verifiable | J1 | Consent screen only |
| Alcohol date type withheld from an 18–20 pair proposing a US venue | J7 | Yes |

---

## 4. Reverse — screens without a direct FDD requirement

Checked to catch invention. **Nine** surfaces have no single FDD clause. None is new scope; each
is a structural or state consequence of a frozen decision. Recorded for explicit approval.

| Screen | Derived from | Justification |
|---|---|---|
| DS-09 Why am I seeing this? | FDD 5.3 + M0 §6.3 | Eligibility transparency without exposing distance. Reduces the "bad matches" report class |
| DS-10 Preferences shortcut | M0 §7.6 | Density mitigation — widening filters from an empty state |
| PL-07 No one available | M0 §7.6 | The expected Game Now outcome at MVP density. Absent from the FDD because the FDD predates the nationwide decision |
| PL-33 Partner disconnected | TDD 8, 16 | Realtime interruption has a user-facing consequence the FDD does not describe |
| PL-34 Leave game? | FDD 5.7 + M1-UX-Architecture P1 | A live game has another person in it; dismissal needs a consequence statement |
| CN-02 Upcoming dates strip | FDD 5.12 | IA consequence of not giving Dates a root tab (D-UX-01) |
| AC-09 Consent records | M0 C3, TDD B9 | Users must be able to see and revoke biometric consent |
| AC-10 Region status | FDD A3 | Transparency counterpart to invisible server-side resolution |
| SY-12 Suspended | FDD A3 | The suspended posture needs a surface, distinct from SF-09 restriction |

### 4.1 Resolved since v1.0

Six of the nine are now traced to FDD v2.2 Amendment B and are no longer untraced:

| Screen | Now traces to |
|---|---|
| PL-07 No one available | **FDD B5** |
| ON-22 Verify to continue (new) | **FDD B1** |
| DS-11 / AC-15 unverified postures (new) | **FDD B1** |
| CN-15 Temporary match conversation (new) | **FDD B3** |
| DT-20 Compare options and vote (new) | **FDD B4** |

Still untraced, and still justified as structural consequences rather than invention: DS-09
(P1, eligibility transparency), PL-33 (realtime interruption), PL-34 (leave confirmation),
CN-02 (component, not a screen), AC-09 (consent records), AC-10 (region status), SY-12
(suspended posture). **Seven, down from nine.**

---

## 5. Coverage result

| Check | Result |
|---|---|
| FDD v2.0 functional requirements 5.1–5.15 with ≥1 screen | **15 / 15** |
| FDD v2.1 Amendment A1–A10 with ≥1 screen or documented constraint | **10 / 10** |
| FDD v2.2 Amendment B1–B6 with ≥1 screen | **6 / 6** |
| FDD v2.3 Amendment C1–C4 with ≥1 screen | **4 / 4** |
| FDD v2.4 Amendment D1–D2 with ≥1 screen or documented constraint | **2 / 2** |
| FDD v2.5 Amendment E1–E6 with an enforcing surface or boundary | **6 / 6** — E3 and E6 have **no** product surface by design |
| FDD v2.6 Amendment G1–G6 with an enforcing surface or boundary | **6 / 6** — G4 and G6 have **no** product surface by design |
| Business rules (FDD 7 + A8) with an enforcing surface | **15 / 15** |
| MVP acceptance criteria mapped to a flow | **15 / 15** |
| Screens with no FDD trace | **7**, down from 9; all justified in §4 |
| FDD requirements with no screen | **1** — FDD 6, deferred to M2 by design |

---

## 6. Status

M1 deliverable 7, maintained as the live traceability record. Updated at the **M5 architecture
gate** for FDD v2.5 Amendment E (CR-019). The M1 screen baseline itself is unchanged and remains
frozen — Amendment E adds enforcing boundaries, not screens.
