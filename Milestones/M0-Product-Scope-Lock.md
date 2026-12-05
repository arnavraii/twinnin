# M0 — Product & Scope Lock

| Version | Status | Date | Audience |
|---|---|---|---|
| **1.0** | **APPROVED — BASELINE FROZEN** | Approved 2026-10-15 | Product / Design / Engineering |

> **BASELINE FROZEN 2026-10-15.** This document is the approved M0 product baseline. No part of
> it changes without an approved change request in `CHANGE-REQUESTS.md`. Sections 1, 3, 4, 5, 6,
> 11, 13 and 14 were accepted as written; decisions D-a through D-g were approved as recorded.
> **D-b remains subject to the M5 Canadian-region capability verification. If required feature
> parity cannot be achieved, no workaround is implemented and no region is changed silently —
> a formal change request is raised for approval.**

**Exit gate:** approved product baseline. **MET.**
**Source:** `Dating_Chemistry_App_Design_Milestones_v2.docx` section 3, M0.

**v0.3 changes:** the seven sign-off decisions recorded in 15.1, with D-b and D-d modified by the product owner; C8 rewritten for a Canadian primary region; C8a and C17 added; 7.6 amended; conditions recorded in 15.2. **v0.2 changes:** scope revised for nationwide Canada + USA launch. New sections 7 (jurisdiction strategy), 8 (localization), 9 (cross-border matching), 11 (compliance register), 12 (cost, dependency and schedule impact) and 14 (requirements traceability). Supersedes v0.1 in full.

M0 delivers a frozen MVP scope, a confirmed adults-only and store-content boundary, the Dating/Connected/Couples boundary, a north-star and funnel metric set, and the jurisdictional, localization and taxonomy decisions. **No M1 work and no application development begins until this document is approved.**

---

## 1. Working name

The FDD lists "final product name and brand system" as open before build lock. M0 requires only a **naming placeholder**; the brand system is M2.

- **Working name: Narrate.** Internal documents, repository names, and placeholder UI only.
- Final name is an M2 deliverable and must clear a trademark and app-store-name check **in both Canada and the USA** before M3 produces screen art carrying it. Add CIPO and USPTO searches, plus a `.ca`/`.com` domain check.

---

## 2. Milestone numbering

> **DECIDED 2026-10-15** — Milestones doc numbering retained, M1 and M2 swapped. CR-001 approved. The M0–M13 structure is unchanged, per requirement 11.

**M1 is UX Architecture; M2 is Brand + Design System.** A design system answers layout and component problems, and the answers are better once the screen inventory, edge states and navigation model exist — more so now that every screen has a bilingual variant and jurisdiction-conditional states. M3–M13 are unchanged.

| # | Milestone |
|---|---|
| M0 | Product & Scope Lock |
| M1 | UX Architecture |
| M2 | Brand + Design System |
| M3 | High-Fidelity Core Screens |
| M4 | Game Experience Prototype |
| — | **APPROVAL GATE — no application code before this point** |
| M5 | Backend Foundation (incl. identity, profile, age assurance, jurisdiction engine) |
| M6 | Discovery + Matching |
| M7 | Game Engine |
| M8 | Connection + Communication |
| M9 | Date Planning |
| M10 | Premium + Operations |
| M11 | Security / QA / Closed Beta |
| M12 | Launch |
| M13 | Scale & Optimize |

`MILESTONE-TRACKER.md` is the single authority for this sequence and the active milestone. The .docx requires the M1/M2 swap edit; until made, the tracker governs.

---

## 3. Scope lock — MVP vs Later

FDD section 2 is ratified as the scope baseline with the ambiguities below resolved. **Frozen at approval.** Additions require a change request.

### 3.1 Ratified from FDD section 2

| Area | MVP | Later |
|---|---|---|
| Accounts | Email/phone login, age assurance, profile | Passkeys / social expansion |
| Discovery | Cards/profile feed, filters, like/pass/game invite | Advanced recommendation ML |
| Games | 5 core games, live + turn-based | Seasonal packs, creator/partner packs |
| Communication | In-game chat, persistent chat after connection | Rich media expansion |
| Calling | Mutual voice/video request | Advanced call effects |
| Dates | Plan, propose, confirm, calendar/deep links | Direct partner booking / affiliate marketplace |
| Premium | Entitlements and subscription foundation | Boosts, packs, premium insights |
| Scale | Production-ready modular MVP | Regional services / dedicated realtime tiers |
| **Jurisdictions** | **Canada + USA, nationwide, jurisdiction-gated release** | **Additional countries** |
| **Languages** | **en-CA, en-US, fr-CA** | **Additional locales** |

### 3.2 Ambiguities resolved

| # | Question | Resolution | Rationale |
|---|---|---|---|
| S1 | Is Couples play in MVP? | **No.** Architectural provision only. | FDD 1 calls it retention "after matching"; FDD 2 omits it; M13 places couples retention in the scale phase. Section 5. |
| S2 | Is Game Now in MVP? | **Yes, baseline only.** Availability pool, eligibility filter, accept/decline card. No ranking, queue prioritisation or wait-time prediction. | FDD 5.5 is a functional requirement; M6 scopes it as "baseline". |
| S3 | Are both live and turn-based modes MVP? | **Yes, both.** | FDD 2 and M7 require them; turn-based is also the density answer (section 7.6) and the realtime degradation path (TDD 16). |
| S4 | Does the Spicy intensity level ship in MVP? | **Level modelled, no content authored.** MVP authors Icebreaker, Romantic, Flirty, Chemistry. Spicy exists in the enum and consent model with zero prompts until after first store review. | FDD 5.9 requires a store-compliant Spicy level yet places explicit content outside the mobile MVP. An unexercised top tier risks the initial review for no launch value; the enum slot makes enabling it a config change, not a migration. Bilingual authoring (section 8) doubles the cost of any content tier, strengthening the case for deferring this one. |
| S5 | Is partner booking integration MVP? | **No. Deep-link only.** Booking state model, `BookingProvider` interface and webhook handler are built; zero partner contracts signed. | FDD 9 makes partner integration optional; Milestones 6 defers provider contracts. Also avoids negotiating partners in two countries at once. |
| S6 | What is MVP premium? | **Entitlement layer plus one subscription SKU, priced in CAD and USD.** No boosts, packs or premium insights. Safety and reporting never paywalled; basic connection messaging usable unpaid. | FDD 2, 5.15; requirement 8. |
| S7 | Is there a web client? | **No.** iOS and Android only; marketing site out of scope for M0–M13. | TDD 1; requirement 1. |
| S8 | Is moderator/admin tooling MVP? | **Yes, minimal.** Report queue, user restriction, media approve/reject, audit view — operable in English and French. | FDD 3, 5.13; TDD 13. |
| **S9** | **Is French MVP or deferred?** | **MVP, non-negotiable.** fr-CA covers UI, legal copy, notifications, store listings, support macros and all game content. | Requirement 4. Quebec's language legislation requires French for consumer-facing commercial services; deferring it means not offering the product in Quebec, which contradicts nationwide Canadian availability. |
| **S10** | **Is cross-border matching MVP?** | **Yes.** Distance-based eligibility ignores the national border between jurisdictions in `public` release state. | Requirement 9. Section 9. |
| **S11** | **Does nationwide availability mean simultaneous nationwide release?** | **No.** Availability is architectural; release is per-jurisdiction and gated. | Requirement 3 read with the stated recommendation. Section 7. |

