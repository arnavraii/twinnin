# Milestone Plan v2.2 — Amendments A and B

## Amendment A - Canada + USA Launch (v2.1)

> This amendment revises the v2.0 milestone plan for nationwide Canada and United States launch. The M0-M13 structure is unchanged. It is additive: v2.0 content not named here stands.

### C1. M1 and M2 are swapped (CR-001, approved 2026-10-15)

M1 is UX Architecture, with the approved clickable low-fidelity flow as its exit gate. M2 is Brand + Design System, with the approved design system as its exit gate. The deliverable lists in section 3 swap with the milestones, except that motion language, haptics and sound principles remain with the design system in M2.

Rationale: a design system is a set of answers to layout and component problems, and the answers are better once the full screen inventory, edge states and navigation model exist. This matters more under this amendment, because every screen now has a bilingual variant and jurisdiction-conditional states. Section 5 build-order items 2 and 3 swap accordingly.

M0 and M3 through M13 are unchanged in both number and name.

### C2. Revised durations

Added effort against the v2.0 baseline. These are scope additions, not re-estimates of existing work. Full driver detail is in the revised M0 section 12.3.

| ID | Milestone | v2.0 | Added | Revised |
|---|---|---|---|---|
| M0 | Product & Scope Lock | 1 wk | +1 wk | 2 wk |
| M1 | UX Architecture | 1-2 wk | +1 wk | 2-3 wk |
| M2 | Brand + Design System | 1-2 wk | +0.5 wk | 1.5-2.5 wk |
| M3 | High-Fidelity Core Screens | 2-3 wk | +1 wk | 3-4 wk |
| M4 | Game Experience Prototype | 2-3 wk | +2-3 wk | 4-6 wk |
| M5 | Backend Foundation | 2-3 wk | +3-4 wk | 5-7 wk |
| M6 | Discovery + Matching | 2-3 wk | +1 wk | 3-4 wk |
| M7 | Game Engine | 3-5 wk | +1 wk | 4-6 wk |
| M8 | Connection + Communication | 2-3 wk | +0.5 wk | 2.5-3.5 wk |
| M9 | Date Planning | 2-3 wk | +1 wk | 3-4 wk |
| M10 | Premium + Operations | 1-2 wk | +0.5 wk | 1.5-2.5 wk |
| M11 | Security / QA / Closed Beta | 2-4 wk | +2 wk | 4-6 wk |
| M12 | Launch | 1-2 wk | +1 wk | 2-3 wk |
| M13 | Scale & Optimize | Ongoing | - | Ongoing |

These figures are a PLANNING RANGE, not a commitment or a baseline to be tracked against. A schedule reforecast is a required deliverable at M4 exit, when the actual bilingual authoring rate, the legal findings and the jurisdiction policy scope are known. No downstream commitment is made against these numbers before that reforecast.

Gross total rises from 24-38 weeks to roughly 40-55 weeks. The gross figure overstates calendar impact: translation runs in parallel with M2-M4 once M1 fixes the string inventory, legal work runs in parallel with M1-M4 and need only land before M5 exit, and per-jurisdiction gate clearance parallelises across jurisdictions and continues after first launch. The realistic critical-path addition is roughly 9-12 weeks, giving 33-50 weeks to first public launch in the first jurisdictions, with the remainder reaching public state on a rolling basis.

The largest irreducible item is M5's jurisdiction and compliance foundation, which cannot be parallelised against itself and gates everything downstream.

### C3. Added scope by milestone

| ID | Added scope |
|---|---|
| M0 | Jurisdiction strategy; localization scope; cross-border matching; compliance register; cost, dependency and schedule analysis |
| M1 | Bilingual layout constraints; jurisdiction-conditional states; Game Now empty and low-availability states as first-class surfaces; waitlist flow for non-public jurisdictions; self-describe identity paired with a matching category; interest taxonomy final list |
| M2 | Type scale and component sizing for 15-25 percent French text expansion |
| M3 | French variants of core screens reviewed as designs; assurance-method variants; cross-border date notice |
| M4 | Bilingual authoring across 5 games and 4 intensity levels; per-prompt moderation rubric in both languages; independent French content-boundary review; text expansion inside composed game art |
| M5 | Jurisdiction policy engine and resolution service; per-jurisdiction assurance method matrix; biometric consent and destruction; non-biometric method; three data-rights regimes; multi-regime retention policy; release-state machinery; storage-region posture |
| M6 | Cross-border eligibility; per-pair policy intersection; jurisdiction and locale segmented analytics |
| M7 | Prompt parity and translation-gated prompt versioning; locale-independent scoring |
| M8 | Timezone-correct notifications with quiet hours |
| M9 | Drinking-age gating by venue jurisdiction for both users; cross-border travel notice; venue-currency display; per-jurisdiction safety resources |
| M10 | Dual CAD/USD SKUs with tax and banking for both storefronts; bilingual moderation tooling |
| M11 | Per-jurisdiction compliance matrix testing; bilingual QA; accessibility against both regimes; legal sign-off per jurisdiction gate; metro-concentrated beta; cross-border functionality tested before release |
| M4 exit | Schedule reforecast against observed bilingual authoring rate, legal findings and jurisdiction policy scope |
| M12 | Two storefronts; staged rollout by jurisdiction rather than a single release |
| M13 | Additional jurisdictions and locales; multi-region storage if measured need arises |

