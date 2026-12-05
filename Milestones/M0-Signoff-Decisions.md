# M0 Sign-off Decision Register

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **Decided 2026-10-15 — conditional sign-off. M0 not finally approved.** | 2026-10-15 | Product owner |

The seven decisions in `M0-Product-Scope-Lock.md` §15.1, each with options, recommendation,
rationale, impacts and lock-in. **All seven are now decided — see Outcomes below.** D-b and D-d
were modified by the product owner. **M0 remains active and is not finally approved. Nothing
here has been actioned: no infrastructure, no vendor, no spend, no M1 work, no code.**

## Outcomes — recorded 2026-10-15

| # | Recommendation | Outcome | Change record |
|---|---|---|---|
| D-a | Ratify as proposed | **Approved as recommended** | — |
| D-b | Single US region | **Modified — Canadian primary region**, subject to platform capability verification; no infrastructure yet; subprocessors documented independently; must not be represented as eliminating privacy assessments | **CR-004** |
| D-c | Enum only, no content | **Approved as recommended** — S4 retained in the domain model, no S4 content authored or shipped at initial launch | — |
| D-d | Criteria now, list at M11 | **Approved with modification** — criteria locked now, jurisdictions selected later on readiness and density evidence; **public cross-border metro pair is not a hard first-wave requirement** | **CR-005** |
| D-e | Scope and book now | **Approved as recommended** — booked so findings land before the M5 decision gate; no unnecessary full engagement now | — |
| D-f | Paid sample now | **Approved as recommended** — small paid sample validates provider and Québécois register; bulk when strings and content stabilise | — |
| D-g | Accept 33–50 wk | **Approved as a planning range only** — not a commitment; **reforecast required at M4 exit** | **CR-006** |

Accepted in principle on 2026-10-15 and not reopened here: Canada + USA as initial launch
countries; the four jurisdiction release states; registration and waitlist gating by readiness;
cross-jurisdiction matching only between `public` jurisdictions; jurisdiction rollback;
locale-independent versioned prompt ids; reviewed translation parity; per-user jurisdiction
rules; stricter-of-two per-pair rules; a mandatory non-biometric age-assurance path; biometric
legal evaluation before provider selection; rolling launch readiness.

---

## Summary — recommendations as originally put

Superseded by **Outcomes** above where they differ (D-b, D-d, D-g).

| # | Decision | Recommendation as put | Class |
|---|---|---|---|
| D-a | Taxonomy lists | Ratify as proposed | **A** |
| D-b | Storage region (C8) | Single US region, disclosed transfer, Law 25 PIA | **A** |
| D-c | Spicy intensity level (S4) | Model the enum, author no content | **B** |
| D-d | First-wave jurisdictions | Lock the criteria now, defer the list to M11 | **C** |
| D-e | External counsel | Scope and book now; full engagement lands before M5 start | **B** |
| D-f | Translation vendor | Paid sample now; bulk engagement at M3/M4 | **B** |
| D-g | Revised schedule | Accept 33–50 wk; hold levers 4 and 5 | **C** |

**Class A — irreversible or expensive after M1/M5:** D-a, D-b.
**Class B — decide now, changeable later:** D-c, D-e, D-f.
**Class C — safe to defer:** D-d, D-g.

Only **D-a** and **D-b** genuinely must be settled before M1. The rest are recommended now
because deciding is cheap, not because delay is structurally damaging.

---

## D-a — Ratify the taxonomy lists