### 3.3 Explicitly out of MVP

Named so they cannot re-enter without a change request: recommendation ML; creator or seasonal game packs; group or more-than-two-player games; video or voice messages; profile media beyond photos; Couples Mode; affiliate booking marketplace; boosts and consumable purchases; web or tablet-optimised clients; multi-region deployment; call recording; AI-generated profile or prompt content; read receipts beyond FDD 5.11; **machine-translated user-generated content; locales beyond en-CA, en-US and fr-CA; Mexico or any third country; Indigenous-language localization; in-app currency conversion.**

---

## 4. Adults-only positioning and store content boundary

### 4.1 Positioning

- **18+ only, both countries, no jurisdictional variation.** Age assurance precedes any interaction with another user (FDD 5.1; requirement 5).
- A declared DOB under 18 ends registration. The account is not held for later eligibility; the attempt is retained only as an abuse-control signal.
- No feature is reachable by an unverified account other than onboarding, support, policy documents and account deletion.
- **No interaction is permitted before the user's jurisdiction is resolved** (section 7.4), because the applicable assurance method depends on it.

The 18+ floor is stricter than the age of consent in both countries. It collides with the **"drinks" date type** (FDD 5.12), since the legal drinking age is higher than 18 nearly everywhere in scope:

- **United States: 21 in every state.** A "drinks" date suggested to any user aged 18–20 is unlawful nationwide — the larger of the two problems, affecting the whole US market.
- **Canada: 18** in Alberta, Manitoba and Quebec; **19** in the rest.

M9 must gate alcohol-oriented date types and venue suggestions on the local legal drinking age of **both** users on the plan, not just the proposer.

### 4.2 Content boundary

Governs every authored prompt, all game art, all store assets and all user-generated media, **in both languages**.

**Permitted:** romantic, flirtatious, suggestive and innuendo-bearing content; questions about attraction, intimacy preferences and relationship history, phrased non-graphically.

**Prohibited, in authored content and user media alike:** nudity, partial nudity or lingerie-only profile imagery; depiction or description of sexual acts; explicit anatomical language; fetish or kink-specific content; content sexualising anyone who appears underage; violence, coercion or non-consent themes; alcohol or drug use as a game objective.

**Store positioning:** App Store 17+, avoiding a "Frequent/Intense Sexual Content or Nudity" rating; Google Play "Mature 17+". Positioned as a dating app with social games, never as an adult or 18+ entertainment title. Ratings apply per storefront in both countries.

**Bilingual boundary review.** The boundary must be applied to the French content independently, not inherited from the English review. Register and connotation differ: a prompt that is playful in English can read as crude in Québécois French, and vice versa. The M4 rubric is authored in both languages and each prompt is cleared in each language separately.

**Rubric ownership:** this section is the boundary. The per-prompt moderation rubric (FDD 10) is authored in M4 alongside game content and reviewed against this section before any prompt enters the catalog.

---

## 5. Dating Mode and Connected/Couples continuation

FDD 1 asserts Dating Mode is primary and Connected/Couples play extends retention, without defining the boundary. Defined here.

### 5.1 Dating Mode — MVP, primary

Two users with no persistent connection. Entered from a mutual match or Game Now. Discovery, like/pass/invite, lobby, game, in-game chat and reactions, chemistry result, private Keep Talking decision. Chat is **temporary and game-scoped** (FDD 5.8). Intensity: Icebreaker through Chemistry. Success condition: bilateral Keep Talking producing a `connections` row.

### 5.2 Connected Mode — MVP, secondary

Two users with an active connection. Persistent chat, voice/video by mutual request, date planning and booking, and replay of the five games for enjoyment rather than qualification. Intensity carries forward from the highest mutually accepted level and is never raised automatically. Success condition: a confirmed date plan.

### 5.3 Couples Mode — not MVP

A distinct retention surface for established pairs: serialised or longer-form packs, relationship streaks and milestones, possibly deeper intensity tiers under a separate content boundary. Owner: M13.

**Architectural provisions required in MVP** so Couples Mode is additive rather than a rewrite:

- `game_sessions` must not assume participants are unconnected; mode is a session attribute.
- The game catalog carries an audience/mode flag; eligibility reads it rather than inferring from connection state.
- `consent_decisions` is keyed by session, not match, so a connected pair can hold a standing level without re-consenting every session.
- Chemistry scoring tolerates repeat pairings without inflating or decaying to zero.
- Any future pack inherits the bilingual authoring requirement; the content model must not assume a single locale (section 8.3).

No Couples-specific UI, content or endpoint is built in MVP.

---

## 6. North-star and funnel metrics

### 6.1 North-star

**Weekly Connected Pairs (WCP)** — distinct user pairs who, within a rolling 7-day window, completed at least one game session and both chose Keep Talking, producing a connection.