### C4. Jurisdiction release gating (amends M12)

M12 no longer represents a single launch event. It launches the first wave of jurisdictions, and subsequent jurisdictions reach public state on a rolling basis as their gates clear. The staged rollout required by v2.0 M12 is explicitly geographic.

A jurisdiction reaches public state only when all ten readiness gates in the revised M0 section 7.3 pass, each with a named owner and a dated record: a valid age-assurance method configured and live; a jurisdiction-valid biometric consent and destruction flow or a configured non-biometric method; required locales complete and human-reviewed; valid privacy notice and terms with functional data-rights flows; content boundary reviewed against local law in every required language; moderation coverage in required languages during local active hours; drinking-age and date-type configuration loaded and tested; store age rating approved for the storefront; support coverage and escalation staffed in required languages; and named owner sign-off recorded in the release register.

Moving a jurisdiction backward is a supported operation rather than an incident.

Sequencing priority for public jurisdictions, in order: compliance readiness, product quality, and user density. A public cross-border metro pair is NOT a first-wave launch requirement. Cross-border functionality must be tested before release, but that is an M11 test obligation rather than a constraint on which jurisdictions go public first.

### C5. External dependencies with milestone deadlines

These are external and have lead times. Two should be started before M1: legal, because it gates age-assurance vendor selection and therefore M5; and translation, because UI strings are needed at M1, earlier than game content at M4.

| Dependency | Needed by | Risk if late |
|---|---|---|
| External counsel - US multi-state age-verification survey and biometric privacy opinion | M0 sign-off / M5 start | Blocks vendor selection; stalls M5 |
| Age-assurance vendor - both countries, biometric-compatible terms, non-biometric fallback, bilingual hosted screens | M5 | Blocks readiness gates 1 and 2 in every jurisdiction |
| Privacy counsel - Quebec Law 25 privacy-impact assessment | M5 | Blocks Quebec and the storage-region decision |
| fr-CA translation vendor and Quebecois reviewer | M1 for UI, M4 for game content | Blocks readiness gate 3; blocks Quebec; delays M4 exit |
| French-capable moderation staffing | M11 | Blocks readiness gates 6 and 9 for Quebec |
| Calling provider with Canada and US coverage | M8 | Blocks M8 |
| Venue and activity data covering both countries including cross-border metros | M9 | Degrades M9 to a thinner experience |
| Apple and Google dual-storefront tax and banking setup | M10 | Blocks dual-currency billing and paid launch |

### C6. Governance additions (amends section 6)

- No work proceeds ahead of the active milestone, which is named in MILESTONE-TRACKER.md. Work belonging to a later milestone is out of scope even when trivial or adjacent.
- No change to FDD or TDD architecture is implemented without a recorded change request in CHANGE-REQUESTS.md and explicit approval.
- No application code is written before the M4 approval gate. Scaffolding, schema, configuration, CI and example components all count as code.
- MILESTONE-TRACKER.md is the single authority for milestone numbering and for which milestone is active. Where it and this document disagree, the tracker governs until this document is amended.
- A milestone delivering a user-facing surface is not complete unless that surface is complete in every required locale.
- No jurisdiction is marked publicly available without its ten-gate record and a named approver.

## Amendment B — CR-008 resolved in place (v2.2)

> Approved 2026-10-15 with M1.

Amendment A C1 swapped M1 and M2, but the document body below it still read the pre-swap order,
so a reader who stopped before the amendment got the wrong sequence. **v2.2 corrects the body
itself**, and the amendment is now a record of the change rather than the only place it is true:

- Section 2 summary table: the M1 and M2 rows are swapped in place.
- Section 3: the headings are renamed, and each milestone's deliverable bullets moved with it.
  "Motion language, haptics, sound principles" stays with the design system in M2.
- Section 5 build order: items 2 and 3 exchanged.
- The header note records the correction.

### C7. M1 exit, recorded

M1 completed with twelve deliverables. The screen inventory was classified before M2 so that
M3 plans against bespoke compositions rather than navigational destinations:

| | Count |
|---|---|
| Inventory entries | 161 |
| **P0 unique screens** | **71** |
| M3 owns | 61 |
| M4 owns, incl. 5 irreducible game renderers | 10 |
| P0 sheets | 17 |
| P0 states / variants | 54 |
| Blocking-interstitial family | 1 family, 14 variants |
| P1 deferred | 2 |

A structured walkthrough of ten critical journeys found one backtrack and two intentional dead
ends across 100 taps; both navigation defects it surfaced were fixed under CR-009 and CR-010.