| Field | |
|---|---|
| **Decision** | Ratify the gender identity, trans-visibility, dating preference and intent lists in M0 §10, or amend them. |
| **Options** | **1.** Ratify as proposed — 9 identities plus `self_describe` with a hidden matching category; `trans_visibility` as a separate optional attribute; 4 preference values; 5 intents. **2.** Narrow the identity list to 4–5, drop `self_describe`. **3.** Broaden further, or make free text the primary identity field. **4.** Defer to M1. |
| **Recommended** | **Option 1 — ratify as proposed.** |
| **Why** | The shape (separate fields, broad) is already decided; only the lists remain. Ratifying unblocks the one genuinely novel piece of taxonomy UX — pairing `self_describe` with a hidden matching category so those users are discoverable at all. Option 2 strands users on any later broadening and reads as dated for a 2026 launch. Option 3 breaks eligibility: free text cannot be matched against. Option 4 saves nothing — M1 onboarding design needs the list, so deferral just moves the same decision past the point where it blocks work. |
| **MVP impact** | None to scope. Determines onboarding screens, profile edit, and the shape of the discovery eligibility query. |
| **Cost impact** | Negligible. ~40–60 additional fr-CA strings, requiring a reviewer with community familiarity rather than a general translator. |
| **Schedule impact** | None if ratified now. Deferral blocks M1 onboarding and profile design. |
| **Lock-in** | **Very high.** `preferences.genders` and `profiles.gender_identity` are enums read by discovery eligibility. After M6 a change means a schema migration **plus re-prompting every existing user about their gender identity** — which is a trust event, not just an ops cost. Narrowing later is worse than broadening later, because removing an option strands the users who chose it. |
| **Class** | **A** |

---

## D-b — Storage region and cross-border transfer

| Field | |
|---|---|
| **Decision** | Primary data region and cross-border transfer posture. |
| **Options** | **1.** Single US region, disclosed transfer, Law 25 PIA. **2.** Single Canadian region, disclosed transfer for US users. **3.** Dual region with Canadian data residency. **4.** Defer to M5. |
| **Recommended** | Option 1. |
| **DECIDED** | **Option 2 (modified) — Canadian primary region**, subject to verification that the selected managed platform provides every TDD-required capability in that region. Single primary region, not multi-region. No infrastructure provisioned before M5. Cross-border processing and international subprocessors documented independently (C17). Canadian storage must not be represented as eliminating applicable privacy assessments (C8a). Recorded as CR-004. |
| **Why (original recommendation)** | PIPEDA permits US storage where the transfer is transparent; Canadian residency is not strictly required. Critically, **a Canadian region would not avoid the Law 25 assessment** — Quebec's requirement attaches to transfer *out of Quebec*, not out of Canada, so a Toronto region triggers it just as a US region does. That removes the main argument for Option 2, leaving only posture. Option 3 roughly doubles the operational surface — replication, failover, per-region key management, tested restore in both — before any measured need, contradicting TDD §15's staged path. Option 4 risks the decision arriving after M5 has built schema and infrastructure around a different assumption. |
| **MVP impact** | None to features. Sets M5 infrastructure and the privacy notice text from day one. |
| **Cost impact** | Option 1 is the cheapest. Option 3 adds recurring infrastructure and a standing operational burden. The Law 25 PIA cost is identical under options 1, 2 and 3. |
| **Schedule impact** | Zero to decide now. Deferring risks a mid-M5 migration. |
| **Lock-in** | **High.** Changing region after production data exists means a data migration, re-disclosure to users, a revised privacy notice, and a fresh PIA. Recoverable, but expensive and user-visible. |
| **Class** | **A** |

---

## D-c — Spicy intensity level

| Field | |
|---|---|
| **Decision** | Confirm S4: the Spicy level exists in the enum and consent model but ships with zero authored prompts until after first store review. |
| **Options** | **1.** Model the enum, author no content. **2.** Author and ship Spicy at launch. **3.** Remove Spicy from the model entirely. **4.** Defer. |
| **Recommended** | **Option 1.** |
| **Why** | An unexercised top content tier invites store-review scrutiny the product does not need on first submission, for no launch value. Bilingual authoring now doubles the cost of any tier, so the tier with the least validated demand is the right one to defer. Option 3 is actively worse than Option 1: removing the enum makes later addition a schema and consent-model change rather than a configuration change. |
| **MVP impact** | Four authored intensity levels instead of five. Reduces M4 game-content authoring by roughly a fifth. |
| **Cost impact** | Saves roughly 20% of game-content authoring **and** its translation — the saving is doubled by bilingual scope. |
| **Schedule impact** | Absorbed within M4's +2–3 wk. Does not move the critical path. |
| **Lock-in** | **Low — by design.** Enabling Spicy post-launch is content authoring plus a config change, with no migration. This is precisely what keeping the enum slot buys. |
| **Class** | **B** |

---

## D-d — First-wave jurisdictions and order