It cannot move unless the differentiator works: it requires a completed game (not a swipe) and bilateral consent (so one-sided volume cannot inflate it). It sits upstream of the real-world outcome while staying high-volume enough to read weekly in closed beta.

**Long-term value metric:** Confirmed Date Rate — confirmed date plans per connected pair within 28 days of connection. Reported from M9; not the beta north-star because its volume is too low to read weekly.

**Segmentation requirement.** WCP and every funnel metric below must be reportable **by jurisdiction and by locale** from M6 onward. Without it, a healthy aggregate can conceal a broken French funnel or a jurisdiction where verification is failing, which is precisely the risk this geography introduces.

### 6.2 Funnel

Ratifies FDD section 8 and names the step each event gates.

| Stage | Events | Step metric |
|---|---|---|
| Onboarding | `signup_started`, `age_verified`, `profile_complete`, `discoverable` | Verified-and-discoverable rate per signup |
| Discovery | `profile_view`, `like`, `pass`, `game_invite`, `match` | Invite-accept rate; match rate per session |
| Games | `invite_accept`, `lobby_ready`, `round_complete`, `game_complete`, `escalation_accept`, `chemistry_result` | Game completion rate per lobby entered |
| Connection | `keep_talking`, `connection_created`, `first_message`, `call_accept` | Connection rate per completed game (**north-star driver**) |
| Dates | `date_plan_started`, `proposal_sent`, `confirmed`, `booking_started`, `booking_confirmed`, `reminder_opened`, `post_date_feedback` | Confirmed rate per plan started |
| Retention | D1/D7/D30, games per user, connections per user, repeat game rate, second-date intent | D7 retention; repeat game rate |

Added for this scope: `jurisdiction_resolved`, `assurance_method_selected`, `assurance_escalated`, `locale_selected`, `cross_border_candidate_shown`, `cross_border_connection_created`.

### 6.3 Guardrails

A north-star rise that moves any guardrail the wrong way is a regression, not a win.

| Guardrail | Why |
|---|---|
| Reports per 1,000 game sessions | Growth must not come from unsafe pairings. |
| Blocks per 100 connections created | Detects connections produced by pressure rather than interest. |
| Game abandonment rate | Detects games that are too long, confusing or unfun. |
| Escalation decline rate | A rate near zero suggests coercive consent UX, or that declining is not genuinely private (FDD 5.9). |
| Median time to first message after connection | Detects hollow connections. |
| Crash-free session rate | Milestones M12. |
| **Age-assurance completion rate, by jurisdiction and method** | A method that works in one jurisdiction may fail badly in another; this is the top-of-funnel kill switch. |
| **French-vs-English funnel delta at each step** | Detects an under-tested or poorly translated French experience. |

### 6.4 Instrumentation requirement

Every event is defined with a name, properties and an owner before the milestone emitting it is accepted. A surface with no instrumentation is not complete (Milestones 6). Numeric targets are set at M11 entry against observed beta data; inventing them now would produce targets with no basis.

---

## 7. Jurisdiction strategy

> **DECIDED 2026-10-15** — nationwide Canada + USA from initial public launch, built as one app on one backend with jurisdiction-aware configuration, released per jurisdiction behind compliance gates.

### 7.1 The governing distinction

**Technical availability is not launch readiness.** The product is built, tested and architected for every Canadian province/territory and US state from the start. A jurisdiction becomes publicly available only once it passes its own compliance and operational readiness checks.

This gives the larger addressable market without separate applications, and without the alternative failure mode: being legally exposed in fifty-plus jurisdictions on day one because the build was national but the compliance work was not.

### 7.2 Release states

Every jurisdiction holds exactly one state. The state is server-resolved and never client-trusted.

| State | Meaning | Registration | Discovery / play |
|---|---|---|---|
| `dev` | Built and unit-tested; policy row may be incomplete | Blocked | No |
| `internal` | Policy row complete; staff accounts only | Staff only | Staff only |
| `closed_beta` | Readiness gates passed; invite-only | Invite only | Yes, within beta cohort |
| `public` | All gates passed; generally available | Open | Yes |

- A user in a non-`public` jurisdiction **cannot register**, and is offered waitlist capture with locale and coarse region only.
- **Cross-border and cross-jurisdiction matching occurs only between jurisdictions in `public` (or both in the same `closed_beta` cohort).**
- Moving a jurisdiction backward is a supported operation, not an incident: it suspends new registration and discovery there while preserving existing accounts, data-rights flows and support access.

### 7.3 Per-jurisdiction readiness gates

A jurisdiction reaches `public` only when all ten pass, each with a named owner and a dated record.

| # | Gate |
|---|---|
| 1 | An age-assurance method valid in that jurisdiction is configured and live (section 11, C1–C2) |
| 2 | Where biometric methods are used, a jurisdiction-valid consent and destruction flow is live; otherwise a non-biometric method is configured (C3) |
| 3 | All required locales complete and human-reviewed (section 8) |
| 4 | Privacy notice and terms valid there; data-rights request flows functional (C5–C7) |
| 5 | Content boundary reviewed against local law in every required language (section 4.2) |
| 6 | Moderation coverage in required languages during that jurisdiction's active hours |
| 7 | Drinking-age and date-type configuration loaded and tested (section 4.1) |
| 8 | Store age rating approved for the applicable storefront |
| 9 | Support coverage and escalation path staffed in required languages |
| 10 | Named owner sign-off recorded in the release register |

### 7.4 Jurisdiction resolution

A user's jurisdiction determines their assurance method, data-rights regime, required locale, drinking age and content ceiling, so it must be resolved **server-side before any interaction** and cannot be self-asserted.

Signals, in precedence order:

1. **Store/billing region** — strong, hard to spoof, available without permissions.
2. **Coarse device geolocation at verification** — strong, requires permission.
3. **IP geolocation** — weak; VPN-prone. Corroborating only.
4. **User-declared region** — never sufficient alone.

Rules:

- All signals are recorded. Where they conflict, apply the **strictest applicable policy** among the candidates and flag for review.
- Resolution to state/province granularity is required, not just country — BIPA, state age-verification statutes and drinking age are all sub-national.
- A strong-signal change (new billing region, sustained new geolocation) triggers **re-resolution**. If the new jurisdiction requires an assurance method the user has not satisfied, dating interactions are suspended until they do; existing connections, chat history and data-rights access are preserved.
- Jurisdiction, and every transition, is audited (TDD 12).

### 7.5 Policy dimensions

Configuration, never branching code. Per jurisdiction: age floor; permitted assurance methods and escalation threshold; biometric consent requirement and retention/destruction period; drinking age; required locales; data-rights regime; content intensity ceiling; applicable statute references; release state.

### 7.6 Density and staged rollout

Nationwide availability across two countries is the aspect with real product risk, and it is specific: the game loop needs two live, mutually eligible adults inside each other's radius. The failure mode is not a slow feed — it is **Game Now finding nobody**, breaking the differentiator on first use.

The release-state model is the primary mitigation: jurisdictions reach `public` in deliberate order, so density is concentrated by construction rather than by hope. Additionally:

- **M11 closed beta is metro-concentrated** — two or three metros, at least one Canadian and one US. **A public cross-border metro pair is not a first-wave launch requirement (D-d, CR-005).** Cross-border functionality must be tested before release, but that is an M11 test obligation, not a constraint on sequencing. Public jurisdiction sequencing prioritises, in order: compliance readiness, product quality, user density.
- **Turn-based is a primary mode, not a fallback.** FDD 2 and M7 already require it. In low-density jurisdictions it is the default: an invite resolving over hours needs no concurrent partner. M1 must design Game Now's empty and low-availability states as first-class surfaces, and M7 must not treat turn-based as secondary.
- **Game radius may exceed date radius.** No travel is implied until a date is planned, so game-only pairings can use a wider radius. Confirm at M1.

---

## 8. Localization scope

> **DECIDED** — en-CA, en-US and fr-CA in MVP (requirement 4). French is not deferrable; see S9.

### 8.1 Locales

| Locale | Role |
|---|---|
| `en-CA` | Canadian English. Diverges from en-US in spelling, date format and legal copy. |
| `en-US` | US English. |
| `fr-CA` | Canadian/Québécois French. **Not** fr-FR — vocabulary, register and legal terminology differ, and fr-FR copy reads as foreign in Quebec. |

Locale is user-selectable and defaults from device settings, but in jurisdictions where a locale is legally required the required locale must be **available and complete**, independent of what the user selects.

### 8.2 Localization surface

Everything user-facing, not just UI strings: interface copy; onboarding and age-assurance flows including provider-hosted screens; **all game prompts and game-specific art containing text**; legal copy (terms, privacy notice, consent text, biometric notices); push, email and in-app notifications; store listings, screenshots and keywords; support macros and help content; moderation notices and enforcement messages; error and empty states.

Out of scope, per 3.3: machine translation of user-generated content. Users write to each other in whatever language they choose; the product does not translate it.

### 8.3 Prompt parity — the non-obvious requirement

Two players in the same session may be in different locales. **Both must be answering the same question.**

- A prompt is a locale-independent record with a stable id and version; locale affects rendering only.
- A prompt version is playable only when **every required locale for the session's participants** has a reviewed translation at that version. A prompt whose French translation is missing or stale is not servable to a session containing a French-locale player.
- A translation revision that changes meaning increments the prompt version; a typographical fix does not.
- Chemistry scoring compares answers at the prompt level, never at the rendered-string level.

This constrains M4 and M7 and must be in the TDD before M5 builds the content model.

### 8.4 Design consequences

- **Text expansion.** French runs roughly 15–25% longer than English. Every layout must absorb it without truncation or reflow breakage. This affects M1 layout, M2 type scale, and every M3 screen and M4 game surface — game surfaces most, since prompt text sits inside composed art rather than plain containers.
- **Bilingual review of design**, not just copy: the French variant of each core screen and each game surface is reviewed as a design, not spot-checked as a string swap.
- Locale switching must not require reinstall or logout.

### 8.5 Quality bar

Professional human translation with a Québécois French reviewer. Machine translation may be used for internal drafts only and never ships. Legal copy and biometric consent text require legally-reviewed translation, not general translation — a consent notice that is invalid in French is an invalid consent.

---

## 9. Cross-border and cross-jurisdiction matching

> **DECIDED** — supported in MVP (requirement 9).

### 9.1 Rule

Distance-based eligibility **ignores the national border**. Vancouver–Bellingham, Windsor–Detroit, Toronto–Buffalo and Montreal–Plattsburgh pairs are first-class. Both jurisdictions must be in `public` (section 7.2).

### 9.2 Which jurisdiction's rules apply

Two classes of rule, resolved differently. This is the key design decision in this section.

| Class | Resolution | Examples |
|---|---|---|
| **Per-user** | Each user is governed by **their own** jurisdiction | Age-assurance method, biometric consent and retention, data-rights regime, privacy notice, required locale, currency |
| **Per-pair** | The **stricter of the two** applies to the shared surface | Content intensity ceiling, permitted date types, drinking-age gating, any jurisdiction-specific content restriction |

The per-pair rule deliberately mirrors the existing consent model — FDD 5.9's "effective level is never above the lower mutually accepted level." Jurisdiction ceiling and consent ceiling compose:

    effective level = min(ceiling(A.jurisdiction), ceiling(B.jurisdiction), mutually accepted level)

### 9.3 Cross-border date planning

A confirmed cross-border date is materially different from a local one and must not be presented as equivalent.

- Before a cross-border plan is confirmed, **both users see a clear notice** that the proposed venue is in another country and that crossing requires valid travel documents and a border crossing.
- The product states the requirement; it does not advise on eligibility, admissibility or document validity, and must not imply either user is able to cross.
- Venue prices display in the **venue's** local currency, not the viewer's. No in-app conversion (3.3).
- Drinking-age gating uses the **venue's** jurisdiction and **both** users' ages (section 4.1) — a Montreal 18-year-old proposing drinks in Plattsburgh fails on the US threshold of 21.
- Calendar entries, reminders and directions resolve in each user's own timezone and locale.