| Field | |
|---|---|
| **Decision** | Which jurisdictions reach `public` first, and in what order. |
| **Options** | **1.** Lock the selection criteria now; defer the list to M11. **2.** Fix the full list now. **3.** Fix a provisional wave now and revisit at M11. |
| **Recommended** | **Option 1.** |
| **Why** | The list depends on inputs that do not yet exist: the US state age-verification matrix (C1, M5), the biometric evaluation (C3), translation completion, and observed beta density from M11. Choosing metros now would be guessing dressed as a decision. But the *criteria* do need locking now, because they shape M1's waitlist UX, M5's policy-row build order, and M11's beta recruitment. **Criteria as locked (CR-005 applied):** sequencing prioritises, in order, **compliance readiness, product quality, user density**; at least one Canadian and one US jurisdiction in wave 1; prefer wave-1 states without their own age-verification statute, to keep C1 off the critical path; **Quebec in wave 2, not later** — its gates built and tested from M5, so sequencing only, no architectural debt. A public cross-border metro pair was proposed as a criterion and **removed by CR-005**: cross-border functionality is tested before release as an M11 obligation, not a sequencing constraint. |
| **MVP impact** | None. |
| **Cost impact** | None now. |
| **Schedule impact** | None. Deferral is free — the release-state model exists precisely to make this a late, low-cost decision. |
| **Lock-in** | **Very low.** This is the decision the release-state machinery was built to keep cheap. |
| **Class** | **C** |

---

## D-e — External counsel

| Field | |
|---|---|
| **Decision** | Whether to engage external counsel now for the US multi-state age-verification survey and the biometric-privacy opinion. |
| **Options** | **1.** No spend now; engage so the work lands before M5 start. **2.** Full engagement now, pre-M1. **3.** Engage at M5 start. **4.** Paid scoping conversation now; full engagement timed to land before M5 start. |
| **Recommended** | **Option 4.** |
| **Why** | The architecture already absorbs legal uncertainty (see below), so the survey's *output* is not needed until M5 configures policy rows — Option 2 spends early for no gain. But Option 3 ignores lead time: counsel engagements have scheduling latency, and discovering a six-week lead time at M4 would delay M5's start. A short scoping call now costs little, confirms the CR-003 sequencing is adequate, and establishes the booking. |
| **MVP impact** | None. |
| **Cost impact** | Scoping call minimal. Full engagement is a one-off, unchanged in size by *when* it is booked. |
| **Schedule impact** | Zero if booked with lead time. Material risk to M5's start if left until M5 begins. |
| **Lock-in** | Low for the spend timing. **High for the sequencing rule** — selecting a facial verification vendor before the evaluation is the expensive mistake, and that is already locked by CR-003, not by this decision. |
| **Class** | **B** (the sequencing rule itself is already Class A and decided) |

### Architecture must support, at no cost

Already specified; keeping it costs nothing and means a late legal answer changes **data, not code**:

- Per-jurisdiction policy rows carrying permitted assurance methods, escalation threshold, biometric-consent flag and retention period (TDD B2, B9).
- A non-biometric method as a first-class path, independently operable, not a bolt-on (TDD B4).
- Retention and destruction periods as configuration, explicitly **not hardcoded ahead of the evaluation** (TDD B4).
- Consent records versioned against the policy version in force when taken (TDD B9).
- A provider-agnostic, multi-provider adapter, since method availability varies by jurisdiction.

### What requires money now

Only the scoping call. The full survey and opinion are a later, separately-authorised spend. **No counsel has been approached.**

---

## D-f — Translation vendor

| Field | |
|---|---|
| **Decision** | Whether to engage a fr-CA translation vendor now. |
| **Options** | **1.** No spend; engage at M4 when game content exists. **2.** Full engagement now for UI strings at M1. **3.** Paid sample now — roughly 200 UI strings and 20 prompts across intensity levels — with bulk engagement at M3/M4. **4.** In-house or contract reviewer only. |
| **Recommended** | **Option 3.** |
| **Why** | **A correction to my earlier framing:** I said translation "gates M1, earlier than game content." That holds for the *vendor relationship and a sample*, but overstates the *translation work itself*. M1 needs the design constraint — expansion allowance and a bilingual review plan — not translated strings, and there are no final strings at M1; translating draft copy would be rework. What a paid sample does buy is real: it validates the 15–25% expansion figure against actual fr-CA copy in this product's register rather than a generic rule, and it tests whether the vendor can carry Québécois register for flirty and romantic content. That is a genuine capability question, not a commodity — and discovering at M4 that a vendor cannot do it is the expensive failure. Option 4 underestimates the legal-translation requirement: consent text needs legally-reviewed translation, since a consent notice invalid in French is an invalid consent. |
| **MVP impact** | None. |
| **Cost impact** | Sample is small. Bulk cost lands at M4 and scales with catalog size. Recurring thereafter: French is a permanent multiplier on content velocity, not a one-time project. |
| **Schedule impact** | Sample now removes the M4 vendor-capability risk at negligible cost. Bulk work parallelises with M2–M4 once M1 fixes the string inventory. |
| **Lock-in** | **Medium.** Switching vendors mid-catalog costs terminology consistency and a glossary rebuild, but it is a commercial cost, not an architectural one. |
| **Class** | **B** |

### Architecture must support, at no cost

- Locale-independent content records with per-locale translation rows carrying review status (TDD B3, B9).
- Prompt parity: version gating on reviewed translations for every required locale (TDD B3).
- Layouts absorbing 15–25% text expansion (TDD B3, M0 §8.4).
- Full string externalisation from the first line of UI code — no hardcoded user-facing strings, ever.
- Locale switching without reinstall or logout.

### What requires money now

Only the sample. **No vendor has been approached.**

---

## D-g — Accept the revised schedule

| Field | |
|---|---|
| **Decision** | Accept the revised 33–50 week critical path, or apply a lever from M0 §12.4. |
| **Options** | **1.** Accept as scoped. **2.** Non-biometric assurance as the primary method, deferring facial estimation. **3.** Defer Quebec to a later wave. **4.** Fewer prompts per intensity level at launch. **5.** Fewer wave-1 jurisdictions. |
| **Recommended** | **Option 1 — accept**, holding 4 and 5 as live contingencies. |
| **Why** | Options 2 and 3 trade product quality or market for time. Option 2 raises onboarding friction and hits the age-assurance completion guardrail (§6.3) — for a dating product, onboarding completion is close to existential, and the funnel damage likely outlasts the weeks saved. Option 3 costs Quebec. Option 5 is not really a lever: it costs nothing architecturally and is simply how the release model already works. Option 4 is the honest contingency if M4 runs hot, because it degrades replay variety rather than market access or compliance posture. |
| **MVP impact** | None if accepted. |
| **Cost impact** | Full cost as scoped in §12.1, of which per-verification fees are the only driver scaling with user growth. |
| **Schedule impact** | 33–50 weeks to first public launch; remaining jurisdictions roll afterward. The weakest input is M5's +3–4 wk, which cannot be parallelised against itself and is where slippage will appear first. |
| **Lock-in** | **Low.** Schedule is continuously revisable, and levers 4 and 5 remain available until M11. Lever 2 becomes more expensive once M5 is built around a biometric-primary flow — though C4's mandatory non-biometric path keeps even that cheaper than it would otherwise be. |
| **Class** | **C** — re-confirm at M4 exit, when M4's actual bilingual authoring rate is known. |

---

## Reversibility classification

| Class | Decisions | Meaning |
|---|---|---|
| **A — irreversible or expensive after M1/M5** | D-a taxonomy, D-b storage region | Enum and infrastructure commitments. Changing either after M5/M6 means a migration; D-a additionally means re-prompting every user about their gender identity. **These two must be settled before M1.** |
| **B — decide now, changeable later** | D-c Spicy, D-e counsel, D-f translation | Deciding now is cheap and removes risk. None creates a trap: D-c is a config change by construction, D-e and D-f are commercial timing with the architecture already absorbing the uncertainty. |
| **C — safe to defer** | D-d first-wave list, D-g schedule | D-d is the decision the release-state model exists to keep cheap; only its criteria need locking now. D-g is continuously revisable and should be re-confirmed at M4 exit. |

---

## Status

**M0 is conditionally signed off and not finally approved.** No M1 work has begun, no application scaffolding or code exists, no
vendor has been selected or approached, and nothing has been purchased. M0 remains the active
milestone until explicitly approved and recorded in the gate log in `MILESTONE-TRACKER.md`.