### 9.4 Safety

Cross-border pairs complicate the safety path: trusted-contact sharing, emergency surfaces and law-enforcement escalation may involve two countries. 911 serves both, so the immediate emergency surface needs no branching, but crisis lines, support resources and escalation routing are per-jurisdiction configuration (C10). Moderation of a cross-border report must apply the stricter standard of the two.

---

## 10. Dating preference taxonomy

> **DECIDED 2026-10-15** — gender identity and dating preference are **separate fields with broad identity options**. The lists below are ratified at approval.

Fixed at M0 because `preferences.genders` and `profiles.intent` are enums read by discovery eligibility (TDD 5; FDD 5.3). Changing them after M6 means a migration plus re-prompting every user.

### 10.1 Gender identity — `profiles.gender_identity`

Single-select, describing the user. Separate from who they want to meet.

`woman` · `man` · `non_binary` · `genderqueer` · `genderfluid` · `agender` · `bigender` · `two_spirit` · `self_describe`

- **`two_spirit`** is included specifically because of the Canada/US market; omitting it here would be a visible gap.
- **`self_describe`** accepts a short moderated free-text label. Free text cannot be matched against, so a self-describing user **must also pick one matching category** — `woman`, `man` or `non_binary` — used only by the eligibility query and never displayed in place of their own label. Without this, self-describing users are undiscoverable. M1 must design the pairing explicitly.

### 10.2 Trans status — `profiles.trans_visibility`

A **separate optional attribute**, not identity options such as "trans woman" alongside "woman".

- Values: `not_specified` (default) · `shown`.
- A trans woman selects `woman` as identity and separately chooses whether to display trans status.
- Encoding trans identities as distinct gender options forces disclosure in order to exist in the taxonomy and fragments the matching pool — a user seeking women would also have to select "trans woman" to see them. An optional user-controlled display attribute avoids outing anyone and keeps eligibility clean.
- Never an eligibility input, never a filter or ranking signal, never inferable from the API when `not_specified`.

### 10.3 Dating preference — `preferences.genders`

Multi-select: `women` · `men` · `non_binary_people` · `everyone`

- `everyone` is stored explicitly rather than as "all boxes ticked", so a future identity addition is automatically included for `everyone` users without a re-prompt.
- **Eligibility:** A and B are mutually eligible when A's preference set includes B's matching category **and** B's includes A's. `everyone` matches all. Both directions must pass; a one-sided match never produces a candidate (FDD 5.3).

### 10.4 Editability

- Dating preference, intent, interests: freely editable.
- Gender identity: **editable, rate-limited to once per 90 days**, audited (TDD 12). Locking it after verification was rejected — it burdens legitimate change and age assurance does not verify gender — but unlimited changes are an impersonation vector, so the limit stands.
- `trans_visibility`: freely editable, never rate-limited.

### 10.5 Relationship intent — `profiles.intent`

Single-select: `long_term` · `short_term` · `open_to_either` · `friends_first` · `not_sure`

Displayed but **not a hard eligibility filter in MVP.** Mismatched intent is surfaced as a profile signal rather than excluding the candidate, because hard filtering collapses the candidate pool — a real concern given section 7.6. Revisit at M13 when ranking replaces simple eligibility.

### 10.6 Interests — `interests`

A controlled taxonomy of roughly 60–100 curated tags in about eight categories, no user-created tags in MVP (TDD 5). Final list is an M1 content deliverable; M0 fixes only that it is controlled, non-user-extensible and sized in that range.

### 10.7 Translation

Every label in 10.1, 10.3, 10.5 and 10.6 requires a reviewed fr-CA translation. Gender and identity terminology especially: literal translation is frequently wrong, and getting it wrong in this field is more visible to users than almost anywhere else in the product. Reviewed by a Québécois French speaker with community familiarity, not a general translator.

---

## 11. Compliance obligations register

Requirement 13, part one. Each obligation has an owning milestone. None is optional at nationwide scale. **Blocking** means the milestone cannot exit without it.

| # | Obligation | Why it applies | Owner |
|---|---|---|---|
| C1 | **US state age-verification matrix.** Per-state determination of whether a statutory age-verification duty applies, and at what standard, driving the assurance-method config per state. | Several states impose their own duties on services of this kind; others none. "The US" is not one regime, and nationwide availability inherits the whole patchwork. | **M5, blocking** |
| C2 | **Canadian age-assurance posture.** Federal and provincial expectations; documented rationale for the chosen standard. | Requirement 6; no single Canadian equivalent to a US state statute, so the posture must be reasoned and recorded. | M5 |
| C3 | **Biometric privacy — BIPA, CUBI and comparable laws.** Written consent before capture, published retention and destruction schedule, no sale or profit, destruction on schedule. Evaluate **before** selecting a facial method. | FDD 5.1 makes facial age estimation the primary flow. Illinois BIPA regulates exactly this, carries a private right of action with statutory damages per violation, and has produced the sector's largest privacy settlements. Texas CUBI is AG-enforced. Whether template-free age estimation falls in scope is genuinely contested — which is an argument for the conservative posture, not for assuming exemption. | **M5, blocking. Requirement 7 — evaluation precedes vendor selection.** |
| C4 | **Non-biometric assurance alternative.** At least one configured method that avoids biometric capture entirely. | Makes C3 survivable: a jurisdiction where biometric risk is unacceptable can be served rather than excluded. Also the accessibility fallback. | **M5, blocking** |
| C5 | **Quebec Law 25.** Explicit consent, privacy-impact assessment before out-of-province transfer, portability, named privacy officer, breach notification. | Stricter than PIPEDA; applies to Quebec residents. | **M5, blocking** |
| C6 | **PIPEDA.** Meaningful consent, access and correction, safeguards, breach reporting. | Canadian federal baseline. | M5 |
| C7 | **US state privacy rights.** Access, deletion, correction, opt-out and "sensitive data" handling under the applicable state regimes. Biometric and precise-geolocation data are sensitive in several. | Nationwide US availability. | M5 |
| C8 | **Data residency.** **Decided (D-b): a Canadian primary data region**, subject to verification that the selected managed platform provides every TDD-required capability in that region — managed Postgres, Auth, storage, Realtime, PITR with tested restore, pooling. Single primary region, not multi-region. A capability gap is raised as a change request, not worked around. **No infrastructure is provisioned before M5.** | Requirement 2; decided now so M5 does not migrate later. | M5 |
| C8a | **Canadian storage does not eliminate privacy assessments.** Quebec Law 25's assessment obligation attaches to transfer out of **Quebec**, not out of Canada, so a Canadian region outside Quebec triggers it exactly as a foreign region would. PIPEDA transparency obligations continue. US state obligations are unaffected by storage location. This must not be represented otherwise, internally or to users. | Explicit condition of D-b. | **M5, blocking** |
| C17 | **Subprocessor and cross-border processing register.** Maintained independently of the primary region, recording per subprocessor: purpose, data categories, processing locations, retention, transfer basis. A Canadian primary region does not make the system domestic — age assurance, push, crash/analytics, calling, media CDN, email/SMS and support tooling are all candidates for processing outside Canada. Reflected in the privacy notice per locale and reviewed on every provider change. | Explicit condition of D-b. | **M5, blocking** |
| C9 | **Quebec French-language obligation.** French for consumer-facing commercial services. | Requirement 4; section 8. | **M4 content / M1–M3 layout, blocking for Quebec** |
| C10 | **Per-jurisdiction safety resources.** Crisis lines, support resources, law-enforcement escalation routing; stricter-standard moderation for cross-border reports. | Section 9.4. | M9 |
| C11 | **Drinking-age configuration.** Per-state/province, applied to both users and the venue jurisdiction. | Section 4.1. | M9 |
| C12 | **Dual-currency pricing and tax.** CAD and USD SKUs, store-native billing, tax/banking setup for both storefronts. | Requirement 8. | M10 |
| C13 | **Timezone-correct notifications.** Recipient-local delivery with quiet hours across six-plus zones per country. | Requirement 10; sections 9.3. | M8 |
| C14 | **Store ratings in both storefronts.** Section 4.2 targets, per country. | | M11 |
| C15 | **Accessibility.** AODA/ACA expectations in Canada and ADA-related expectations in the US, against FDD 6's existing commitments. | Nationwide consumer service. | M11 |
| C16 | **Retention and deletion policy.** Messages, verification metadata, biometric artefacts, reports and media — reconciled across PIPEDA, Law 25, US state regimes and BIPA destruction schedules, which do not agree on periods. | TDD 12 already requires a policy; this scope makes it multi-regime. | **M5, blocking** |

---

## 12. Cost, dependency and schedule impact

Requirement 13, parts two and three.

### 12.1 Cost drivers

**Unit costs below are planning ranges to be replaced by quotes, not quoted figures.** No vendor has been approached. They are listed so the shape of the cost is visible, and because one of them is variable per user and therefore matters more than the rest.

| Driver | Type | Shape | Note |
|---|---|---|---|
| **Age-assurance verifications** | **Recurring, per user** | Per-check fee, method-dependent — facial estimation at the low end, document-plus-liveness materially higher | **The dominant ongoing compliance cost and the one to get quoted first.** It scales with signups, not revenue, and every failed or escalated check is also billable. Escalation rate drives it as much as unit price, so the C1 threshold design is a cost decision as well as a legal one. |
| Legal — US multi-state AV survey | One-off | External counsel engagement | Feeds C1. Needs refresh as statutes change. |
| Legal — BIPA/biometric opinion | One-off | External counsel engagement | Feeds C3/C7. **Must precede vendor selection** per requirement 7. |
| Legal — Quebec Law 25 PIA | One-off | External counsel or privacy consultancy | Feeds C5/C8. |
| Legal — bilingual terms, privacy notice, consent text | One-off + revisions | Drafting plus legally-reviewed French translation | Section 8.5: general translation is insufficient here. |
| **fr-CA translation — game content** | One-off, scales with catalog | 5 games × 4 intensity levels × prompts per level, professional translation plus Québécois review | **The largest one-off localization cost.** Also the recurring cost of every future content pack. |
| fr-CA translation — UI, legal, notifications, store, support | One-off + maintenance | Word-rate translation plus review | Maintenance on every copy change. |
| French-capable moderation | Recurring, staffing | Coverage during Quebec active hours | Gate 6 and gate 9 both require it. |
| Bilingual support coverage | Recurring, staffing | Gate 9 | |
| Privacy officer (Law 25) | Recurring, named role | May be fractional or combined | C5 |
| Dual storefront tax/banking | One-off | Administrative | C12 |
| Data-rights request handling | Recurring, ops | Three overlapping regimes | C6, C7, C16 |

Two structural points matter more than any individual number. First, **per-verification fees are the only cost here that scales with user growth** — everything else is one-off or step-function staffing, so the verification contract deserves the most negotiating attention. Second, **French is a permanent multiplier on content velocity, not a one-time project**: every future game, pack and prompt carries translation and bilingual review, which is a standing tax on the differentiator.

### 12.2 External dependencies

| Dependency | Needed by | Risk if late |
|---|---|---|
| External counsel — US multi-state AV + BIPA opinion | **M0 sign-off / M5 start** | Blocks C1 and C3; blocks vendor selection; would stall M5 |
| Age-assurance vendor — both countries, BIPA-compatible terms, non-biometric fallback, bilingual hosted screens | M5 | Blocks gates 1 and 2 everywhere |
| Privacy counsel / consultancy — Law 25 PIA | M5 | Blocks Quebec and the C8 storage decision |
| fr-CA translation vendor + Québécois reviewer | **M1 (UI strings), M4 (game content)** | Blocks gate 3; blocks Quebec; delays M4 exit |
| French-capable moderation staffing | M11 | Blocks gates 6 and 9 for Quebec |
| Calling provider with CA + US coverage | M8 | Blocks M8 |
| Venue/activity data covering both countries incl. cross-border metros | M9 | Degrades M9 to a thinner experience |
| Apple + Google dual-storefront tax and banking | M10 | Blocks C12 and paid launch |

The first and fourth are the ones to start now: legal because it gates vendor selection, and translation because it gates M1 rather than M4 — UI strings are needed earlier than game content.

### 12.3 Schedule impact

Added effort per milestone, against the Milestones doc baseline. These are additions to scope, not re-estimates of existing work.

| Milestone | Baseline | Added | Driver |
|---|---|---|---|
| M0 | 1 wk | +1 wk | This revision; legal pre-read to frame C1/C3 |
| M1 UX Architecture | 1–2 wk | +1 wk | Bilingual layout constraints; jurisdiction-conditional states; Game Now empty states; waitlist flow; self-describe pairing |
| M2 Design System | 1–2 wk | +0.5 wk | Type scale and component sizing for 15–25% French expansion |
| M3 Hi-Fi Core Screens | 2–3 wk | +1 wk | French variants reviewed as designs; assurance-method variants; cross-border date notice |
| **M4 Game Prototype** | 2–3 wk | **+2–3 wk** | **Bilingual authoring across 5 games × 4 levels; independent French boundary review; text expansion inside composed game art** |
| **M5 Backend Foundation** | 2–3 wk | **+3–4 wk** | **Jurisdiction policy engine and resolution; assurance method matrix; biometric consent and destruction; three data-rights regimes; multi-regime retention policy; release-state machinery** |
| M6 Discovery + Matching | 2–3 wk | +1 wk | Cross-border eligibility; per-pair policy intersection; jurisdiction/locale segmented analytics |
| M7 Game Engine | 3–5 wk | +1 wk | Prompt parity and translation-gated versioning; locale-independent scoring |
| M8 Connection | 2–3 wk | +0.5 wk | Timezone-correct notifications with quiet hours |
| M9 Date Planning | 2–3 wk | +1 wk | Drinking-age gating; cross-border notice; venue currency; per-jurisdiction safety resources |
| M10 Premium + Ops | 1–2 wk | +0.5 wk | Dual currency; bilingual moderation tooling |
| **M11 Security / QA / Beta** | 2–4 wk | **+2 wk** | **Per-jurisdiction compliance matrix testing; bilingual QA; accessibility in both regimes; legal sign-off per gate** |
| M12 Launch | 1–2 wk | +1 wk | Two storefronts; staged rollout by jurisdiction rather than one release |
| | **24–38 wk** | **+15.5–17.5 wk** | |

**Gross: roughly 40–55 weeks.** But that overstates the calendar impact, because several additions are not on the critical path:

- Translation of UI strings and game content runs **in parallel** with M2–M4 design work once M1 fixes the string inventory, provided the vendor is engaged early (12.2).
- Legal work (C1, C3, C5) runs in parallel with M1–M4 and must only **land** before M5 exit.
- Per-jurisdiction gate clearance (7.3) is parallelised across jurisdictions and continues after first public launch — the first jurisdiction going `public` does not wait for the fiftieth.

> **These figures are a planning range only, not a commitment or a tracking baseline (D-g, CR-006). A schedule reforecast is a required deliverable at M4 exit, when the bilingual authoring rate, legal findings and jurisdiction policy scope are known.**

Netting those out, **the realistic critical-path addition is roughly 9–12 weeks, for a revised 33–50 weeks to first public launch** in the first jurisdictions, with remaining jurisdictions reaching `public` on a rolling basis after that. The single largest irreducible item is M5's jurisdiction and compliance foundation, which cannot be parallelised against itself and gates everything downstream.

### 12.4 What would reduce this

Offered as options, not recommendations; each trades scope or market for schedule.

- **Non-biometric assurance as the primary method**, with facial estimation deferred, removes the C3 critical path and much of the BIPA exposure — at the cost of a heavier onboarding flow and likely a lower completion rate, which is the top-of-funnel guardrail in 6.3.
- **Launch Quebec in a later wave.** The release-state model already permits it. Saves roughly 2–3 weeks of M4 and the French gates, at the cost of the Canadian market's second-largest province and a visible reputational choice. Not recommended, but it is the lever with the largest single effect.
- **Fewer prompts per intensity level at launch**, with the catalog growing post-launch. Reduces M4's bilingual authoring directly and proportionally, at some cost to replay variety.
- **Fewer jurisdictions in the first public wave.** Costs nothing architecturally — this is what the model is for.

---

## 13. Decisions deferred, with owning milestone

| Decision | Owner | Must be settled by |
|---|---|---|
| Final product name and brand system (CIPO + USPTO clearance) | M2 | Before M3 screen art |
| Age-assurance provider and per-jurisdiction escalation thresholds | M5 | Before M5 exit; **requires C3 evaluation first** |
| Non-biometric method selection | M5 | Before M5 exit (C4) |
| Canadian region capability verification (C8) — platform feature parity | M5 | **Before any infrastructure is provisioned** |
| Subprocessor register population (C17) | M5 | Before production launch |
| Calling provider (LiveKit / Agora / Twilio), CA + US coverage | M8 | Before M8 start |
| Venue discovery and booking partners; affiliate strategy | M9 / M13 | Deep-link fallback is sufficient for MVP |
| Premium packaging and CAD/USD price points | M10 | Before M10 exit |
| Per-prompt moderation rubric, both languages | M4 | Before any prompt enters the catalog |
| Interest taxonomy final list | M1 | Before M3 |
| Store-review positioning and bilingual screenshots | M11 | Before M12 submission |
| Multi-regime retention and deletion policy | M5 | Before production launch (C16) |
| p50/p95/p99 latency SLOs | M11 | Before M12 (TDD 16) |
| First-wave jurisdiction list and order | M11 | Before M12 |

---

## 14. Requirements traceability

The thirteen requirements in the scope update, and where each is satisfied.

| # | Requirement | Satisfied by |
|---|---|---|
| 1 | One Flutter app for Android and iOS | S7; TDD 1 unchanged; TDD amendment B1 |
| 2 | One PostgreSQL/Supabase backend, jurisdiction-aware config | 7.4, 7.5; TDD amendment B2, B6 |
| 3 | Nationwide Canada + USA | 7.1, 7.2; S11 — availability architectural, release gated |
| 4 | English + French incl. Quebec | 8, S9; C9; FDD amendment A2 |
| 5 | Mandatory 18+ before dating interactions | 4.1; FDD 5.1 unchanged; new business rule A8 |
| 6 | Configurable age-assurance by country/state law | 7.5, C1, C2; FDD amendment A3; TDD amendment B4 |
| 7 | Evaluate BIPA and biometric requirements **before** selecting facial methods | C3 (blocking, evaluation precedes selection); C4 alternative; 13 |
| 8 | CAD and USD | S6, C12; FDD amendment A6 |
| 9 | Location-based and cross-border matching | 9; TDD amendment B5 |
| 10 | Date planning and booking in both countries | 9.3, C10, C11, C13; FDD amendment A5 |
| 11 | Maintain M0–M13 structure | 2 — structure unchanged; M1/M2 swap is CR-001, within the existing structure |
| 12 | Update FDD, TDD, tracker | `FDD-v2.1-Amendment.md`, `TDD-v2.1-Amendment.md`, amended .docx files, `MILESTONE-TRACKER.md` |
| 13 | Identify costs, dependencies, schedule impacts | 11, 12 |

---

## 15. M0 exit checklist

| # | Item | State |
|---|---|---|
| 1 | Working name placeholder set | **Approved** |
| 2 | Milestone numbering reconciled; M0–M13 structure maintained | **Decided** — CR-001 (2) |
| 3 | MVP scope frozen; eleven ambiguities resolved; out-of-scope list agreed | **Approved** |
| 4 | Adults-only positioning and bilingual content boundary confirmed | **Approved** |
| 5 | Dating / Connected / Couples boundary defined | **Approved** |
| 6 | North-star, funnel and guardrails defined, jurisdiction/locale segmented | **Approved** |
| 7 | Jurisdiction strategy: availability vs readiness, release states, ten gates | **Accepted in principle** (7) |
| 8 | Localization scope, prompt parity, quality bar | **Accepted in principle** (8) |
| 9 | Cross-border matching and per-user vs per-pair rule resolution | **Accepted in principle** (9) |
| 10 | Dating preference taxonomy | **Approved** — D-a, lists ratified (10) |
| 11 | Compliance register, eighteen obligations with owners | **Approved** |
| 12 | Cost drivers, dependencies, schedule impact | **Approved as planning range** — D-g (12) |
| 13 | Deferred decisions assigned | **Approved** |
| 14 | Requirements traceability complete | **Approved** |
| 15 | Seven sign-off decisions recorded | **Approved** — 15.1 |

### 15.1 Sign-off decisions — recorded 2026-10-15 (conditional sign-off)

All seven decided. Detail in `M0-Signoff-Decisions.md`.

| # | Decision | Outcome | Section |
|---|---|---|---|
| D-a | Taxonomy lists | **Approved as proposed** — broad separate-field taxonomy ratified | 10 |
| D-b | Data residency | **Modified** — Canadian primary region, subject to platform capability verification; no infrastructure yet; subprocessors documented independently; Canadian storage must not be represented as eliminating privacy assessments | 11 C8, C8a, C17 |
| D-c | Spicy level | **Approved** — S4 retained in the domain model, no S4 content authored or shipped at initial launch | 3.2 |
| D-d | First-wave jurisdictions | **Approved with modification** — readiness criteria locked now, actual jurisdictions selected later on readiness and density evidence; **public cross-border metro pair is not a hard first-wave requirement**; sequencing by compliance readiness, product quality, density | 7.2, 7.6 |
| D-e | External counsel | **Approved** — scope and book early enough for findings to land before the M5 decision gate; no unnecessary full engagement now | 12.2 |
| D-f | Translation | **Approved** — small paid sample to validate provider and Québécois register; bulk work when strings and content stabilise | 12.2 |
| D-g | Schedule | **Approved as a planning range only** — 33–50 wk is not a commitment; **schedule reforecast required at M4 exit** | 12.3 |

### 15.2 Conditions carried from the sign-off

| # | Condition | Owner |
|---|---|---|
| 1 | Verify the managed platform provides every TDD-required capability in the chosen Canadian region before committing; a gap is a change request, not a workaround | M5 |
| 2 | No infrastructure provisioned before M5 | M5 |
| 3 | Subprocessor and cross-border processing register maintained independently of primary region | M5 (C17) |
| 4 | Canadian primary storage never represented as eliminating applicable privacy assessments | M5 (C8a) |
| 5 | Cross-border functionality tested before release, without constraining jurisdiction sequencing | M11 |
| 6 | Schedule reforecast delivered at M4 exit | M4 |
| 7 | Counsel findings land before the M5 decision gate | M5 |

### 15.3 Risks carried out of M0

| Risk | Severity | Owner |
|---|---|---|
| Facial age estimation under BIPA — private right of action, statutory damages per violation | **High** | M5 (C3) |
| Per-verification fees scale with signups, not revenue; escalation rate compounds it | **High, cost** | M5 (12.1) |
| Bilingual authoring doubles M4 and taxes all future content velocity | **High, schedule** | M4 (C9) |
| Game Now finds nobody at low jurisdictional density | **High, product** | M1 states, M7 turn-based, 7.2 release order |
| US state AV patchwork inherited across all states | Medium–High | M5 (C1) |
| Multi-regime retention periods conflict | Medium | M5 (C16) |
| Legal dependency gates vendor selection and therefore M5 | Medium | 12.2 |
| Cross-border date planning creates a travel expectation the product cannot verify | Medium | M9 (9.3) |

---

## 16. Approval

**Status: APPROVED 2026-10-15. Baseline frozen. M0 COMPLETE.**

All sections accepted, all seven sign-off decisions approved as recorded in 15.1, and the
conditions in 15.2 carried forward to their owning milestones. Recorded in the gate log in
`MILESTONE-TRACKER.md`. The active milestone advanced to **M1 — UX Architecture**.

Standing condition on D-b: if required feature parity cannot be achieved in the Canadian primary
region, **no workaround is implemented and no region is changed silently**. A formal change
request is raised for approval (C8, CR-004).

| Role | Date |
|---|---|
| Product owner — approved | 2026-10-15 |
