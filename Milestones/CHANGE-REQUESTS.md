# Change Requests

Any proposed deviation from the FDD, TDD or Milestones doc is recorded here **before**
implementation, and implemented only after approval. One entry per request.

Template:

    ## CR-00n — <short title>
    - **Raised:** <date> / <milestone>
    - **Problem:** what the spec says, and why it does not work
    - **Proposed change:** the specific amendment
    - **Affected sections:** FDD x.y, TDD x.y, Milestones x
    - **Milestone impact:** schedule / dependency effects
    - **Status:** Proposed | Approved | Rejected | Superseded

---

## CR-001 — Swap M1 and M2

- **Raised:** 2026-10-15 / M0
- **Problem:** The Milestones doc orders M1 Brand + Design System before M2 UX Architecture.
  A design system is a set of answers to layout and component problems, and those answers are
  better once the full screen inventory, edge states and navigation model exist. Brand-first
  risks a token set that the real flows then fight.
- **Proposed change:** M1 becomes UX Architecture (exit gate: approved clickable low-fi flow);
  M2 becomes Brand + Design System (exit gate: design system approved). Deliverable lists swap
  with the milestones; "motion language, haptics and sound principles" stays with the design
  system in M2. M3-M13 unchanged.
- **Affected sections:** Milestones doc sections 2 and 3 (M1, M2); Milestones section 5 build
  order items 2 and 3.
- **Milestone impact:** None on duration or dependencies. Both are 1-2 weeks and both precede M3.
- **Status:** **Approved** 2026-10-15. `MILESTONE-TRACKER.md` updated. The .docx still needs the
  corresponding edit.

---

## CR-002 — Canada + USA nationwide scope

- **Raised:** 2026-10-15 / M0
- **Problem:** The v2.0 FDD and TDD assume a single undefined launch geography and a single
  language. Nationwide Canada + USA availability adds obligations neither document mentions:
  per-jurisdiction age assurance, biometric-privacy consent for facial age estimation
  (BIPA/CUBI), a US state age-verification matrix, Quebec Law 25 and PIPEDA, US state privacy
  rights, mandatory French for Quebec, cross-border matching, dual currency, drinking-age
  gating, and timezone-correct notifications. FDD 5.1 presents facial age estimation as the
  primary flow without the consent and destruction obligations that attach to it in Illinois and
  Texas.
- **Proposed change:** Amendment A to all three documents.
  - **FDD** A1-A11: jurisdictional scope and release gating; localization as a new functional
    area with prompt parity; configurable age assurance with server-side jurisdiction
    resolution, biometric consent and a mandatory non-biometric method; cross-border matching
    with per-user vs per-pair rule classes; date-planning amendments; dual currency; timezone
    notifications; eight new business rules; analytics and acceptance-criteria additions.
  - **TDD** B1-B12: jurisdiction as data not code; jurisdiction policy model and resolver;
    localization architecture; age-assurance adapter with consent records and destruction jobs;
    cross-border matching; single-region storage posture with disclosed transfer; dual-currency
    price points; timezone-aware notification workers; eleven new or amended entities;
    three-regime privacy implementation; expanded testing and definition of done.
  - **Milestones** C1-C6: M1/M2 swap recorded; revised durations; added scope per milestone;
    jurisdiction release gating in M12; external dependencies with deadlines; governance
    additions.
- **Affected sections:** FDD 2, 5.1, 5.3, 5.4, 5.12, 5.14, 5.15, 7, 8, 9, 10, new 5.16;
  TDD 1, 2, 5, 6, 12, 15, 18, 19; Milestones 2, 3, 5, 6.
- **Milestone impact:** M0-M13 structure maintained. Gross 24-38 wk to 40-55 wk; critical path
  ~33-50 wk after parallelisation. Largest additions: M5 (+3-4 wk) and M4 (+2-3 wk). Full
  analysis in M0 section 12.
- **Status:** **Approved in substance** 2026-10-15 by the M0 scope update. Amendment A written
  into `Dating_Chemistry_App_FDD_v2.1.docx`, `Dating_Chemistry_App_TDD_v2.1.docx` and
  `Dating_Chemistry_App_Design_Milestones_v2.1.docx`, with Markdown equivalents in this folder.
  v2.0 files retained unmodified as the pre-amendment baseline. **Formally in force on M0
  approval.**

---

## CR-003 — Biometric evaluation precedes vendor selection

- **Raised:** 2026-10-15 / M0
- **Problem:** FDD 5.1 names facial age estimation as the primary flow. Selecting a facial
  verification vendor before evaluating Illinois BIPA and comparable laws would commit the
  product to a method whose legal exposure has not been assessed. BIPA carries a private right
  of action with statutory damages per violation, and whether template-free age estimation falls
  within its scope is genuinely contested rather than settled.
- **Proposed change:** Sequence the M5 work so that the biometric legal evaluation completes
  before any facial verification vendor is selected or integrated, and require at least one
  fully operable non-biometric method so that a jurisdiction can be served without biometric
  capture. Do not hardcode a retention maximum ahead of the evaluation.
- **Affected sections:** FDD 5.1 (via A3); TDD 2, 12 (via B4); M0 C3, C4.
- **Milestone impact:** No added duration beyond what CR-002 already books for M5, but it
  constrains M5's internal ordering and makes external counsel an M0/M5-start dependency rather
  than an M5-exit one.
- **Status:** **Proposed** — confirm at M0 sign-off. This is scope-update requirement 7 made
  operational.

---

## CR-004 — Canadian primary data region (supersedes C8 as originally recommended)

- **Raised:** 2026-10-15 / M0, by the product owner at conditional sign-off (D-b modification)
- **Problem:** M0 §11 C8 and TDD Amendment B6 recommended a single **US** region with disclosed
  cross-border transfer. The product owner prefers a **Canadian primary** region.
- **Change:** Canadian primary data region, subject to verification that the selected managed
  platform provides every TDD-required capability in that region — managed Postgres, Auth,
  object storage, Realtime, point-in-time recovery with tested restore, connection pooling, and
  any feature other TDD sections depend on. A capability gap is raised as a change request, not
  worked around. Single primary region, not multi-region; multi-region remains a TDD §15
  growth-stage option. **No infrastructure is provisioned before M5.**
- **Conditions attached:**
  - Canadian primary storage must **not** be represented, internally or to users, as
    eliminating applicable privacy assessments. Quebec Law 25's assessment obligation attaches
    to transfer out of **Quebec**, not out of Canada, so a Canadian region outside Quebec
    triggers it exactly as a foreign region would. PIPEDA transparency obligations continue and
    US state obligations are unaffected by storage location. Recorded as C8a.
  - Cross-border processing and international subprocessors are documented **independently** of
    the primary region, in a subprocessor register maintained from M5. Recorded as C17.
- **Affected sections:** M0 §11 C8 (rewritten), C8a and C17 (new), §13, §15.1, §15.2;
  TDD Amendment B6 (rewritten), B10 (one bullet added).
- **Milestone impact:** No duration change. Adds an M5 capability-verification gate before
  infrastructure commitment, and an M11 latency validation for US users served from a Canadian
  region. Remedies for a missed SLO are CDN/edge, query tuning and pooling before any region
  change, which would itself require a change request.
- **Status:** **Approved** 2026-10-15. Written into `Dating_Chemistry_App_TDD_v2.1.docx` and
  `TDD-v2.1-Amendment.md`.

---

## CR-005 — Cross-border metro pair is not a first-wave launch requirement

- **Raised:** 2026-10-15 / M0, by the product owner at conditional sign-off (D-d modification)
- **Problem:** The D-d criteria proposed "at least one cross-border metro pair in wave 1" as a
  first-wave selection criterion. This constrains jurisdiction sequencing on a testing goal.
- **Change:** A public cross-border metro pair is **not** a hard first-wave launch requirement.
  Cross-border functionality must be tested before release, but as an M11 test obligation rather
  than a sequencing constraint. Public jurisdiction sequencing prioritises, in order: compliance
  readiness, product quality, user density.
- **Affected sections:** M0 §7.6, §15.1 D-d; Milestones Amendment C3 (M11 row) and C4;
  `MILESTONE-TRACKER.md`. FDD Amendment A10's cross-border acceptance criterion is unaffected
  and remains a pre-release test requirement.
- **Milestone impact:** None. Removes an artificial constraint on M11/M12 sequencing.
- **Status:** **Approved** 2026-10-15. Written into
  `Dating_Chemistry_App_Design_Milestones_v2.1.docx` and `Milestones-v2.2-Amendments.md`.

---

## CR-006 — Schedule figures are a planning range, with reforecast at M4 exit

- **Raised:** 2026-10-15 / M0, by the product owner at conditional sign-off (D-g)
- **Problem:** The revised durations risked being treated as a commitment or tracking baseline
  while their largest inputs — bilingual authoring rate, legal findings, jurisdiction policy
  scope — are still unknown.
- **Change:** The 40–55 week gross and 33–50 week critical-path figures are a **planning range
  only**. A schedule reforecast is a required deliverable at **M4 exit**. No downstream
  commitment is made against these numbers before that reforecast.
- **Affected sections:** Milestones Amendment C2 and C3; M0 §15.1 D-g; `MILESTONE-TRACKER.md`.
- **Milestone impact:** Adds a reforecast deliverable at M4 exit.
- **Closed:** 2026-10-15 at M4 exit by `SCHEDULE-REFORECAST.md` v1.0. Remaining critical path
  reforecast to **31–44 weeks**; M5–M12 to 30.5–43.5 wk. Evidence used was a **100% gate
  revision rate** and a **0.6 scope-adding CR per milestone** rate, not calendar elapsed time,
  which is not transferable from the compressed M0–M4 working mode. **No approved scope was
  changed.** One recommendation (production art as an explicit M7 exit condition) is recorded as a
  recommendation only and would require its own CR.
- **Status:** **Approved** 2026-10-15. **CLOSED — deliverable complete 2026-10-15.**

---

## CR-007 — FDD clarifications surfaced by M1

- **Raised:** 2026-10-15 / M1
- **Problem:** Four inconsistencies in the frozen FDD surfaced while mapping screens to
  requirements. None is new scope; each is an ambiguity that two engineers would resolve
  differently. M1 has recorded a working resolution so design could proceed, but the FDD is the
  authority and needs amending.

  **C-1 — Comfort level: ceiling or starting point?**
  FDD section 4 workflow step 13 collects "Flirting Comfort Level" during onboarding, while
  FDD 5.9 states intensity "progress[es] from Icebreaker to Romantic, Flirty, Chemistry and
  store-compliant Spicy". If a user sets their comfort to Chemistry, does a session start there
  or at Icebreaker? **M1 resolution:** comfort is a personal **ceiling**, never a starting point.
  Every session starts at Icebreaker and escalates only by mutual consent. Reachable ceiling =
  min(A comfort, B comfort, both jurisdiction ceilings). The alternative — starting mid-ladder —
  would let two users skip the consent mechanism that FDD 5.9 exists to create.

  **C-2 — The match greeting has no home in the model.**
  FDD 5.4 requires the match notification to retain "a standard greeting option", but FDD 5.8
  says temporary game chat does not become persistent chat and FDD 5.11 unlocks persistent chat
  only at mutual connection. A greeting sent at match is neither: it precedes any game, so it is
  not game-scoped, and it precedes connection, so it cannot be persistent. TDD 5
  `conversations.type` has no value for it. **M1 resolution:** a greeting is a single
  non-persistent message against the match, explicitly labelled as such in the UI
  (D-UX-07, DS-05). TDD needs a conversation scope for it, or FDD 5.4 needs to drop it.

  **C-3 — Venue voting has no data model.**
  FDD 5.12 states "Both can vote/select venue", but TDD 5 `date_plan_versions` carries a single
  `venue_ref` and TDD 11 makes each proposal an immutable single-venue version. Voting among
  candidate venues is not representable. **M1 resolution:** M1 designs single-venue
  propose/counter (DT-04 to DT-11), which satisfies "select" but not "vote". Either FDD 5.12
  drops voting, or TDD 5 gains a candidate-venue set per version.

  **C-4 — No requirement covers the Game Now empty case.**
  FDD 5.5 specifies the availability pool and the player-found card but not the outcome where no
  eligible player is available. Under the nationwide decision this is the **expected** outcome at
  MVP density (M0 section 7.6), not an edge case. The FDD predates that decision.
  **M1 resolution:** PL-07 designed as a first-class destination whose job is conversion to
  turn-based. Recorded in M1-FDD-Traceability section 4.

- **Proposed change:** Amend FDD 5.9 and section 4 step 13 for C-1; amend FDD 5.4 and TDD 5 for
  C-2; amend FDD 5.12 or TDD 5 for C-3; add a requirement under FDD 5.5 for C-4.
- **Affected sections:** FDD 4, 5.4, 5.5, 5.9, 5.12; TDD 5, 11.
- **Milestone impact:** None on M1 or M2 — working resolutions are recorded and design can
  proceed on them. C-2 and C-3 affect the M5 data model and must be settled before M5. C-1
  affects M7 engine logic. C-4 is already satisfied by M1's design.
- **Status:** **APPROVED 2026-10-15.** All four resolutions accepted by the product owner, with
  two strengthened: C-2 must be an explicitly modelled temporary match conversation rather than a
  message hacked into the permanent model, and C-3 must support multiple date options with
  per-user voting rather than overloading `venue_ref`. Written into FDD v2.2 Amendment B (B1-B6)
  and TDD v2.2 Amendment B (B13-B17).

---

## CR-008 — Milestones .docx body still reads the pre-swap M1/M2 order

- **Raised:** 2026-10-15 / M1
- **Problem:** `Dating_Chemistry_App_Design_Milestones_v2.1.docx` carries Amendment A C1, which
  swaps M1 and M2, but the document's original section 2 summary table and section 3 detail
  headings still read "M1 - Brand + Design System" and "M2 - UX Architecture". The amendment
  governs and `MILESTONE-TRACKER.md` is authoritative, so nothing is ambiguous in practice, but
  a reader who opens the .docx and does not reach Amendment A will get the wrong order.
- **Proposed change:** Edit the original section 2 and 3 headings in place so the body matches
  Amendment A, rather than relying on a reader finding the amendment.
- **Affected sections:** Milestones .docx sections 2, 3, 5.
- **Milestone impact:** None. Documentation hygiene.
- **Status:** **RESOLVED 2026-10-15.** `Dating_Chemistry_App_Design_Milestones_v2.2.docx` now
  carries the corrected ordering in the body itself: the section 2 summary table rows are
  swapped, the section 3 headings renamed with their deliverable bullets moved with them, and
  section 5 build-order items 2 and 3 exchanged. The header note records the correction. A reader
  who never reaches Amendment A now gets the right order.

---

## CR-009 — Progressive onboarding (D-UX-02 as modified)

- **Raised:** 2026-10-15 / M1, by the product owner at M1 conditional review
- **Problem:** M1 recommended verify-then-build, placing age assurance — the highest-friction
  step in the product, nine screens — before any product value. That maximises abandonment at the
  top of the funnel, which is the one guardrail a dating product cannot afford to lose.
- **Change:** Progressive onboarding. Account creation and basic profile construction precede age
  assurance; age assurance is required before discoverability or any interaction with another
  user. An unverified account cannot appear in Discover, like, match, use Game Now, play with
  anyone, chat or call. Abandoned unverified profiles get retention and deletion handling, with no
  prematurely hardcoded period.
- **Also corrected under this CR:** jurisdiction resolution now runs **before** account creation.
  The walkthrough found six taps of credentials being spent before a non-public region was
  discovered, after which the credentials were discarded — M0 §7.2 forbids an account in a
  non-public jurisdiction. J9 drops from 7 taps to 2 (`M1-Walkthrough.md` §4 D-2).
- **Affected sections:** FDD B1 (new); TDD B13 (new); M0 §4.1 unchanged — the 18+ floor and the
  rule that no interaction precedes assurance both stand. M1-UX-Architecture P3 and §5.1,
  M1-User-Journeys §2 and §3.1, M1-Jurisdiction-And-Assurance-UX §1.
- **Milestone impact:** No duration change to M1. Adds to M5: a `verification_state` on `users`,
  endpoint-level enforcement, and a policy-driven abandoned-account deletion job.
- **Status:** **APPROVED 2026-10-15.**

---

## CR-010 — Drinking-age pre-filter

- **Raised:** 2026-10-15 / M1, from the structured walkthrough
- **Problem:** The only backtrack found in the product. DT-02 offered every date type; the
  drinking-age check ran at DT-03 after the user had chosen a type and begun choosing a venue.
  Two to three wasted taps and a refusal that reads as a bug.
- **Change:** A conservative pre-filter at DT-02 against the more restrictive of the two users'
  home jurisdictions shows alcohol types disabled with an inline reason. Venues in a stricter
  jurisdiction are omitted from DT-04 rather than failing after selection. The authoritative check
  against the chosen option's venue jurisdiction is unchanged and still applies to both users.
- **Why it is safe:** the pre-filter can only withhold a type that would have been refused anyway,
  or at worst one a more permissive venue jurisdiction would have allowed. The failure mode is a
  missing option, never an unlawful suggestion.
- **Affected sections:** FDD B6 (new); M1-User-Journeys §5.5; DT-02, DT-03, DT-04.
- **Milestone impact:** None. M9 implements one extra evaluation it already had the data for.
- **Status:** **APPROVED 2026-10-15.**

---

## CR-011 — Chemistry scoring must not fabricate precision

- **Raised:** 2026-10-15 / M3 review, by the product owner
- **Problem:** The first `A2-Chemistry` hi-fi screen displayed four dimensions as two-digit
  integers (88, 79, 66, 62) derived from five binary choices in a single game. Two of those
  dimensions — lifestyle and dating intent — had essentially no relevant evidence from a
  Would You Rather session at all. The numbers implied a measurement the evidence could not
  support. FDD 5.10 required results to be labelled as entertainment signals but set no evidence
  threshold for displaying one.
- **Change:** A binding product and technical requirement. No numeric chemistry dimension may be
  displayed unless a **documented scoring rule** produced it from a **sufficient number of
  relevant responses**. Relevance is counted **per dimension**, not per round. Where evidence is
  insufficient, an explicit unavailable state renders — never hidden, never zero, never
  interpolated or defaulted. Where a band can be justified but a numeral cannot, a qualitative
  band from a documented ordered set renders instead. Every displayed value states its basis.
  The session-level result follows the same gate.
- **Affected sections:** FDD 5.10, 6 → **FDD Amendment C, C1**; TDD 5, 9, 18 → **TDD Amendment C,
  B18 and B19**. `M3-Screen-Designs.md` §2.12 and §7; `CLAUDE.md` rule 31.
- **Data model added:** `chemistry_dimensions` (`min_relevant_responses`, `rule_ref`,
  `band_set_ref`), `chemistry_dimension_bands`, `prompt_dimension_relevance`,
  `session_dimension_results` (`relevant_response_count`, `presentation`). `presentation` is
  decided server-side as numeric / qualitative / unavailable; the API returns the mode and the
  response count alongside any value, so a client cannot render a number without its basis.
- **Milestone impact:** No duration change to M3. Adds real scope to M7: the relevance model and
  the presentation gate are engine work, not a view concern. Rules and band sets are versioned so
  a stored result stays explicable after a rule changes.
- **Status:** **APPROVED 2026-10-15.** Written into `Dating_Chemistry_App_FDD_v2.3.docx` and
  `Dating_Chemistry_App_TDD_v2.3.docx`. `A2-Chemistry` re-rendered.

---

## CR-012 — Date options are an editorial list, not stacked cards

- **Raised:** 2026-10-15 / M3 review, by the product owner
- **Problem:** The first `C7-DateOptions` screen used three equally weighted `radius.object`
  containers — exactly the stacked-card pattern AP-1 prohibits, and a drift back toward the
  failure mode the whole visual direction exists to prevent.
- **Change:** One emphasised option carries a full-width media band with a scrim; every other
  option is a ruled row with an inset thumbnail, separated by hairlines on the ground, with no
  container. Structure comes from photography, whitespace, typography and separators. Unselected
  options remain fully visible and votable.
- **Affected sections:** FDD 5.12 → **FDD Amendment C, C2**; `M3-Screen-Designs.md` §2.6;
  `CLAUDE.md` rule 33.
- **Milestone impact:** None. Same information, different composition.
- **Status:** **APPROVED 2026-10-15.** `C7-DateOptions` re-rendered.

---

## CR-013 — Chat preserves context without becoming a game surface

- **Raised:** 2026-10-15 / M3 review, by the product owner
- **Problem:** The first `B4-ChatDark` screen carried a lit "Play again?" passage above the
  composer — drifting toward a game surface inside a messaging thread, while simultaneously
  under-stating the connection's origin.
- **Change:** The header subtitle carries the originating game and the carried-forward intensity
  level. The thread opens with a quiet, non-interactive context line naming that game and the
  connection date. Two restrained contextual actions — Play Again and Plan a Date — sit above the
  composer as hairline pills, not accented controls. The lit passage is removed and Plan a Date
  moves out of the header. **Chat carries no stage, light pool, game material, score or game
  chrome.**
- **Affected sections:** FDD 5.11 → **FDD Amendment C, C3**; `M3-Screen-Designs.md` §2.10;
  `CLAUDE.md` rule 32.
- **Milestone impact:** None on M3. M8 gains the requirement that a persistent conversation can
  read its originating session and carried level.
- **Status:** **APPROVED 2026-10-15.** `B4-ChatDark` re-rendered.

---

## CR-014 — Consumer copy must not hardcode catalogue size

- **Raised:** 2026-10-15 / M3 review, by the product owner
- **Problem:** `C1-Welcome` read "Five games, built to be played with one other person". A
  consumer-facing claim about catalogue size becomes false the moment a sixth game ships or a
  game is retired, and it would need changing in two locales plus both store listings.
- **Change:** Consumer copy never states the number of games. "Games built for two." Applies to
  onboarding, store listings, marketing and notifications, in every locale. Catalogue size remains
  a scope fact in the specifications, not a product claim in the interface.
- **Affected sections:** FDD 6 → **FDD Amendment C, C4**; `C1-Welcome`; `CLAUDE.md` rule 34.
- **Milestone impact:** None.
- **Status:** **APPROVED 2026-10-15.** `C1-Welcome` re-rendered.

---

## CR-015 — Prompt catalogue as source records with localized renderings

- **Raised:** 2026-10-15 / M4 review, by the product owner
- **Problem:** Nothing prohibited building the prompt catalogue as two parallel libraries, one
  English and one French. That would give a prompt two identities, duplicate its dimension
  relevance and its safety classification, and reduce FDD A2.1's prompt-parity requirement from a
  guarantee to a convention — two players in different locales could answer different prompts.
  Duplicated safety classification is the sharper risk: a prompt cleared as suggestive in English
  whose French rendering lands harder would carry two different classifications.
- **Change:** The catalogue is locale-independent, versioned **source records** carrying no text,
  with **renderings** per locale tied to a specific source version. Option slots carry stable
  option keys; scoring compares keys, never rendered strings. Relevance and safety are tagged once
  on the source, and every rendering is cleared against the safety class independently.
  Servability is a join checked at round construction. A rendering over its character budget
  cannot reach `reviewed`; a `machine_draft` can never reach `reviewed` without a human.
- **Affected sections:** FDD 5.7, A2.1 → **FDD Amendment D, D1**; TDD 5, 6 → **TDD Amendment D,
  B20 and B22**. `M4-Prompt-Catalogue-Model.md`.
- **Milestone impact:** No duration change to M4. Adds a tagging and review step per prompt to M4
  content work, and makes a prompt authoring tool M10 scope rather than optional. M7's engine
  gains a servability join at round construction.
- **Status:** **APPROVED 2026-10-15.** Written into `Dating_Chemistry_App_FDD_v2.4.docx` and
  `Dating_Chemistry_App_TDD_v2.4.docx`.

---

## CR-016 — Chemistry band neutrality, provisional thresholds, no session numeral

- **Raised:** 2026-10-15 / M4 review, by the product owner
- **Problem:** Three gaps in the chemistry framework. The low-alignment band was labelled "Little
  in common here", which contradicted the non-punitive mismatch philosophy on the one surface that
  summarises the mismatches. The evidence thresholds were described as initial but not bound as
  provisional. And the absence of a session-level numeral rested on no rule being authored yet
  rather than on a stated requirement.
- **Change:** The low band becomes **"Different takes"** — neutral, never `state.danger`, never a
  downward glyph. **All** evidence and numeric-eligibility thresholds are explicitly provisional
  pending M11 validation, held as configuration with a review-due marker and never compiled into
  application code. **No session-level numeric chemistry score ships at MVP** unless a separately
  documented and validated rule is approved; the API returns no numeric session value before then.
  The fail-safe stands verbatim.
- **Affected sections:** FDD 5.10, C1 → **FDD Amendment D, D2**; TDD 5 → **TDD Amendment D, B21
  and B22**. `M4-Chemistry-Rule-Framework.md` §3, §4; the `Chemistry` prototype board.
- **Milestone impact:** None to duration. Removes the session numeral from MVP scope.
- **Status:** **APPROVED 2026-10-15.**

---

## CR-017 — Contact shadow is light occlusion, not UI elevation

- **Raised:** 2026-10-15 / M4, from polishing Chemistry Cards
- **Problem:** The M2 rule states depth is light falloff and there are no drop shadows in dark
  mode. A physical card lying on a lit stage that cast no shadow reads as a sticker, so the rule
  as written would have made the polished renderer worse.
- **Change:** Clarify that the no-drop-shadow rule governs **UI planes**. A soft contact shadow
  beneath a **physical object within a Theatre stage** is light occlusion by that object and is
  permitted. It does not license drop shadows on UI surfaces in dark mode, which remain
  prohibited.
- **Affected sections:** M2 `M2-Design-Tokens.md` §5.1 (clarification); `M4-Game-Specifications.md`
  §3.4. Recorded as D-M4-13.
- **Milestone impact:** None.
- **Status:** **APPROVED 2026-10-15** — narrow clarification, recorded rather than taken silently.

---

## CR-018 — M7 cannot exit on placeholder renderers

- **Raised:** 2026-10-15 / M5 architecture gate, by the product owner
- **Problem:** The M7 exit gate read "two-user game E2E passes", which **placeholder art
  satisfies**. Four of the five renderers are at geometric placeholder art (M4 approval, rule 41).
  A renderer that functions but is visually unfinished would therefore have passed M7, leaving the
  deficiency to be discovered at **M11** — the most expensive place to find it, and after the
  schedule had been committed on the assumption M7 was complete.
- **Change:** The M7 exit gate becomes conjunctive. M7 closes only when **(1)** two-user game
  end-to-end passes for all five renderers, **and (2)** all five carry **implemented, approved
  production visual and material treatment**, **and (3)** the four-axis distinction requirement
  passes per renderer — composition, gesture, material, reveal path — under the monochrome,
  text-removed test recorded at M4.
- **Affected sections:** Design Milestones M7 exit gate (Amendment C5, v2.3);
  `MILESTONE-TRACKER.md` M7 row; `SCHEDULE-REFORECAST.md` §3.1.
- **Milestone impact:** **Lengthens M7; adds no scope.** The production treatment was already
  required by the approved M2 and M4 baselines — this makes the gate capable of detecting its
  absence. The reforecast already carries renderer art as a parallel workstream of 3–5 weeks that
  must complete before M7 closes.
- **Status:** **Approved** 2026-10-15.

---

## CR-019 — FDD/TDD Amendment E: resolution of the six M5 gate conflicts

- **Raised:** 2026-10-15 / M5 architecture gate
- **Problem:** The M5 architecture gate found **six conflicts** between the approved FDD/TDD and
  what the architecture requires. Per rule 2 they were raised, not resolved, and implementation
  was blocked on them. Four needed a decision rather than a clarification.
- **Change:** FDD and TDD advance to **v2.5 (Amendment E)**, resolving all six:

  | Conflict | Resolution | Sections |
  |---|---|---|
  | 13.2 Server authority had no mandated API layer | Authenticated server-side domain layer is the sole writer of authoritative state; **RLS is defence in depth, never the sole control over a mutation**; no client write path | FDD E1 / TDD E1 |
  | 13.3 Canadian residency vs US latency | Canadian primary retained; latency measured per country from M5; **no personal-data replication outside Canada without a CR** | FDD E6 / TDD E3 |
  | 13.4 Realtime vs server authority | Realtime is a transport for server-authored changes; escalation responses constant in shape and timing, verified by test | TDD E2 |
  | 13.5 Geospatial precision vs privacy | **Modified by the product owner:** minimization first, per-purpose precision and retention, threat model. No persistent exact user coordinate; no location history table | FDD E2 / TDD E4 |
  | 13.6 Audit durability | Audited events are durable DB records, transactional with the change for named sensitive classes, append-only. **Operational logs are not the ledger** | FDD E3 / TDD E5 |
  | 13.7 Backup vs destruction | Assurance artefacts excluded from the primary DB and its ordinary backup set; only a minimum non-reversible verification result retained | FDD E5 / TDD E7 |
  | 13.8 Policy caching vs staleness | Every policy-derived decision records the policy id and version; version-token invalidation | FDD E4 / TDD E6 |

- **Affected sections:** FDD 5.2, 5.17 (new), 7, 11, 12; TDD 6, 7, 8, 12, 16, B4.
  `Milestones/FDD-v2.5-Amendments.md`, `Milestones/TDD-v2.5-Amendments.md`,
  `M1/M1-FDD-Traceability.md`.
- **Milestone impact:** None to scope. M5 duration already reforecast to 6–8 wk to carry the
  decision gate and the resulting build.
- **Status:** **Approved** 2026-10-15 at the M5 conditional approval.

---

## CR-020 — Prompt catalogue readiness is coverage and quality, not a count

- **Raised:** 2026-10-15 / M5 architecture gate, by the product owner
- **Problem:** The opening workstream document carried **400–600 source records** as an MVP
  target. A count target measures volume, and this is the one workstream where volume pressure
  directly threatens quality — the prohibited shortcut (mass generation with automated approval)
  looks most reasonable precisely when a number is behind schedule. The figure was also an
  unvalidated estimate: the rejection, localization-attrition and throughput rates that would
  justify it have never been measured.
- **Change:**
  1. **400–600 is a planning estimate, not a target or a launch KPI.**
  2. **Readiness is defined by coverage and quality** — per-game/per-intensity coverage sufficient
     for non-repeating sessions, per-dimension relevance coverage, reviewer agreement with a stable
     rubric, per-jurisdiction locale completeness, independent safety clearance, zero budget
     failures.
  3. **The minimum catalogue size is not frozen.** It is proposed after the first Would You Rather
     tranche measures rejection rate, localization attrition against the 28-character fr-CA budget,
     and reviewed-sources throughput.
  4. **An inter-reviewer agreement metric** is added on independently reviewed samples for
     **intensity, safety classification and chemistry-dimension relevance** — minimum 10% of each
     tranche, ~25% of the first WYR tranche, fr-CA sampled separately, disagreements adjudicated
     into the rubric.
- **Affected sections:** `WORKSTREAM-Prompt-Catalogue.md` §3, §7.1, §8, §9, §10 (W-01, W-02);
  `SCHEDULE-REFORECAST.md` §3.2.
- **Milestone impact:** None to scope. It may revise the reforecast's 6–10 week English authoring
  estimate once the first tranche supplies real rates — which is the point.
- **Status:** **Approved** 2026-10-15.

---

## CR-021 — TDD Amendment F: M5 implemented deviations

- **Raised:** 2026-10-15 / M5 implementation
- **Problem:** Nine differences emerged between the approved architecture and the
  architecture **as implemented**, each either a consequence of an approved decision or a
  defect found and fixed during implementation. Per rule 2 they are recorded rather than
  absorbed silently. The product owner directed that the PostGIS deviation specifically be
  recorded in the M5 exit documentation and the applicable TDD amendment.
- **Change:** TDD advances to **v2.6 (Amendment F)**, recording:
  - **F1 PostGIS deferred** until a demonstrated use case requires it, and explicitly
    **not** to be introduced merely to conform to an earlier architectural assumption.
    Minimization removed the need: no persistent exact user coordinate means no user
    geometry to index.
  - **F2** RLS enabled on the policy schema, with one reviewed onboarding view.
  - **F3** Audit atomicity is structural (composite functions), not a runtime transaction
    check — a function cannot reliably detect whether its caller opened a transaction.
  - **F4** Verification state is a validated state machine with per-edge actor
    authorization; a job may never cause a transition into `verified`.
  - **F5** In-flight assurance attempts carry an explicit, once-consumable provider
    mapping; the callback never takes outcome, method or user from the request body.
  - **F6** Consent withdrawal is never blocked; undefined policy takes the
    privacy-protective branch; destruction on withdrawal is unconditional.
  - **F7** Destruction is a workflow with counted attempts and coded failures, confirmed
    only on a confirmed provider response.
  - **F8** Observability adds no new personal data; latency segmented by country; telemetry
    retention fails closed and stays distinct from operational backup retention.
  - **F9** Constant-shape responses and a timing floor, with floor overruns surfaced.
- **Affected sections:** TDD 6, 7, 12, 16, B4, E1–E7. `Milestones/TDD-v2.6-Amendments.md`.
- **Milestone impact:** None to scope. All nine are already implemented and verified.
- **Status:** **Approved** 2026-10-15 — directed by the product owner at the M5 continuation.

---

## CR-022 — Working name changed from Narrate to Twinnin

- **Raised:** 2026-10-31 / M5, by the product owner
- **Problem:** "Narrate" was recorded in M0 as a **working name** — "placeholder; final name
  is M2", and "internal documents, repository names, and placeholder UI only". D-M2-37 was
  modified at M2 approval so that final naming does not block product design, permitting a
  **temporary internal wordmark** while final logo, splash branding and store assets remain
  blocked pending trademark clearance. The product owner has chosen **Twinnin**.
- **Change:** The working name and internal wordmark become **Twinnin**, applied forward.
  - **Documents updated:** `CLAUDE.md`, `MILESTONE-TRACKER.md`, and the active M5
    deliverables (`M5-Exit-Report.md`, `M5-Dev-Provisioning-Runbook.md`,
    `M5-Location-Data-Minimization.md`).
  - **Code updated:** environment variables `NARRATE_*` → `TWINNIN_*`
    (`TWINNIN_ENV`, `TWINNIN_EXPECTED_REGION`, `TWINNIN_ASSURANCE_PROVIDER`,
    `TWINNIN_JOB_SECRET`, `TWINNIN_ASSURANCE_CALLBACK_SECRET`); Supabase
    `project_id` → `twinnin-dev`; the `twinnin.environment` setting; local database and
    container names.
  - **FROZEN BASELINES ARE NOT EDITED.** `M0-Product-Scope-Lock.md` and
    `M2/M2-Brand-And-Directions.md` continue to say "Narrate", because that is what was
    approved at the time. This follows the precedent set at M1 final approval: *do not
    modify a frozen baseline merely to update historical names*. This CR is the record of
    the supersession.
- **Affected sections:** M0 §1 working name (superseded, not edited); D-M2-37 (satisfied by a
  new temporary wordmark, its conditions unchanged); `Implementation/` configuration.
- **Milestone impact:** **None to scope or schedule.** The rename landed at the cheapest
  possible moment: no infrastructure is provisioned, so no deployed environment variable,
  project reference or secret had to be migrated. The same change after provisioning would
  have been a coordinated configuration migration.
- **Not changed by this CR, and still blocked:**
  - **Trademark clearance (CIPO + USPTO) remains a precondition** for final logo, splash
    branding and store assets (D-M2-37). "Twinnin" is a working name and an internal
    wordmark until cleared.
  - The repository root folder name is unchanged. Renaming it is cosmetic and would break
    existing local paths; it is the product owner's call.
  - Migration `0001_foundation.sql` had its **header comment** updated. This touches an
    otherwise forward-only artefact and is acceptable **only** because no environment has
    the migration applied (rule 53). Once DEV exists, no applied migration is edited again
    for any reason, including a rename.
- **Status:** **Approved** 2026-10-31 — directed by the product owner.

---

## CR-023 — iOS-first release sequencing

- **Raised:** 2026-10-31 / M5, by the product owner
- **Problem:** The frozen M0 platform decision is "iOS + Android only, one Flutter codebase,
  one Supabase backend". It fixes the *platforms* but says nothing about **release order**.
  The product owner has directed that **iOS ships first**, the United States being the
  primary initial market.
- **Change:** Release sequencing only.
  - **iOS is the first shipped platform.** Android is **deferred to a later wave, not
    cancelled.**
  - **One Flutter codebase is retained** (rule 8, unchanged). "iOS first" is a build and
    release decision, not a code decision: the app is written once and the iOS build ships
    first. No Swift rewrite, nothing discarded.
  - Android builds remain buildable throughout; they are simply not released first.
- **Explicitly NOT changed:**
  - **M0 geography is unchanged.** Canada + USA both remain MVP, nationwide,
    jurisdiction-gated. Confirmed by the product owner: this is launch order, not scope.
  - **fr-CA remains MVP and non-deferrable** (rule 9). Quebec's requirements stand, and the
    5–8 week translation/review path stays on the critical path.
  - **The Canadian primary data region stands** (D-b, CR-004). US latency remains measured
    and reported per country (TDD E3); it is not a reason to replicate personal data across
    the border.
  - Dual CAD/USD SKUs (M0 C12) unchanged.
- **New consequences to carry:**
  1. **A macOS machine is now required.** Xcode is macOS-only and is mandatory for iOS
     compilation, code signing and App Store submission. The development machine is Windows,
     so iOS builds are impossible on it today. Product owner has chosen to **acquire a Mac**.
  2. **Apple Developer Program (US$99/yr) moves from M11 to now** — it is required for
     device testing and TestFlight. It is a **paid commitment and needs approval** before
     purchase (rule 3).
  3. **App Store review becomes the launch gate**, replacing Play as the first hurdle. For an
     adults-only dating product with escalating intimacy levels this is a **material launch
     risk**, not a formality. It belongs in the M11/M12 risk register. The Spicy (S4) tier
     being unauthored (D-c) helps considerably.
  4. CI gains macOS runner cost; the Firebase dependency allowlist stays a no-op until a
     `pubspec.yaml` exists.
- **Affected sections:** Milestones M12 launch sequencing; `MILESTONE-TRACKER.md` platforms
  row; CI configuration.
- **Milestone impact:** No change to scope or to the 31–44 week planning range. Android work
  shifts right; iOS work does not move left by itself.
- **Status:** **Approved** 2026-10-31 — directed by the product owner.

---

## CR-024 — SUPERSEDED: scoped exception to begin the Flutter client shell before M5 closes

- **Raised:** 2026-10-31 / M5
- **Problem:** Rule 1 forbids working ahead of the active milestone, and the client
  application belongs to M6–M9. M5 cannot close until counsel's biometric opinion (C3) and
  the vendor's DPA answer arrive — **neither of which is engineering work, and neither has
  been commissioned.** Meanwhile there is no runnable application of any kind: 45 code files
  and ~7,750 lines of verified backend exist, but nothing that opens on a phone.
  The product owner has asked for the iOS app.
- **Proposed change:** A **narrow, time-boxed exception** permitting the Flutter client
  **shell only**, in parallel with the open M5 external criteria.

  **In scope — work that depends on nothing unresolved:**
  - Flutter project scaffold, one codebase, iOS build target first (CR-023)
  - The M2 design system in code: colour tokens, type scale, spacing, the three shape roles,
    motion durations and easings — all already approved and frozen
  - The four root tabs and navigation skeleton (D-UX-01), with the approved
    blocking-interstitial family
  - Static renderings of approved M3 screens, wired to **nothing**
  - Localization scaffolding for en-CA, en-US, fr-CA with French expansion handling
  - Accessibility and reduced-motion plumbing (rule 37)

  **Explicitly OUT of scope — unchanged, still prohibited:**
  - Discovery, matching, or any M6 logic
  - Game engine or any of the five renderers (M7; and CR-018 now gates M7 on production art)
  - Any call to a live backend, any real user data, any assurance integration
  - Anything that would pre-empt a decision not yet made
- **Why it is safe:** every input is already approved and frozen (M2 tokens, M3 screens, M1
  navigation). The shell consumes no unresolved decision, so it cannot be invalidated by
  counsel's findings, the DPA answer, or hosted verification. It also builds and runs on
  Windows, so it proceeds while the Mac is acquired.
- **Why it is worth doing now:** the critical path is currently blocked on an email. This
  converts dead time into a visible artefact, and surfaces design-system defects while the
  design is fresh rather than in M6 under delivery pressure.
- **Risks:** the shell could drift from backend reality and need rework in M6. Bounded by
  keeping it wired to nothing, and by treating it as disposable if M6 contradicts it.
- **Milestone impact:** none to M5. May shorten M6 by moving its scaffolding earlier; the
  reforecast is **not** revised on the strength of that until it is observed.
- **Status:** **SUPERSEDED 2026-10-31 by the M5/M6 Transition Decision (CR-028).**
  The product owner granted a broader authorization than this CR requested — not a
  shell-only exception but **M6 engineering proper**, while M5 stays administratively
  open solely for the Supabase DPA response. CR-024's in-scope list is absorbed into
  CR-028's foundation scope; its out-of-scope list survives except that M6
  discovery/matching is no longer prohibited.

---

## CR-025 — PROPOSED: defer the PITR recovery drill to M12

- **Raised:** 2026-10-31 / M5
- **Problem:** M5 exit criterion 8 requires recovery to be exercised from backup. Its
  **logical** half is complete and verified: dump → restore into an empty database →
  application rows and the **audit ledger** preserved → suites 010 and 040 re-run and
  passing **on the restored database** → audit ledger still append-only after recovery.
  A restore that silently loses a trigger would have been caught.

  The **point-in-time-recovery** half cannot be exercised, and not for lack of effort. It
  is blocked by three approved decisions that cannot all hold at once:

  | Decision | Effect |
  |---|---|
  | **D-M5-03** | PITR is enabled on **production only**, 7-day window |
  | **D-M5-11** | Staging holds no real personal data, so needs no PITR |
  | **DEV authorization** | Free tier, **no PITR**, synthetic data only |
  | **M5 gate** | **Production provisioning is prohibited** |

  Read literally, criterion 8 cannot close until production exists — which is **M12**. That
  would make M5 unclosable for the remainder of the project, which is not what the
  criterion was written to require.

- **Proposed change:** Split criterion 8 and settle each half where it is meaningful.
  - **Logical recovery: MET at M5**, as evidenced above.
  - **The PITR drill moves to M12 pre-launch**, where production exists, PITR is enabled,
    and the drill tests the thing it is actually about: that a point-in-time restore works
    on the system holding real personal data.
  - **The drill becomes an M12 exit condition**, not a backlog item, so it cannot be
    skipped. It must verify: a restore to a chosen timestamp succeeds; the restored
    database passes suites 010 and 040; the audit ledger remains append-only; and the
    **assurance artefact store is absent from the restored set** (FDD E5), which is the
    compliance-critical property.
- **Why this is not a weakening:** nothing is marked N/A and no criterion is lowered
  (rule 62). The requirement is **relocated to the only milestone where it can be
  satisfied**, and strengthened there by naming four specific assertions rather than
  "recovery exercised".
- **Alternatives considered and rejected:**
  - *Enable paid PITR on DEV* — contradicts the free-tier DEV authorization, and would
    drill recovery on synthetic data, proving little.
  - *Provision production now* — explicitly prohibited.
  - *Hold M5 open until M12* — blocks M6 through M11 on a drill that cannot run.
- **Affected sections:** M5 exit criterion 8; Milestones M12 exit conditions;
  `M5-Exit-Report.md`; `M5-Final-Architecture.md` section 8.
- **Milestone impact:** None to scope or schedule. Removes an unsatisfiable blocker from
  M5 and adds a named, testable condition to M12.
- **Status:** **APPROVED** 2026-10-31. Seven-day PITR remains a **mandatory
  production-readiness control**, relocated to M12 with four named assertions. Not required
  on DEV, and does not block M5 merely because production is intentionally unprovisioned.
  Recorded in Milestones v2.4 Amendment D3.

---

## CR-026 — Function region pinning is caller-asserted, not a deploy-time property

- **Raised:** 2026-10-31 / M5 hosted verification
- **Problem:** TDD E3 requires that "functions handling personal data" be **pinned to the
  primary region**, and D-M5-06 treats an unpinned function as a residency defect. Both
  were written assuming pinning is a **deploy-time setting**. Hosted verification shows it
  is not.

  Observed on the live project:

  | Observation | Consequence |
  |---|---|
  | The platform exposes **no region header** on function responses | A header-based verification is impossible; the original check reported `unknown` for all four functions and was useless |
  | Execution region is selected by the **caller's `x-region` invocation header** | Region is **caller-influenced**, not fixed at deploy |
  | With no header, the default region is **usually** the project region but **not guaranteed** — one invocation of `jobs-maintenance` was refused by the guard, six subsequent ones were not | Relying on the default produces **intermittent** cross-region execution |

  **Two functions were additionally found executing in `us-east-1`.** `assurance-callback`
  and `jobs-maintenance` authenticate by shared secret rather than user JWT, so they call
  `Deno.serve` directly and **bypassed the `serve()` wrapper that calls the region guard**.
  Forced to `us-east-1` they returned HTTP 200 — they ran, and processed a request, outside
  Canada. Both handle personal data: the callback records assurance outcomes, and the jobs
  function executes deletions and artefact destruction.

  A header-based check would never have found this. It was found only because the
  verification was rewritten to test the control actively.

- **Change — record how pinning actually works, and make it enforceable:**
  1. **Region pinning is enforced server-side by a fail-closed guard, not by deployment
     configuration.** Every function that touches personal data asserts its execution
     region and **refuses to serve** (HTTP 503 `region_not_pinned`) if it is not the
     primary region.
  2. **Any function not using the `serve()` wrapper must call the guard explicitly as its
     first action.** This is the defect above. Applied to both affected functions.
  3. **Callers should send `x-region: <primary region>` explicitly.** The default is
     usually correct and is not guaranteed; without the header, occasional legitimate
     requests will be refused. The client must set it, and must treat a 503
     `region_not_pinned` as retryable rather than as a user-facing error.
  4. **Verification is by active test, not by header inspection:** force a non-primary
     region and assert refusal; invoke with the default and assert it is not refused. Both
     assertions run per function.
- **Why fail-closed is the right posture:** because the region is caller-influenced, the
  only reliable control is the function refusing to run in the wrong place. Occasional 503s
  are the correct trade against processing intimate personal data outside Canada.
- **Affected sections:** TDD E3; D-M5-06; `tests/hosted/verify.ts`;
  `supabase/functions/_shared/domain.ts` (guard exported);
  `assurance-callback` and `jobs-maintenance` (guard wired in);
  `M5-Hosted-Verification-Record.md`.
- **Milestone impact:** None to scope. Adds a client requirement for M6 onward: send
  `x-region` and handle 503 `region_not_pinned` as retryable.
- **Status:** **Approved** 2026-10-31 — recorded as the implemented position; the defect is
  already fixed and verified (31 pass, 0 fail).

---

## CR-027 — PROPOSED: Age Assurance Simplification

- **Raised:** 2026-10-31 / M5, by the product owner
- **Problem:** MVP standard onboarding requires stronger age assurance before any
  interaction, with facial age estimation and face-to-document matching available as
  method classes. The product owner directs that **no user be required to submit to
  facial age estimation, face geometry analysis, liveness scanning or face-to-document
  matching simply to create and use a normal account**, moving to a lower-friction
  age-eligibility approach comparable to mainstream dating applications while retaining
  stronger verification where legally or operationally necessary.
- **Change:** Replace *mandatory assurance before interaction* with **mandatory age
  eligibility before interaction**, the method combination selected by jurisdiction,
  platform and product policy. Separate five domain concepts that a single `verified`
  state currently conflates. Biometric methods remain fully supported but are
  **configurable rather than universal**, and are not part of standard MVP onboarding.
- **Full impact analysis:** `Milestones/M5/CR-027-Impact-Analysis.md` — all fifteen
  requested items, including Apple and Google platform research dated 2026-10-31.
- **Key findings:** (1) both platforms now ship age-signal APIs returning a RANGE not a
  birthdate, with Play reaching Canada by mid-Aug 2026; (2) removing biometrics does not
  remove the legal question but **changes it** to whether the lighter combination is
  sufficient — and Google Play states that easily circumvented age gates are insufficient;
  (3) Google Play **mandates Restrict Minor Access for dating apps** plus Child Safety
  self-certification; (4) **"photo verified", if implemented as automated face comparison,
  would reintroduce BIPA exposure**; (5) the trade exchanges a bounded, insurable legal
  exposure for an unbounded child-safety one.
- **Nothing removed:** every preserved component in the CR has a role in the revised model
  and stays. Biometric methods cannot be enabled without a policy row and a consent record.
- **Decisions recorded 2026-10-31:** **A approved** (with revised criterion 9) · **B
  rejected** · **C photo-verified EXCLUDED from MVP** — no feature, no column, no workflow ·
  **D platform-signal contradiction is a HARD BLOCK**, modelled richly and never as simple
  equality · **E no biometric opinion commissioned now**, preserved as a mandatory
  pre-activation gate · **F CR-025 approved**.
- **Implemented 2026-10-31:** migrations 0016–0018; endpoints `age-eligibility-submit` and
  `age-eligibility-status`; `assurance-start` re-scoped to step-up; API gate moved to age
  eligibility. **FDD v2.6 / TDD v2.7 / Milestones v2.4 (Amendment G/D).** UX amendment in
  `M5/CR-027-UX-Amendment.md`. **77 assertion groups passing on local AND hosted; 35 hosted
  checks, 0 failures.**
- **Correction on record:** decision E assumed L1 concerned facial estimation. It did not —
  L1 is the NON-biometric sufficiency question ('is declared DOB + account verification +
  platform signal legally sufficient?'). The biometric opinion was D1. Both honoured as
  directed: no biometric opinion commissioned, and **L1 remains registered to M11
  jurisdiction readiness**, not dropped.
- **Status:** **APPROVED and IMPLEMENTED** 2026-10-31. Nothing removed from the assurance
  architecture; no vendor selected; no biometric processing enabled; no frozen baseline
  edited. M6 not started.

## CR-028 — APPROVED: governance exception — M6 begins while M5 is open for the DPA response

- **Raised and approved:** 2026-10-31 / M5→M6 transition, by the product owner
- **Problem:** Rule 1 forbids working ahead of the active milestone and rule 3 forbade beginning
  M6 before M5 is reviewed and approved. M5 is at **11 of 12 exit criteria MET** with
  **no engineering work outstanding**; the single remaining dependency is the **written Supabase
  DPA response** (criterion 10) — a vendor contractual statement, not engineering. Holding all
  client work behind it would stall the project on an inbound email.
- **Decision:** **M6 engineering is authorized to begin** while M5 remains administratively open
  **solely** for the DPA response.
- **Explicit limits recorded with the authorization:**
  - This does **not** permit unresolved engineering or security requirements to be carried
    forward in any future milestone. It is specific to a non-engineering external dependency.
  - The DPA criterion is **not** complete, waived or N/A, and must not be reported as such.
  - **If the DPA response reveals a material conflict with the approved architecture, affected
    work stops and a CR is raised.** The conflict surface is residency and subprocessor
    handling — `M5/M5-C17-Register.md` and rule 13 — which is backend, so client work is
    unlikely to be the affected work, but the obligation stands either way.
- **Still prohibited, unchanged:** M7 work · production infrastructure · biometric vendor
  integration · production users or data · changing a frozen visual or product requirement
  without a CR · treating the DPA response as resolved.
- **Correction recorded with the same decision:** **L1** is the **non-biometric** legal
  sufficiency question — whether declared DOB + account verification + applicable trusted
  platform age signals and controls are sufficient for a given jurisdiction. It **remains a
  mandatory M11 jurisdiction-public-readiness requirement**. **D1** is the **biometric** legal
  opinion and **remains deferred** unless biometric verification is proposed for activation.
  This supersedes the premise stated in CR-027 decision E, which had conflated the two.
- **Review cadence directed:** M6 is **not** to be built invisibly and shown at the end. Once the
  Flutter foundation and the first representative approved screens run, **stop and present visual
  evidence** for an implementation-fidelity checkpoint. That checkpoint is **not** a new design
  milestone and does not reopen M1–M4.
- **Development targets:** Chrome and Windows desktop for rapid visual review; Android
  emulator/device for real mobile behaviour; **iOS platform-compatible from the beginning**, with
  compilation and device testing later on macOS/Xcode. **Desktop convenience must not drive
  mobile UX decisions.**

## CR-029 — RESOLVED: the severity-3 interstitial ground, where M2 and M3 disagreed

- **Raised:** 2026-10-31 / M6, found while implementing the blocking-interstitial family
- **Problem:** two frozen baselines give different grounds for the same surface.
  - `M2/M2-Surface-Language.md` §5 (approved and frozen with M2) gives **severity 3** the
    ground **`ground.0`**.
  - `M3/M3-Surface-Luminance-Strategy.md` §3 rule 1 (approved at M3, **D-M3-08**, resolved
    against the design recommendation) makes `ground.0` **exclusive to Class A Theatre**,
    with **no exception, including navigation chrome** — and §2.3 lists **all blocking
    interstitials as Class C Workshop**. CLAUDE.md rule 21 restates D-M3-08 as binding.
- **Assessment:** this is **not an open question**. M3 is the later approved baseline, it is
  "the governing document for M3 and the one that decides what the product actually looks
  like", and D-M3-08 was decided explicitly on this exact point. The M2 table's severity-3
  cell is **stale**, not in force. It is recorded here rather than left implicit, because a
  future reader comparing the two documents will otherwise find a contradiction with no
  resolution attached to it.
- **What was implemented:** severity 3 takes the deepest **permitted** ground and recovers
  its gravity from three signals that do not depend on `ground.0`:
  1. a **heavy vignette** (`scrim.vignette`), tightest light pool of the three severities;
  2. a **filled** 32pt glyph rather than an outline — asserted in the constructor, so a
     caller cannot pass an outline variant at severity 3;
  3. **no dismiss route**, including the system back gesture (`PopScope(canPop: false)`).
  None of the three is colour-alone, so the family stays compliant with FDD 6 / WCAG 1.4.1,
  and the SY-12 / SF-09 severity split — the reason severities exist — still reads.
- **Change requested:** none to the architecture. **Amend `M2-Surface-Language.md` §5** to
  point at D-M3-08 for the severity-3 ground, as a documentation correction, at the next
  amendment pass. **No frozen baseline is edited by this CR.**
- **Status:** **RESOLVED 2026-10-31 — APPROVED AS IMPLEMENTED, in favour of the M3
  interpretation.** M3's later explicit rule controls. **`ground.0` remains exclusive to
  Class A Theatre, with no severity-interstitial exception**, and **no exception to the
  Class A ground rule is to be introduced.** A severity-3 Class C blocking surface recovers
  its visual weight through the approved **Workshop vocabulary** — vignette, severity glyph,
  typography and composition, and blocking behaviour — **never through `ground.0`.**
  `M2-Surface-Language.md` §5's severity-3 cell is confirmed **stale**; it is to be amended
  to point at D-M3-08 at the next amendment pass. **No frozen baseline is edited by this CR.**

## CR-030 — PROPOSED: suppress the distance band where the anonymity set is too small

- **Raised:** 2026-10-31 / M6, from the D-M5-07 density study the gate review directed
  (`M6/M6-D-M5-07-Density-Study.md`, evidence in `M6/density-evidence/sweep.txt`)
- **Problem:** the active ~3 km resolution is sound where density is urban — both dense
  metro scenarios pass every criterion, and halving to 1.5 km produces a singleton cell even
  in a metro core. It is **not** sound in sparse areas, and **no resolution fixes that**:
  - No rural measurement passes at any swept resolution. At 25,000 m cells — 625 km² —
    rural Canada still holds `min_cell_k = 1`, because density is 0.02 users/km².
  - The resolutions that pass a dense metro, {3,000 · 6,000 · 12,000} m, are **disjoint**
    from the one that passes the Canadian suburban scenario, 25,000 m. At 25,000 m a metro
    collapses to one cell, one realised band, entropy 0 — private and useless.
  - A **per-jurisdiction** resolution does not help: `ca-metro-dense`, `ca-suburban` and
    `ca-rural` are all **CA-ON**. Density varies ~3,000× within one jurisdiction and far
    less between jurisdictions, so the knob would be tuned to an average Ontarian who does
    not exist.
  - Separately, an adversary who can place accounts and intersect the bands served from
    nine vantage points narrows the worst-case suburban or rural target to an anonymity set
    of **1**. Rule 43's letter holds — no cell index leaves the domain layer — but its
    intent does not for users in sparse cells.
  - The exposed users are a **subset** of the low-k users at every one of the 35
    measurements, so a single control closes both the k-anonymity and the repeated-query
    findings.
- **Proposed change:** keep one configurable resolution at **3,000 m, unchanged**, and make
  the **disclosure** density-adaptive rather than the geometry:
  1. `app.distance_band_between` returns **null** where the counterparty's cell holds fewer
     than *k* discoverable users. Null is already the established "no band" value.
  2. The threshold is a column on `app.location_cell_configs`, not a literal — same reason
     resolution is configurable (D-M5-07 as modified, rule 51).
  3. **Suppression withholds the band, never the candidate.** The counterparty still appears
     in the feed. This is D-M5-10's principle — a privacy control that costs reach is one
     people switch off — and it keeps rural availability intact (~27 candidates within
     25 km in the model).
  4. No client change: a suppressed band is already rendered identically to a hidden one and
     to an unknown one, and that parity is already asserted by a test.
- **Affected sections:** FDD E2 / TDD E4 (banded distance), rule 43, D-M5-07, D-M5-10. A new
  migration extending `app.distance_band_between` and `app.location_cell_configs`; suite 130
  gains the suppression cases; suite 140 keeps the sweep as the evidence.
- **Milestone impact:** **D-M5-07 cannot close, and M6 exit criterion 6 cannot be met, until
  this is decided.** The synthetic sweep establishes what the right rule is; it does not
  stand in for validating the rule actually deployed. Implementation is roughly one
  migration and two test groups; the dependency is approval, not effort.
- **Explicitly NOT proposed:** increasing the cell size (finding F2 — it exchanges a privacy
  failure for a utility failure), per-jurisdiction resolution (F4), persistent precise
  coordinates, a location history, or PostGIS (rule 54). None of the findings would improve
  with finer data.
- **Status:** **PROPOSED — awaiting the product owner's decision. Not implemented.** The
  active resolution and the band table are unchanged in the repository.

## CR-031 — PROPOSED: the 44pt touch-target minimum fails Android's 48dp requirement

- **Raised:** 2026-10-31 / M6, by the Android device validation the gate review required
  (`M6/M6-Android-Validation.md`, evidence in `M6/android-validation/`)
- **Problem:** the approved minimum is **44 pt** — `M2-Design-Tokens.md` §9 ("44, touch
  target minimum") and `M3-Bilingual-And-Platform.md` §6 ("all actions ≥ 44 pt"), realised
  as `Layout.touchTarget = 44.0`. Measured on an Android device at 420 dpi, every primary
  control renders **116 px = 44.2 dp**, against Android's documented **48 dp** minimum.
  - Both controls on the welcome screen fail: `Get started` and `I already have an account`.
  - 44 pt is the **iOS** Human Interface Guidelines figure. It was almost certainly adopted
    from there, and it is correct there.
  - **Android and iOS are both shipping products** (rule 72), so a minimum that satisfies
    one and fails the other is not a minimum. Google Play's pre-launch accessibility report
    flags targets below 48 dp, and this would be found at submission rather than now.
  - This was invisible to every test before the device run: a golden renders at 390 pt
    logical where 44 is 44, and nothing asserted a density-converted minimum.
- **Proposed change:** raise `Layout.touchTarget` from **44 to 48**, and amend the two
  baseline documents to state **48 dp/pt** as the cross-platform minimum.
  - 48 satisfies Android's requirement **and** iOS's, because 44 pt is a *minimum* there,
    not a maximum. One number can serve both; two cannot.
  - Visual impact is small and confined: the pill already uses `minHeight`, so controls grow
    by 4 pt and the stadium shape is computed from the resulting height rather than assumed.
    Goldens will need regenerating; no composition changes.
  - Add a regression test that converts dp at the device density, since a logical-pixel
    assertion is exactly what failed to catch this.
- **Affected sections:** `M2-Design-Tokens.md` §9, `M3-Bilingual-And-Platform.md` §6,
  `Layout.touchTarget`, the golden baselines.
- **Milestone impact:** **M6 exit criterion for accessibility is not met while this is
  open.** The change itself is small; the dependency is approval, because **both documents
  are frozen approved baselines and a token is not mine to change** (rule 2, rule 71).
- **Not proposed:** an Android-only value. A conditional on platform for a design token is
  the same defect as a conditional on jurisdiction in application code — the minimum is a
  product decision, not a platform one.
- **Status:** **PROPOSED — awaiting the product owner's decision. Not implemented.**
  `Layout.touchTarget` is still 44.0 in the repository and no frozen baseline is edited.

### CR-031 — AMENDED AND RESOLVED 2026-10-31

**Direction received:** *"fix the touch-target failure. Do not weaken the minimum or exempt
custom Nocturne controls. The visual object may remain smaller while its semantic/hit
target satisfies the approved accessibility minimum."*

**The original proposal is withdrawn.** It proposed raising `Layout.touchTarget` from 44 to
48 and amending two frozen baselines. The direction points at a better answer, and the
implemented resolution **touches no frozen baseline at all**:

- `Layout.touchTarget` stays **44** — the approved visual minimum from
  `M2-Design-Tokens.md` §9 and `M3-Bilingual-And-Platform.md` §6, unchanged.
- `Layout.hitTarget` is added at **48** — the hit and semantic minimum. 48 satisfies
  Android's requirement and also satisfies iOS, where 44 is a minimum rather than a maximum.
- A `HitTarget` primitive grows the box that receives the gesture **and that the semantics
  tree reports**, leaving the painting alone. It sits inside the control's `Semantics` and
  `GestureDetector`, because a generous hit area under a small semantic node would pass a
  widget check and still fail on a device — which is the exact shape of this defect.

**Nothing was exempted.** An audit of every activatable node on all twelve delivered
screens found **27 undersized targets**, not the two the device run showed: pills, the back
control, the Email/Phone segment, the date fields, the contact and code fields, and the
preferences steppers. Two needed more than a wrapper:

- **The step buttons** sit inside a plane whose height was fixed at 44, and a child cannot
  exceed a parent that fixes its height — wrapping them alone left them 48 wide and still
  44 tall. They are now lifted into a 48 pt box **above** the painted plane, which stays 44.
- **Input planes** (date cells, contact and code fields) are the one place the painted
  height grows, 44 → 48. An input plane *is* its own target: the semantic node is the
  editable, so there is nothing to enlarge around it. Recorded here rather than left for a
  reader to notice in a diff.

**Verification.** `app/test/hit_target_test.dart` measures the **semantics tree** — what
TalkBack announces and what `uiautomator` reports — across every delivered screen and at
200% text, and asserts the two minimums stay distinct so they cannot silently collapse back
into one. The widget audit and the device agreed exactly: both measured 326 × 44.
On-device re-validation after the fix: **7 PASS · 0 FAIL · 0 UNKNOWN**, touch targets now
≥ 126 px (48 dp at 420 dpi). Goldens were regenerated and reviewed; compositions are
unchanged.

**Status:** **RESOLVED 2026-10-31 — implemented as directed and verified on the device.**
No frozen baseline was edited.

## CR-032 — RECORDED: four M5 functions remain on the Data API path

- **Raised:** 2026-10-31 / M6, while moving the domain layer off the Data API
- **Problem:** `assurance-start`, `assurance-callback`, `consent-withdraw` and
  `jobs-maintenance` still reach PostgreSQL through PostgREST with the service-role key.
  The six M6/eligibility functions were migrated to the direct server-only connection in
  `_shared/db.ts`; these four were not.
  - They are **not exercised by the M6 end-to-end path**, and rewriting nineteen call
    sites in consent-handling and artefact-destruction code that no test drives is risk
    taken for no M6 benefit.
  - The consequence, stated rather than hidden: **they require `app` and `policy` to be
    exposed on the Data API, which they are not, so they do not work against the hosted
    project.** That is not a regression — they have never worked hosted, because
    `service_role` holds no privileges in those schemas — but it is now known.
- **Proposed change:** migrate the four to `_shared/db.ts` in the milestone that next
  exercises assurance or maintenance, with tests that drive them. Until then
  `serviceClient()` is retained for their use only, documented as such, and nothing new
  uses it.
- **Milestone impact:** none on M6. **M7 must not assume these functions work hosted.**
  The cron that would run `jobs-maintenance` is not scheduled.
- **Status:** **RECORDED — deliberate, scoped deferral. Not a silent gap.**

## CR-033 — PROPOSED: identity resolution depends on a legacy PostgREST GUC

- **Raised:** 2026-10-31 / M6, found while building the hosted authorization controls
- **Problem:** `app.current_user_id()` reads `current_setting('request.jwt.claim.sub')` —
  the **flattened legacy** GUC. Current PostgREST emits `request.jwt.claims` (a JSON
  object) and only *also* emits the flattened form while `db-use-legacy-gucs` is true,
  which is today's default and is not guaranteed.
  - Every RLS own-row policy routes through this function. If the platform ever disables
    legacy GUCs, `current_user_id()` returns null and **every own-row policy silently
    denies** — a total loss of the direct client read path, with no error anywhere.
  - It is **latent today**: no client reads a table directly, and the domain layer uses a
    direct connection as the owning role, so nothing currently depends on it.
  - It also caused a real divergence: the local stack ran PostgREST with
    `PGRST_DB_USE_LEGACY_GUCS=false`, so local RLS identity behaved differently from
    hosted. **Corrected to true** so the two match.
- **Proposed change:** read both spellings, preferring the JSON object:
  `coalesce(current_setting('request.jwt.claims', true)::jsonb ->> 'sub',
  current_setting('request.jwt.claim.sub', true))::uuid`. One function, forward-only
  migration, no behavioural change while legacy GUCs remain on.
- **Affected sections:** `app.current_user_id()` and therefore every RLS policy. TDD E1.
- **Milestone impact:** none on M6 — nothing uses the path yet. **It should be resolved
  before the first client flow reads a table directly** (`M5-Final-Architecture.md` §3).
- **Status:** **PROPOSED — not implemented.** It touches the function every RLS policy
  depends on, and that is a change to make deliberately rather than in passing.

### CR-030 — APPROVED 2026-10-31

**Approved at the M6 final gate, with the validation moved to the gate that can actually
perform it.** Real density and k-anonymity validation belongs at the
**closed-beta / jurisdiction-readiness** gate (M11/M12), not at M6: the measurement needs a
real population, and the M6 study established the *rule* rather than the deployed
configuration's validity.

**Preserved location-minimization controls, in force and not weakened:**

| Control | Where |
|---|---|
| No persistent exact coordinate | FDD E2 / rule 43; `app.quantise_to_cell` discards the input in the same statement |
| No location history | D-M5-08; `app.user_location_cells` is current-value only, no trigger history |
| Configurable coarse cell resolution | D-M5-07; `app.location_cell_configs`, never a literal in schema, constraint, query or rule (rule 51) |
| No raw cell identifier exposed to another user | rule 51; only band keys leave the domain layer |
| Banded distance presentation | `app.distance_band_between` returns an i18n key, computed from cells, never from a precise distance |
| Anti-trilateration controls | Band thresholds quantised (`bands_lower_quantised`); measured by `trilateration_min_anonymity` |
| Density / k-anonymity validation **before a market becomes public** | `app.measure_location_resolution`; now a **jurisdiction-readiness gate requirement** |

**A market that cannot meet the approved privacy/density threshold is GATED, not served
with a weakened location model.** That is the decision, recorded here so it cannot later be
re-opened as a product-pressure trade: the band is suppressed, or the market waits. The
privacy model is not the variable.

**Status:** **APPROVED 2026-10-31. Validation re-assigned to the jurisdiction-readiness
gate. D-M5-07 is closed for M6.**

### CR-033 — approval NOT recorded; surfaced as instructed

The M6 approval made CR-033 conditional: approved **only if** it is solely the hosted
access-path correction represented by rules 73/74. **It is not**, so no approval is
recorded here.

**What rules 73/74 already cover, and what is already approved and implemented:** the
domain layer reaching PostgreSQL through a direct server-only connection, `app` and
`policy` staying off the client-facing Data API, and paired positive/negative controls.
None of that is CR-033.

**What CR-033 additionally proposes — a security change:** replacing the body of
`app.current_user_id()`, the function **every RLS own-row policy routes through**, so that
it reads the JSON `request.jwt.claims` in preference to the legacy flattened
`request.jwt.claim.sub`. That is a change to identity resolution in the database. It is
forward-only, one function, and behaviour-neutral while legacy GUCs remain enabled — but it
is a data/security change, not an access-path correction, and it is exactly the kind of
change this register exists to make deliberate.

**Why it still matters even though it is latent:** nothing depends on it today, because no
client reads a table directly and the domain layer connects as the owning role. If the
platform ever stops emitting the legacy GUC, `current_user_id()` returns null and **every
own-row policy silently denies, with no error anywhere**. It should be resolved before the
first client flow reads a table directly (`M5-Final-Architecture.md` §3), which is not M6.

**Status:** **PROPOSED — awaiting an explicit decision on the function change itself.**
Not implemented. The conditional approval is deliberately not applied.

## CR-034 — RAISED: the approved branded outcome copy carries emoji, which rule 29 forbids

- **Raised:** 2026-10-31 / M6 final approval, while cataloguing the approved strings
- **Problem:** the approved copy is
  **`✨ You're both Twinnin!`** and **`⚡ You've been buzzed off.`**
  Both lead with a pictograph (U+2728, U+26A1). **CLAUDE.md rule 29, from the frozen M2
  baseline, is unqualified: "No emoji in UI, reactions or affordances"**
  (`M2-Anti-Patterns.md`). The two cannot both be followed.
- **Why this is raised rather than decided:** the instruction is explicit, recent and from
  the approver, and the strings are catalogued **exactly as approved** — I have not
  silently dropped the glyphs. But rule 29 is a frozen approved baseline, and silently
  overriding one approval with another is how a design system stops meaning anything. This
  is the same shape as CR-029, where M2 and M3 disagreed and the resolution was recorded
  rather than assumed.
- **Nothing is in violation today.** Neither string is rendered: both are catalogued and
  bound to domain states that do not exist yet (the mutual game outcome and the disclosed
  ending are M7/M8). `test/branded_outcome_copy_test.dart` **fails if any widget
  references either key**, so the decision cannot be bypassed by someone wiring up a screen
  before this is settled.
- **The options, with what each costs:**
  1. **Amend rule 29 to permit a pictograph in approved brand-voice outcome copy only** —
     narrow, explicit, and keeps the approved copy intact. Needs wording tight enough that
     it does not become a general emoji licence, since AP-? exists because emoji drift into
     reactions and affordances.
  2. **Keep rule 29 absolute and render the glyph as artwork** — a drawn mark rather than a
     text emoji. Preserves both the visual intent and the rule, and renders consistently
     across platforms, which an emoji font does not. Costs an asset per mark.
  3. **Keep rule 29 absolute and drop the glyphs from the strings** — the copy becomes
     "You're both Twinnin!" and "You've been buzzed off." Cheapest, and loses the
     celebratory beat the glyph was carrying.
- **Recommendation: option 2.** It honours the approved copy and the frozen rule at once,
  and an emoji rendered by the platform font is in any case a typographic variable we do
  not control — which is a poor fit for a brand's single most celebratory moment.
- **Affected sections:** rule 29, `M2-Anti-Patterns.md`, the two catalogue entries.
- **Milestone impact:** **none on M6** — nothing renders. It must be settled **before the
  M7 mutual-outcome screen is built**, which is the first surface that would show one.
- **Status:** **RAISED — awaiting a decision. Strings catalogued as approved; no screen
  renders them; no frozen baseline edited.**

---

## CR-034 — APPROVED WITH ARTWORK TREATMENT, 2026-11-01

**Decision: separate copy from artwork.** Option 2 of the three presented. Rule 29 stands
unqualified and unamended; `M2-Anti-Patterns.md` is untouched.

**The approved localized strings contain no Unicode pictograph:**

| Key | Approved string |
|---|---|
| `twinninMutualOutcome` | `You're both Twinnin!` |
| `buzzedOffDisclosedOutcome` | `You've been buzzed off.` |

Implemented 2026-11-01 in `app/lib/l10n/app_en.arb`. U+2728 and U+26A1 are removed from the
string values. `test/branded_outcome_copy_test.dart` now asserts the exact approved wording
**and** scans both values for any codepoint in the pictograph/emoji ranges, so the glyphs
cannot return to the catalogue by a later edit. This closes the one place where an emoji
could have reached the UI as *text*, which is what rule 29 forbids.

**The sparkle and spark concepts survive as brand artwork, not as text.** Constraints,
binding on whoever builds the surface:

* follows the Nocturne visual system — it is a drawn mark on an approved surface class, not
  a platform-font glyph, and it takes its colour, size and timing from tokens (rule 71);
* **never represented as a text emoji** in a string, a label, a tooltip, a notification
  body or a store listing;
* carries appropriate accessibility semantics — decorative where the sentence already says
  everything, labelled where it does not;
* **never the sole carrier of meaning** — the sentence stands alone with the artwork absent,
  which is also what makes the reduced-motion and image-failure paths correct by default;
* supports reduced motion if animated, and under reduced motion the copy inherits the job
  the motion was doing (rule 37) — state the outcome in words, never describe the animation;
* the positive outcome is **not** casino or confetti treatment — no shower, no burst, no
  coin, no slot-reel, no repeated celebratory loop. Rule 25 bars a gamification layer and
  this is the moment most likely to grow one;
* the Buzzed Off outcome is **not punitive** — no red, no `state.danger`, no failure buzzer,
  no warning haptic, no shake, no negative score, no humiliation animation (rules 24, 36).

**The privacy restriction is unchanged and binding.** `buzzedOffDisclosedOutcome` must never
render for the private Keep Talking non-mutual outcome, or any state where it would disclose
which participant declined. The implementation guard in
`test/branded_outcome_copy_test.dart` is **retained**: it fails if any widget references
either key, and names the conditions to satisfy first. It is removed only by the milestone
that builds the legitimate rendering states, together with the negative test proving the
disclosed string cannot render for a private Keep Talking result.

**fr-CA remains intentionally unauthored** pending human review for tone. The brand name
"Twinnin" is never translated.

**Status:** **APPROVED 2026-11-01 and IMPLEMENTED for the string catalogue.** The artwork
itself is an M7 deliverable under the constraints above; no screen renders either string yet.

---

## CR-033 — SECURITY DIFF AS REQUESTED, 2026-11-01. STILL NOT APPROVED, NOT IMPLEMENTED.

Requested at the M7 scope acknowledgement: a compact security diff on
`app.current_user_id()` before any decision. Nothing below is implemented. **The proposal as
originally written in this register should NOT be approved — the evidence below shows it
introduces two regressions.** A corrected body is offered as candidate C.

### 1. Current function body — as applied, `0001_foundation.sql:79`

```sql
create or replace function app.current_user_id()
returns uuid
language sql
stable
as $$
  select nullif(
    current_setting('request.jwt.claim.sub', true),
    ''
  )::uuid
$$;
```

No `security definer`. No `set search_path`. No `revoke`.

### 2. Proposed body — as this register originally stated it

```sql
  select coalesce(
    current_setting('request.jwt.claims', true)::jsonb ->> 'sub',
    current_setting('request.jwt.claim.sub', true)
  )::uuid
```

**Measured, not assumed — and it is defective.** Probed on `postgres:15` in a throwaway
container, 12 cases, against both bodies plus candidates:

| Caller context | Current | Proposed | Candidate C |
|---|---|---|---|
| A — no GUC set at all | `null` | `null` | `null` |
| B — JSON `claims` only (legacy GUCs **off**) | **`null` — the whole point of the CR** | uuid | uuid |
| C — both spellings (hosted today) | uuid | uuid | uuid |
| D — `claims` present, **no `sub`** (service-role token) | `null` | **ERROR 22P02** | `null` |
| E — `sub` present but not a uuid | `null` | **ERROR 22P02** | `null` |
| F — `claims` not valid JSON, legacy good | uuid | **ERROR 22P02** | uuid |
| G — `claims` set to empty string | `null` | **ERROR 22P02** | `null` |
| H — legacy GUC only | uuid | uuid | uuid |
| I — RLS as `authenticated`, JSON only | 0 rows (denies) | 1 own row | 1 own row |
| J — RLS, no identity | 0 rows | — | 0 rows |
| K — RLS, garbage identity | 0 rows | — | 0 rows |

Two regressions in the proposal as written:

* it **drops the `nullif(..., '')` guard**. Once any `request.*` GUC has been set in a
  session, `current_setting('request.jwt.claim.sub', true)` returns `''` rather than `null`,
  and `''::uuid` raises. Case D is a **service-role request on today's hosted
  configuration** — a token with no `sub`. Every RLS-evaluating statement would raise
  instead of deny.
* it casts the `claims` GUC to `jsonb` **unguarded**. Cases F and G raise. Case G matters
  because PostgREST's anonymous-request value for `request.jwt.claims` is a platform detail
  we have not pinned, and `''::jsonb` raises.

An error denies access, so neither regression leaks data — both **fail closed, loudly**.
They would, however, break working requests, which is its own kind of outage.

### 3. Why the current implementation is insufficient

`request.jwt.claim.sub` is the **flattened legacy** GUC. Current PostgREST emits
`request.jwt.claims` as a JSON object and emits the flattened form **only while
`db-use-legacy-gucs` is true** — today's default, deprecated upstream, and not a setting we
control on a managed platform.

### 4. The exact failure being corrected

Case B. If the platform stops emitting the legacy GUC, `current_user_id()` returns `null`
for every request, **every own-row RLS policy evaluates `id = null` -> denies**, and
**nothing raises**. A silent, total loss of the direct client read path, presenting as "the
app shows no data" with no error to chase. It is a **loss-of-availability** failure, not a
disclosure failure: the failure direction is already closed.

**It is latent today.** No client reads a table directly (rule 73), and the domain layer
connects as the owning role, so no production path evaluates these policies yet.

### 5. Dependent RLS policies — 30 call sites, 10 migrations

`0004_identity_profile` (12: `users`, `profiles`, `profile_preferences`, `profile_interests`)
· `0005_location_cells` (1: `user_location_cells`) · `0006_assurance` (2:
`assurance_consents`, `assurance_attempts`) · `0007_conversations_dates` (11:
`conversations`, `conversation_participants`, `connections`, `date_plans`,
`date_plan_options`, `date_plan_option_votes`) · `0017_age_eligibility_model` (1) ·
`0019_discovery` (1: `discovery_decisions`) · `0020_matching` (1: `matches`).
Also reached indirectly through `app.is_participant()` and `app.is_interactive()`.

### 6. Behaviour by caller — measured

| Caller | Current | Candidate C |
|---|---|---|
| **anonymous request** | `null` -> every own-row policy denies | same |
| **authenticated user** | uuid from the verified JWT (legacy GUC today) | uuid from either spelling |
| **expired / invalid JWT** | never reaches the query — rejected at the token layer, no GUC set -> `null` | same |
| **service role** | bypasses RLS by `bypassrls`; function returns `null` (no `sub`) | same, and **no longer raises** |
| **direct PostgreSQL / domain connection** | connects as the **owning role**; no GUC set -> `null`; RLS not the control (rule 42) | same |
| **hosted Edge Function** | uses `db.ts`, the direct connection — identical to the row above | same |
| **tests using assumed roles** | `set local role authenticated` + `set_config('request.jwt.claim.sub', ...)` (`070_rls_as_authenticated.sql:51`) | **must gain a JSON-claims variant**; see §13 |

### 7. SECURITY INVOKER

Both bodies are `language sql stable` with no `security definer` -> **INVOKER**
(`pg_proc.prosecdef = false`, confirmed). It must stay INVOKER: it reads request state, and
`definer` would add owner privilege for no reason.

### 8. search_path — **not pinned today, and that is an inconsistency worth fixing**

The current function has **no `set search_path`**, while every other security-relevant
function in the schema pins one (`set search_path = app, audit, pg_temp`, 20+ sites).
Exploiting it needs `CREATE` on a schema earlier in `search_path`; `anon` and
`authenticated` have `CREATE` nowhere, and PG15 revokes `CREATE` on `public` from `PUBLIC`
by default — **verified: no migration grants `CREATE` to either role.** So it is not
exploitable today; it is an unpinned primitive that should be pinned while it is being
touched at all. Candidate C pins `pg_catalog, pg_temp`.

### 9. Can a caller-controlled session value influence identity? **Yes — and that is the design, which is exactly why rule 42 exists.**

Identity *is* a session GUC. Measured, case K: as `authenticated`, calling
`set_config('request.jwt.claims', <other user>, true)` and re-querying returns **the other
user's row**. Anything that can execute arbitrary SQL in a session can become any user.

The boundary is therefore **not** the function — it is that **no client has a SQL channel**:
`app` and `policy` are off the client-facing Data API (rule 73), no `set_config` wrapper is
exposed, no function callable by `authenticated` sets a `request.*` GUC (**verified: zero
`set_config` call sites in any migration**), and no authoritative mutation relies on RLS as
its only control (rule 42). This is the honest answer to the question, and it does not change
between the current body and any candidate.

### 10. Can identity come from a request payload? **No.**

No domain function accepts a caller-supplied actor for its own authorization. `callFn` in
`functions/_shared/db.ts` passes **named** arguments, and `authenticate()` derives the user
from the verified JWT and reads `app.users` over the server-only connection. An assurance
outcome is likewise read back from the provider by reference and never taken from a request
body (rule 56). The function reads GUCs only; it has no parameters.

### 11. Fail-closed behaviour

| Condition | Current | Proposed | Candidate C |
|---|---|---|---|
| identity absent | `null` -> denies | `null`/raises | `null` -> denies |
| identity empty string | `null` -> denies | **raises** | `null` -> denies |
| identity malformed | `null` -> denies | **raises** | `null` -> denies |
| `claims` unparseable | n/a | **raises** | `null`, or legacy value if present |

`null` denies because every policy is an equality against the row's owner; `null = x` is
`null`, which is not `true`. Measured: cases J and K both return **0 rows**.

### 12. EXECUTE privileges — **confirmed: default PUBLIC EXECUTE**

No `revoke` on this function, and `usage on schema app` is granted to `authenticated`
(`0004:328`), so `anon`, `authenticated` and `service_role` can all execute it (verified via
`has_function_privilege`). **Not a hole** — it returns only the caller's own request
identity, and is useless without a SQL channel. Contrast the authoritative functions, every
one of which carries `revoke all ... from public, anon, authenticated`. If the decision is to
touch this function, the EXECUTE grant should be decided explicitly rather than left as a
default.

### 13. Tests that must exist before any change ships

Today's suite proves isolation **only through the legacy GUC**
(`070_rls_as_authenticated.sql:51`), so it would pass against a body that had quietly
stopped working on the JSON path. Required:

| Claim | Status |
|---|---|
| User A cannot become User B | exists, legacy GUC only — **needs a JSON-claims variant** |
| anonymous acquires no identity | exists (010, 070) — needs the JSON path |
| direct client writes remain impossible | exists; `hosted/authorization.sh`, 19 paired controls |
| service/domain operations behave intentionally | **gap — case D is the regression this suite would have caught** |
| malformed / missing identity fails closed | **gap — no test covers `''`, non-uuid or unparseable claims** |
| RLS protects every dependent table | exists per table; must be **re-run under JSON-only claims** |
| equivalence across GUC spellings | **gap — the central claim of the CR, untested** |

Every one of these runs under the local PostgREST stack **with `db-use-legacy-gucs` set
both ways**, per rule 74: a negative must reach the boundary it claims to test.

### A narrower fix that avoids changing the shared primitive

**Yes, two — and one of them is better than the CR.**

1. **Do nothing to the function; pin the platform setting.** Record
   `db-use-legacy-gucs = true` as a verified hosted configuration item with its own hosted
   check, so that the day it changes is a failing test rather than a silent outage. Zero
   security surface. It depends on a deprecated upstream flag, so it buys time rather than
   solving it.
2. **Add `app.request_user_id()` alongside, and leave `current_user_id()` untouched.** New
   policies and the first direct-read milestone use the new function; the 30 existing call
   sites migrate table-by-table with their own tests, under the milestone whose client
   actually reads those tables. This is the shape rule 73 already requires for the direct
   read path: *"opened deliberately, with designed grants and its own tests — never as a
   side effect."* It avoids a 30-policy blast radius in a single statement.

**Candidate C — the body I would ship if the function is changed at all.** Never raises,
fails closed in every case, reads either spelling, pins `search_path`:

```sql
create or replace function app.current_user_id()
returns uuid
language plpgsql
stable
set search_path = pg_catalog, pg_temp
as $$
declare v_raw text; v_sub text;
begin
  v_raw := nullif(trim(coalesce(current_setting('request.jwt.claims', true), '')), '');
  if v_raw is not null then
    begin
      v_sub := (v_raw::jsonb) ->> 'sub';
    exception when others then
      v_sub := null;            -- unparseable claims establish no identity
    end;
  end if;
  if v_sub is null then
    v_sub := current_setting('request.jwt.claim.sub', true);
  end if;
  v_sub := nullif(trim(coalesce(v_sub, '')), '');
  if v_sub is null then
    return null;                -- no identity: RLS denies
  end if;
  begin
    return v_sub::uuid;
  exception when others then
    return null;                -- malformed identity establishes none
  end;
end;
$$;
```

Cost, stated plainly: `plpgsql` with exception blocks is slower than the one-line `sql`
body, and it is evaluated inside RLS predicates. That cost is unmeasured. It should be
measured on a realistic row count before this ships, because the cheap-looking alternative
is the unguarded cast that cases D-G just failed.

**Recommendation: narrower fix 2 plus candidate C's body for the new function**, with
`current_user_id()` left exactly as it is until the milestone that opens the direct client
read path migrates the policies table-by-table.

**Status:** **PROPOSED — NOT APPROVED, NOT IMPLEMENTED. The original proposal is
superseded by this diff and should not be approved as written.** No migration exists. No
function has been altered.

---

## CR-033 — RESOLVED 2026-11-01. APPROVED WITH MODIFICATION.

**The proposed rewrite of `app.current_user_id()` is REJECTED and was never implemented.**
No migration contains that body. The empirical findings in the security diff above are
accepted as the basis for the rejection: loss of the empty-string guard causes uuid-cast
failures, unguarded claims parsing causes request failures, the service-role / no-`sub`
context is a real regression, the blast radius is ~30 call sites, and changing the shared
primitive globally is disproportionate to the immediate requirement.

### What was implemented

| Deliverable | Status |
|---|---|
| `0023_identity_primitive_hardening.sql` | **APPLIED.** `search_path` pinned to `pg_catalog, pg_temp`; the fail-closed contract and the trust boundary written into the function comment. **Body byte-for-byte unchanged.** |
| `tests/sql/150_identity_context.sql` | **13 checks, all PASS.** Twelve caller contexts plus the function's own shape. |
| `request_user_id()` | **NOT created.** Direction approved; introduced only when a milestone requires it. |
| The ~30 RLS call sites | **Untouched.** |

### Semantics preserved, and now pinned by test

`app.current_user_id()` reads the **legacy flattened GUC `request.jwt.claim.sub` only**.
The JSON `request.jwt.claims` object is **not read**, in any form. Hardening was kept
strictly separate from identity resolution: the migration adds a `set search_path` clause
and a comment and nothing else, and suite 150 asserts the resolved identity in every
context so that a semantic change cannot later arrive disguised as hardening.

**The documented fail-closed contract** — executable, not asserted in prose:

| Identity context | Documented behaviour | Deny? |
|---|---|---|
| GUC absent | `null` | quiet |
| GUC empty string | `null` | quiet |
| GUC malformed uuid (`not-a-uuid`, whitespace) | **raises 22P02** | loud |
| `claims` empty | inert — not read | quiet |
| `claims` unparseable JSON | inert — not read | quiet |
| `claims` with no `sub` | inert — not read | quiet |
| `claims` with an invalid uuid `sub` | inert — not read | quiet |
| **conflicting sources** (legacy = A, claims = B) | **legacy wins — A** | n/a |
| anonymous | `null`; also no grant on `app.profiles` (42501) | yes |
| authenticated | own uuid; sees exactly their own row | **positive control** |
| service role | `null`, **without raising**; bypasses RLS by privilege | n/a |
| **JSON-claims-only** (legacy GUCs off) | `null` → every own-row policy denies | **the open gap** |

Absent, malformed or untrusted identity **never** resolves to a user, and never to a
default, a fallback or a previously seen value. A malformed value fails **loudly** rather
than quietly, deliberately: a malformed `sub` cannot arrive from a verified JWT, so
swallowing it would hide a misconfigured token issuer.

**The last row is a known gap, not a desired property.** With `db-use-legacy-gucs` off,
PostgREST emits only the JSON object, identity resolves to `null`, and every own-row policy
denies **silently**. It is a loss of **availability**, not of confidentiality — the failure
direction is already closed — and it is latent because no client reads a table directly
(rule 73). Suite 150 §K asserts it so it stays visible, and the assertion's failure message
says plainly that reading the claims object is a change of identity source requiring the
deliberate per-table migration, not hardening.

**Negative control on the suite itself** (rule 74 — a test must reach the boundary it
claims to test): the rejected body was installed in a throwaway database and the suite
**failed at the first affected case**, reporting
`an empty legacy identity GUC produced raised:22P02, expected null`. With the approved body
it reports 13 PASS. The suite demonstrably catches the defect it exists for.

### Trust boundary — recorded explicitly, as required

**RLS is defence in depth. It does not and cannot defend against a caller that already has
arbitrary SQL execution and can therefore manufacture trusted session context.** Identity
is a session GUC; `set_config` changes it. Suite 150 §I **asserts this as true** rather than
leaving it implied — a caller with arbitrary SQL becomes any user at will, and if that ever
stops being true the trust-boundary record itself is wrong and the test fails.

The approved trust chain is unchanged:

> **Flutter → authenticated authoritative domain/API layer → controlled server-side
> database connection/context → PostgreSQL / RLS**

**Flutter never receives a general SQL channel, and never the ability to set database
request identity.** Verified: `app` and `policy` are off the client-facing Data API
(rule 73); **zero `set_config` call sites exist in any migration**, so no function callable
by `authenticated` can set a `request.*` GUC; identity is never taken from a request payload
(rule 56); and no authoritative mutation relies on RLS as its only control (rule 42).

### Future identity primitive — direction approved, not built

`app.request_user_id()` is approved **in direction only**, and is introduced **only when a
milestone actually requires the request-identity path**. It is **not** created to close this
CR. When it is introduced it must be independently specified and tested, and
`current_user_id()` references are **never** replaced automatically. Migration from the
legacy primitive proceeds **deliberately, per table / policy / access path**, each with:
explicit grants · paired positive **and** negative authorization tests · hosted
verification · documented caller context · no client SQL channel · no
request-payload-controlled identity. This is rule 73's deliberate-opening principle, not a
refactor.

### A verification defect found while doing this work

Adding suite 150 surfaced that **`080_two_user_e2e.sql` and `090_attempt_mapping.sql` were
failing and CI was reporting green.** Two causes, both in the harness:

* the `sql tests` step applied no fixtures, so `fixtures.seed_policy()` did not exist;
* a `for` loop's step status is that of its **last** command, so a failure part-way through
  was invisible. **The gate could not fail.**

Fixed forward in `.github/workflows/verify.yml`: the fixtures are applied as their own
step, and both loops abort on the first failure and name the file. **No product defect and
no test was weakened** — both suites pass once the fixtures exist (5 and 6 checks). Recorded
as a **verification defect** in the same class as `M6-Harness-Integrity.md` §1, and as the
same principle as rule 74: a gate that cannot fail proves nothing. Full local run after the
fix, on a clean database: **23 migrations, 15 suites, 139 PASS assertions, 0 failures.**

**Status:** **RESOLVED 2026-11-01. Hardening applied; semantics preserved; regression
coverage added and negative-controlled; trust boundary recorded.** CR-033 no longer blocks
M7. `app.request_user_id()` remains unbuilt by design.

---

# CR-035 — No path in the product creates an `app.users` row

**Raised:** 2026-11-04 · **Status:** OPEN, awaiting product-owner decision
**Found by:** device proof of Google sign-in. Applies equally to email and phone.

## Problem

`_shared/domain.ts::authenticate()` resolves identity from the JWT and then requires a row in
`app.users`, throwing `unauthenticated` where there is none:

```
if (!data || data.deleted_at) throw Errors.unauthenticated();
```

**Nothing creates that row.** No migration carries a trigger on `auth.users`; no deployed
function inserts into `app.users`; and `age-eligibility-submit` — the natural candidate, since
it is "gated on nothing, deliberately" — cannot be it, because it takes a `Caller` and so
authenticates first. The gate precedes the only endpoint that could pass it.

An account created through the app therefore exists in `auth.users`, holds a valid session,
and **cannot reach a single domain endpoint**. That is not rule 14's "inert and invisible",
which describes an account that exists and is withheld from others; it is an account that does
not exist to the domain at all, including to itself.

## Evidence (hosted DEV, 2026-11-04)

| | |
|---|---|
| Google callback user | `auth.users` 1 · `app.users` **0** |
| Accounts created by email code | stranded **3** · provisioned 0 |
| Accounts created by phone code | stranded **2** · provisioned 0 |
| Harness fixtures (created directly in SQL) | provisioned **5** |

Device log, immediately after a verified Google callback:

```
api.completed {endpoint: auth.user, status: 200}
api.completed {endpoint: age-eligibility-status, status: 401}
api.failed    {error_code: unauthenticated}
```

The token is good — `auth.user` returns 200. The domain refuses it.

## Why this was invisible until now

Every prior device run used a review build carrying a harness-minted token for a
**pre-provisioned fixture**, and every hosted suite seeds `app.users` directly in SQL. Both
bypass account creation entirely. This is the same class of finding as rule 74: the path was
never exercised, so nothing that passed proved it worked.

## Why it is not fixed in place

`app.users.jurisdiction_code` is `not null` with a FK to `policy.jurisdictions`, and D-UX-02 /
FDD B1 require **jurisdiction to resolve before account creation**. There is no
jurisdiction-resolution endpoint. Creating the row demands answers that are FDD/TDD decisions,
not implementation details:

1. **Where does provisioning happen** — a trigger on `auth.users`, a dedicated
   `account-create` function, or inside the first authenticated call?
2. **Which actor type may create the row?** Rule 67's shape says the **service** may, a user
   may not, and a job may not. A trigger is none of those three.
3. **How does jurisdiction resolve**, and what happens when it cannot? Rule 7 says
   jurisdiction is data; rule 67 says eligibility fails closed where no requirement row
   exists. A default would be a conditional on country in disguise.
4. **Is the row written in the same transaction as its audit entry** (rule 44)?
5. **What retention class** attaches at creation (rule 53)?
6. **What does the client do** while unprovisioned — today it shows a generic failure after
   a successful sign-in, which reads as "your code was wrong" when it was not.

A trigger on `auth.users` is the smallest change and is **not recommended**: it makes account
creation an unattended database side effect, with no actor type, no audit transaction and no
jurisdiction input, which is three rules at once.

## Recommendation

A dedicated **`account-provision`** function, called once after a session is first
established, that takes the resolved jurisdiction, writes `app.users` and its audit row in one
transaction, is idempotent on repeat calls, and is the **only** endpoint exempt from the
`app.users` precondition in `authenticate()`. Sized at roughly one migration and one function.

**Milestone impact:** this is onboarding, which is M6 — complete, approved and frozen
(2026-11-03). It is a defect in frozen work rather than new scope, so it needs the product
owner's direction on whether it is repaired under M6 as a defect, or carried as M8 scope.
**It blocks any real user reaching the product by any sign-in method**, so it does not block
M7 renderer work, which runs against provisioned fixtures.

**Not implemented pending approval** (rule 2).

### CR-035 — RESOLVED 2026-11-10. Approved as an M6 defect repair; implemented and verified.

Approved by the product owner as an **M6 defect repair**, not deferred to M8, with a
dedicated authoritative endpoint and explicitly **not** an `auth.users` trigger.

**The lifecycle now runs end to end:**

    jurisdiction resolution -> authentication -> account-provision -> domain user exists
      -> age eligibility -> interaction eligibility

**Built**

* `0029_account_provisioning.sql` — `app.provision_user()` (idempotent, audits in the
  same body and therefore the same transaction) and `app.public_jurisdiction()`, the
  approved public projection. Plus `policy.jurisdiction_release.registration_open`: the
  four release states could not express "registration is closed here", though
  `set_release_state` already promised that moving backward suspends registration.
* `jurisdiction-resolve` — the only unauthenticated function in the product. Returns a
  display name, a boolean, and a short-lived HMAC-signed resolution. Never the release
  state, the gate count, the approver or a policy version (rule 73). No listing: a public
  list of where registration is open is a launch schedule.
* `account-provision` — the only domain endpoint callable by a valid Auth user with no
  `app.users` row, via `serveUnprovisioned`, a named wrapper with one caller rather than
  a boolean option on the ordinary one.
* `_shared/jurisdiction_token.ts` — HMAC-SHA256 over code and expiry, constant-time
  verify, one opaque refusal for forged, tampered, expired, malformed and absent.

**Identity is structural, not checked.** There is no `user_id` field in the
provisioning request body — not ignored, not validated: none. A caller cannot name
another identity because there is nowhere to put one (rule 56). The jurisdiction is
verified twice server-side: the signature at the API layer, the registry inside
`provision_user`. Neither is the client's word.

**Actor: `service`, `on_behalf_of` the requesting user.** The user requests; the
authoritative service performs, after validating a jurisdiction the user did not get to
assert freely. Rule 67's shape is preserved — a trigger would have been none of the three
permitted actor types.

**Retention: `abandoned_unverified_account`**, which already existed in the taxonomy and
is exactly this state. No new category, no new period, nothing hardcoded (rule 52). The
taxonomy did represent this state, so there was nothing to surface.

### Two further defects of the same family, found by the device run

Both were invisible to every suite and both are on the onboarding path.

1. **The correlation id was not a UUID.** The Flutter client emitted sixteen hex
   characters; several domain functions pass that value into a `uuid` parameter,
   `audit_write`'s `p_correlation_id` among them. Provisioning returned **500** on the
   first real device sign-in while **41/41 hosted checks passed**, because curl sent no
   `x-correlation-id` at all and the server generated its own. `age-eligibility-submit`
   carried the identical latent defect. Repaired at both ends — the client emits a v4
   UUID so one id still correlates across both sides, and `correlationIdFrom()`
   normalises a malformed header rather than letting it fail a request. Regression-covered
   client-side and by a hosted control that **sends the exact broken value**.

2. **`app.mark_account_verified` had existed since 0018 with no caller but fixtures.**
   `tests/e2e/seed.sh` documents the workaround in its own header. The Auth service
   confirmed the contact; the domain never learned, so a real user who had just entered a
   correct code was routed **back to the contact screen they had completed**, for ever.
   Now called by `account-provision`, derived from the Auth service's own
   `email_confirmed_at` / `phone_confirmed_at` rather than claimed by the caller (rule 6).
   It sets concept 2 and nothing else — the hosted suite asserts concept 2 true and
   concept 1 still `unknown` in the same row at the same moment (rule 64).

### Evidence

| | |
|---|---|
| `tests/sql/200_account_provisioning.sql` | 5 sections, never seeds `app.users` |
| Local, clean database | 29 migrations · 20 suites · **129 PASS** · 0 failures |
| `tests/hosted/account_provisioning.sh` | **44 PASS · 0 FAIL**, fresh identity per method |
| Flutter | **150 tests pass**, analyzer clean |
| CI gates | logging-rule, migration-lint, harness-integrity (18 checks) all PASS |
| Device, fresh phone identity | otp → verify → jurisdiction-resolve → account-provision → age-eligibility-status, **all 200**, landing on date-of-birth |

The hosted suite caught **two defects in itself** on the way, both fixed rather than
accommodated: it assigned to `UID`, a bash readonly builtin, so every id became the
Windows gid; and `harness_integrity.sh` refused it for creating hosted users without
removing them, which is now a trap on EXIT, INT and TERM.

**One piece deliberately not built.** The client declares its jurisdiction from
`TWINNIN_DECLARED_JURISDICTION`, default `CA-ON`. The server side of D-UX-02 is complete
and enforced; the missing part is the **screen** — a device reports a country, never a
province, and `jurisdiction_code` is subdivision-level. Asking the user is onboarding
design, which this CR explicitly does not authorize. The declaration is never trusted:
an unknown code and a closed jurisdiction are refused regardless.

---

## CR-036 — APPROVED BY THE PRODUCT OWNER, 2026-11-11: game backdrops are SUPPLIED ART, not painted in code

**Raised and decided in the same exchange.** The product owner, reviewing the Guess Me
device captures: *"Let's not design the background of games, add a placeholder where I
can upload images."* Scope and form were then settled by direct answer: **each game has
its own backdrop**, delivered as **an asset slot in the repository**.

### The problem

Three approved renderers paint their environment in Dart — Would You Rather's two worlds
(sky, ground, forms, particulate), Guess Me's room and figure, and the material each
reveal happens in. That work is slow, it is being judged from screenshots, and it is not
where the product owner wants the effort spent. Supplied art is also the normal path for
this kind of surface: `M2-Game-Visual-Language.md` §5 already assumes art exists and only
insists the **prompt** stay a live text layer rather than being baked into it.

### What was decided

| | |
|---|---|
| **Scope** | All five MVP games. One slot each — **never one shared backdrop** |
| **Form** | An asset slot in the repository: `assets/backdrops/<game>.png` |
| **Empty slot** | The stage shows a plainly marked empty slot naming the path |
| **Who supplies** | The product owner. No art is authored in code from here |

### What was built

| Deliverable | Status |
|---|---|
| `app/lib/features/play/stage/game_backdrop.dart` | **NEW.** `BackdropSlot` (five slots, one per game), `GameBackdrop` (the layer), `GameBackdropScope` (whether art is supplied) |
| `app/assets/backdrops/` + `README.md` | **NEW.** The five file names and what the slot does and does not replace |
| `app/pubspec.yaml` | Declares the directory, so art dropped in later needs no further change |
| `GameStage.slot` | **Required**, not optional: a renderer that forgot it would silently have nowhere to put the art it was given |
| `app/test/game_backdrop_test.dart` | **NEW**, 4 tests |

**The image is the bottom-most layer** — beneath the stage's own light pool and vignette,
and beneath whatever the renderer paints. Where art is supplied, that renderer's painted
**scenery** steps aside so the image is not hidden behind an opaque fill: Guess Me drops
its far-side fill, its lit-side sheen and its figure; Would You Rather drops the
atmosphere, forms, ground and particulate. Who Is More Likely's beam and Chemistry Cards'
card stock are objects rather than rooms and had no scenery to drop.

### The line this CR draws, and why it is a line

**Scenery steps aside. GEOMETRY NEVER DOES.** The mirror's axis, marks, flare and
reflected pool; the diptych's seam, raking light and label shade; the beam — all stay
painted whether or not art is supplied. The gesture is aimed at that geometry, and a
backdrop that could take the mirror line away with it would make the game unplayable by
dropping in a photograph. Rule 4 and rule 79 are untouched: **composition remains each
renderer's identity**, which is also why a single shared backdrop was rejected in favour
of one per game.

### What this does NOT do

* **It changes nothing visible today.** Every slot ships empty, `hasImage` is false
  everywhere, and all five renderers paint exactly what they painted before — 234 Flutter
  tests pass and the analyzer is clean. The empty-slot marker is the only addition, and
  it carries no semantics.
* **It is not an in-app upload control.** There is no file picker, no new dependency and
  no server involvement. The image is a repository asset.
* **It does not re-open the three approved renderers' four-axis results.** It will when
  art lands: a supplied backdrop changes the silhouette, so **the silhouette capture for
  any game whose art is dropped in must be re-taken before that game can be said to pass
  the four-axis test** (rule 48, CR-018). That is a consequence to track, not a licence
  to skip it.
* **It does not authorise any production or store asset.** Final logo, splash branding
  and store assets remain blocked pending CIPO + USPTO clearance (D-M2-37).

### Milestone impact

M7, in flight. No schema, endpoint, policy or data change; no new dependency; nothing
crosses a jurisdiction or privacy boundary. Guess Me's device checkpoint evidence was
captured **before** this change and remains valid for the renderer as it is painted today.

---

## CR-037 — RECORDED 2026-11-12: a game stage must surface its own failure

**Found on a device during the Guess Me checkpoint capture, and directed by the product
owner the same day.** Not a change of architecture: a defect in how a shared path reported
itself, fixed where it belonged.

### The defect

`play_controller.answer()` returned `bool`. On a refusal the renderer returned the choice
to merely *placed*, and the only explanation was written to `_notice` — which renders in
the **Play lobby** (`play_tab.dart`), a screen the player is not on while they are
playing. From the stage it read as:

> I committed → nothing happened → my choice quietly became uncommitted.

All four renderers sent through that one call, so all four had the same silence. It was
never a Guess Me problem.

### The distinction that was missing

A boolean cannot separate **"did this request succeed"** from **"does the server have
their answer"**, and those differ whenever a response is lost. Collapsing them is what
makes a client ask someone to answer a round they have already answered.

`AnswerCommit` (`app/lib/features/play/answer_commit.dart`):

| Value | Meaning | What the stage does |
|---|---|---|
| `committed` | the server holds this answer | proceeds to waiting |
| `locked` | the server holds a **different** answer from them: an answer locks on commit | **reconciles FORWARD** to waiting — never asks them to answer again |
| `refused` | reached, and refused on its own terms | states the failure, offers **no** retry |
| `failed` | nothing authoritative is known | keeps the choice, offers retry of the **same** option |

### The treatment

`GameStage.failure` — a shared slot, because the failure is shared. Two lines of type and
one quiet control on the stage's own ground: **no snackbar** (it leaves, and the stage is
where the problem is), **no red card** (`state.danger` is for danger; rule 24 keeps red
off this surface), **no modal** (the round is recoverable), **no motion** (nothing
happened that is worth animating). It says *"That didn't go through. / Your choice is
still where you put it."* and offers *Try again*.

It says **nothing about the other participant** — not whether they have answered, not
whether they are waiting. A failure line that varied with their state would be a side
channel (rule 78).

### What retry cannot do

Retry re-enters each renderer's **single `onAnswer` call site** (rule 79), so it can never
send a different option than the one the player placed — substituting a choice to make a
request succeed would be the client deciding the answer (rule 6). `app.submit_answer` is
idempotent for the same key, so a retry after an uncertain send creates no second row and
**no duplicate evidence** (rule 77).

### A second defect, caught by the first device capture of the new state

**Two accent elements on one screen** — the retry and the renderer's lead control both in
ember, which rule 22 forbids and which leaves a screen with no primary action. The retry
now takes the brightest ink instead. `test/stage_failure_test.dart` counts accent-carrying
text **including the style wrappers** a lead control sets its colour through; the first
version of that guard counted `Text.style` only and was blind. Mutation-checked.

### Verification

| | |
|---|---|
| Flutter | **241 tests pass**, analyzer clean |
| `test/stage_failure_test.dart` | **NEW.** Would You Rather and Who Is More Likely driven through induced failure → stage says so → retry → committed, with the one-accent rule asserted. Chemistry Cards is covered **by source, which is weaker, and is said so in the test**: its card is passed by drag and a `CustomSemanticsAction`, so there is no tap that suite can make |
| `test/guess_me_stage_test.dart` | three added: says-so-and-retries, `locked` reconciles forward, `refused` offers no retry |
| `tests/hosted/commit_recovery.sh` | **NEW.** On a device, against the real hosted session: the network is taken away at the moment of commit, the stage says so, the server holds **zero** answers, the network returns, the same option is sent again, and the server holds **exactly one** — still one after further deliveries |

### Milestone impact

M7, in flight. No schema change, no endpoint change, no new dependency. The three approved
renderers gain the shared treatment without any change to their composition, gesture,
material or reveal — their four-axis results stand.

---

## CR-038 — RECORDED 2026-11-12: the session survives token expiry

**Step 0 of the post-M7 prerequisite workstream**, directed by the product owner
after a DEV review token expired twice mid-capture and dropped the client to
sign-in. **Extending the token's life was explicitly ruled out as the answer.**

### What changed, and the M6 decision it reverses

`api_transport.dart` carried this note: *"Deliberately not persisted. M6 has no
durable-session requirement, and a refresh token written to disk is a credential
at rest that nothing in this milestone needs."* That was right for M6 and is
wrong now: a journey must survive expiry without losing onboarding progress,
discovery context or an active game. **TDD 4 already allows for it** — "local
cache stores non-sensitive presentation state and resumable session metadata;
server remains canonical" — so this is the anticipated path, not a new
architecture.

| Piece | What it does |
|---|---|
| `AuthSession` | Now carries the **refresh grant** and the **expiry the auth service stated** — never a client guess |
| `ApiTransport.refresh()` | Exchanges the grant. **Single-flight**: concurrent callers share one attempt, because DEV has `refresh_token_rotation_enabled` and three parallel refreshes would rotate the grant out from under two of them |
| Pre-emptive refresh | Two minutes before expiry, **before** the request goes out |
| 401 retry | **Once**, behind a refresh — the server's clock is the one that counts. A second 401 is an authorization answer, not a loop |
| `restore()` | At launch. A session that expired **while the app was closed is refreshed, not discarded** |
| `refreshIfNeeded()` | On foreground, via `AppLifecycleListener` — no package |
| `SessionStore` / `SecureSessionStore` | The stored session, encrypted with an **Android Keystore** key (`SessionStore.kt`), hardware-backed where the device provides it |

### What is deliberately NOT done

* **No new dependency.** The store is a method channel beside the existing OAuth
  one, in keeping with the project's one-network-package position.
* **iOS stores nothing yet.** The Keychain equivalent arrives when the build
  moves to macOS; until then iOS behaves as today rather than writing a
  credential somewhere this code cannot vouch for.
* **The DEV review token was not given a longer life.** It was given a **refresh
  grant**, so a review build exercises the same renewal a real sign-in does.
* **A dropped network is not a logout.** An unreachable refresh keeps the
  session; only a *refused* grant (400/401) signs out and clears the store.

### Verification

| | |
|---|---|
| `test/session_refresh_test.dart` | **16 tests**: pre-emptive refresh, no needless refresh, 401-retry-once, no retry loop, single-flight under concurrency, refused grant signs out and clears, unreachable refresh does not, process resume, resume after expiry-while-closed, nothing stored means nothing restored, a grant-less session is never written down, foreground after long and short sleeps, malformed store, throwing store, round trip |
| `tests/hosted/session_resume.sh` | **On a device, FAILURES 0.** `jwt_exp` lowered to 60s for the run and restored on exit. A game survived foreground expiry; **an answer reached the server after expiry**; the app survived background→foreground and **process death→relaunch** across further expiries |
| Game regressions | **264 Flutter tests pass**; hosted five-game E2E **90 checks, 0 failures** |

### One harness defect found and fixed alongside

`device_ui.py` resolved a label by *smallest matching node*, so "Lock it in"
matched the reading line **"Lock it in when you are sure"** rather than the
button — silently, because tapping a label does nothing and adb reports success
either way. An exact label match now beats a longer one that contains it. Size
is the right tie-break between a node and its parent and the wrong one between
two unrelated nodes.

---

## CR-039 — RECORDED 2026-11-13: onboarding gains a jurisdiction step, and the measured baseline moves

**Rule 19 requires this to be recorded rather than absorbed**: "Do not add steps
to onboarding without a change request, and do not cite structural validity as
justification for the length."

### What changed

The jurisdiction screen, directed by the product owner as item 1 of the post-M7
prerequisite remediation. It is **not new scope** — D-UX-02 and FDD B1 have
always put jurisdiction resolution before account creation, and CR-035 recorded
the build-time `TWINNIN_DECLARED_JURISDICTION` default as standing in for a
screen that did not exist. The server side has been built and enforced since M5;
what was missing was any way for a person to say where they actually are.

### The measurement, before and after

| | Screens | Taps |
|---|---|---|
| Before (post-CR-027, measured) | 5 | 4 |
| **After** | **6** | **6** |

Two taps: the country, then the place. Country first because fifty-one states
and thirteen provinces in one list is a scroll nobody should do to find their own
home.

**The historical 33 taps / 28 screens figure is untouched** — it is the
pre-CR-027 baseline and is preserved as the record of what was approved at the
time. The two are not a before-and-after of each other and are still not
presented as one.

`test/onboarding_measurement_test.dart` walks the real widgets and **counts**;
it was not edited to accept a number. Both paths — platform signal available and
unavailable — remain identical in length, which is the CR-027 property, and the
hard-block branch remains terminal.

### Why the step is worth its two taps

Jurisdiction decides the age floor, the content ceiling, the required locales and
whether registration is open at all. Until now the client declared `CA-ON` at
build time and the server resolved that, so a person in Quebec was provisioned
as Ontarian — which is wrong about the drinking age, wrong about Law 25 and
wrong about which language we owe them. A wrong answer obtained in zero taps is
not a shorter journey.

### Also recorded here

* **The jurisdiction picker is deliberately unfiltered.** It lists all thirteen
  provinces and all fifty-one states because `jurisdiction-resolve` has no
  listing endpoint on purpose — "a public list of where registration is open is
  a launch schedule". A test asserts every place is present, so filtering it to
  the open ones would fail rather than quietly publishing the schedule.
* **A closed jurisdiction is not an error treatment.** It is stated plainly and
  names the place; the product working correctly is what produced the sentence.
* **A layout defect found by the measurement test:** the screen overflowed by
  86px at phone height because `TwinninScreen` gives its child the remaining
  height and expects the child to scroll itself. All four new screens now do.

---

## CR-040 — Location capture, and a discovery feed that widens instead of emptying

**Raised** 2026-11-13, during post-M7 Step 2 (discovery completion).
**Status** APPROVED by the product owner, 2026-11-13, in the terms recorded below.

### Problem

Two findings, one of which invalidates earlier evidence.

**1. No user can establish their own location.** `app.set_user_location` has existed
since migration 0005, but **no edge function and no Flutter code calls it**. Every
piece of discovery evidence produced to date — M6's matching E2E, and
`tests/hosted/new_user_journey.sh` itself — sets the actor's cell with a SQL
statement issued by the harness. `app.within_distance` returns false when either
user has no cell, so **a genuinely new account cannot appear in, or receive, a
discovery feed at all.** The full new-user E2E required at the Step 2 gate could
not have passed even with the DEV email quota lifted: the fixture dependency the
gate was written to exclude was inside the harness rather than in the profile rows.

**2. Discovery declares emptiness.** When the feed returns nothing the client shows
"No one new right now / We'll keep looking. Widening your preferences usually
helps." In a product whose density is low at launch (M6-D-M5-07-Density-Study: no
resolution fixes rural) that sentence is the most common first experience, it reads
as a verdict on the person, and it asks the user to fix a problem the server is
better placed to fix.

### Approved change

**Location is captured from the device, with permission, explained as being for
finding matches near them.** Coarse precision only; the coordinate is a transient
argument to `app.set_user_location`, quantised and discarded in the same statement
(FDD E2, rule 43). No history, no persistent coordinate, no cell identifier served
to anybody (D-M5-08, D-M5-09).

**The feed widens rather than reporting nothing.** When no candidate is found inside
the user's stated `max_distance_km`, the server retries at successively larger radii
from a configurable ladder up to a configurable ceiling, and the client never states
that there are no matches.

### The tension this carries, stated rather than resolved silently

`max_distance_km` is **a filter the user set**. Serving a candidate outside it is
overriding a stated preference, and `app.discovery_feed`'s own contract called it
"the actor's stated preferences". The approved resolution is that widening is
permitted **only when nothing closer exists**, and that a candidate beyond the
user's stated distance is **never passed off as nearby**:

* the feed returns `beyond_preference` per candidate, so the client can say so
  plainly even where the subject has set `hide_distance` and therefore has no band;
* the existing band is unchanged and still computed from the cell, never from a
  precise distance.

A user who wants a hard distance limit has no way to express one after this change.
That is a **recorded consequence, not an oversight** — it needs a product decision
about whether `max_distance_km` becomes a preference or keeps a strict mode, and it
is noted for the discovery milestone rather than settled here.

### Affected sections

FDD E2 (location minimization — unchanged, this is its first client caller),
TDD E4, FDD B1 (onboarding gains a location step), rule 43, rule 51, D-M5-07.
`app.discovery_feed` is **not** altered: migration 0037 adds
`app.discovery_candidates` and `app.discovery_feed_expanding` beside it
(expand/contract, rule 53), so no destructive DDL runs in this change.

### Milestone impact

Inside the authorized post-M7 prerequisite work (Step 1 location prerequisite,
Step 2 discovery completion). No new dependency, no new provider, no paid service:
the permission is a platform API reached through a MethodChannel, in the
dependency-free pattern the client already uses for OAuth, session storage and
photo picking.

---

## CR-041 — Cell distance was computed on a grid that is not uniform

**Raised** 2026-11-13, by a failing assertion in `tests/sql/240_discovery_expansion.sql`.
**Status** APPLIED in migration 0038. Correctness fix to approved M6 code, recorded
because it changes a result the approved architecture described.

### Problem

`app.quantise_to_cell` sizes a longitude cell by the latitude of the point being
quantised — correct, because a degree of longitude is shorter further from the
equator. The consequence is that **a longitude index is comparable only to another
index computed at the same latitude.**

`app.within_distance` and `app.distance_band_between` both multiplied a raw index
delta by `resolution_m` as though the grid were uniform. A pair at different
latitudes therefore had their east-west separation overstated. With the active 3 km
configuration, Toronto (43.65) to Ottawa (45.42) is about 352 km and the old
arithmetic returned 522 km, 48% high.

It was found because a new assertion expected the discovery feed to reach Ottawa on
the 400 km rung and it reached it on the 1000 km rung instead. The assertion was
correct and was **not** adjusted to match the behaviour (rule 58).

### Severity, stated plainly

Distance was **overstated, never understated.** Nobody was ever shown as closer
than they are, and no position was leaked at any precision. The failure mode is
wrongly excluding a candidate who is inside the distance the user asked for, and
rendering a band one or two steps too far. **A matching-quality defect, not a
privacy one.** Within a single city the latitudes barely differ and the error is
under a couple of percent, which is why it survived M6's suites and the density
study — both of which placed their users close together.

### Change applied

Migration 0038 adds `app.cell_distance_m`, which converts each index back to its own
cell-centre degrees using the same longitude scaling the quantiser applied, then
computes an equirectangular distance at the mean latitude. `app.within_distance` and
`app.distance_band_between` are replaced to call it.

**No precision is added and nothing new is stored.** A cell centre is what a cell
already is, the reconstruction is in-memory, and callers still receive only a
boolean or a band key (rule 43, D-M5-08, D-M5-09). 0005 and 0019 are not edited;
this is forward-only (rule 53).

The formula lived in two functions and was wrong in both, so it is now one helper
they share — the next correction cannot land in one and miss the other.

### Affected sections

FDD E2, TDD E4, rule 43, D-M5-07. `M6-D-M5-07-Density-Study.md` is **not** amended:
its 35 measurements placed users within one metropolitan area, where the error is
immaterial, and its conclusion that no resolution fixes rural density is unaffected.
It is flagged here so that a future re-reading of that study knows the arithmetic
underneath it changed.

---

## CR-042 — Every new account was invisible, because its birth date was a placeholder

**Raised** 2026-11-13, by the first run of `tests/hosted/new_user_match_e2e.py`.
**Status** APPLIED in migrations 0040 and 0041. **One question is escalated and
deliberately NOT settled here** — see "What this leaves open".

### Problem

`app.profiles.birth_date` is `not null`, and `profile-upsert` inserted
`date '1900-01-01'` when it could not find an existing one. Its comment said
"the eligibility flow sets the real one". **The eligibility flow never set it.**
`app.evaluate_age_eligibility` received the declared date, decided on it, wrote
an evidence row recording that a declared date *had been evaluated*, and
discarded the date itself.

In the order the client runs — jurisdiction, account, eligibility, profile — the
profile row is created *after* eligibility, so there was never an existing date
to find. Every new profile therefore stored `1900-01-01`. `app.discovery_feed`
filters candidates with

    extract(year from age(now(), p.birth_date)) between age_min and age_max

and a person born in 1900 is 125, outside every permitted range. So **every
genuinely new account was silently excluded from every discovery feed**, while
`profile-readiness` correctly reported it discoverable, because completeness has
nothing to do with the age filter. A real new user would have finished
onboarding, been told they were discoverable, and waited forever.

### Why nothing caught it for two milestones

**No test had ever built an account from nothing.** `fixtures.seed_user` sets a
real birth date directly, and every hosted suite replayed accounts that already
had one. The single path a real new user takes was the single path nothing
exercised. The same blind spot hid CR-040's missing location step.

### Change applied

* **0040** adds `app.users.declared_birth_date`, with its purpose and retention
  category stated on the column (rule 53), a plausibility constraint, and
  `app.record_declared_birth_date`. It also **narrows 0004's table-level SELECT
  grant on `app.users`** so the new column is not readable by `authenticated`:
  nothing exposes the `app` schema today, but a claimed date of birth joining a
  future client-readable surface as a side effect of this migration is what
  rule 73 forbids.
* **0041** replaces `app.evaluate_age_eligibility` with the same body plus one
  call, so the claimed date is persisted **in the transaction that recorded the
  decision**. 0018's text was copied mechanically rather than retyped.
* `profile-upsert` now sources the date from that column. The placeholder
  remains only as a last-resort fallback.
* `tests/sql/250_new_account_visibility.sql` builds an account in the client's
  order and asserts it **appears in a feed**, with the placeholder restored as
  the paired control proving the assertion is about the date.

### What this leaves open — escalated, not decided

**Rule 14 (D-UX-02) states the approved order as "account and profile are built
before age assurance". The implementation does the reverse, and that inversion
is the root cause.** With the approved order the profile would already exist and
carry a real date, and none of 0040 or 0041 would be needed.

Restoring the order means changing an approved, frozen M1 screen sequence, and
also changes the onboarding step count recorded in CR-039. That is a UX change
request for the product owner, not something a correctness fix decides. Until it
is decided, `app.users.declared_birth_date` is authoritative and
`app.profiles.birth_date` is a display copy derived from it. **The duplication is
a recorded consequence of the inverted order, not a design preference.**

### Affected sections

FDD B1, FDD E4, rule 14 (D-UX-02), rule 45, rule 73. Migrations 0004 and 0018
are not edited (rule 53).

---

## CR-043 — A new account had no preferences row, and no candidate had an age

**Raised** 2026-11-13, by `tests/hosted/new_user_match_e2e.py` after CR-042 was
applied. **Status** APPLIED in migration 0042 and in `preferences-update` and
`discovery-feed`.

Two defects, found one behind the other, both of the same family as CR-040 and
CR-042: **no test had ever built an account the way the product does.**

### 1. A brand-new account's own feed was empty forever

`app.provision_user` created `app.users` and nothing else.
`app.profile_preferences` holds the search defaults — no gender filter, 18-99,
25 km — **as column defaults on a row that was never inserted.**

`app.discovery_candidates` returns early when the actor has no preferences row.
That instinct is right: an actor whose filters are unknown should not be served
strangers. The consequence was that a new account's own discovery feed was
permanently empty.

**And the one action that could have fixed it reported success.**
`preferences-update` issued `update app.profile_preferences set ... where
user_id = $1`. An UPDATE matching no rows succeeds, so the endpoint returned 200
and the list of fields it had "changed", having changed nothing.

Applied: migration 0042 adds `app.ensure_profile_preferences` and makes
`app.provision_user` a wrapper that calls it in provisioning's own transaction,
so "an account has preferences" is an invariant rather than something each
caller remembers. 0029's logic is renamed to `app.provision_user_core` and its
text copied mechanically, so the idempotence, jurisdiction, locale and audit
rules exist in one place. Existing accounts are backfilled — a defaults row
holds no personal data, so a backfill cannot invent anybody's preference.
`preferences-update` is now an upsert with a `returning` clause, applying the
requested values on both paths, and raises rather than reporting a write that
did not happen.

### 2. Every candidate was served `age: null`

`discovery-feed` computed the displayed age with
``new Date(`${isoDate}T00:00:00Z`)``, but the driver maps a PostgreSQL `date` to
a JavaScript `Date`, not a string. Appending `T00:00:00Z` to a stringified
`Date` produces an invalid date, so **every candidate's age was null.**

It had no live inputs until now: before CR-042 every new profile carried the
1900 placeholder and was filtered out of the feed before anything rendered it,
and the older accounts the suites replayed were never read through this path
with the age asserted. `ageFrom` now accepts both shapes and returns null only
when the value is genuinely unusable, and the hosted E2E asserts a real integer
age on a served candidate.

### Why these three CRs arrived together

CR-040, CR-042 and CR-043 are one finding in three parts: **the onboarding path
a real new user takes was never exercised end to end.** The fixtures inserted a
location cell, a real birth date and a preferences row directly, so each missing
step was invisible to every suite that existed. The remedy is not only the three
fixes but `tests/sql/250_new_account_visibility.sql` and
`tests/hosted/new_user_match_e2e.py`, which build accounts from nothing and
assert that somebody can actually see them.

### Affected sections

FDD B1, rule 6, rule 53. Migrations 0004 and 0029 are not edited.

---

## CR-044 — A release build can silently fall back to the offline fixture environment

**Raised** 2026-11-14, at the post-M7 prerequisite acceptance gate, on the product owner's
instruction to review `AppConfig` fallback behaviour.
**Status** RAISED, NOT APPROVED, NOT IMPLEMENTED. Required before release readiness, not
before M8.

### Problem

`AppConfig.fromEnvironment()` (`app/lib/config/environment.dart`) returns
`AppEnvironment.offline` whenever `TWINNIN_API_URL` or `TWINNIN_PUBLISHABLE_KEY` is absent,
**in any build mode**. Offline is a fully navigable build backed by in-memory fixtures with
no network at all, and its sign-up screen accepts the single verification code `000000`.

Nothing in the build distinguishes "deliberately offline for the visual checkpoint" from
"release build whose `--dart-define`s were forgotten". A release or store build made without
them would install, launch, and present a complete, friendly, entirely fake dating app that
asks for an email address, accepts `000000`, and stores a profile nowhere. The existing
guards do not catch it: `assertNotProduction` inspects a URL that is empty, and
`assertReviewSessionIsDevOnly` returns early because no review session is compiled in.

**This is the same failure that cost three runs on the device journey**, where an offline
APK reported "that code didn't match" for a perfectly good server-issued code. There it
wasted time; in a release build it would be shipped.

### Proposed change (narrow, deliberately)

Refuse rather than fall back: in `fromEnvironment`, when the API configuration is absent
**and the build is a release build** (`kReleaseMode`), throw a `StateError` naming the
missing defines, in the same shape as `assertNotProduction` — a build misconfiguration that
would otherwise ship a fake client is not a warning. Debug and profile builds keep the
offline default unchanged, so the visual checkpoint, the widget suite and the device
harnesses are untouched. Covered by a unit test asserting both branches.

**Not proposed here:** any change to what offline does, to the review-session path, or to
how configuration is supplied.

### Affected sections

`app/lib/config/environment.dart`, rule 59, rule 3. No schema, no migration, no server
change, no new dependency.

### Milestone impact

None on M8. It is a **release-readiness** item; the natural owner is M11 (Security / QA /
Closed Beta), and it can be applied earlier at the product owner's word since it is a few
lines and a test.

---

## M8 DECISION GATE — product owner, 2026-11-14

The four decisions below were taken together at the post-M7 acceptance gate. Each is
recorded against its own CR; this block is the single place they are dated.

### CR-040 — DECIDED: option (a). `max_distance_km` is a SOFT PREFERENCE at MVP.

The widening ladder and the existing privacy model stand. Binding conditions:

* widening happens **only** under the approved discovery rules — only when nothing closer
  exists, in ladder order, to the configured ceiling;
* **`beyond_preference` stays explicit** on every candidate it applies to. It is not an
  internal hint and it is not optional on the wire;
* **a widened candidate is never presented as satisfying the user's selected distance.**
  Not by omission, not by rounding, not by a band that implies proximity;
* **no exact coordinate and no cell identifier is served to anybody**, at any precision
  (rule 43, D-M5-08, D-M5-09);
* **banded distance only**, computed from the cell.

A **strict-distance option** is carried to **M11 beta evaluation**, to be decided from real
density and empty-feed data rather than added speculatively now. The absence of a hard
distance limit is therefore a **recorded, decided consequence**, no longer an open tension.

**CR-040 does not block M8.**

### CR-042 — DECIDED: option (a). D-UX-02 / rule 14 is AMENDED to the implemented order.

The approved onboarding order becomes:

    jurisdiction -> account -> DOB / age eligibility -> profile -> interests / photos /
    location -> discoverability

Preserved as binding:

* **`app.users.declared_birth_date` is authoritative**;
* **`app.profiles.birth_date` is a derived display copy only**;
* **no independent mutation and no drift between the two** — the profile copy is written
  from the declared column and never edited against it;
* the **narrowed grant** on the declared column stands (not readable by `authenticated`);
* the **age-evidence row and its policy version model are unchanged** (rule 45).

The profile-before-eligibility order is **not** restored merely to remove one tested derived
column. The frozen-baseline amendment is recorded formally in
`Milestones/M8/CR-042-UX-Amendment.md`; the M1 and M3 baselines are **not edited** (a frozen
baseline records what was approved at the time).

**CR-042 does not block M8.**

### CR-044 — DIRECTION APPROVED, implementation left at its release-readiness gate.

**A release build must fail closed when required API configuration is absent.** A store or
release build must never silently become the offline fixture app. Implementation stays at
the release-readiness gate (M11) unless needed earlier, on the product owner's word.

### CR-045 — M8 milestone dependency CHANGED: calling no longer blocks M8 start.

**Problem.** `M0-Product-Scope-Lock.md` records "Calling provider (LiveKit / Agora /
Twilio), CA + US coverage — M8 — Before M8 start" and "Blocks M8". Nothing in connection,
persistent conversation, carried level, block/report or quiet hours requires a calling
provider, while a provider is a new subprocessor carrying the most sensitive payload in the
product across the border — a C17 register entry **before** it is a dependency (rule 3).

**Change, APPROVED 2026-11-14.** **Calling remains MVP scope.** Provider selection no longer
blocks M8 from starting. M8 executes in four parts:

* **M8-A — Connection + Safety.** Mutual Keep Talking creates a connection; a **new**
  persistent conversation; a temporary conversation is **never mutated** into a persistent
  one; block; report; **safety controls are never paywalled.**
* **M8-B — Chat.** The three immutable conversation scopes; persistent messaging; origin and
  session context; carried level where approved; quiet non-game chat composition; Play Again
  and Plan a Date as quiet controls; error, empty, offline and accessibility states.
* **M8-C — Notifications.** Device-token lifecycle; recipient-local timezone delivery; quiet
  hours; the connection and chat notifications; privacy-safe notification content.
* **M8-D — Calling.** A provider **sub-gate** that must be passed before any provider
  integration: (1) compare LiveKit / Agora / Twilio or other justified candidates;
  (2) verify Canada **and** US support; (3) assess voice/video quality and Flutter / iOS /
  Android SDK maturity; (4) assess privacy, data routing and residency; (5) add the C17
  register entry; (6) review DPA and subprocessor terms; (7) obtain approval.

The **provider-independent call eligibility boundary is designed now**: a call requires an
**active connection** **and** a **persistent conversation** **and** **both users
interaction-eligible**, decided server-side (rule 6, rule 16, rule 63). **No
provider-specific media code is written until the sub-gate is approved.**

**Calling is not removed from MVP.** Where M8's authoritative scope requires calling, **M8
cannot receive final completion while M8-D is incomplete** — the split is a sequencing
change, not a scope reduction.

**Affected sections.** `M0-Product-Scope-Lock.md` §13 dependency table and the "Blocks M8"
row; `Milestones-v2.2-Amendments.md` dependency row; `MILESTONE-TRACKER.md` M8 row. M0
section 3 (scope lock) is **unchanged** — calling stays in MVP.

### Authorization granted

**M8-A is AUTHORIZED to begin**, in dependency order: **connection creation -> block/report
-> persistent conversation**, stopping at the **M8-A hosted two-user / device checkpoint**
before M8-B. **Calling-provider integration is not begun. M9 is not begun.**

---

## M8-A APPROVED, AND M8-B AUTHORIZED — product owner, 2026-11-14

**M8-A — Connection + Safety: APPROVED.** The implementation and the checkpoint evidence
(`Milestones/M8/M8A-Checkpoint.md`) are accepted. Nine properties are named as **preserved**
and are now regression-protected rather than merely implemented:

1. a mutual Keep Talking creates **one** active connection;
2. the new persistent conversation is created **transactionally** with it;
3. a temporary conversation is **never mutated** into a persistent one;
4. a **blocked pair cannot produce `mutual`**;
5. block ends the connection, closes the conversation and ends the match **atomically**;
6. blocked pairs disappear **bidirectionally**;
7. block and report **remain non-paywalled**;
8. safety logging **remains privacy-safe**;
9. the M8-D eligibility boundary **remains provider-independent**.

### Unblock — DECIDED: not in MVP

**A block remains final.** `app.unblock_user` is **not implemented**. If unblock is
introduced later it must **never automatically restore** the match, the connection, the
conversation, or discovery eligibility/history. The M8-A §5 item is closed on this decision.

### DEV residue — DECIDED

The existing DEV guard is **not weakened**. The four nonconforming synthetic accounts are
**recorded here for a later controlled DEV cleanup**, and **their deletion is not part of
M8-B**:

| What | When created | Why nonconforming |
|---|---|---|
| Two phone-only accounts, null email | 2026-11-04, 2026-11-11 | test-OTP probes; no address to be on `.invalid` |
| Two `@twinnin-dev.test` accounts | 2026-11-04, 2026-11-11 | sign-in probes on a non-reserved TLD |

Consequence, recorded so it is not rediscovered: `tests/hosted/e2e_game_session.sh` stays
unrunnable until that cleanup. Keep Talking is covered hosted by
`tests/hosted/connection_safety_e2e.py` and locally by `tests/sql/190_session_lifecycle.sql`.

### fr-CA — pending, and a gate rather than a blocker

The 29 new M8-A strings, and every string M8-B adds, remain **authored but pending human
review for tone** (rules 9, 39). This **does not block M8-B engineering** and **remains a
Quebec / public-readiness gate** (M11).

### M8-B — CHAT: AUTHORIZED

Persistent chat is authorized against the authoritative FDD/TDD/M8 scope: immutable scopes;
authoritative persistent messaging (sender from authenticated identity, active connection,
persistent conversation, both participants interaction-eligible, ordering, idempotent
send/retry, pagination/history, reconnect/resume, appropriate realtime delivery, no client
write bypass); **message bodies are never logged**; block prevents sending, receiving,
calling eligibility and future connection interaction immediately; historical conversation
handling follows the approved privacy/retention model with **no invented deletion
semantics**; rule 32's quiet non-game composition; the branded `mutual` outcome screen bound
to the **authoritative server state only**, with `You've been buzzed off.` **never** rendering
for a private Keep Talking non-mutual outcome and the negative test required; the full
error/offline/resume matrix; accessibility and localization.

**Not authorized: M8-C notifications, M8-D calling, M9.**

---

## CR-046 — Realtime PUSH delivery for chat (RAISED, NOT APPROVED, NOT IMPLEMENTED)

**Milestone** M8-B. **Status** raised at the M8-B checkpoint, 2026-11-14. **Blocks nothing**:
chat is complete and works without it.

### Problem

TDD lists realtime delivery for messages. M8-B delivers messages by **polling the domain
API** — the same pattern a game renderer uses to wait on a reveal (rule 79). A new message
appears within one poll interval rather than instantly.

Polling is correct and safe, and it is not a placeholder: the resume read is cursor-based, so
a client that was away fills every gap from the right end. What it is not is *instant*.

### Why push was not simply built

A realtime push transport is **a new client-facing access path**, and both ways of opening
one are reserved to an approved CR:

1. **Publish a table to Realtime.** Postgres-changes subscriptions apply RLS per subscriber.
   That would put a domain table on the client-facing surface, which **rule 73** forbids
   without a CR answering the six access-path questions — and `app.messages` is the single
   most private table in the product.
2. **Broadcast from the database** (`realtime.send()` plus a policy on `realtime.messages`).
   That authorizes the subscriber from **request identity**, which is exactly
   `app.request_user_id()` — **approved in direction and deliberately NOT built** under
   **rule 76**, to arrive "when a milestone actually requires the request-identity path,
   independently specified and tested".

Building either quietly, inside a chat milestone, is precisely the "side effect of how the
server talks to its database" that rule 73 names.

### Options

**(a) Keep polling. No change.** Instant delivery is not achieved. Zero new access path, zero
new attack surface, and the interval is tunable.

**(b) A content-free signal table in `public`.** The domain layer writes
`(conversation_id, recipient_id, message_id)` — **no body** — and the client subscribes under
RLS, then fetches the message itself through the domain API. Push latency with **no message
content on the client-facing surface**. Costs: a second write per message, and it still needs
request identity to resolve the subscriber, so rule 76's work is a prerequisite.

**(c) Publish `app.messages` to Realtime.** Simplest, and **not recommended**: it puts message
bodies on the client-facing surface and makes RLS the sole control over reading them, which is
what rules 42 and 73 exist to prevent.

### Recommendation

**(a) for now, (b) when latency is shown to matter** — and (b) only after `app.request_user_id()`
is specified and tested in its own right under rule 76. **(c) is rejected on the architecture.**

A **measurement** should decide it rather than an assumption: the poll interval is 4 s, and
whether that is felt as slow in a real conversation is a beta question (M11), not a design one.

**Affected if approved:** a new migration, a `public` table and its grants, the Realtime
publication, hosted verification of the subscription path, and `app.request_user_id()` first.

---

## M8-B APPROVED, M8-C AUTHORIZED — product owner, 2026-11-14

**M8-B — Chat: APPROVED.** The implementation and `Milestones/M8/M8B-Checkpoint.md` are
accepted. Thirteen properties are named as **preserved** and are now regression-protected:
one authoritative send-eligibility decision; live connection / block / eligibility checks;
privacy-preserving `unavailable` refusals; sequence-based ordering and cursors;
database-enforced idempotency; different-body / same-token rejection; a durable outbox across
failure, offline and auth refresh; no message-body logging; immutable conversation scopes;
persistent conversation context; a server-bound `You're both Twinnin!`; **no
`You've been buzzed off.` on a private Keep Talking outcome**; and safety-never-paywalled CI
enforcement.

### CR-046 — realtime: DECIDED, and carried forward

**`app.messages` is NOT to be exposed through the client-facing Data API** — option (c) is
rejected, as recommended. **`app.request_user_id()` is NOT to be built solely to obtain
realtime chat**, which closes option (b) for now.

**The 4-second polling path stands for MVP engineering**, and four things are to be
**measured** rather than assumed: perceived receive latency; request volume; battery and
network impact; foreground / background behaviour.

**CR-046 is carried as a REQUIRED chat-delivery decision before M11 / public beta.** If
polling proves inadequate, the return is a **server-mediated realtime/push design that
preserves rule 73** — never a direct exposure of a domain table.

### Blocked history — DECIDED

**A blocker may continue to access historical conversation content** for safety and evidence
purposes. This **reverses** the M8-B behaviour, where a blocked pair's history was served to
neither side; that behaviour was conservative, not approved, and the decision is now taken.

After a block, and unchanged:

* no sending; no new messages; no calls; **no interaction resurrection**;
* **no notification to either side about the blocker's history views**;
* **the blocked counterparty cannot infer whether history was viewed.**

**History is not deleted merely because a block occurred.** Retention and deletion remain
governed by the approved retention and privacy rules (`policy.retention`, rule 52).

### Plan a Date — DECIDED

**The action stays ABSENT until M9's date-plan domain exists.** No disabled control, no dead
control.

### M8-C — NOTIFICATIONS: AUTHORIZED

Authorized against the authoritative M8 / M0 requirements: a secure device-token lifecycle for
Android and future iOS; **privacy-minimized default payloads** carrying no intimate game
answers, chemistry information, report or block information, or other sensitive dating
content, with chat defaulting to copy of the form **"New message from [Name]"** rather than
the message body — **any future message-preview option requires its own explicit product and
privacy decision**; only the currently authorized notification classes, with **no
engagement, streak or gamification notifications invented**; delivery in the **recipient's**
local timezone with quiet hours, overnight ranges, DST, Canada/US differences, multiple
devices and travel all tested; **block and closed-connection suppression**, and never
notifying a user that they were blocked, who declined Keep Talking, or about private safety
actions; deep links that **re-check authorization on open**; the full failure matrix; and
**notification failure must never fail the underlying chat or connection transaction**.

**Not authorized: M8-D calling, M9.**

---

## M8-C ENGINEERING APPROVED, M8-D PROVIDER SELECTION AUTHORIZED — 2026-11-14

**M8-C — Notifications: ENGINEERING APPROVED.** Recorded status:

> **Engineering complete · production push integration pending FCM / C17 / DPA setup**

**Real push delivery is NOT claimed** and must not be until it is executed against the real
provider. Eleven properties are preserved and regression-protected: no message or content
payload on the notification table; exactly the approved classes; reviewed templates build the
text at dispatch; the recipient's timezone controls delivery; quiet hours use recipient-local
wall time; DST and travel behaviour; a notification failure never rolls back the underlying
message or connection action; block and closed-state suppression re-checked at delivery;
deep-link authorization re-checked when opened; token ownership, rotation and revocation; and
no notification for a block, a report or a private Keep Talking decline.

**Blocked history — symmetric archive access APPROVED.** After a connection ends or a block:
both participants retain historical **read-only** access; neither may send; the archive
exposes **no end reason**; there are **no read receipts or view telemetry** that could
disclose who opened it; no block notification; retention and deletion remain separate.

**Notification display name — APPROVED**, at the minimum required for "New message from
[Name]". C17 is updated to reflect the actual data flow to the push provider. **Never sent
through push:** a message body, a game answer, a chemistry result, a Keep Talking decision,
block or report data, or intimate preference content.

**FCM external gate — six steps, none to be bypassed.** (1) create and configure the
Firebase/FCM project; (2) record Google/FCM in C17; (3) review the applicable DPA,
subprocessor and data-routing terms; (4) configure credentials securely; (5) prove a real
Android push; (6) prove block, quiet-hours and privacy behaviour against the real provider.
**The stub must continue refusing production use.**

**Account-deletion E2E stays with the authoritative deletion milestone**; the current cascade
evidence is preserved.

### M8-D — CALLING PROVIDER SELECTION AUTHORIZED

**No SDK integration.** A provider decision table first, comparing LiveKit, Agora, Twilio and
any materially stronger justified candidate on fourteen named factors, with pricing at ~1k,
~10k and ~100k MAU. One recommendation and one fallback, with **verified vendor facts,
assumptions and items needing contractual/DPA confirmation kept separate**.

**The provider-independent eligibility boundary is preserved**: active connection + persistent
conversation + both users interaction-eligible. **No provider may decide application
eligibility.**

**Calling privacy assumptions**, against which provider behaviour must be flagged: no call
recording by default; no transcription by default; no biometric analysis; no call content
logging; a block immediately removes call eligibility; no calling before a persistent
connection; call tokens short-lived and server-minted.

**Prohibited until the provider-selection gate is approved:** creating accounts, purchasing
plans, adding SDKs, creating C17 entries, and beginning implementation. **M9 is not begun.**

---

## M8-D PROVIDER DECISION — LIVEKIT SELECTED, DEVELOPMENT INTEGRATION BUILT (2026-11-15)

**Product owner, 2026-11-15.** LiveKit approved as the primary voice/video provider.
Fallback **Daily**.

**Twilio is not selected, and the recorded reason is corrected.** It is active, supported
and open to new customers; the previously announced December 2026 Programmable Video EOL was
**reversed on 21 October 2024**. It loses for Twinnin on **Canadian media residency** (no
Canadian region at any price) and **Flutter/architecture fit** (no maintained first-party
Flutter SDK). The EOL argument is removed from the comparison and must not reappear.

### Residency terminology — BINDING

Never document LiveKit as "all data stays in Canada". Two separate things:

* **Realtime media and signalling** — production target: a Canada-pinned LiveKit region.
* **Project, session-analytics, observability and metadata** — separate residency controls.
  **US or EU only, immutable at project creation. Canadian storage is NOT established.**

Preserved as **five** C17 entries (X11a media · X11b signalling · X11c metadata/telemetry ·
X11d support · X11e subprocessors), because the five have five different answers.

### What was built

The call lifecycle in the domain layer (0053, amendments in 0054), six `calls-*` endpoints,
server-side short-lived token minting that runs **only after** `app.call_eligibility`
permits, per-call E2EE whose key the provider never receives, and the Flutter calling client
with the full state matrix. The existing eligibility boundary is unchanged: **active
connection + persistent conversation + both users interaction-eligible**, decided
server-side on every attempt. **No provider decides Twinnin eligibility**, and there is no
code path by which a provider response could make a call permitted.

Privacy defaults are enforced by the grant rather than by client behaviour: `roomRecord`,
`roomAdmin`, `roomCreate`, `ingressAdmin` and `canPublishData` all false, publishable
sources restricted to the call's medium, screen share never. `tests/ci/calling_privacy.sh`
fails the build if a recording, egress or transcription API appears anywhere.

**Evidence:** `Milestones/M8/M8D-Checkpoint.md`. 258 SQL assertions · 402 Flutter tests ·
39 edge-function tests · 128 hosted checks against a real SFU · a device run measured at the
SFU · four regression suites green · eight CI gates green.

### What is withheld, and stays withheld

* **No LiveKit account. No Scale tier purchased. No Canadian region pinning configured** —
  pinning is a Scale feature, and Scale was explicitly not to be purchased for development.
  Development ran against a **self-hosted LiveKit server** (Apache 2.0, the vendor's own
  image), so **no call data has reached LiveKit Cloud**.
* **The ten contractual questions are OPEN.** Five are not answered by any public document.
  **None may be reported as answered until written vendor evidence exists.**
* Before production calling: activate the required tier, enable Canadian region pinning,
  verify the actual project configuration, and re-run the residency and routing evidence.

**M9 is not begun.** Production provisioning, age-assurance vendor selection and biometric
integration remain prohibited.

---

## M8-D approved with one device item open, and M8 final status recorded (2026-11-15)

**Decision.** The LiveKit calling implementation and its evidence are **accepted**. M8-D
engineering is **PASS**. The named properties are preserved in full and are listed in the
tracker header and in `Milestones/M8/M8D-Checkpoint.md` §9; they are not re-litigated by
later work.

**M8 is NOT closed.** Recorded status: **M8-A PASS · M8-B PASS · M8-C engineering PASS /
real FCM pending · M8-D engineering PASS / two-client E2EE video pending.**

**Two evidence items gate closure.**

1. **Two-Twinnin-client E2EE video render.** Proof required in both directions:
   Twinnin A -> encrypted video -> SFU -> Twinnin B decrypts -> Twinnin B renders. A physical
   device plus the emulator, two physical devices, or two capable emulator hosts are all
   acceptable. **E2EE is never weakened to make the test easier.** The present blocker is the
   development host's memory, measured in §9 of the checkpoint, not the implementation.
2. **Real Android push**, through M8-C's existing six-step FCM / C17 / DPA gate. No message
   body and no intimate content in a payload.

**Operational.** The self-hosted DEV LiveKit container is stopped and removed when not
actively testing — done. **LiveKit Scale is not purchased.** The ten contractual and
production questions remain OPEN and **may not be inferred from self-hosted testing**.

**M9 is not begun** and does not begin until both items pass, unless a new explicit
governance exception is approved. The report at that point is the concise M8 final-exit delta
only: real FCM result, two-client E2EE video result, final communication E2E, final test
totals, unresolved production contractual gates, and M8 PASS or the remaining blocker.

---

## Two-Twinnin-client E2EE video render — PASSED (2026-11-15)

**The M8-D device item is closed.** **Twinnin A -> encrypted video -> SFU -> Twinnin B
decrypts -> Twinnin B renders**, and the reciprocal direction, on a physical Redmi Note 7
Pro paired with the Android emulator, two different synthetic DEV accounts, against the
self-hosted LiveKit server, **with E2EE enabled throughout. Nothing was disabled to make it
pass**, and nothing may be in any later re-proof: a run without the per-call key tests the
opposite of the claim.

**Why the SFU could not have answered this and was never asked to:** it cannot decrypt
either. The instrument is the pixels on the counterparty's screen, measured as sustained
change, with a paired control in which the other device's camera is turned off and the
picture must die. Every state with no decryptable video measured **exactly 0.00** motion,
and the control is simultaneously the causal proof, because the thing that changed was the
**other** device's camera.

Audio, mute (asked of B's own track by identity and kind), camera toggle in both directions,
a network interruption with recovery, and end call leaving `ended | completed | key cleared`
with the connection and persistent conversation intact, were all verified in the same
condition.

**Provenance is recorded per claim**, because not every claim comes from one run, and
**A's taps were human** — MIUI refuses input injection and view dumps on that handset even
with "USB debugging (Security settings)" on. A harness that silently fell back to
screenshots would have reported a human-driven run as an automated one.

**Seven harness defects were found and fixed**, each capable of producing a false result,
including a tap the platform refused that read as a success, an empty capture that read as a
perfect black frame, a muted-track count that depended on the other device, an unreachable
egress API that would have read as "nothing was recorded" (rule 74), and one assertion that
was literally `check(..., True)`. All are listed in
`Implementation/hosted-evidence/m8d-two-client/RESULTS.md`.

**M8 status: M8-A PASS · M8-B PASS · M8-C engineering PASS / real FCM pending · M8-D PASS.**
**M8 remains OPEN on the single remaining evidence item — real Android push**, behind the
existing six-step Firebase / FCM / C17 / DPA gate, which is not bypassed, not partially
credited, and not satisfied by the stub. **M9 is not begun.** LiveKit Scale is not
purchased, and the ten contractual questions remain OPEN and may not be inferred from
self-hosted testing.

---

## Real FCM push — PROVEN, keylessly (M8-C, 2026-11-15)

**Decision honoured: option B.** `iam.managed.disableServiceAccountKeyCreation` was **not**
disabled, **no service-account private key was created or downloaded**, billing was **not**
enabled and Cloud Run was **not** deployed. The sender authenticates by impersonating the
existing `twinnin-fcm-sender` (role `roles/cloudmessaging.admin` only) for a token that
expires in about an hour. Two IAM additions were made, both named in the approved setup
list: the **IAM Service Account Credentials API** enabled, and **Service Account Token
Creator** granted to the product owner's user **on that one service account**, not
project-wide.

**Result: 33 checks on a physical Redmi Note 7 Pro and 33 on an Android 16 emulator, zero
failures.** Delivery is evidenced by **FCM's own message ids** and by the posted notification
read back out of `dumpsys notification` — never by a database row marked `delivered`.

Proven on both: token registration · FCM acceptance · arrival backgrounded · the approved
title `New message from {name}` with no body and a planted marker absent · idempotent
re-dispatch · deep link opening and routing · a foreground message arriving and posting **no**
banner · arrival after process death · quiet hours deferring **in the recipient's stored
timezone** · release after the window · revoked device refused · re-registration restoring
delivery · block suppression · stale deep link refused at the server. The emulator
additionally exercised the **Android 13+ `POST_NOTIFICATIONS` runtime grant**, which the
Android 10 handset cannot.

**Every negative is paired with a positive** (rule 74): each suppression is followed by
lifting the condition and proving the same path still delivers.

### Findings that change how this must be tested

1. **FCM accepting a message is not delivery.** `register()` / `onRegistered` return a
   Firebase Installation ID; FCM **accepted** sends to it and returned real message ids, and
   **nothing ever arrived**. The registration-token path delivers. A gate that treats a
   provider 200 as arrival can be satisfied by a path that delivers nothing.
2. **A force-stopped app receives no broadcasts on any Android.** `am kill` is the condition
   a cold-delivery test claims to reproduce; the precondition is now asserted.
3. **Quiet hours DEFER rather than drop** — `deliver_after` moves to the end of the window.
   An earlier statement in this project's record said otherwise and is corrected.
4. **The installation-id manifest flag is a mode switch**, not an opt-in, and the C17 claim
   that declining it meant no Google-held identifier was wrong: an FCM token is itself a
   device identifier. Corrected in X5a.

### Carried as a production-readiness dependency, not an engineering gap

**The hosted sender runtime.** Supabase Edge Functions have no Google-attested identity, so
no keyless path exists from them; the proof ran the deployed sender code **locally** against
the hosted database and real devices. **Local execution is not hosted execution** (rule 60).
The production target is a keyless **Cloud Run sender in `northamerica-northeast1`** running
as `twinnin-fcm-sender`, approved in direction only and awaiting billing and infrastructure
approval. C17 X5 also still needs the Google DPA confirmed for this account and the
subprocessor list recorded; **FCM has no region selection**, which is a fact to record rather
than a setting to configure.

**M8 is at its final approval gate. M9 is not begun.**

---

## M8 — APPROVED / COMPLETE / BASELINE FROZEN (2026-11-15)

**M8-A PASS · M8-B PASS · M8-C PASS · M8-D PASS.** Accepted totals: SQL 258 · Flutter 412 ·
Deno 39 · hosted calling 128 · real FCM 33/33 per device · CI gates PASS.

**M8-C evidence boundary, quoted in full or not at all:** *FCM application / provider
behaviour — REAL DEV PROOF. Production hosted sender runtime — PENDING.*

**M8-D preserved properties:** E2EE · short-lived room-scoped tokens · server-authoritative
call eligibility · recording OFF · transcription OFF · no call-content logging · a block
removing call eligibility · a call ending without destroying the connection or the chat.

**Production dependencies carried, never weakened:** the production keyless FCM sender
runtime · Google/FCM DPA and C17 production requirements · LiveKit's ten contractual
questions · production LiveKit tier and Canadian region pinning · the Supabase DPA ·
outstanding human-reviewed fr-CA. **LiveKit Scale is not purchased and production Cloud Run
is not deployed merely because M8 closed.**

**M9 is the active milestone; implementation waits on an approved scope check.**

---

## M9-A — core Date Planning: IMPLEMENTED, at the checkpoint (2026-11-15)

**Built:** plan / options / independent votes / **server-computed confirmation** / cancel,
drinking-age gating by the **venue's** jurisdiction applied to **both** participants, the
cross-border notice, the DEV venue fixtures, five endpoints, three surfaces, and the
previously absent **"Plan a date"** row on the connection.

**Evidence:** SQL 269 assertions over 59 migrations · hosted two-user E2E **49 checks, 0
failures** through the deployed endpoints · Flutter 431 · Deno 39 · all CI gates.
Detail: `Milestones/M9/M9A-Checkpoint.md`.

**Decisions honoured:** no Google Places account, key or dependency (D-M9-01); versioned
append-only `policy.drinking_age` with the applied version retained per option and
re-evaluation at confirmation (D-M9-02); **no M9-C safety work begun** (D-M9-03).

### Raised for decision

1. **`custom` cannot be gated.** A free-text date type is not classifiable server-side, so a
   person can describe a bar as "custom" and escape the drinking-age gate. A real limitation
   of the approved type list, raised rather than patched silently.
2. **150 English strings project-wide have no French**, found by a new locale test. **Not
   introduced by M9-A**, whose own copy is complete in both, and **not fixed here** —
   translating 150 strings without review is machine translation (rule 9). The test is a
   ratchet: the backlog may shrink, never grow.
3. **No legally verified drinking-age values exist.** All 64 live rows are `dev_fixture`;
   the Canadian values rest on secondary sources and the thirteen provincial and territorial
   statutes are uncited. **Required before production**, and `policy.drinking_age_verified()`
   answers it mechanically rather than by comment.
4. **The emphasised option has no media band** (M3 §2.6) because that needs venue
   photography, which arrives with M9-B.

**M9-B and M9-C are not begun. M10 is not begun.**

---

## M9-A — the `custom` drinking-age bypass: FIXED (2026-11-15)

**Date type and alcohol classification are now separate concerns.** `app.classify_alcohol`
decides from **three inputs, strictest wins**: the **type** (`drinks` restricted by
definition, undisableable), the **venue** where the server knows it serves alcohol, and one
**structured declaration** for `custom` only. **No keyword matching, no classifier, and the
free-text note is never read.** An undeclared `custom` option is **refused**. A client
declaration may only **raise** the classification. **Confirmation re-classifies**, so venue
data arriving in M9-B stops a plan confirming rather than being ignored.

**Schema:** `app.venues.alcohol_service` (`serves` | `none` | `unknown`) ·
`app.date_type_traits.requires_declaration` · `app.date_plan_options.alcohol_declared` /
`alcohol_involved` / `alcohol_source` (`venue` | `date_type` | `declared` | `none`).

**UX wording:** *"Will this involve alcohol? — Buying or drinking alcohol at the venue.
Local law sets a minimum age for that, and it applies to both of you."* and, where the venue
decides, *"This venue serves alcohol, so the local minimum age applies."* The wording is the
scope of the rule and no wider: buying or drinking, not being somewhere licensed, and it
never says which participant is affected.

**A narrowing found by two existing assertions:** the first fix let a known-serving venue
force the classification for any type, so **a coffee at a bar was gated** — broader than the
law, which restricts buying alcohol rather than presence. The venue override now applies only
where a declaration is the basis.

**Evidence:** SQL §L (14) and §M (4) · hosted §8b (16) · Flutter (3). Totals now **SQL 271 ·
hosted dates 65 · Flutter 434 · Deno 39 · all CI gates**. Regressions unchanged: chat 123,
notifications 96, M8-A 67, M7 90.

**A false pass was caught on the way:** "an undeclared custom option is refused" initially
passed because the plan had been confirmed by the previous section, not because of the rule.
The paired positive controls failing around it is what exposed it (rule 74).

**No `DESTRUCTIVE-APPROVALS.md` entry was written** for retiring the superseded
`add_date_option` signature: that ledger records authorized removal of data-bearing schema,
and recording an authorization nobody gave would make it worthless.

---

## M9-A — APPROVED / COMPLETE / BASELINE FROZEN (2026-11-15)

Evidence accepted: SQL 271 over 62 migrations · hosted 65 · Flutter 434 · Deno 39 · all CI
gates · regressions chat 123, notifications 96, M8-A 67, M7 90.

**Preserved:** the separation of date type from alcohol classification and all seven of its
authoritative behaviours; the **narrower scope** — the policy represents buying or drinking
alcohol, not presence at a venue that serves it; the approved declaration copy; and the rule
that a refusal never discloses which participant caused it.

**Carried:** all drinking-age rows remain DEV fixtures with `policy.drinking_age_verified()`
authoritative, and primary-source legal verification is a production/jurisdiction-readiness
dependency · the fr-CA ratchet, never closed by machine translation · **M3 §2.6's
emphasised-option media band, which M9-B cannot close without explicitly revisiting.**

**M9-B is AUTHORIZED**: venue discovery, booking-state abstraction, external deep links.
DEV venue data initially; **no Google Places credentials before the provider gate**.
M9-C and M10 are not begun.

---

## M9-B — venue discovery, booking state and external links: IMPLEMENTED (2026-11-16)

**Evidence:** SQL 278 over 66 migrations · hosted 32 · Flutter 450 · Deno 39 · all CI gates.
`Milestones/M9/M9B-Checkpoint.md`.

**Search takes a user-chosen AREA and never a location** — proven at the gateway by a
request carrying coordinates returning exactly what the area alone returns. No coordinate
column exists on areas or venues, and no table exists in which a search could be recorded;
both are asserted by pattern.

**Booking state is separate from plan state by construction:** its own table, no booking
column on the plan, and `confirmed` requires a provider reference enforced by a constraint —
refused through the function, on a blank reference, and by direct UPDATE, with a paired
positive proving the state is reachable at all. **`confirmed` is unreachable today** with no
partner contracts, and the surface says *"Not booked — walk in."*

**Every external URL is validated before launch**: https only, no credentials in the
authority, every other scheme refused. The host is named before leaving, and a link that
cannot be opened says so.

**M3 §2.6 revisited and deferred with its dependency recorded.** `photo_ref` holds a
provider reference rather than bytes; no placeholder photography was invented. The media
band is blocked on the Places **attribution** question.

### Raised for decision

1. **The Google Places provider gate** — `Milestones/M9/M9B-Places-Provider-Gate.md`.
   Nothing created: no project, no key, no dependency, no C17 entry.
2. **Provider rows may not store display fields.** Only the place ID is exempt from Google's
   caching limits. DEV fixtures storing names and hours are fine; provider-sourced rows must
   store `venue_ref` + jurisdiction + currency only. **Not built**, and the largest piece of
   work the gate unlocks.
3. **Places attribution is unknown.** Google's policy could not be read; it governs how
   photos may be displayed at all, so it blocks the media band. **Recorded as unanswered
   rather than guessed.**

**M9-C and M10 are not begun.**

---

## M9-B — Google Places (New) activated on DEV: FINAL CHECKPOINT (2026-11-17)

Activated under the M9-B authorization after gcloud re-authentication; account
`admin@rayztrixone.io` and project `twinnin-513703` verified before any change. Key
`twinnin-dev-places-server` restricted to `places.googleapis.com`, piped into the Supabase
secret store without being printed. `apikeys.googleapis.com` enabled for key management;
nothing else. Migrations **0067** (provider rows hold a place ID and our own determinations;
display fields refused by constraint) and **0068** (classification from all `types`).

### Defects found and fixed forward

1. **Classification from `primaryType` missed a bar** — the M9-A custom bypass reopened
   through provider data. Fixed in 0068.
2. **`dates-view` dropped `venue_source`** — Google options rendered nameless. *(device)*
3. **The production date flow had no link launcher** — no external link ever opened in the
   real app; the 2026-11-16 interim's deep-link claim rested on tests alone. *(device)*
4. **Link failure was silent on the options surface.** *(device)*
5. **A venue chosen on the picker was silently dropped** — pre-existing since M9-A. *(device)*

### Raised for decision (production)

1. **C17 X12b** — device photo fetch discloses the user's IP to Google; proxy or accept.
2. **Attribution** — text "Google Maps" under the space-limited allowance, or the logo.
3. **Derived alcohol classification** stored from Google types — a reading of terms that
   could not be read.
4. **Bearer-key risk** — Supabase has no static egress; a Montréal Cloud Run proxy with
   keyless identity is the upgrade path (Places accepts OAuth, observed).

**M9-C and M10 are not begun.**

---

## M9-B.1 — Google Places production hardening (2026-11-18)

Migration **0069**: jurisdiction and currency from the Twinnin AREA; Google address and types
transient; deferred commit guard on Google venue rows; confirmation floor for venue-established
restrictions; `record_provider_venue` dropped (no data; 0061's reasoning). A NY place ID
proposed under the Toronto area is refused. Attribution moved above results; area and kind
marked. **Accessibility defect found and fixed:** `ChoiceRow` and `Pill` exposed their label
twice to screen readers. Corrected cost model (photos were over-counted). Production credential
design: separate project, keyless Cloud Run service identity, three-operation gateway —
documented, not built. Approved decisions recorded as CLAUDE.md rule 82. **M9-C not begun.**

---

## M9-C — calendar, trusted-contact share, safety check-in, feedback (2026-11-18)

No CR raised: implemented within the approved scope (D-M9-03 Option B). Migrations **0070**
(five date notification classes) and **0071** (schedule settings, templates, check-ins,
contact templates, feedback). Two spec conflicts resolved by keeping the safer frozen rule —
quiet hours hold the check-in **reminder** but never the **escalation**; and with no approved
channel to a non-user contact, the DEV outbox **throws in production**, so escalation fails
closed until a provider is chosen and entered in C17. Frozen class-set assertions in 280 and
the hosted notifications suite re-pinned with reasons (rule 58). Evidence:
`Milestones/M9/M9C-Checkpoint.md`. **M10 not begun.**

---

## M9-C approval and follow-up (2026-11-18)

M9-C **PASS / FROZEN**. Migration **0072**: check-in form values served from the policy rows
(`app.checkin_settings()`), removing the client's compiled-in copy. Twilio SMS + SendGrid
evaluated (`M9/M9C-Contact-Provider-Evaluation.md`) — **not integrated**; blocking questions
are third-party recipient consent, the DPA, and Law 25/C17. **M0 C10 (per-jurisdiction safety
resources) found unbuilt** while freezing M9 — raised for decision, not moved. M10: scope check
only (`M10/M10-Scope-Check.md`).

---

## M9-D — safety resources and trusted-contact confirmation (2026-11-18)

Product owner verdict CHANGES: build M0 C10 now (not moved to M10); a trusted contact must
confirm once before any alert. Migrations **0073** (versioned, append-only
`policy.safety_resources`; four cited national rows, all `cited_unverified`) and **0074**
(`app.trusted_contacts`; request → one-time link → agree/decline/withdraw; alerts only to
confirmed contacts; details deleted on decline/withdrawal/expiry; audited). Dependency added:
`shared_preferences` (offline resources, M1 SF-06/07). No new subprocessor. M9 exit gate rerun
clean — `Milestones/M9/M9D-Checkpoint.md`. M10 scope approved; implementation not started.

---

## M9 final PASS (2026-11-18)

M9 **PASS / COMPLETE / FROZEN**. Safety-resource verification owned by Trust & Safety /
Compliance (Canada ON → QC → BC → AB → rest; then US by launch priority); rows stay
`cited_unverified` until then. Contact request expiry 7 days and 3/day accepted as policy rows.
Production dependencies carried; they do not reopen M9. **M10 active: M10-A entitlement
foundations only.**

---

## M10-A — entitlement foundations (2026-11-18)

No CR: within the approved M10 scope. Migration **0075**. Protected capabilities enforced by
trigger; entitlement catalogue empty; `store` grants locked by constraint until the storefront
gate. `Milestones/M10/M10A-Checkpoint.md`. M10-B/C/D not started.

---

## M10-B — moderation review and internal admin tool (2026-11-18)

M10-A approved and frozen. Migration **0076** (operators, role permissions, report reviews,
audited reads/decisions/reopen). Separate internal web tool; nothing privileged in the consumer
app (tested). **No enforcement built:** restricting an account would change `app.is_interactive()`,
frozen by rule 63 — a CR is needed and is put to the product owner. `Milestones/M10/M10B-Checkpoint.md`.

---

## M10-B approval (2026-11-18)

M10-B **PASS / FROZEN**. Operator/consumer separation and server-authoritative role permissions
preserved. Decision 2 = **(a)**: enforcement is a separate account-restriction gate — CR-047.
Production admin hosting + operator SSO and C16 moderation retention carried as
production-readiness gates. **M10-C begun; M10-D not started.**

---

## CR-047 — Account restriction: a separate enforcement gate beside eligibility (RAISED, NOT APPROVED, NOT IMPLEMENTED)

**Raised:** 2026-11-18, at the product owner's instruction (M10-B verdict, decision 2 = A).
**Status: RAISED — the capability matrix below must be approved before any implementation.**

### Problem

A moderation review (M10-B) records an outcome and changes nothing about the reported account.
Restricting an account cannot go into `app.is_interactive()`: rule 63 makes it read **age
eligibility and nothing else**, and overloading it would make "not eligible" and "restricted"
indistinguishable — wrong for the person (different copy, different appeal, different expiry),
wrong for the audit trail, and a regression of a frozen rule.

### Proposed change

1. **A separate state, never a rewrite of `is_interactive()`.** `app.account_restrictions`:
   `user_id`, `kind` (`temporary_restriction` · `suspension` · `permanent`), a fixed
   **user-facing category** (closed enum, approved copy per category and locale), an **internal
   rationale** (operator-only — never shown, logged or put in an audit row), `effective_from`,
   `expires_at` (**required** for `temporary_restriction` and `suspension`, **null** only for
   `permanent`), `lifted_at` + `lift_reason`, the applying operator, and the report review(s)
   it rests on. Append-only apart from lifting; a change is a new row.
2. **One resolver, checked beside eligibility — never inside it.**
   `app.account_restricted(user, capability) → (restricted, kind, until)` is evaluated **at
   every service boundary on every call** (no cache), so a restriction takes effect on the
   person's next request. Every domain function that serves a restricted capability calls it
   alongside `is_interactive()`; multi-party paths (discovery, Game Now, invitations) also
   exclude a restricted **counterparty**.
3. **The capability matrix is policy data** (`policy.restriction_capabilities`, kind ×
   capability), and a trigger refuses any row naming a protected capability — the M10-A
   `never_gated` mechanism reused, so enforcement cannot take away what a paywall cannot.
4. **Audited in the same transaction** (rule 44): `moderation.restriction_applied`,
   `moderation.restriction_lifted` — sensitive types that require an operator reason.
5. **Permissions:** `temporary_restriction` — moderator; `suspension`, `permanent` and any
   lift — safety lead.
6. **Immediate effect on live state:** applying `suspension`/`permanent` ends any live call
   (end reason `ended_by_system`, no counterparty attribution), and closes active game
   sessions as `abandoned` through the existing 0028 path. Connections, chat history and date
   plans are **not destroyed** (they belong to the other person too).

### Proposed capability matrix (for approval — ✔ allowed · ✘ restricted)

| Capability | temporary_restriction | suspension | permanent |
|---|---|---|---|
| Discoverable to others / see the feed | ✘ | ✘ | ✘ |
| Like, match, Game Now, new game invitation | ✘ | ✘ | ✘ |
| Continue an already-open game session | ✘ | ✘ | ✘ |
| Message an existing connection | ✔ | ✘ | ✘ |
| Start / accept a call | ✘ | ✘ | ✘ |
| Propose / vote on a date plan | ✘ | ✘ | ✘ |
| Edit profile / photos | ✔ (re-reviewable) | ✘ | ✘ |
| **Block, report** | ✔ protected | ✔ protected | ✔ protected |
| **Safety resources, check-in, trusted-contact share** | ✔ protected | ✔ protected | ✔ protected |
| **Sign in, see the restriction notice, appeal** | ✔ protected | ✔ protected | ✔ protected |
| **Data rights: access, correction, deletion, consent withdrawal** | ✔ protected | ✔ protected | ✔ protected |

Protected rows are the M10-A `never_gated` set plus the notice/appeal path; rule 57 (consent
withdrawal never blocked) applies unchanged.

### What the restricted person sees, and what others see

- **The person:** one approved, bilingual notice per kind × category, with the end date where
  there is one and the appeal route. **Never** the internal rationale, the moderator, the
  reporter, the number of reports, or the report narrative.
- **A connection / counterparty:** the restricted person becomes unavailable **exactly as an
  account that is no longer interactive does today** — no "suspended" label, nothing that
  would let the reporter's identity or the outcome be inferred.
- **The reporter:** no outcome is disclosed to the reporter at MVP (avoids retaliation
  inference); a future "we took action" acknowledgement is a separate decision.

### Affected sections

FDD 5.13 / TDD 13 (risk signals may restrict discovery, messaging, calling); rule 63 is
**not** amended — the new gate sits beside it; rule 44 (two new audited events); M10-A
protected capabilities (reused); the consumer surfaces that must render the notice (M1 SF
family, new copy — fr-CA by human review, rule 9).

### Decisions requested

1. Approve the matrix as drafted (in particular: messaging stays open under a temporary
   restriction; profile editing stays open)?
2. Appeal route at MVP: in-app request to the support queue (M10-D), or email only?
3. Reporter acknowledgement at MVP: none (recommended), or a neutral "we reviewed your report"?
4. Does `permanent` attempt to prevent re-registration? **Recommended: no at MVP** — any
   durable identifier for that purpose is new personal-data processing needing its own
   privacy assessment (and no biometric, rule 65).

### Milestone impact

Implementable as an M10 sub-phase after approval (estimate 3–5 days incl. hosted proof and
bilingual copy). Not started; M10-C proceeds independently.

---

## M10-C — analytics and experiment flags (2026-11-18)

No CR: within the approved M10 scope (§2 M10-C). Migrations **0077** (operator role
`product_lead`) and **0078** (metric catalogue; `record_metric` refuses unknown and derived
metrics — same signature; derived core-flow metrics for closed days; small-cell suppression;
versioned append-only flags; deterministic assignment stored nowhere). **No subprocessor, SDK or
paid service** — no C17 entry. New CI gate `flags_never_decide.sh`. `Milestones/M10/M10C-Checkpoint.md`.
CR-047 raised separately; M10-D not started.

---

## M10-C approval (2026-11-18)

M10-C **PASS / FROZEN**. Small-cell minimum **5** accepted provisionally (review 2027-05-18), with
a condition: **suppressed cells must not be recoverable through totals or overlapping filters** —
met by **0079** (closed ISO-week cells only, each suppressed independently, no totals of any kind;
flag populations rounded to a multiple of the minimum and suppressed all-or-nothing). DEV harness
saturation recorded as a **test-environment defect** and repaired by fixture isolation in
`new_user_match_e2e.py`; the 20-candidate feed limit is unchanged. **M10-D begun.**

---

### CR-047 — revision 2: decisions recorded; precise matrix and incoming-message behaviour PROPOSED (2026-11-18)

**Status: APPROVED IN PRINCIPLE — STILL NOT IMPLEMENTED.** Implementation waits for approval of
the precise matrix and the incoming-message behaviour below (product owner, CHANGES 1).

**Decisions recorded (product owner, 2026-11-18):**
1. **Appeal:** in-app, including for suspended users; **independently reviewable by an authorized
   safety lead**.
2. **Reporter acknowledgement:** a neutral "your report was received" — no outcome, no account
   detail.
3. **Re-registration:** a permanently restricted person must not evade enforcement with a new
   account — by **privacy-preserving controls; no biometric identification, no device
   fingerprinting**.
4. **Temporary restriction messaging:** new outgoing messages and calls disabled; historical
   read-only access and essential safety/data-rights functions preserved; incoming behaviour to
   be defined before implementation.

**Precise capability matrix — PROPOSED (✔ allowed · ✘ refused · RO read-only)**

| # | Capability (server check) | temporary_restriction | suspension | permanent |
|---|---|---|---|---|
| 1 | Appear in anyone's discovery feed | ✘ | ✘ | ✘ |
| 2 | Read own discovery feed; like / pass | ✘ | ✘ | ✘ |
| 3 | Game Now; send or accept a game invitation | ✘ | ✘ | ✘ |
| 4 | Continue an open game session (closed as `abandoned` via 0028 on apply) | ✘ | ✘ | ✘ |
| 5 | Send a message | ✘ | ✘ | ✘ |
| 6 | Read existing conversations and connections | RO | RO | RO |
| 7 | Start / accept a call (a live call ends on apply) | ✘ | ✘ | ✘ |
| 8 | Propose, vote on or confirm a date plan; read existing plans | RO | RO | RO |
| 9 | Edit profile and photos | ✘ | ✘ | ✘ |
| 10 | Block, report — **protected** | ✔ | ✔ | ✔ |
| 11 | Safety resources, check-in, trusted-contact share — **protected** | ✔ | ✔ | ✔ |
| 12 | Sign in, see the SF-09 notice, open and follow an appeal — **protected** | ✔ | ✔ | ✔ |
| 13 | Data rights: access, correction, export, deletion, consent withdrawal (rule 57) — **protected** | ✔ | ✔ | ✔ |
| 14 | Help & support (AC-13, M10-D) — **protected** | ✔ | ✔ | ✔ |

Differences between the kinds are **duration and appeal**, not capability: temporary and suspension
**require** `expires_at` (suspension is reserved for a safety lead and a longer maximum, both policy
rows), permanent has none. Row 9 is ✘ in all three (revision 1 allowed editing under a temporary
restriction; decision 4's "disable outgoing" reads most naturally as freezing what others see).

**Incoming-message behaviour — PROPOSED (recommendation A):**
- **A (recommended):** while a person is restricted, **every conversation with them is read-only for
  BOTH sides.** The counterparty sees the **same neutral "unavailable" state** already shown when an
  account is no longer interactive — no restriction label, nothing that reveals a report, a reporter
  or an outcome. No new message, call ring or date vote reaches the restricted person. On lift, the
  conversation reopens; nothing sent during the restriction is queued or delivered later.
- B (not recommended): the counterparty may keep sending and the restricted person reads but cannot
  reply — invites one-sided pressure on someone who cannot answer, and the unanswered sender would
  see a behaviour difference that leaks the restriction.

**Re-registration control — PROPOSED:** on a `permanent` restriction, store a **keyed HMAC**
(server-held secret, per environment) of the account's normalized sign-in email (and verified phone,
if one is ever held) in a separate enforcement table — **never the raw value, never device, IP,
biometric or document data**. Account provisioning compares the HMAC of the new sign-in identity; a
match is not silently refused — it lands on SF-09 with the appeal route. Limits stated plainly: a
different email is not caught; this deters, it does not guarantee. The retained HMAC needs its own
**retention row (C16) and privacy assessment (Law 25 / PIPEDA)** before activation, because it
survives the account's deletion.

**Appeal — PROPOSED mechanics:** an appeal is an M10-D support case of a dedicated category, routed
only to safety leads, and **the reviewer may not be the operator who applied the restriction**
(enforced in the database, as M10-B enforces roles). Outcome: uphold, shorten, or lift — audited.

**Decisions requested:** (1) approve the 14-row matrix; (2) incoming behaviour A or B; (3) approve
the HMAC re-registration control subject to its C16 row and privacy assessment.

---

## M10-D — support tooling and escalation runbooks (2026-11-18)

No CR: within the approved M10 scope (§2 M10-D) and the product owner's M10-C verdict. Migrations
**0079** (M10-C condition: fixed ISO-week analytics cells, no totals; rounded, all-or-nothing flag
population), **0080** (operator role `support_agent`) and **0081** (support cases, validated
lifecycle, protected `account.support`, privacy-safe diagnostics, case safety resources). Consumer
AC-13 Help & support. **No vendor — no C17 entry.** Harness: discovery visibility premise
established by isolation (feed limit unchanged). `Milestones/M10/M10D-Checkpoint.md`,
`M10D-Support-Runbooks.md`. CR-047 unchanged (revision 2 awaiting approval). **M11 not started.**

---

## M10-D approval (2026-11-18)

M10-D **PASS / FROZEN**, runbooks included. First-response targets accepted **provisionally as
internal targets, not guaranteed response times** (safety 4 h · access 24 h · data rights 72 h ·
technical 72 h · other 120 h). Privacy officer, legal contact and on-call safety lead **stay OPEN
until assigned**. M10 exit gate run — `Milestones/M10/M10-Exit-Report.md`.

---

## CR-048 — `support.reply` notification class (APPROVED NARROWLY, IMPLEMENTED ON DEV)

**Raised and approved:** 2026-11-18 (product owner, M10-D verdict decision 3).
**Problem:** a person learns of a support reply only by opening Help.
**Change:** one new class in the frozen M8-C set — `support.reply` (0082) — enqueued **only** when
an operator sends a reply to the person (0083), never for a note, assignment, escalation,
de-escalation or resolution. **Content-free:** the fixed title "Twinnin support replied" / "Le
soutien Twinnin vous a répondu" and "Open Help & support to read it."; no case text, category,
escalation status, operator or case id; the payload is the class alone. **Authorization re-checked
on opening:** a tap opens the app; Help reads through `support-cases`, which accepts only the
verified caller. Existing suppression unchanged (push off, quiet hours defer, not-interactive
accounts not notified — they still see the reply in Help).
**Affected:** M8-C class set (SQL 280 and hosted notifications re-pinned with dated amendment
notes, rule 58); SQL 390 G1–G5; hosted support +2 checks. fr-CA template pending human review.

---

### CR-047 — revision 3: DECIDED (2026-11-18)

**Status: APPROVED — NOT IMPLEMENTED.**
- **Approved:** the 14-row matrix; incoming behaviour **A** — under a restriction, the
  conversation is read-only for **both** participants with neutral "unavailable" messaging;
  historical access preserved under existing retention rules. In-app appeal reviewed by a safety
  lead who did not decide; neutral reporter acknowledgement.
- **Conditionally approved, IMPLEMENTATION PROHIBITED:** the HMAC re-registration control, until
  C16 retention and a privacy assessment are approved. It must never be used to infer identity
  across unrelated accounts without an approved retention/legal basis.
- **Not built:** nothing of CR-047 exists in code. Its scheduling (before M10 final exit, or later)
  is put to the product owner in the M10 exit brief.

---

## M10 final approval (2026-11-18)

M10 **PASS / FROZEN (DEV scope)**. **CR-047 enforcement re-classified as a MANDATORY PRE-BETA SAFETY
GATE**, scheduled in M11; HMAC re-registration still prohibited until C16 + privacy assessment.
Pricing/packaging/storefront stays unimplemented pending a separate product decision. DEV cleanup of
four synthetic accounts authorized and performed (identities, preconditions and results in
`M10/M10-Exit-Report.md` §5; audit ledger unchanged; the test guard unchanged). Hosted game-session
suite rerun: **16 PASS · 1 FAIL** after a harness pagination fix — a test-isolation defect, carried.
**M11: scope check only** — `M11/M11-Scope-Check.md`.

---

## M11 scope approval (2026-11-18)

Phases A–G approved, **A first**. Free closed beta (no subscriptions or purchases; entitlement
infrastructure kept, purchasing and paywalls disabled). ON first, QC second — **review candidates,
not approved launch jurisdictions**. Mac + Apple Developer Program needed; purchase deferred to the
iOS build-readiness checkpoint. Governance roles approved, **individuals unassigned**.
Decisions recorded in `M11/M11-Scope-Check.md`.

---

## CR-047 — IMPLEMENTED ON DEV as M11-A (2026-11-18)

Migrations **0084** (enum values) and **0085** (enforcement). Built exactly as revision 3 approved;
**HMAC re-registration NOT built.** One design correction during implementation: restriction
capabilities are a **separate enforcement catalogue**, because putting them in the M10-A entitlement
catalogue would have made them sellable (caught by SQL 360 B3). One frozen assertion re-pinned with a
dated note (370 A2 / hosted admin: moderators gain `enforcement.read` and `enforcement.apply_temporary`).
Raised for decision: disclosure parity of a listed-but-unavailable counterparty
(`M11/M11A-Checkpoint.md` §4.1). Evidence: `M11/M11A-Checkpoint.md`.

---

## CR-049 — A closed-beta environment (DRAFT, 2026-11-18)

**DRAFTED ONLY — NOT APPROVED, NOT ACTIVATED.** `M11/CR-049-Beta-Environment-DRAFT.md`: a separate
`ca-central-1` project, data isolation, access control, C16-driven deletion, incident response,
7-day PITR and per-jurisdiction rollback, behind preconditions P1–P9 (CR-047 live, C16, privacy
assessment incl. Law 25 PIA, L1, data rights, DPAs/C17, fr-CA review, staffed safety coverage,
operator SSO). Drafting authorizes no real-user data.

---

## M11-A approval (2026-11-18)

M11-A **PASS / FROZEN**. Decisions recorded once (no duplicate CRs): disclosure parity → **CR-050**
below; SF-09 shown automatically on an `account_restricted` refusal, never over Help, appeals, safety
resources or data rights (a client follow-up inside CR-047's approved scope, not a new CR); admin
browser verification required. CR-049 remains draft-only. **M11-F begun** with the hosted game-suite
isolation fix.

---

## CR-050 — Disclosure parity of restricted and ineligible counterparties (APPROVED, IMPLEMENTED ON DEV)

**Approved:** 2026-11-18 (M11-A decision 2, option b). **Problem:** under CR-047 behaviour A a
restricted counterparty stayed listed read-only while an ineligible one vanished — "listed but
unavailable" became a state only a restriction produced, so a reporter could infer an outcome.
**Change (migration 0086):** `list_connections` keeps an ineligible counterparty listed read-only
(history kept); `date_plan_access` no longer depends on the counterparty's eligibility; `list_matches`
hides a restricted counterparty as it already hid an ineligible one. A blocked pair and a deleted
account still disappear. **Affected:** M8-A connection reads (an ineligible connection no longer
vanishes — frozen behaviour changed by this approved CR). Rule 63 untouched (the actor's own
eligibility still gates everything). **Evidence:** SQL 400 P0–P6; hosted `restriction_e2e` (3 parity
checks). `M11/M11F-Checkpoint.md`.

---

## M11-F security checkpoint approval (2026-11-18)

Automated security checkpoint **PASS** — **not** security clearance for beta; F1–F5 stay open until
remediated and verified. Decisions, recorded once: (1) findings accepted into remediation; (2) F1 +
F2 → **one** CR, CR-051 below; (3) F3 → a report requires a valid interaction context, and an
authorized report gets the same neutral acknowledgement whatever the target's current availability
(folded into CR-051 — same endpoint, same migration, no separate CR); (4) F4 + F5 fixed now as
hardening inside approved behaviour (no CR: no authorization semantics change); (5) independent
penetration-test vendor **selection** begins now (C17 assessment first; no external testing or data
access without approval); the test runs after the Medium findings are fixed and load/latency testing
is complete. 92 automated probes are never described as a penetration test.

---

## CR-051 — Request throttling, report deduplication and report context (APPROVED, IMPLEMENTED ON DEV, 2026-11-18)

**Implemented:** migration 0087; evidence SQL 410 (41 checks), hosted `security_probe_e2e` 112/0, full
hosted regression — `M11/M11F-Security-Plan.md` §7. F4/F5 hardening shipped alongside (no CR).

**Problem.** M11-F automated security findings: **F1** (Medium) no general request throttling —
`chat-send`, `safety-report`, `discovery-feed` accepted 30/30 back-to-back; **F2** (Medium) identical
reports from one reporter about one person were all stored; **F3** (Low) `safety-report` answered 404
for an unknown id and 200 for a real stranger — an account-existence oracle, and a report needed no
relationship at all.

**Change.**
1. **Throttling (F1), server-enforced.** `policy.rate_limits` — buckets of (window, maximum),
   provisional and review-dated, versioned (rule 45: the version is stored on each counter row);
   never constants in code (rule 7). `app.rate_counters` — one fixed-window counter per person, bucket
   and window; opaque (no content, no target), pruned as windows end. `app.rate_limit_take()` is
   called by `serve()` **after** eligibility and restriction; an over-limit request is refused
   **429 `rate_limited`** before any work. `_shared/ratelimit.ts` classifies **every** consumer
   endpoint (unlisted = refused, Deno coverage test), every limited endpoint carries a `general`
   ceiling for abusive patterns, and chat, discovery, invitations, calls, date writes, venue search,
   profile and media writes carry their own. **Never limited:** every protected path — block, report,
   safety resources, check-in, date feedback, the restriction notice and appeal, Help & support (its
   own M10-D limits), consent withdrawal, eligibility, data rights when built — and leaving or ending
   something (abandon, end a call, cancel a date). A Flutter-only control is not a control.
2. **Report deduplication (F2).** A report from the **same reporter, about the same person, for the
   same reason and the same context** (conversation / session, null-safe) **while an earlier one is
   still open** (`reviewed_at is null`) is **merged, never discarded**: `repeat_count` and
   `last_repeated_at` advance; a narrative becomes an **additional statement** (`app.user_report_additions`,
   same retention class, never logged); each submission is still audited (`merged: true`). A different
   reason, a different context, or an earlier report already reviewed → a **new** report. The reporter
   gets the identical acknowledgement either way. Moderators see the count and additional statements
   (audited read).
3. **Report context (F3).** A report requires an interaction the reporter actually had with that
   person: a connection (current or ended), a shared conversation (any scope, including historical), a
   game session or invitation, a match, or the reporter's own discovery decision about them. A
   supplied conversation or session must contain both. Without context the refusal is **one**
   response — `403 report_context_required` — identical for a stranger and for an id that does not
   exist, so it is not an oracle. With context, the acknowledgement does not depend on the target being
   restricted, ineligible or deleted-pending.

**Affected.** M8-A `app.report_user` (re-created; return shape unchanged); the request wrapper;
`admin-moderation` report detail; SQL suites that filed reports between unrelated fixtures (context
added, with a note — rule 58). Rules 63 and 82 untouched: rate limiting is a third gate beside
eligibility and restriction, never inside either. **Evidence required:** SQL suite with positive and
negative controls; hosted `security_probe_e2e` re-run; relevant hosted regressions.

---

## M11-F remediation approval (2026-11-18)

F1–F5 remediation **PASS / FROZEN** (CR-051 + hardening) — not independent penetration-test clearance.
Rate limits accepted **provisionally** (`policy.rate_limits`, review 2027-05-18 against observed beta
traffic). The overall (`general`) ceiling must never indirectly block a protected safety path — to be
proven under saturation in the load slice. DEV session pooler (5432) drops recorded as an
infrastructure item; tests use the transaction pooler (6543). Next: load + Canada/US latency.

---

## M11-F load/latency checkpoint (2026-11-18)

DEV **performance baseline ACCEPTED; performance remediation OPEN.** Not a capacity or beta-readiness
pass; the measured failures are preserved (1.06% errors at 20 users; protected-path 5xx under DB
saturation — **a release blocker**, even though rate-limit exemptions work). Targets approved
provisionally: p95 ≤ 1 s · p99 ≤ 2 s · errors < 1% · **zero** server errors on protected safety paths
under the approved operating load. A temporary low-cost US runner is approved in principle — **nothing
is provisioned until a concrete resource/cost limit is approved**; synthetic data only.

---

## CR-052 — Route Edge Functions through the transaction pooler (ADOPTED ON DEV, pool size 25, 2026-11-18)

**Adopted** after the approved conditions: connection limits (peak 31–36 of 57, guard at 49), transaction
semantics (code review; regressions green), clean game reruns (3/3 full output). Rollback verified both
ways (`tests/hosted/pooler_mode.py`). Size 25 meets every target at 20 users and under stress (twice);
the platform default (~15) does not. Intermittent game failure reproduced (2/12), instrumented, open.
*Earlier status:* EVALUATED — adoption at approval.

**Result:** at 24 busy functions, direct = 263 errors (92 on protected paths); pooler = **0** errors, 8
backend connections. Pooling exposes queueing (stress p95 5.2 s, p99 at 20 users 3.3 s) — **not
sufficient alone**. Rate limits exact under both. Functional regressions green under the pooler (one
unexplained game exit in the first window; 81/81 in the second). DEV restored to direct, verified.
Detail: `M11/M11F-Load-Latency.md` §8.

**Problem.** At ~25 busy functions DEV exceeds its 60 Postgres connections and every endpoint —
protected safety paths included — returns 500. **Root cause found during evaluation:** the platform's
`SUPABASE_DB_URL` inside Edge Functions is a **direct** connection (backends appear as `postgres.js`;
a pooled backend appears as `Supavisor`). `_shared/db.ts` assumed a pooler that is not there, so each
isolate holds its own pool (max 2) and demand scales with distinct busy functions × isolates.

**Proposed change (evaluation only).** A server-only secret `TWINNIN_DB_POOLER_URL` (the transaction
pooler, port 6543) that `db.ts` uses when set; unset = unchanged. Compatibility checked in code:
no session-level `set_config`/`SET`; identity is an explicit function parameter, never a session GUC;
advisory locks are transaction-scoped only; `prepare: false`; multi-statement work uses `begin()`.
**Pooling alone is not assumed to fix exhaustion** — bounded before/after tests measure connections,
errors and protected-path availability, plus functional regressions under the pooler.

**Affected.** `_shared/db.ts` (rule 73's server-side path — still server-only; no schema exposure
change). **Not** adopted until the evaluation is reviewed and approved; the switch is unset afterwards.

---

## CR-053 — Edge Functions occasionally execute outside `ca-central-1` (APPROVED 2026-11-19 — (a) + (b); client part IMPLEMENTED)

**Observed (DEV, 2026-11-19, transaction pooler at 25).** During repeated hosted game-suite runs, 4
requests out of roughly 1,200 were refused by our own guard with `503 region_not_pinned`
(`assertRegionPinned`: the runtime's `SB_REGION` was not `ca-central-1`) although every request
carried `x-region: ca-central-1`. Steady-state probes did not reproduce it: 0 of 600 (one persistent
connection to one function; then a fresh connection per request across six functions). The refused
calls were on less-used game functions (`games-round`, `games-reveal`), which points at **cold starts
placed in another region**. Platform logs are not available on this project, so the region chosen
and the reason are **not observed**.

**What held:** the guard failed closed — no request was processed outside the region, so the C17 X3
control is intact. **What failed:** availability. This is the most likely cause of the intermittent
`round_still_open` game failure: an unchecked answer refused this way leaves the round open (the
answers are now checked; the latest refusals surfaced on other calls, never as a silent pass).

**Options.** (a) Keep failing closed, and let the CLIENT retry a `503 region_not_pinned` once or
twice with a short backoff on idempotent calls (game answers are idempotent per rule 78; sends carry
a client token) — no server change, no relaxation. (b) Ask Supabase in writing how `x-region`
interacts with cold starts and whether placement can be guaranteed (adds to the DPA/residency
questions). (c) Accept as is. **Never** remove or soften the guard.

**Recommendation:** (a) + (b). **Affected:** the client transport (`api_transport.dart`) only; C17 X3
note. **Not implemented** — awaiting approval.

**Decision (product owner, 2026-11-19):** approve (a) only for explicitly idempotent / safe-to-repeat
calls, with regression tests; approve (b). **The guard is unchanged.**

**As built (a).** `api_transport.dart`: `regionRetrySafeEndpoints` — 19 read-only endpoints plus four
idempotent by the server's own contract (`games-round` returns the open round; `games-answer` identical
retry; `games-ready` a state; `chat-send` keyed on a client token). A `503` whose code is exactly
`region_not_pinned`, on a listed function endpoint, is retried at most `regionRetryLimit` = 2 times
(300 ms, 600 ms); anything else — another 503, another code, any other endpoint (calls start/accept, a
vote, a like, a report, a block, an invitation, Keep Talking, profile/media writes, anything reaching
Google) — fails closed on the first refusal, and after the last retry the refusal is returned as it came.
Tests: `test/region_retry_test.dart` (5: retry + success; bounded and still failing closed; ten unsafe
endpoints never retried, paired with the positive control; another 503 not retried; the list pinned) and
`supabase/functions/_shared/region_test.ts` (3: pinned region served; four other regions refused with
the one 503; `serve()` runs the guard before authentication, the database and the handler — the reason a
refused request did nothing and a retry is safe). No server change, no deploy.
**Not changed:** the hosted game suite still reports a refusal as a failure — it observes the platform,
and absorbing the refusal there would hide the deviation this CR records.

**(b) — the written question, DRAFTED; sending approved 2026-11-19, to go from the product owner's Supabase account (dashboard support). OPEN until Supabase answers in writing:**
> Project `xzscnstibtjcdgsygqlt` (ca-central-1). Our Edge Functions are invoked with
> `x-region: ca-central-1`. On 2026-11-19, 4 of ~1,200 invocations ran with `SB_REGION` other than
> `ca-central-1` (our function refuses and returns 503), apparently on cold starts of less-used
> functions. (1) Is `x-region` a guarantee of placement for every invocation, including cold starts and
> failover? (2) If not, under what conditions can an invocation run elsewhere, and which regions? (3) Is
> there a project-level setting that guarantees placement in `ca-central-1`? (4) Are invocation
> metadata or request bodies processed or stored in another region when this happens? We need written
> answers for our cross-border register (residency of personal data).


## CR-054 — Retention data-category vocabulary for every personal table (PROPOSED, M11-B, 2026-11-19)

**Problem.** `policy.retention`'s `data_category` CHECK (migration 0003, M5) allows **10 categories**,
written before chat, calls, date plans, trusted contacts, support, restrictions, notifications,
entitlements and analytics existed. The measured inventory (`privacy.table_inventory`, 0090) classifies
**45 personal tables + 9 operator-reference tables + 1 storage bucket**; most cannot be named by the old list,
so no period could ever be loaded for them — and table comments already cite categories that do not exist
(`profile_media`, "safety").

**Proposed change — names only, NO periods.** Replace the CHECK with this vocabulary (existing names kept
where they fit). `retention_period` stays NULL for every row until counsel establishes it (rule 52); a null
period keeps every job failing closed.

| Category | Tables (subject) | Was |
|---|---|---|
| `account` | users | — |
| `profile` | profiles, profile_preferences, profile_interests | `profile` |
| `profile_media` | profile_media + Storage `profile-media` | — |
| `location_cell` | user_location_cells | `location_cell` |
| `age_eligibility` | age_eligibility_evidence (append-only) | — |
| `platform_age_signal` | platform_age_signals (rule 66) | — |
| `assurance_result` | assurance_attempts, assurance_results | `assurance_result` |
| `assurance_consent` | assurance_consents | — |
| `assurance_artefact` | (provider-side; none in the app DB, rule 46) | `assurance_artefact` |
| `discovery_activity` | discovery_decisions (shared) | — |
| `match_and_game` | matches, game_invitations, game_sessions, game_rounds, keep_talking_decisions (shared) | — |
| `game_answers` | game_answers (shared) | `game_answers` |
| `connection` | connections (shared) | — |
| `messages` | conversations, conversation_participants, messages (shared) | `messages` |
| `call_metadata` | calls (shared) | — |
| `date_planning` | date_plans, date_plan_options, date_plan_option_votes, date_option_acknowledgements, date_bookings (shared) | — |
| `date_safety` | date_checkins (third party), date_feedback | — |
| `trusted_contact` | trusted_contacts (third party) | — |
| `notification_delivery` | notifications, device_tokens, notification_preferences | — |
| `safety_case` | user_reports, report_reviews, user_report_additions, user_blocks, account_restrictions | `safety_case` |
| `support_case` | support_cases, support_messages | — |
| `entitlement` | entitlement_grants | — |
| `operational` | rate_counters (pruned by window) | `operational_logs` (logs stay a separate category) |
| `operator_account` / `operator_reference` | operators; staff ids on approved configuration | — |
| `audit_event` | audit.events (append-only) | `audit_event` |
| `abandoned_unverified_account` | (a lifecycle, not a table) | kept |

**Affected:** `policy.retention` CHECK (expand: add names; nothing removed while rows exist — there are none);
`privacy.table_inventory.data_category` becomes a reference to the same list. **Not affected:** any period,
any job's behaviour. **Milestone impact:** M11-B only. **Recommendation:** approve the names; periods remain
counsel's (C16).


## CR-055 — A jurisdiction kill switch that actually hides accounts and stops interactions (APPROVED 2026-11-20; IMPLEMENTED ON DEV; PASS / FROZEN 2026-11-20)

**Problem (measured — `tests/sql/480_jurisdiction_kill_switch.sql`, hosted DEV 10/10, rolled back).** CR-049 §3.6
promises a per-jurisdiction kill switch: "release state back to `internal` hides every account in it from everyone".
The drill closed CA-ON that way and found:
* **Holds:** a new registration is refused (`registration_open`); block, report, Help & support, a data-rights request
  and the appeal path all stay available.
* **K1** `internal` permits discovery — the closed jurisdiction's users are **not hidden**.
* **K2** no release state hides anything: `policy.release_state_capabilities.discovery_permitted` is true for all four.
* **K3** even a hiding state only affects discovery and matching (`app.pair_discoverable`); an **existing connection
  keeps messaging** (and calling, playing, planning) — interactions never consult release state.
* **K4** provisioning reads `registration_open`, not the release state's `registration_permitted`: two switches that can
  disagree.

**Proposed change (data first, rule 7; never `is_interactive()`, rule 63).**
(a) A release state for a closed jurisdiction — `suspended` — with `discovery_permitted = false`,
`registration_permitted = false` and a new capability column **`interaction_permitted = false`** (true for the others).
(b) A **jurisdiction gate in `serve()`**, beside eligibility, restriction and throttling: when the caller's jurisdiction
— or, for an interaction with another person, either person's — is in a state whose `interaction_permitted` is false,
refuse every endpoint that is NOT a protected capability, reusing CR-047's classification so block, report, safety
resources, check-in, Help & support, the notice and appeal, and data rights are **never** refused.
(c) Provisioning refuses when either `registration_open` is false **or** the state's `registration_permitted` is false.
(d) The drill's K checks become requirements: hidden, interactions refused, protected paths open — and a positive
control that reopening restores them.

**Affected:** `policy.release_state_capabilities` (one column, one row), `app.release_state` (one value),
`_shared/domain.ts` `serve()` (one gate), `app.provision_user_core`, suite 480, CR-049 §3.6. **Milestone impact:** M11-E;
a CR-049 precondition. **Alternatives:** use `internal` with discovery off (breaks its documented purpose for internal
testers); a per-jurisdiction flag instead of a state (two sources of truth). **Recommendation:** (a)–(d).
**Decision (product owner, 2026-11-20): APPROVED for implementation on DEV**, with these requirements: a
server-authoritative suspended state that blocks registration, hides the jurisdiction's people from discovery and
matching and prevents prohibited interactions; availability enforced on BOTH participants, including existing
conversations, games, calls and date plans; block/report, safety resources, check-in, trusted contact, Help, appeals and
data rights kept available; conversations and evidence preserved, never deleted; a neutral unavailable response to the
unaffected participant that reveals neither jurisdiction nor reason; ONE authoritative registration decision; defined
and tested behaviour for active calls, unfinished games, pending invitations and confirmed dates; access restored only
on legal reopening, with no automatic restoration of ended sessions or calls; CR-049 P1–P9 unchanged apart from P7.

**As built (0097, 0098; `_shared/domain.ts`).**
* `suspended` release state; `policy.release_state_capabilities.interaction_permitted` (false only for `suspended`).
* `app.jurisdiction_interaction_permitted(user)`; `app.restricted_for` asks it after the `never_restricted` check, so
  every existing two-sided check (chat, calls, games, dates, discovery) applies to both participants and the
  counterparty gets the CR-050 neutral `unavailable` / `cannot_send` / `call_unavailable`. `is_interactive()` unchanged.
* `serve()` asks the jurisdiction gate BEFORE the restriction gate: the affected person's own request gets
  `403 jurisdiction_unavailable` (never `account_restricted`, so no SF-09); protected endpoints are never asked.
* `app.list_matches` hides a suspended counterparty exactly as a restricted one.
* Entering a state that forbids interaction ends live calls (`unavailable`, key destroyed), abandons active game
  sessions and withdraws pending invitations, and audits the counts. Nothing is deleted; confirmed dates stay confirmed
  and a check-in can still be set. Leaving it needs a stated reason; nothing ended, abandoned or withdrawn returns.
* `policy.registration_permitted(code)` = the state permits registration AND the `registration_open` lever is on; it is
  the only thing provisioning and the public projection read. (On DEV this changed no jurisdiction: all 64 are `dev`.)

**PASS / FROZEN (product owner, 2026-11-20).** Client: SY-12 "not available where you are" (severity 2, never SF-09) on
`jurisdiction_unavailable` — see M11-E checkpoint §Close.

**Evidence:** suite 480 **65/65** local and hosted (rolled back); `tests/hosted/kill_switch_e2e.py` **32/32** through
the gateway (US-TX, which holds no other DEV account, suspended and restored in `finally`, verified `dev`). Details:
`M11/M11E-Checkpoint.md` §CR-055.

## CR-056 — The five SECURITY DEFINER helpers answer only about the caller (APPROVED 2026-11-20 — narrow; M11-F)

**Problem (measured, M11-F §11.4).** `authenticated` holds EXECUTE on five SECURITY DEFINER helpers that answer about
ANY person when called in SQL: `app.is_interactive(user)`, `app.is_participant(conversation, user)`,
`app.has_live_biometric_consent(user, method)`, `policy.resolve(jurisdiction)`, `policy.pair_ceiling(a, b, …)`. No
user-token path reaches SQL today (PostgREST refuses the schemas, the client roles are NOLOGIN, GraphQL is off), so
this is defence in depth, not a live exposure.

**Measured dependencies.** Only RLS needs any of them as `authenticated`: `is_participant` in 6 policies and
`is_interactive` in 1, ALWAYS called with `app.current_user_id()`. The other three are used by no policy. Edge
Functions call them through the server connection, which this change does not affect.

**Decision (product owner, 2026-11-20): APPROVED, narrow.** Investigate revoking direct authenticated EXECUTE first;
preserve legitimate RLS dependencies; test direct SQL access and cross-user disclosure.

**Change (0100).**
* Two caller-bound wrappers, `app.rls_caller_is_participant(conversation)` and `app.rls_caller_is_interactive()`.
  Each takes NO user argument and asks only about `app.current_user_id()`.
* The 7 policy expressions are switched to the wrappers with `ALTER POLICY`; their meaning is unchanged.
* EXECUTE on all five originals is REVOKED from `public`, `anon` and `authenticated`.

**Not changed.** The trust boundary of rule 76: a caller who can run arbitrary SQL can still set the identity GUC and
act as that identity. RLS is defence in depth. **Affected:** 0100, suite 490, the probe ratchet (9d), the security plan.


## CR-057 — Invite-only access to a closed beta, enforced on the server (APPROVED 2026-11-24; DEV PASS / FROZEN 2026-11-24)

**Problem (measured, M11-G review G-E1).** The `closed_beta` release state permits registration and discovery. Its
note says "discovery within the cohort", but **no invitation, allowlist or cohort exists** in the schema or the
functions. Anyone who resolves to the jurisdiction and holds a build can register.

**Decision (product owner, 2026-11-24).** Enforce invite-only access server-side. Invitations are **single-use,
expiring and account-bound**, with **revocation** and **replay protection**.

**Exact scope (0101, suite 500, `account-provision`, hosted `beta_invitation_e2e.py`):**
* **When an invitation is required is POLICY DATA, never a conditional on a state name (rule 7):**
  * `policy.release_state_capabilities.invitation_required`: true for `closed_beta`, false for every other state;
  * `policy.jurisdiction_release.invitation_only`: a per-jurisdiction lever that can only TIGHTEN. It requires an
    invitation where the state would not, and never lifts one the state requires;
  * `policy.invitation_required(code)` is the one decision.
* **`app.beta_invitations`:**
  * the raw token is **never stored**, only its SHA-256;
  * each invitation is bound to **one jurisdiction**, has an **expiry** and can be **revoked with a reason**;
  * it is **consumed exactly once**, binding it permanently to the account that redeemed it.
* **Issue and revoke** run only through `app.issue_beta_invitation` / `app.revoke_beta_invitation`:
  * each checks a permission server-side on every call (`beta_invitations.issue` / `.revoke`);
  * **no role holds either permission until the product owner assigns one**;
  * every issue and revoke is audited in the same transaction;
  * the raw token is returned **once**, to the issuer, to deliver out of band.
* **Redemption is inside provisioning, in the same transaction as the account it creates.**
  * A retry by the account that already exists stays idempotent: provisioning reconciles before it validates.
  * Unknown, expired, revoked, already-used and wrong-jurisdiction tokens are **one indistinguishable refusal**
    (`invitation_invalid`), so the endpoint is not an oracle.
  * A used token presented by a different account is refused: **replay protection**.
* **Privacy:**
  * the table is classified in `privacy.table_inventory` (personal, `pending_policy`; account deletion sets
    `redeemed_by` to NULL, so the token stays spent);
  * an export rule covers the person's own redemption only — never the operator, never the hash.

**Not in scope:**
* the client invitation-entry screen. It adds an onboarding step (rule 19), so it needs its own screen decision
  before it is built. Until then no jurisdiction is invite-only on DEV, and nothing changes for any user;
* the operator endpoint and admin UI to issue invitations;
* any real invitation. **Milestone impact:** M11-G G-1 only.

## CR-058 — Evidence-based `closed_beta` jurisdiction gates, distinct from public gates (APPROVED 2026-11-24; DEV PASS / FROZEN 2026-11-24 — all ten beta gates RETAINED, no waiver)

**Problem (measured, M11-G review G-E2).** `policy.set_release_state` requires ten valid gates for `public` only.
**Nothing stops a jurisdiction being set to `closed_beta` with no evidence at all**, although a closed beta has real
people.

**Decision (product owner, 2026-11-24).** Evidence-based `closed_beta` gates, distinct from public gates. Mandatory
legal, privacy, age and safety requirements are preserved.

**Exact scope (0102, suite 510):**
* **Distinct.** A gate pass now carries a **scope**, `closed_beta` or `public`.
  * Every existing pass is `public`. **A beta pass never counts toward public, and a public pass never stands in for
    a beta one**: evidence that suffices for a small invited cohort is not evidence for an open launch.
  * Integrity is unchanged and applies to both scopes: named approver, evidence, validity, staleness, and a write only
    through `policy.record_gate_pass`.
* **Which gates a state requires is POLICY DATA:** `policy.release_state_required_gates(release_state, gate_number)`,
  checked live in `policy.set_release_state`. Neither state's requirements are compiled in.
* **Seed: conservative, and the owner's to change.**
  * `public` requires all ten, so behaviour is exactly as before.
  * `closed_beta` **also requires all ten**, in its own scope. Engineering removes no requirement; it does not decide
    that a beta may skip any gate.
  * A narrower beta set needs a recorded decision by the product owner and counsel, as a migration. Legal review,
    age assurance (`av_method`), privacy assessment, retention and safety resources are never removable (decision 3).
* **Narrowing is never blocked by gates.** `suspended` (the CR-055 kill switch) stays reachable at any time. Moving
  from `public` to `closed_beta` needs valid beta-scope gates like any other entry; in an emergency the kill switch is
  the tool.

**Not in scope:**
* recording any gate pass;
* appointing any approver;
* moving any jurisdiction's state.

`policy.named_approvers` stays EMPTY. **Milestone impact:** M11-G G-1 only.

**CR-057 / CR-058 close (product owner, 2026-11-24).**
* Both are **DEV PASS / FROZEN**.
* All ten closed-beta gates are **retained**: no legal or safety gate is waived.
* The invitation permissions now belong to the least-privilege **beta_operations** role (0104/0105). Its least privilege
  is enforced by trigger in both directions, and it is **assigned to no one**.

## CR-059 — An accessible invitation-entry screen in onboarding (APPROVED 2026-11-24, M11-G decision 7; BUILT ON DEV)

**Problem.** CR-057 enforces invite-only access at provisioning, but the client had no way to ask for a code. In an
invite-only place, a signed-in person was simply refused.

**Onboarding impact (rule 19).** This adds **one step, only where the server says an invitation is required**. The
33-tap / 28-screen baseline is unchanged for every other place. Order: jurisdiction → account → **invitation (only if
required)** → date of birth → …

**Exact scope:**
* **Server.** `jurisdiction-resolve` returns `invitation_required`, from `policy.invitation_required`. Provisioning
  still enforces it regardless (CR-057); the flag is a courtesy, never the control.
* **Client — reached only on the server's word.** `invitation_required` before provisioning, or `invitation_invalid`
  after it.
* **Client — one neutral refusal** for unknown, expired, revoked, used and wrong-place codes ("This invitation can't
  be used. Check the code, or ask for a new invitation."). It never names a reason, and it is announced as a live
  region.
* **Client — handling the code:**
  * spaces and case are ignored;
  * the code is held in memory only and never logged or persisted;
  * it is cleared the moment the server refuses it.
* **Recovery:**
  * the field stays editable;
  * the next code goes through;
  * Back returns to choosing a place, because no account exists yet;
  * sessions are not persisted, so leaving the app restarts the flow cleanly.
* **Accessible.** It meets the tap-target, labelled-target and contrast guidelines and fits at 200% in en-CA and fr-CA.
  It is in the bilingual layout QA.
* **Copy.** Five en-CA strings plus fr-CA **drafts**. They are **pending product-owner editorial approval**
  (`Twinnin-frCA-m11g-approval.xlsx`) and are not recorded in the ledger.

**Not in scope:**
* a shorter, human-typable code format — today's token is 64 hexadecimal characters, which suits a link or paste but
  not typing (open usability item);
* deep-link delivery of the code;
* the operator issue UI.


## CR-060 — Single-operator mode: one owner login, and appeals the owner decides openly (APPROVED 2026-11-26 by the product owner — "CR-060 approved"; BUILT ON DEV 2026-11-26: 0114–0115, suite 570 24/24, hosted owner_e2e 19/19)

**Problem.** The admin model assumes a team. Each login holds ONE role (`app.operators`). An appeal may be decided only by a safety lead who did not apply the restriction (0085, `appeal_not_independent`; M11-A decision 1). `beta_invitations.*` belongs exclusively to `beta_operations` (CR-057 trigger). `data_rights.request_deletion` may only go to `safety_lead` (D-5 trigger).

The product owner is the **only operator** (2026-11-26) and chose: **"No outside approver, just me."**
* Today, an appeal against the owner's own restriction can never be decided.
* A second login used to "independently" decide it would be a false audit record, so that workaround is refused.

**Proposed change:**
1. **A new operator role, `owner`,** holding every permission in `policy.operator_permissions`:
   * moderation, enforcement and appeals;
   * support and diagnostics;
   * analytics and flags;
   * `beta_invitations.issue/revoke`;
   * `data_rights.request_deletion`.

   The CR-057 and D-5 triggers are amended to admit `owner` and nothing else. This assignment **is** the recorded decision those CRs required.
2. **Appeals decided by the restriction's own author** are permitted **only for `owner`**, and only while **no other active operator holds `owner` or `safety_lead`**.
   * Each such decision is recorded in the same transaction (rule 44) with `independent = false`, both on the appeal and in the audit ledger.
   * For every other role, the independence check is unchanged.
3. **One owner login** is provisioned on DEV, and the five role logins are deactivated, never deleted.
4. **Admin console:** one sign-in shows every panel. An appeal on the owner's own restriction carries a visible line: "You applied this restriction. Your decision will be recorded as not independent."
5. **When a second operator exists,** the exception switches off automatically, because it is evaluated live and never stored.

**Unchanged and never weakened:**
* every action is audited to the operator;
* the server checks permissions on every call;
* the protected safety paths;
* CR-047 never restricts `never_restricted` capabilities;
* the person is told nothing about who decided;
* **the data-rights execution switches stay OFF** (C16), so holding `request_deletion` still refuses until counsel sets retention;
* **legal, privacy and age release gates still need counsel** — `owner` is never an approver for them.

**Honest consequence.** Users lose an independent second opinion on appeals while the owner works alone. No user-facing text promises one (checked: no app string claims an independent review). Blocks and reports protect other users regardless.

**Affected:**
* M10-B (roles);
* M11-A (decision 1, appeals);
* CR-057 and D-5 (triggers);
* SQL suites 400-series (new positive and negative cases);
* `admin_e2e.py`;
* the admin console and `i18n.js` (1 new en string plus an fr-CA draft for editorial approval).

**Milestone impact.** M11 only. No consumer-app change and no new dependency.

## CR-061 — Remove server-side beta invitations; the closed beta is controlled by store distribution (APPROVED 2026-11-27 by the product owner — "remove and clean anything related to invitation"; supersedes CR-057 and CR-059)

**Problem.** CR-057 (invite-only enforced on the server) and CR-059 (the invitation-entry screen) duplicate what Google Play closed testing and Apple TestFlight already do for a closed beta: only listed testers can install the build. The product owner decided the server-side layer is not worth carrying. This is **option A** of M11-G G-E1 ("distribution only"), which the scope check offered alongside option B (CR-057).

**Decision.**
1. **Who can join the closed beta is decided by store distribution** (Play closed testing, TestFlight), not by the server.
2. **Removed:**
   * database: `app.beta_invitations`, issue/revoke/redeem functions, `policy.invitation_required`, and the `invitation_required` / `invitation_only` policy columns;
   * provisioning no longer reads an invitation;
   * the `beta_invitations.*` permissions;
   * the `admin-invitations` endpoint and the admin Invitations tab;
   * the app's invitation screen, its five strings and the verified invitation-link handling (Dart, Android manifest, `MainActivity`, the `inviteHost` build property);
   * the tests for these.
3. **Kept, inert:**
   * the `beta_operations` enum value, because PostgreSQL cannot drop an enum value safely. It holds no permission, and a trigger refuses to give it one;
   * `audit.events` rows and the `beta_invitation.*` sensitive event types (the ledger is append-only, rule 44);
   * the logging rule's deny entries for invitation tokens (removing a deny rule weakens the logging rule, rule 50).
4. **Unchanged:**
   * the `closed_beta` release state and its own gates (CR-058);
   * registration is still one decision (`policy.registration_permitted`);
   * the kill switch (CR-055);
   * game invitations, which are a different feature.

**Honest consequence.** In a jurisdiction set to `closed_beta`, the server now admits anyone who has a build and resolves to that jurisdiction. The store's tester list is the only gate. A build passed around outside the store, or a direct call to the backend, can create an account. Every account still needs age eligibility before it can interact (rule 63), and the kill switch still works. If a per-province invite-only rule is ever needed after public launch, it comes back as a new CR.

**Sequence (rule 53, expand/contract):**
* 0116 switches off: data, provisioning, permissions;
* the functions are redeployed and `admin-invitations` is deleted from DEV;
* 0117 is the destructive drop, registered in `DESTRUCTIVE-APPROVALS.md`.

**Affected:** M11-G (G-E1, decisions 2, 3, 7), CR-049 P-list (store distribution is the access control), CR-060 (owner no longer holds `beta_invitations.*`), SQL suites 500/510/520/570, hosted `beta_invitation_e2e.py` (retired), Flutter tests `invitation_flow_test.dart` / `invite_links_test.dart` (removed).

**Milestone impact.** M11 only. Nothing added; one feature removed.

## CR-062 — A user directory in the admin portal: find, view, correct and delete accounts (APPROVED 2026-11-27 by the product owner — "CR-062 approved"; BUILT ON DEV 2026-11-27: 0118–0119, suite 580, hosted users_e2e 15/15)

**Request (product owner):** "a new tab in the portal to see all user info and update and delete those when required",
for every environment, not only DEV.

**What it reverses.**
* **M10-D "no search":** today an operator reaches a person only through a request that person opened.
* **Rule 42 on edits:** an operator never writes profile or account state directly. This CR keeps that rule by making every edit a domain function.
* **M11-B deletion:** account deletion runs only through `privacy.request/plan/execute_account_deletion`, which is switched OFF. This CR does **not** change that.

**Proposed design.**
1. **Permissions:** three new ones, `users.read`, `users.correct` and `users.delete`. All three go to `owner` only. A trigger refuses them to any other role unless a later CR says otherwise.
2. **Directory:**
   * search by exact email, phone, user id, or display-name prefix;
   * at most 50 results, newest first;
   * **every search and every record opened is audited** (`users.searched`, `users.viewed`), with a required reason, the same way support cases are.
3. **What a record shows** (minimum necessary):
   * account: created, jurisdiction, locale, sign-in method (email or phone, masked);
   * age eligibility state; never the date of birth, only the age band;
   * profile: name, bio, interests, photo count with operator-viewable photos;
   * restrictions and their appeals;
   * report counts, as made and received;
   * connections and matches, as counts only;
   * support cases, as links.
4. **Never shown:**
   * messages and game answers;
   * Keep Talking or escalation decisions;
   * location cells;
   * date plans or venues;
   * trusted contacts;
   * report narratives (they stay in Reports);
   * push tokens;
   * age-assurance artefacts.
5. **Corrections** go through domain functions only, in the same transaction as their audit row (rule 44). Each needs a reason:
   * edit or clear the display name or bio, for moderation;
   * remove a photo;
   * change the locale;
   * **remove age eligibility**, routed to `additional_required` with a stated reason (rule 67). **There is no "make eligible" button**: only the service may grant eligibility.
   * There is no editing of the date of birth, jurisdiction, consent, chemistry, game, match or connection state.
6. **Delete** calls the existing audited deletion path: request, plan, execute.
   * **It refuses while the `account_deletion` switch is off, which it is until counsel sets retention periods (C16).**
   * The console shows the plan, meaning what would be removed and what blocks it, before you confirm.
   * On DEV only, a separate **"Delete test account"** action may remove a synthetic account (a `.invalid` email or a 555-01xx phone). The server refuses it outside DEV.
7. **Suspension and restriction** stay in Reports (CR-047). The directory links to them and does not duplicate them.

**Honest consequences.**
* An operator can now look up anyone. Each lookup is audited and needs a reason, but nothing stops curiosity except the audit trail.
* Because one person holds the only operator login, no one else reviews those lookups.
* Privacy law (PIPEDA, Québec Law 25) expects access limited to what is necessary and logged. Counsel should confirm the field list in item 3 before beta.
* **Deletion for real users still cannot run** until C16 is decided. This CR does not unblock it.

**Affected:**
* M10-B and M10-D (operator model, no search);
* M11-B (deletion entry point);
* `admin-*` endpoints (new `admin-users`);
* the admin portal (new tab, en + fr strings for editorial approval);
* SQL suites (new 580, paired positive and negative cases);
* a hosted e2e;
* `privacy.table_inventory` (no new personal table; audit rows only).

**Milestone impact:** M11 only. There are no new dependencies.

**Decisions needed from the product owner:**
1. Approve CR-062.
2. Confirm the field list (items 3 and 4).
3. Confirm the DEV-only test-account delete (item 6).

**Owner decisions recorded with the approval (2026-11-27):**
1. **Login identifiers are shown in full** (email or phone) in search results and the record: "need the login details, so
   I can see which user". A password is never shown; Auth holds none in readable form.
2. **DEV-only "Delete test account"** is built. It covers only a synthetic account (`.invalid` email or 555-01xx phone).
   The endpoint refuses it on any project other than DEV (`dev_only`).
3. **"Remove test records too"** (0119): 1,170 of 1,366 DEV test accounts held append-only age-eligibility evidence,
   which blocked the delete. That table's DELETE guard (`app.age_evidence_reject_delete`) now permits ONE case:
   `app.delete_test_account` removing a **synthetic** account's evidence. The ledger records how many rows went.
   * A real account's evidence stays append-only, even with the transaction marker set.
   * UPDATE stays refused unconditionally.
   * Suite 580 asserts all three.

4. **The Users tab is ENGLISH-ONLY** ("not required french on this tab"). Its 72 strings have no French. The page
   falls back to English and marks the sections `lang="en"`. `ledger.json` → `english_only` records the decision, and
   `fr_review.py exit-gate` lists those strings on every run instead of counting them as open. This applies to the
   admin surface only and never to consumer copy (rule 9 is unchanged for the app).

5. **Show all users needs no reason** (0121/0122). Every page is still audited; without a typed reason the ledger
   records "no reason given". Search, opening a record, corrections and deletes still require a reason.

**As built, deviations from the proposal:**
* **A photo is taken down** by setting it to `rejected`, with the operator and reason. `app.review_media` decides only
  `pending_review` media, so it cannot take down an already-approved photo.
* **An operator may only clear or trim a bio**, never write new words into it.
* **Deleting a real account** in the directory is not a new path. The tab says that real accounts are deleted through a
  data-rights request in Support, and that path stays OFF until C16.


## CR-063 — The You tab redesigned to the product owner's reference screenshot (APPROVED 2026-11-27 by the product owner — "CR-063 approved, changes ok"; content corrections accepted; BUILT 2026-11-27: Flutter 787/787)

**Request (product owner):** "design the you tab exactly like this screenshot". The owner chose **an exact copy, with the
rules changed**, over a rule-conforming version of the same layout.

**The reference, top to bottom:**
1. A "Your account" title, with the subtitle "Your verification and account status."
2. A tinted banner: a shield-and-tick badge, "Account status", **"Partially verified"**, and "You can use Twinnin now.
   More verification options will be added later."
3. Four bordered, rounded status cards, each with an icon, a CAPS label, a value and a note:
   * Age eligibility: Confirmed (green tick);
   * Contact details: Confirmed (green tick);
   * Photo verification: Not offered yet (a "Coming later" pill and an info icon);
   * Identity verification: Not offered yet (the same).
4. A blue "About verification" information box.
5. Four bordered rows, each with an icon tile and a chevron: Security ("Password and sign-in"), Privacy, Your data,
   Help & support.
6. The tab bar, with a tinted pill on the selected tab.

**Rules this amends (binding rules can change only by an approved CR):**

| Rule | Today | Amended to |
|---|---|---|
| **64**: five concepts, never one rolled-up `verified` badge | Forbidden | A combined **account-status banner** is permitted **on the person's OWN You tab only**. It is never shown to another user, never on a profile or card, and never in Discover. Its wording is derived from the four separate statuses, which stay separate below it. |
| **22 / 71**: no general-purpose card; grouping by light, never a border; no stack of rounded rectangles | Forbidden | The You tab may use bordered rounded **status cards and setting rows**. **Theatre and game surfaces are unaffected.** |
| **22**: at most one accent-filled element; variation never from added accent colour | Ember only | The You tab may use a **lavender/purple tint**, a **blue information box** and **green status ticks**, added as new tokens (`M2-Design-Tokens.md` is amended by addendum, never edited). |

**Risk:** "Partially verified" can be read as "Twinnin checked who this person is". Age eligibility never establishes
identity (rule 64). Because the banner is shown only to the account's owner, that risk is reduced, not removed. Counsel
should see the exact wording before beta (consumer-protection: no implied identity check).

**Content corrections the build must make, whatever is approved:**
* **"Security: Password and sign-in" is false**, because Twinnin has no passwords (sign-in is a one-time code or Google).
  The row becomes **"Sign-in"**, subtitled "How you sign in, and sign out", and it opens the sign-in method and Sign out.
* **The reference drops working features.** Proposed home: two more rows in the same style, above Sign-in:
  * **Your profile**, "Name, photos, interests, preferences and comfort", which opens a list of Edit profile, Photos,
    Interests, Preferences and Comfort;
  * **Settings**, "Notifications, language and region".
  * Blocked accounts moves under **Privacy**; Safety resources stays under **Help & support** (it already appears there
    and on every stage).
  * The **Restriction** row (SF-09) stays: it appears above the banner while a restriction applies.
* **Help stays reachable by everyone** (never gated).

**Required alongside:**
* **French:** every new English line needs French that the owner approves before it ships (rule 9; the ratchet is 0).
  The drafts go in a review table.
* **Tests:**
  * update `branded_outcome_copy` / golden screen tests with a rule 58 note;
  * a test that the banner never renders outside the You tab;
  * accessibility: contrast of the tints, and screen-reader labels for the icons and pills.

**Affected:** M2 (tokens addendum), M3 (You tab hi-fi; deviation recorded, baseline unedited), rules 22, 64 and 71
(CLAUDE.md), `verification_status_screen.dart`, `you_routes.dart`, `app_en.arb` / `app_fr.arb`, Flutter tests.

**Milestone impact:** M11 only. No server change: every status already comes from the server.

**Decisions needed from the product owner:**
1. Approve CR-063, including the three rule amendments.
2. Accept the content corrections: "Sign-in" instead of "Password", the "Your profile" and "Settings" rows, and
   Blocked accounts under Privacy.

**As built (2026-11-27):**
* `verification_status_screen.dart` was rebuilt to the reference. The first screen shows:
  * the title and subtitle;
  * the banner, derived as "Partially verified" when eligibility and contact are both established, otherwise "Not
    finished yet";
  * four bordered status cards, with "Coming later" pills on photo and identity;
  * the "About verification" box;
  * six bordered rows with icon tiles: Your profile, Settings, Sign-in, Privacy, Your data, Help & support. Each
    opens a list of the existing rows, apart from Your data (which opens the data-request screen directly) and Help
    (which opens Help when there is no second row).
* `YouPalette` (colours addendum) is used only by this screen. A Restriction row appears above the banner while a
  restriction applies.
* **Not copied from the reference:**
  * the headings keep the brand display font (Fraunces);
  * the tab bar's selected pill is shared chrome on every tab and is out of this CR's scope, so it is unchanged.
* **Tests:**
  * `test/you_tab_test.dart` (new) proves the banner copy and the palette are used by this screen only;
  * `account_surfaces_test.dart` and `fr_layout_m11h_test.dart` were rewritten with rule 58 notes. The rows are the
    same and the gating is the same, but the tests reach the rows through the cards. They also check the derived
    banner, "Not offered yet" (never a negative) and that no password is ever offered;
  * three goldens (`status-five-concepts-*`) were regenerated and inspected.
* **French:** the 19 new strings are drafts in `l10n/fr-review/Twinnin-frCA-cr063-you-19.md`, awaiting the owner.


## CR-064 — No offline demo: every build runs like production (APPROVED 2026-11-27 by the product owner — "no demo, lets from now on test as real world scenario, like a production app will do"; BUILT 2026-11-27)

**Problem.** A debug build with no configuration started the offline fixture app. That app has a simulated Google
sign-in that opens no Google page, accepts the test code 000000, and has no server. The owner tested it believing it was
the real app and saw behaviour no real user would see.

**Change.** This tightens CR-044 and relaxes nothing. `AppConfig.resolve` now refuses to start ANY build with no
configuration, debug included, with a message naming `run_dev.ps1`. The fixture clients remain for widget tests, which
construct them directly and never go through `resolve`. `Implementation/app/run_dev.ps1` runs the app against DEV:
* it reads only the public URL and the publishable key from `.env`;
* it never prints them;
* it builds for the DEV target.

**Tests.** `release_guard_test.dart`: the positive control "a debug build with nothing configured is offline" is
replaced, with a rule 58 note, by "...REFUSES". Every other refusal is unchanged, and the DEV positive controls still
pass. Flutter 787/787.

**Unchanged.** Production builds are still refused (rule 3). DEV still holds synthetic data only (rule 59).

## CR-065 — Screen 1 (Welcome) in the premium black-and-metallic-gold identity (APPROVED 2026-11-27 by the product owner — the Screen 1 brief, colours "from this project D:\Narrate\narrate", legal footer "Hidden until URLs exist"; BUILT 2026-11-27)

**Scope.** The Welcome screen (ON-02) ONLY. Every later screen adopts the identity only when the owner approves that
screen. Game and Theatre surfaces keep their own rules.

**Rules amended for this screen:**
* **M3 `C1-Welcome`** is replaced. The M3 baseline is unedited; the deviation is recorded here.
* **Rules 21/22:** a near-black ground and a gold-filled primary action are allowed outside Theatre, on this screen only.
* **M2 colours:** an addendum, `BrandGold` in `colours.dart`, with values from the owner's reference project
  `design_tokens.dart`:
  * background `#090909`;
  * a five-stop metallic button gradient;
  * the `#FFFDE7 → #FFD700 → #D4AF37` sheen for the wordmark;
  * a translucent-gold edge;
  * text `#FFFDF5` and `#B6A78A`.
* **Copy.** The two feature lines are replaced by the tagline and description. "Nothing escalates without both of you"
  no longer appears before signup. Rule 20 still holds: the screen stays and still names games before asking for
  anything.

**As built (`welcome_screen.dart`):**
* **Three layers.** A backdrop slot (solid black until approved artwork arrives, then `BoxFit.cover` with no
  distortion), an optional contrast overlay (0 today), and the Flutter foreground. No text, button or logo is ever part
  of an image.
* **Logo slot.** An empty, reserved gold-edged circle. Nothing is drawn as a logo (D-M2-37).
* **Wordmark.** "Twinnin" in metallic gold.
* **Indicator.** An outlined "18+ Only" at the top right. There is no back button.
* **Buttons.** Equal 56 dp gold-gradient and gold-outline pills.
* **Status bar.** Light status-bar icons.
* **Legal footer.** Hidden unless BOTH `TWINNIN_TERMS_URL` and `TWINNIN_PRIVACY_URL` are configured
  (`config/legal_links.dart`, https only). Each name is then its own tap target, at least 48 dp, opening the external
  browser. No URL is invented.
* **Navigation is unchanged.** Create an account goes to registration (jurisdiction first); I already have an account
  goes to sign-in.

**Tests:**
* `welcome_screen_test.dart` (new, 8 tests) covers:
  * each button calls its own entry point;
  * the content is present and the old copy is gone;
  * no footer without both URLs, nor with one;
  * POSITIVE CONTROL: with both, each name opens its own URL;
  * the empty logo slot announces nothing extra;
  * en and fr at 200% text on a 320×568 phone have no overflow and actions of at least 48 dp.
* `onboarding_measurement_test` taps the renamed action (rule 58 note); the 33 taps / 28 screens baseline is unchanged.
* Three goldens were regenerated and inspected. The first set showed Flutter's debug double-underline (no text-style
  root), which was fixed.
* Flutter 795/795, analyze clean, fr_review PASS. Seven new strings are pending French (`PENDING-TRANSLATIONS.md`);
  seven retired strings' ledger entries were moved to `retired`.

**Emulator (emulator-5554, DEV build):** `Milestones/M11/screens/welcome-cr065-emulator.png` and
`welcome-cr065-navigation.png` show Welcome, then Create an account opening "Where are you?", and I already have an
account opening "Where can we reach you?".

**Waiting on the owner:** the approved standalone background artwork. No further visual change to this screen until
then.

### CR-065 — Screen 2: country selection (APPROVED 2026-11-27 by the product owner — the Screen 2 brief, "continue the CSS from the narrate project"; BUILT 2026-11-27)

**Scope.** Only the COUNTRY step of `JurisdictionScreen`. The province/state step that Continue opens is the next
screen. It is unchanged, and it is not redesigned until the owner approves it.

**As built:**
* **Shared blocks.** `design/components/brand_gold.dart` now holds `BrandFrame` (the three layers, light status bar,
  text-style root), `BrandText`, `BrandButton` (gold or outline, disabled when null) and `BrandBack`. Screen 1 was moved
  onto them: its tests pass, and its golden moved by 15 px of border anti-aliasing, which was inspected.
* **Layout.**
  * A black background in its own replaceable layer.
  * A Back control.
  * A gold "YOUR LOCATION" label.
  * "Where do you live?" and the description.
  * Two charcoal cards, Canada and United States, each with a painted flag (no emoji, rule 29; no image asset).
  * A selected card has a solid gold edge and a gold check. That is two signals, never colour alone, and it is
    announced as `selected`, one card at a time.
  * Cards are 72 dp tall.
  * The metallic Continue button is disabled until a country is chosen. Continue opens the existing place step, which
    sends the same code to the same server path.
* **No preselection.** Nothing is selected unless the person's OWN earlier choice in this session is being restored
  (`session.chosenPlace`, or the place the server said was closed). It is never inferred from GPS, locale or IP.
* **Defect fixed (rule 72).** The system back gesture on the place step went straight to Welcome, while the on-screen
  control returned to the country step. A screen with an inner step now handles back first
  (`session.setInnerBack`), so both return to the country step with the choice kept.
* **Onboarding length (rule 19).** Continue adds ONE tap to the measured path. The owner's brief is the recorded
  decision, and `onboarding_measurement_test` counts the tap rather than excusing it.

**Tests:**
* `country_screen_test.dart` (new, 13 tests) covers the copy, no preselection, Continue doing nothing until a choice,
  selection shown and announced, the Canada path, the US path, back with the choice kept, system back, back to
  Welcome, restoration by name and by code (an unknown value restores nothing), the closed-place sentence, and en/fr at
  200% text on a small phone (no overflow; cards and Continue at least 48 dp).
* Three existing suites now tap Continue after the country, with rule 58 notes.
* Flutter 808/808, analyze clean. CI checks run: fr_review, harness_integrity, logging_rule, flags_never_decide,
  safety_never_paywalled, firebase_allowlist and notification_payload all PASS. The other eight cover only the server
  and database, which this change did not touch, and were not run.

**Emulator (emulator-5554, DEV build).** Evidence is in `Milestones/M11/screens/`:
* `country-cr065-walk.png`: empty, Canada selected, provinces, back kept, US states;
* `country-cr065-text200.png`: 200% text;
* `country-cr065-system-back.png`.

Each font-size switch was restored to 1.0 and read back. The emulator crashed twice in its graphics driver
(SwiftShader/Vulkan) and now runs with `-gpu angle_indirect -feature -Vulkan`.

**Noted for Screen 3, not fixed here.** The existing place list has no side margin, so its text touches the left edge.
This is an older layout defect of the next screen.

**French.** Four new strings are pending (`PENDING-TRANSLATIONS.md`, 30 in all), deferred to the end by owner decision.

### CR-065 — location step: country and province/state on ONE screen (owner's brief, 2026-11-28)

Replaces the Screen 2 country step AND the separate province/state step with one black-and-gold screen holding two
dependent selections (`JurisdictionScreen`). Each field opens a full-screen list; the province/state list searches
(case- and accent-insensitive). The place field is disabled until a country is chosen; changing the country clears
the place; Continue is enabled only with both, and sends the SAME catalogue code (`CA-QC`, `US-WY`) to the SAME
`onChoose` — jurisdiction rules, eligibility, release state and the server are unchanged. Nothing is preselected
except the person's own earlier choice in this session; never GPS, locale or IP. (The brief's "invitation checks" no
longer exist — CR-061.)

- **Onboarding length (rule 19):** the measured path is now FIVE taps at this step (country field, country, place
  field, place, Continue) — three with Screen 2, two before CR-065. Counted in `onboarding_measurement_test.dart`;
  the owner's brief is the recorded decision. Screen count unchanged (the lists are pickers inside the step).
- **Removed:** the Screen 2 inner-back registration (`session.setInnerBack`) — there is no inner step now; the system
  back on a list closes the list, on the screen goes to Welcome, as the control does.
- **Strings:** 10 new (French drafts on the pending register); `jurisdictionTitle` / `jurisdictionWhy` deleted and
  moved to the ledger's `retired`.
- **Keyboard:** `BrandTap` (brand_gold.dart) makes the brand buttons, back, fields and rows focusable and activatable
  with Enter/Space, with a gold focus ring.
- **Evidence:** `M11/screens/location-cr065-*.png` (empty, country list, search, filled, country changed, restored,
  200% text and list). Tests: `test/location_screen_test.dart` (replaces `country_screen_test.dart`).

### CR-065 — APP-WIDE black-and-gold redesign (product owner, 2026-11-28)

The owner's "Visual Design Acceptance Criteria" brief: every screen in the Narrate black-and-metallic-gold identity,
continued without intermediate approvals; frontend only — no functionality, backend, content, translation,
monetization or production change.

**What changed (shared, so every screen follows):**
- **The app is DARK regardless of the system setting** (`main.dart`: `ThemeMode.dark` and a builder that reports a
  dark platform brightness). This supersedes D-M2-38's daylight treatment and the "Nocturne is not dark everywhere"
  clause of rule 22 for the app; the M2/M3 baselines are unedited.
- **Tokens** (`colours.dart`): the DARK values of `ground1/2/3` and `ink.hi/mid/lo/faint` are the brand's black,
  charcoal, cream and warm grey; `Accents.ember/emberText` are the brand gold (names kept so every consumer follows);
  `YouPalette` dark tints are charcoal and gold (CR-063's layout unchanged); new `BrandGold.mineBubble`. Light values
  are unchanged (still used by tests that render day mode). `ground0` (Theatre) is unchanged.
- **Components:** the filled `Pill` is the metallic gold gradient with near-black text, the outlined pill a gold edge;
  the back control a gold-edged circle; text inputs a gold edge; a selected `ChoiceRow` gold with its check; the tab
  bar's active tab gold with a FILLED glyph (two signals); interest chips charcoal with a gold edge, selected = solid
  gold edge + check; the preferences switch gold; my chat bubble gold-tinted. `BrandTap` gives the brand controls
  keyboard focus.
- **Layout defects fixed:** profile, photos, location and interests screens had no side gutter (text and chips touched
  the screen edge); every bottom action now sits inside the gutter (`TwinninScreen.padBottomAction`, off for the tab
  bar, Discover's action row and Preferences, which lay themselves out).
- **Not restyled, deliberately:** the five game renderers' composition, material and light (rule 79 — each renderer's
  identity), intensity light, and the semantic state colours (the under-18 and restriction glyphs, success ticks).

**Evidence:** `M11/screens/redesign/` — 48 dark golden screens, 21 dark renders of the remaining screens and game
stages, emulator captures. Flutter 811/811; analyze clean; app-side CI gates 7/7. DEV APK (x86_64 emulator):
`M11/builds/twinnin-dev-redesign-2026-11-28.apk`.

### CR-066 — Photo review in the admin portal (APPROVED by the product owner, 2026-11-28; BUILT on DEV)

**Problem.** A profile photo stays `pending_review` until a human decides, but no human could SEE a photo to decide:
only the reviewer-secret endpoint `media-review` (no UI) or a test script could. The Users tab (CR-062) lists a
photo's state and can take it down, with no image and no approve.

**Built.** `0123_photo_review.sql`: permission `media.review`, owner only (trigger-enforced); `app.media_review_queue`
(pending photos whose upload completed, oldest first, ≤ 50; AUDITED with the photo ids shown) and
`app.media_review_decide` (through the existing `app.review_media`; reviewer `operator:<id>`; a rejection needs a
reason; AUDITED in the same transaction). Endpoint `admin-media` (`queue` with 5-minute SIGNED read links — the
storage path never leaves the server; `decide`, which DELETES a rejected object and reports the delete's own
outcome). Admin portal **Photo review** tab (English only, like Users); the page's CSP admits images from the project
host only. Suite **590** (all checks PASS); hosted **`photo_review_e2e.py` 16/16** (its own synthetic owner operator,
deactivated afterwards; its own synthetic account, deleted with its objects).

**Defect found and fixed (pre-existing).** `_shared/storage.ts` sent `content-type: application/json` on body-less
DELETEs; Storage refuses those (400 "Body cannot be empty"). So **no object delete had ever succeeded** through it —
`media-review` rejections, `media-remove` (a person removing their own photo) and `privacy-storage-cleanup` left
objects behind. Fixed with body-less delete headers; the four functions redeployed. Objects already orphaned by the
old behaviour on DEV have NOT been swept (that is a data-cleanup decision — see CR-067's note).

### CR-067 — DRAFT: signed personal media is served from the CDN cache (raised 2026-11-28, rule 61)

**Observed (hosted DEV, `photo_review_e2e.py`):** a signed read link for a profile photo answered
`cf-cache-status: MISS` then `HIT`; after the object was deleted, the SAME signed link still returned the image
(HTTP 200) from the cache. Rule 47 says personal media is **signed and non-cached**. The cache is keyed to the signed
URL (5-minute token), so a NEW link cannot reach a deleted photo; whether a cached copy outlives the token is NOT yet
measured.

**Options.** (A) Upload with `cache-control: no-store` / `private, max-age=0` on every profile-media object (and
re-set it on existing ones) and re-measure; (B) turn off Smart CDN for the `profile-media` bucket if the plan exposes
it; (C) accept a bounded window equal to the token TTL, with a privacy note. **Recommendation: A, then measure;
B if A does not stop the HIT.** Also decide whether to sweep the orphaned objects CR-066 found.
**Nothing is changed until this is approved.**

### CR-065 — About You screen (owner's reference screenshot, 2026-11-28)

`profile_screen.dart` restyled to the owner's reference: title with its last word in gold (existing string, split on
its last space), a decorative gold profile tile, gold icon + label above each field, rounded charcoal inputs with a
gold edge (brighter on focus), and a full-width metallic-gold Save above the keyboard. **The gender list is now ONE
dropdown**: the field shows the current answer (or the new prompt "Choose one" — fr draft pending) with a chevron
that turns while open; the options open directly beneath it, in the existing order with the existing values; choosing
one closes it; tapping the field or outside closes it unchanged; the selected option is gold with a check, the others
an empty ring. Self-describe, the visibility note, validation, busy and failure states are unchanged.
**Existing defects fixed on the way:** the name/bio hints were passed but never shown; the declared limits (40 / 500 /
60) were never enforced — now enforced, and the bio counted; a new FocusNode was created on every build.
The back control (both kinds) now carries a gold arrow in a brighter gold ring (`BrandGold.ring`), app-wide.
Tests: `profile_building_test` (rule 58 note: the identity list is opened first; new dropdown and limit tests);
Flutter 813/813; goldens regenerated. Evidence: `M11/screens/redesign/emulator-about-you*.png`.

### CR-068 — DRAFT: PhotoGuard (`D:\Photoguard`) for photo MODERATION pre-screening; photo VERIFICATION blocked (raised 2026-12-01)

**Request (product owner, 2026-12-01):** use the separately built PhotoGuard service "for verification and moderation
verification".

**What PhotoGuard is (read, not run, 2026-12-01).** A private FastAPI service, evaluation build 0.1.0, API-key
protected, CPU inference, no outside calls at inference time.
- `POST /v1/moderation/analyze`: one image → OpenNSFW2 score → `APPROVED` (< 0.15), `REVIEW_REQUIRED` or `REJECTED`
  (≥ 0.90). The thresholds are evaluation defaults; the README says they are uncalibrated and that the converted H5
  weights' licence is still under review.
- `POST /v1/verification/analyze`: profile photo + 2–6 selfie frames → YuNet face detection + SFace face embeddings
  → a face-match score. There is no liveness model, and the service never issues `VERIFIED`. SFace's training-data
  provenance is unresolved.

**Part 1 — VERIFICATION: NOT INTEGRATED, and engineering cannot integrate it.** Face matching computes biometric
templates. Rules 12, 64 and 65 and CR-027 decision C: photo and identity verification are not in MVP (no column, no
table, no workflow). Any biometric activation needs the legal and privacy review FIRST (a mandatory pre-activation
gate), and D1, counsel's biometric opinion, is open. A biometric vendor or model is not selected merely because the
architecture could take one. Owner approval alone does not open this gate. It needs its own CR, D1, a privacy
assessment, and consent recorded before capture.

**Part 2 — MODERATION: proposed, not built.** Not biometric (no face template). It is self-hosted, so it adds no
outside processor, but it is a new service component (rule 2), so it needs this CR.
- **Assistive only. PhotoGuard NEVER approves a photo.** Approval stays a named human decision through
  `app.review_media` (rule 55's principle: nothing unattended grants access). A score is stored as a screening
  result beside the photo (model and policy version recorded, rule 45; no image, no embedding). The Photo review
  queue shows the result and sorts flagged photos first.
- **Owner decision 1: `REJECTED` handling.** (a) flag only, a human confirms (recommended until thresholds are
  calibrated); or (b) auto-hide the photo pending human confirmation (it stays `pending_review`, so it is already
  invisible — (b) adds little).
- **Owner decision 2: where it runs on DEV.** (a) a LOCAL worker on this PC: it reads the pending queue through the
  audited operator path, fetches each photo by a short-lived signed link, calls PhotoGuard on `127.0.0.1`, and writes
  the screening result back. No new hosted infrastructure, and DEV holds synthetic photos only. (b) host PhotoGuard
  in a Canadian region the Edge Functions can reach — new infrastructure, cost and a C17 decision. **Recommended: (a)
  for DEV**; (b) only under the production/beta gates (rule 3, CR-049).
- **Carried, not solved here:** licence review of the OpenNSFW2 H5 weights; threshold calibration on labelled,
  consented data; known-CSAM hash matching (PhotoGuard has none), which is a separate provider decision.
**Nothing is built until Part 2 is approved and decisions 1 and 2 are made.**

**CR-068 amendment (product owner, 2026-12-01): "use the implementation directly inside app, not using api".**
On-device inference changes what the result can be trusted for:
- **A score computed on the phone is CLIENT INPUT (rule 6).** A modified app can skip the check or report any score,
  so it can never approve, reject, or reorder the review queue on the server's behalf. On the device it can only be
  an advisory pre-check shown to the person before upload ("this photo may not be accepted"). Server-side human
  review is unchanged, and any server-side screening would still have to run on the server.
- **Verification on the device is still biometric processing** (rules 12, 65). Doing it on the phone does not open
  the legal/privacy gate or D1; Part 1 stays blocked.
- **Distribution sharpens the licence question.** Shipping the OpenNSFW2 weights inside the app binary distributes
  them to every install. The pending weight-licence review must be settled before that, not after.
- **Engineering cost.** Convert the Keras H5 to TFLite (about 23 MB added to the app), add a TFLite plugin (a new
  dependency, which must stay iOS-compatible, rule 72), and add fr-CA copy for the advisory message (French gap
  ratchet 0).
**Still a DRAFT.** Owner decision: (i) an on-device advisory pre-check only; (ii) server-side screening (Part 2);
(iii) both.

**CR-068 — APPROVED as on-device PhotoGuard (product owner's brief, 2026-12-01); DEV proof of concept BUILT.**
No server, no hosting, no external AI API. The phone runs PhotoGuard's EXISTING moderation model before upload.
ADVISORY ONLY (rule 6):
- a flagged photo is HELD (not uploaded) with a neutral note (no red, no glyph), and the person may "Choose another
  photo" or "Use this photo";
- every upload still arrives `pending_review` for a named human;
- the score is never sent, stored or logged;
- a check that cannot run never blocks.

Photo verification and face matching are NOT touched (Part 1 stays blocked).
- **Model:** PhotoGuard's pinned `open_nsfw_weights.h5` (SHA-256 checked), Yahoo open_nsfw ResNet-50 1by2, converted
  unchanged to TFLite float16 by `tools/photoguard/export_tflite.py` → `app/assets/models/photoguard_nsfw_f16.tflite`
  (11.8 MB; f32 23.6 MB and int8 6.1 MB evaluated, report in `tools/photoguard/out/report.json`). Runtime
  `tflite_flutter` 0.12.1 (Apache-2.0; Android LiteRT 1.4.0, iOS TensorFlowLiteSwift 2.12), plus `image` 4.5.4.
  Both are imported by ONE file, `lib/domain/tflite_photo_screening.dart`. LiteRT's unused GPU delegate is excluded
  from packaging. tflite_flutter's Kotlin JVM target is pinned to 11 in `android/build.gradle.kts`.
- **Advisory threshold 0.15** = PhotoGuard's approve-below default. PROVISIONAL (uncalibrated).
- **Emulator (x86_64, `integration_test/photoguard_test.dart`, PASS):**
  - parity with the host Keras model within 0.012 on four benign fixtures;
  - first call (model load) 1.6–1.8 s; warm screen ≈ 200 ms median; a 12-megapixel photo ≈ 210 ms (the engine
    decodes straight to 256×256 — full-size Dart decode had peaked at ~660 MB);
  - resident memory +~100 MB once loaded, peak ≈ +170 MB.
  An emulator is not a phone; physical-device timing is deferred with all device testing.
- **Size:** release APK (all ABIs) 78.1 MB, of which PhotoGuard is ≈ 25 MB (model 11.8 MB + LiteRT 4.3/2.9/6.1 MB for
  arm64/armv7/x86_64 + ~0.3 MB Dart). Per-device arm64 download ≈ +16.5 MB. The int8 model would save 5.7 MB at
  lower fidelity.
- **Licences:**
  - Yahoo open_nsfw code: BSD-2-Clause, "Copyright 2016, Yahoo Inc.". It requires the notice to be reproduced in
    binary distributions.
  - opennsfw2: MIT, "Copyright (c) 2021 Bosco Yung".
  - Neither Yahoo, opennsfw2 nor the TF1 conversion it references states a licence for the WEIGHTS, and opennsfw2
    does not state the weights' conversion lineage.
  - **Release precondition:** counsel/owner confirmation that the weights may be redistributed commercially inside
    the app, plus the notices in the app's licences page. DEV only until then.
- **Tests:**
  - `test/photo_screening_test.dart` 8/8 (hold, use anyway, choose another, never blocks, one importer, no score in
    the upload path);
  - Flutter 822/822;
  - CI gates: calling_privacy, calling_privacy_selftest, firebase_allowlist, flags_never_decide, fr_review,
    harness_integrity, logging_rule, matching_coverage, migration_lint, notification_payload, race_regression,
    safety_never_paywalled and schema_qualification all PASS;
  - sql_suites_container, rollback_recovery and rollback_recovery_container NOT RUN (no backend change).
- **New fr-CA:** 5 strings drafted, pending the owner (pending list 66).
- **Limits on automatic approval:**
  - a client score can be skipped or forged, so it can never approve, reject or reorder on the server;
  - only benign images were checked (calibration needs labelled, consented data);
  - no CSAM hash matching.
  Server-trusted screening needs a separate approval (Part 2).

### CR-065 — TWINNIN UI redesign guide v2 (owner's `TWINNIN_UI_REDESIGN_README (1).md`, 2026-12-01/02): P0 tabs BUILT on DEV

**Discover (§3.1).**
- The candidate's REAL approved photos now fill the screen, fetched through the existing `media-list` endpoint.
  Discover had always shown the warm stand-in field with a developer "PLACEHOLDER" label.
- Photo segments at the top; tapping the left or right edge changes photo.
- **View profile** (48 dp) opens a new full profile, DS-02, which had been a no-op: every photo, the band, the full
  bio and the same three actions.
- Still full-bleed. Rule 22 has no general-purpose card, so the photograph does the work of the guide's "portrait
  card".

**Match moment.** Now says "Play a game to start talking", reusing the approved Connections string.

**Play (§3.2).**
- A Game Now hero ("Play now" / "Find someone to play with"), the one gold fill.
- Continue Playing, then invitations, as panel rows.
- Each match with the five games as tiles, one glyph per game. Titles are unchanged; no descriptions exist and none
  were written (game content is the owner's).
- Defect fixed: the lobby floated to mid-screen inside the shell's AnimatedSwitcher.

**Connections (§3.3).**
- Gold-edged panels, approved-photo avatars (`features/shared/person_avatar.dart`), and CONNECTED / MATCHES sections.
- On a connection, Messages is the primary action, and voice / video / plan a date are a compact row of labelled
  controls. Safety stays a titled section on the same surface.

**You (§3.4).**
- A header with the person's own photo, name and Edit profile.
- The status banner opens the five separate statuses on their own page, `AccountStatusScreen` (CR-063's cards,
  unchanged).
- Grouped sections: Your profile, Settings, Safety and privacy, and Help & support.
- No completion percentage. No Membership row: the pricing gate is not opened, and no existing screen exists for it.

**Match → Play → Chat (guide §4): ALREADY SERVER-ENFORCED — not rebuilt.**
- `app.conversation_access` refuses any send into a non-persistent conversation, or one without an active
  connection. It also refuses a sender or counterparty who isn't eligible, and a blocked pair.
- Restriction gates sit on top of that (0085).
- `app.record_keep_talking` requires a `complete` session. `app.create_connection_for_pair` (block guard, `for update`,
  idempotent) is the ONLY path that creates a connection and a persistent conversation.
- Game Now creates no match; only 0020 inserts matches.
- Existing chats are untouched.

**Verification:**
- Flutter 824/824. Hit-target and French-layout suites pass; a 44 dp View profile was caught and fixed at 48 dp.
- Goldens regenerated, plus a new `you-tab-grouped-dark`. The five-concepts golden now renders the status page.
- Hosted `chat_e2e.py` **123/123 PASS** on DEV.
- `game_session_e2e.py` and SQL suites 190 / 260 / 270 / 400 / 480 / 550: **NOT RUN** (Docker Desktop not running).
- CI file gates: calling_privacy, calling_privacy_selftest, firebase_allowlist, flags_never_decide, fr_review,
  harness_integrity, logging_rule, matching_coverage, migration_lint, notification_payload, race_regression,
  safety_never_paywalled and schema_qualification all PASS. sql_suites_container, rollback_recovery and
  rollback_recovery_container NOT RUN.
- New fr-CA drafts: 4, pending (70 total).

**Dependencies recorded, not built:**
- Connection list states (game in progress / decision pending) and message previews need data `connections-list`
  does not carry.
- Game descriptions are owner content.
- `app.servable_media` checks the viewer's eligibility but NOT a block, contrary to its own comment — a backend
  finding, raised here and not changed.

**Redesign v2, P1 (2026-12-02):**
- **Discover is ONE screen** (owner: the profile must not open a separate screen with a back button).
  - The first view is the photo, with name, age and distance.
  - Scrolling down, or View profile (which only scrolls), shows the whole bio and the other photos. The bio appears
    once, below the photo.
  - Pass, Like and Invite stay fixed at the bottom.
  - DS-02 `candidate_profile_screen.dart` is DELETED.
- **Safety Centre (§3.5).**
  - `features/safety/safety_centre_screen.dart` is a ProtectedSurface. It groups support lines, blocked accounts, a
    "Report or block someone" EXPLANATION row (a report starts from the person it is about), the restriction notice
    when one applies, privacy and data, and Help.
  - On the You tab, Safety and privacy now shows "Safety centre" plus Privacy and your data.
  - Shared `features/shared/settings_group.dart`: information rows are their own semantics node (a merge defect was
    caught by the test).
- **Photos (§3.11).** A 3×2 grid of portrait slots with the real review state as a chip (existing copy), a 48 dp remove
  control and gold "+" empty slots. The "Add a photo" control stays.
- **Not changed:** Keep Talking / chemistry (§3.7) was reviewed and its approved composition kept. Onboarding (§3.6)
  had already been redesigned.
- **Tests:** Flutter 830/830, including `test/redesign_p1_test.dart` (no route pushed by View profile; no dead report
  control; restriction row only when restricted). Goldens regenerated, plus `safety-centre-dark`.
- **New fr-CA:** 8 Safety Centre strings drafted, pending.

**Sign-in methods (product owner, 2026-12-02): Google (Gmail) or a phone number on Android; Sign in with Apple
ADDITIONALLY on iOS only.**
- **ON-05 layout:** Continue with Google first; Continue with Apple when offered; the separation note (concept 2 is not
  concept 1); "or"; the phone-number field; then "Send me a code" (the one gold fill).
- **Email:** the email-code option is no longer on this screen. The server's email path is untouched, and nothing in
  the backend changed.
- **Apple:**
  - Uses the SAME provider hand-off as Google (`_signInWith('apple')`).
  - Offered only when `defaultTargetPlatform == iOS` AND the build sets `TWINNIN_APPLE_SIGNIN=enabled`.
  - **DEV's Supabase Apple provider is NOT configured** (`external_apple_enabled = false`). It needs an Apple
    Developer account (Services ID + key), and Apple's own setup is the owner's. Until then the button is absent,
    never inert.
  - iOS still has no OAuth implementation (the Android channel only); that arrives with the macOS build.
- **Tests:** Flutter 833/833 (new: Android shows Google + phone with no email and no Apple; Apple shown and wired when
  given; the router's iOS + flag gate). `harness_geometry_test` updated under rule 58 (the field is now always the
  phone field). Goldens regenerated.
- **New fr-CA:** 2 strings drafted, pending.
- **Emulator capture NOT taken:** the emulator crashed (exit 139) before install.

### CR-069 — Welcome: the sub-headline removed; F5's "explains the game differentiator" no longer met on ON-02 (APPROVED by the product owner, 2026-12-02 — "Remove sub headline", then option 1 "remove it anyway")

- **Problem.** The owner asked for the Welcome sub-headline ("Meet someone through games, conversations and real
  connections.") to be removed. It was the only line on ON-02 that names games. Rule 20 (M1, F5 rejected) says the
  welcome screen that explains the game differentiator before signup is never removed.
- **Decision.** Remove the sub-headline. The Welcome screen itself stays (F5 stays rejected in that sense), but it no
  longer states the game differentiator before signup. The owner was told this explicitly and chose it.
- **Change.** `welcome_screen.dart` no longer renders `welcomeDescription`; the string stays in the catalogue (en and
  its approved fr-CA), unused, so it can return without a new review. `welcome_screen_test.dart` asserts it is gone
  (rule 58 note). Goldens regenerated. CLAUDE.md rule 20 carries a one-line amendment. M1 is unedited (frozen).
- **Same day, same screen:** the headline became "Less Swiping." / "More Sparking." (owner spec), two native text
  lines, line 2 italic in a champagne-gold gradient; fr-CA drafted and pending. Font: Fraunces until Playfair Display
  is bundled (download not yet approved). The owner's background artwork (`assets/images/backgrounds/welcome.png`) is
  on the screen under a bottom-weighted scrim; with artwork the empty logo ring is omitted and the wordmark sits with
  the headline.

- **Logo (owner, 2026-12-03).** The owner's logo (`assets/images/app_icon/Twinning Logo.png`, 1254 px, transparent)
  fills the Welcome screen's reserved logo slot (resized copy `assets/images/logo/twinnin_logo.png`, 480 px) and is
  the Android launcher icon (legacy mipmaps on #090909 plus an adaptive icon, logo inside the safe zone). A **DEV
  working asset only**: the final logo, splash and store assets stay blocked pending CIPO + USPTO trademark clearance
  (D-M2-37). iOS icons are not set (no macOS build yet).

**Onboarding mockups (product owner, 2026-12-03): the location step (ON-03) and the sign-in step (ON-05).**
- Shared, in `brand_gold.dart`: painted ruby waves top and bottom (`BrandFrame(waves: true)`, new `ruby`/`rubyDeep`
  tokens, decoration only), `BrandLogoHeader` (back control + the owner's DEV logo + gold wordmark), and
  `BrandTwoToneTitle` (the approved title split by WORD, last words gold — no new copy), and a `provider` button kind.
- ON-03: "YOUR LOCATION" as a pin pill, centred two-tone title, field labels with globe / pin icons. Behaviour unchanged.
- ON-05: moved onto the black-and-gold frame; Google as a charcoal provider pill; "or" between hairlines; a phone field
  with the chosen country's flag and a fixed **+1** (no dropdown: Canada and the US share +1). The number is sent as
  E.164 (`+1` + ten digits; a typed leading 1 is accepted). The separate provider note is gone — the body already says
  the account is separate from age (rule 64).
- **Not done:** the Google "G" mark (Google's trademark artwork; only from Google's official file, download not yet
  approved). All copy is the existing approved en/fr-CA; no new strings.
- Tests: Flutter 837/837. Rule-58 notes in `onboarding_measurement_test` (types a synthetic +1 number, not an email),
  `harness_geometry_test` (finds the field by its accessibility node), `redesign_p1_test` (checks the body's age
  separation). New goldens `on-03-location-brand`, `on-05-contact-brand`; ON-05 goldens regenerated.
- **Google "G" added (owner, 2026-12-03 — "yes download the Google logo").** Downloaded Google's official sign-in
  branding assets (`developers.google.com/static/identity/images/signin-assets.zip`, 855 KB); the "G" was cut unchanged
  from the dark icon-only button (@4x) with only its dark circle made transparent:
  `assets/images/icons/google/google_g.png` (80 px, shown at 20 dp) with a README stating its source and terms.
  `BrandButton` gained an optional decorative `leading` mark.
- **Provider button styled to the owner's design (2026-12-03).** `BrandButtonKind.provider`: a metallic-gold gradient
  ring (brightest at the centre), a warm gold glow around it, a near-black fill a touch lighter at the top, a larger
  label and a 26 dp "G". The glow is light around the ring (CR-065's identity), owner-directed. Golden note:
  flutter_test draws shadows without blur by default, so `on-05-contact-brand` re-enables them for that one render.
- **Provider button revised (owner, 2026-12-03).** Ring, fill and inset edge now use the exact values of the owner's
  reference project (`D:/Narrate/narrate` `GradientBorderCard`): a diagonal gold ring, brightest top-left. **No light
  outside the border** (owner: "the shadow shouldnt be outside the button border"): the outer glow is removed and
  replaced by a subtle radial glow INSIDE the ring at its top-left (`BrandGold.providerInnerGlow`). Flutter 837/837.
- **About You redesigned to the owner's mockup (2026-12-03).** `ProfileScreen` moved onto the ruby-wave brand frame
  with the logo header; in ONBOARDING (the flow passes `step`) it reads "Let’s make your first impression", shows the
  profile flow's REAL progress (step 1 of 4: about, interests, photos, location — derived from the flow's own steps),
  and its action is Continue; editing from You keeps "About you" and Save with no progress. A LIVE preview shows the
  name and line as typed with a placeholder avatar (no invented photo). Each field has a glyph tile and a prompt; three
  line starters insert an editable OPENING PHRASE after any existing text (never a written bio; never past 500). The
  gender question states it is used for matching and not shown as a label (rule 20 unchanged: same list, no trans
  option folded in). Fields, limits and validation unchanged; no step added (rule 19). The sparkle is an icon, not an
  emoji (rule 29). 15 new strings, fr-CA drafts PENDING (register: 97). Defect found and fixed in passing: the shared
  failure line needs a Twinnin surface and threw on the brand frame, so the refusal line is drawn locally. Two
  dropdown tests now settle the page scroll (rule-58 note in the test). Flutter 838/838; golden `pb-about-brand`.
- **All four profile steps on one frame, and Back fixed (owner, 2026-12-03).** New `BrandStepScreen`
  (`design/components/brand_step.dart`): ruby-wave frame, logo header with Back, the flow's real progress, a two-tone
  title, each step's OWN content, the action pinned above the keyboard; it provides the dark Workshop surface so the
  steps' existing text and pills render unchanged. Interests (step 2), Photos (step 3) and Location (step 4) moved onto
  it; their content, limits and copy are unchanged; onboarding actions read Continue, editing from You keeps Save/Done.
  **Defect fixed — "i cant go back":** the onboarding steps drew a back arrow wired to nothing. Back now goes to the
  previous step (`ProfileController.back`, plus the system Back via `PopScope`); nothing saved is undone; About You
  shows the answers entered this session (memory only, never stored or logged); Continue from a revisited step moves
  ONE step on, never to wherever readiness would jump. No Back on the first step. No new strings. Tests:
  `profile_back_test.dart` (3); goldens `pb-interests-brand`, `pb-photos-brand`, `pl-location-brand`. Flutter 844/844.
- **Interests styled to the owner's mockup (2026-12-03).** Each category: a gold glyph and bold heading over a panel
  (warm near-black lit from above, thin gold edge, radius 28). Each tag: a dark pill with a dim gold edge and its own
  glyph (a client-side map of the 84 M1 codes; an unknown code simply has no glyph); chosen = bright gold edge, a soft
  gold glow and a gold check, never colour alone. The count moved above Continue ("N interests selected"); the bound
  is in the intro "(3 – 10)". **Copy deliberately differs from the mockup:** "so we can suggest better matches and
  games" was NOT used — nothing in the app or server reads interests for matching or games today, so the intro says
  only "to show what you’re into". The mockup's photo collage is not built (no such artwork in the repo). Tags keep a
  48 dp minimum height (CR-031), so fewer fit per row than in the mockup. 2 new strings (fr-CA drafts pending, register
  99). Two count tests updated with a rule-58 note. Flutter 844/844.
- **Two defects from the emulator (owner, 2026-12-03).** (1) **Interest labels in French for English accounts:**
  `interests-list` selected `coalesce(label_fr, label_en)` for everyone, so once 0088 filled `label_fr` every account
  got French while `label_locale` said `en`. Now French only for an `fr-CA` account with a French label. Deployed to
  DEV (v67); `profile_media_e2e.py` gained a check that an English label is English — hosted run 37/37 PASS.
  (2) **Dark-red rectangles in the interest panels:** the ruby waves' `MaskFilter.blur` glow smeared into blocks behind
  scrolling content on the emulator's Impeller (OpenGL ES) renderer; a still capture showed clean panels. The glow is
  now layered fading strokes (no blur) and the waves sit in their own `RepaintBoundary`. Goldens regenerated (tests
  draw the glow now, where the blur was off before). Flutter 844/844.

- **Location step rewritten with the owner's copy (owner, 2026-12-03).** Title "Your next spark could be closer than you
  think.", a "Your privacy comes first." heading over the precision facts, "Find My Spark" / "Maybe Later" together
  at the bottom. The two emoji became icons (rule 29). Two claims were NOT carried over because Discover does not do
  them: matching people "who share your interests" and "enjoy the same games" (the feed is unranked). "Your location
  stays private" became "Other members never see where you are, only a rough distance", because a distance band IS
  shown. The "a few kilometres" precision fact is kept. `location_step_test.dart` looks for the new wording (rule-58
  note); golden regenerated. Flutter 844/844. **`fr_review` gate FAILS:** five strings the owner had approved in French
  (locationTitle, locationWhy, locationPrecision, locationShare, locationSkip) are now STALE and need the owner's
  re-approval; one new string (locationPrivacyHeading) is a pending draft. Claude does not edit the ledger.
- **Non-blocking photo onboarding and REPLACE (owner, 2026-12-04; built on DEV).** Continuing past the photo step
  never waited for a moderator (it already moved on with a waiting photo); this adds the owner's screen and a safe
  Replace. **Screen:** after an upload the photo is shown large with its server state, "Only you can see this photo
  until it's approved.", **Replace Photo** and the primary **Wait for Review — Continue** (plain Continue once one is
  approved; "Add a photo" when there is none). A not-approved photo stays visible to its owner as a state (no image —
  it was deleted at rejection) with Replace, and can be dismissed. Tapping a tile shows it large. Same screen from You.
  **Server (`0124_photo_replacement.sql`):** `media-slot` takes `replaces`; only a WAITING (uploaded) or NOT-APPROVED
  photo can be replaced, never an approved one. Claiming changes nothing visible: the unconfirmed replacement holds no
  place, is served to nobody and is not counted. `media-confirm` SWAPS in one transaction
  (`app.complete_media_upload`): the original is locked, re-checked, retired (`removed`, or stays `rejected` and is
  marked retired — who decided is kept), the new row confirmed into its place as `pending_review` with NOTHING
  inherited, and `media.replaced` audited (ids only). The retired object is deleted after the swap, best effort, as
  `media-remove` does. A repeated claim abandons the earlier one; a unique index allows one confirmed replacement per
  photo; an original removed meanwhile is never swapped (409 `replacement_stale`, the stale object deleted). Discover
  still needs an APPROVED photo (`profile_completeness` unchanged except that an in-flight replacement is not counted
  as a second waiting photo). PhotoGuard unchanged and still advisory; no provider, hosting or model change.
  **App:** Replace uses the same picker and on-device check; cancel changes nothing; a failed upload keeps the original
  and says so; one operation at a time, so repeated taps start one upload. 6 new strings (fr-CA drafts, pending).
  **Evidence:** SQL suite **600** new (32 checks) — all 367 assertions PASS in the container; hosted
  **`photo_replace_e2e.py` 42/42** on DEV (synthetic Alice/Bob; paced under the 20/min media-write limit, which was not
  changed); `profile_media_e2e.py` 37/37 after its reset was narrowed to live photos (rule-58 note: the new run leaves
  retired rejected rows on the shared account). Flutter **858/858** (new `photo_replace_test.dart` 13; two
  profile-building assertions and two fakes updated with rule-58 notes); goldens `pb-photos-brand` regenerated and
  `pb-photos-waiting-brand` added. **Not covered:** the reviewer-secret path of `media-review` (secret unset on this
  machine — rejections went through `app.review_media`; the admin portal path is CR-066's and unchanged); the emulator
  check is the owner's (Claude does not drive the app).
- **Photo review friction removed from onboarding (owner, 2026-12-04, same day as the entry above).** Onboarding's
  photo step no longer shows review status: after an upload the photo is shown large with **"Photo added"** (a fact
  about the upload, implying nothing about who can see it), **Replace Photo** and a gold **Continue**. The
  "Waiting for review" chips, the "only you can see" note, the waiting count, the "not shown to anyone" caption and the
  "Wait for Review — Continue" label are gone from onboarding (that string was retired). The intro "Someone checks
  every photo before anyone else sees it" stays, so nothing implies the photo is public. A NOT-APPROVED photo is never
  called "added" — it still says so. **My Photos (from You) keeps every accurate state** (waiting, approved, not
  approved, and the captions). **Blocking check (item 9):** nothing blocked a pending photo — the router counts a
  waiting photo as the step done, the server's photo step is satisfied by a pending OR approved photo, and Discover
  does not require the VIEWER's profile to be complete (0036). What remains is visibility, kept on purpose: a profile
  is shown to others (Discover, Game Now pairing) only with an APPROVED photo. No server, PhotoGuard or moderation
  change. Tests: `photo_replace_test.dart` onboarding test rewritten and a My Photos test added (rule-58 note: the
  state assertions moved with the state); golden `pb-photos-waiting-brand` replaced by `pb-photos-added-brand`.
  Flutter **859/859**; analyze no errors/warnings. 1 new string ("Photo added", fr-CA draft pending).
- **My Photos redesigned, with reorder and main photo (owner, 2026-12-04; built on DEV).** You → My Photos is now
  `MyPhotosScreen` (onboarding keeps `PhotosScreen`, untouched): a compact header (back, two-tone "My photos", "n of 6")
  inside the gutter; a responsive 3-column portrait grid of six places; the first photo marked **Main photo** (gold
  chip and metal edge); SMALL "Pending review" / "Not approved" chips on tiles (approved needs none); no review
  sentence on the page ("Someone checks every photo…" removed here). Opening a photo shows its detail (the full review
  explanation appears only there) and its actions: **Make main photo**, **Move earlier / later**, **Replace** (waiting
  or not-approved only — never an approved photo; the 0124 swap, nothing inherited), **Remove**. Live photos can be
  held and dragged onto another to reorder (the sheet's actions are the non-gesture equivalent). One gold "Add a photo"
  pinned above the gesture bar. **Server (`0125_photo_order.sql`, new endpoint `media-reorder`):** the only missing
  capability — a photo's position was set once at upload. `app.reorder_media` takes the FULL order of the caller's own
  live photos (each once; anything else refused, nothing moves); position 0 is the main photo. ORDER IS NEVER APPROVAL:
  others are still served approved photos only, in that order — a waiting photo moved first is the main photo for
  others only once approved, and the sheet says so. The one-photo-per-place rule moved from a partial unique index to
  an equivalent EXCLUDE constraint, DEFERRABLE INITIALLY IMMEDIATE, so a swap can be saved in one transaction while
  every other writer is checked immediately as before (23P01; `media-confirm` maps it). `media-reorder` is classified
  `profile.edit` (restriction) and `profile_write_minute` (rate limit). **Clipping (item 8):** the header, grid and
  button sit inside the 16 dp gutter and BrandFrame's safe area; tested at 320 dp and 200 % text without overflow.
  **Evidence:** SQL suite **610** new (19 checks); all SQL suites PASS in the container; hosted
  **`photo_order_e2e.py` 13/13** and **`photo_replace_e2e.py` 42/42** re-run on DEV; Flutter **869/869** (new
  `my_photos_test.dart` 9); golden `ac-03-my-photos-brand` added. 12 new strings (fr-CA drafts, pending). PhotoGuard,
  review and approved-only visibility unchanged; no external service.
- **Discover redesigned as a vertical profile story (owner, 2026-12-04; built on DEV).** DS-01 is now one profile at a
  time as a scrolling story: compact top bar ("Discover" + **Filters**, which opens the existing preferences); a large
  rounded portrait hero photo with NOTHING drawn over it; name and age (age gold), the distance BAND and the
  beyond-your-distance line UNDER the hero; compact interest tags (one the viewer also chose has a gold edge and a
  check, announced "…, in common" — a fact, never a score); the person's own bio on a rounded passage; their other
  approved photos; a game passage ("Get to know {name} through a game" — the existing Invite to play decision); and an
  end line. Pass / Like / Invite to play stay fixed BELOW the story (never over it). Every like control is the existing
  profile-level Like; nothing opens a chat (match → game → private Keep Talking → chat is unchanged). The next profile
  cross-fades in (reduced motion respected); the story is a lazy list with images decoded near display size; the
  controller now **prefetches the next person's photo links** (in memory, one person ahead only, dropped as the feed
  moves — this relaxes the earlier "current person only" choice, still never on disk) and the screen warms that hero
  image. Scrolling down folds the tab labels away (icons and accessibility labels stay); scrolling up restores them.
  **Server:** `discovery-feed` now also returns each candidate's INTERESTS (approved taxonomy labels in the VIEWER's
  language, `shared` where the viewer chose the same tag), only for the people the feed already decided the viewer may
  see — M3 §2.9's approved interest passage, which no endpoint served. Deployed to DEV (verified: 200, 8 candidates,
  every one with an interests list). **Not shown, because the data does not exist:** profile prompt answers,
  lifestyle details, relationship intentions, any verification badge (rule 64: no rolled-up badge; photo and identity
  verification are not in MVP), compatibility numbers or activity indicators — none were invented. **Owner direction
  recorded:** "rounded cards" in Discover (photos and passages use `radius.object`), extending CR-063/CR-065's dark-gold
  amendments of rules 22/71 to this screen; a CR entry should record it. **Tests:** new `discover_story_test.dart`
  (8: identity under the hero, shared-interest semantics, no badge/score/activity text, likes/invite/pass decisions,
  no chat control, band/beyond, Filters, en+fr at 320 dp/200 % text, prefetch hand-over without a second fetch);
  `redesign_p1_test` "View profile scrolls" rewritten (rule-58 note: the control no longer exists; one-screen
  behaviour kept); `hit_target_test` exempts only a control PART-SCROLLED out of a list (rule-58 note — it measured the
  visible sliver; an unclipped short control still fails); semantics fixed so the game passage's button and each like
  control are their own nodes (they had merged into the passage); Filters raised to 48 dp. Goldens:
  `ds-01-story-{top,middle,end}-brand` added; ds-01 and shell goldens regenerated. 9 new strings (fr-CA drafts).
- **Opening screen shows the name under the logo (owner, 2026-12-04; owner chose "match create-account").** Android
  12+'s system splash can only draw an icon (no text under it), so it is now plain black with no icon
  (`values-v31` / `values-night-v31` LaunchTheme, an empty `splash_icon_none` drawable; pre-31 `launch_background` and
  `NormalTheme` black too — no white flash in light mode). The app's own **`LaunchScreen`** then shows the heart logo
  with the gold "Twinnin" wordmark beneath it (same logo and gold sheen as the create-account header) on the ruby-wave
  frame. It is shown ONLY while a stored session restores (`_resume`), capped at 8 s, never a fixed delay — which also
  stops a returning person seeing the welcome screen flash before their own account. Review builds and builds with
  no server skip it. Golden `launch-brand` added; debug APK builds; Flutter 881/881. Logo is the DEV working asset
  (trademark clearance D-M2-37 still pending).
- **Profile prompts — new feature (owner, 2026-12-04: "Build profile prompts"; built on DEV).** A person answers up to
  three questions; the answers appear in their Discover profile story (M3 §2.9's planned "prompt answer set as a
  Fraunces quote"; no such data existed). **Server (`0126_profile_prompts.sql`):** `app.profile_prompt_questions`
  (catalogue, not personal: 12 questions with English text and a French DRAFT, every one `status = 'draft'` — **the
  wording is mine and awaits the owner's approval**; retire, never delete) and `app.profile_prompt_answers` (PERSONAL,
  category `profile`, cascades with the account, exported as own rows; 0-3 per person, 1-150 characters, each question
  once). The only writer is `app.set_profile_prompts` (replaces the whole set). Endpoints `profile-prompts` (catalogue
  in the caller's language with `text_locale`, plus own answers) and `profile-prompts-set` (`profile.edit`,
  `profile_write_minute`); `discovery-feed` adds `prompts` (question in the viewer's language + answer) only for
  people it already lets the viewer see. Answers are never logged (rule 50), scored or translated (rules 9, 31).
  **App:** You → **Profile prompts** (new row) opens an editor — pick a question from a sheet (one already chosen is
  not offered), write the answer with a 0/150 count, Change question / Remove, one Save for the whole set, saved /
  refused said; never an onboarding step (rule 19). The Discover story interleaves the person's words (first prompt,
  bio, other prompts) with their photos, each with the profile-level Like. **Seeded:** `tests/hosted/seed_profile_
  prompts.py` gave all **1,344 synthetic test accounts** 2-3 answers each (3,333 answers) through the domain
  function — invented generic text; `app.is_synthetic_account` gates it and **0 real accounts were touched**.
  Verified on DEV: feed 200 with prompts on 8/8 candidates; `profile-prompts` 200 (12 questions); an unknown question
  refused 400. **Evidence:** SQL suite **620** new (19 checks) — all SQL suites PASS (420/450 privacy registers
  included); new `profile_prompts_test.dart` (5); goldens `profile-prompts-brand` added, ds-01/shell regenerated.
  11 new UI strings + 12 question texts (fr-CA drafts, pending). **Open:** owner approval of the question wording;
  moderation of answers is the same as the bio (reportable; no pre-review, and the admin portal cannot yet clear a
  prompt answer the way CR-062 clears a bio).
- **Launch screen now visible (owner, 2026-12-04: "I can't see the launch screen").** It showed only while a stored
  session restored — a split second, and not at all when signed out. It now stays at least **1.5 s**, and longer only
  while a restore is still running (cap 8 s), in every start path (restore, signed out, review build).

### Chemistry Stories, Discover, Build Your Story & Secret Spark (TWINNIN_CHEMISTRY_STORIES_README, owner 2026-12-04; built on DEV)

**Questions (§2).** `0127`: the 12 profile questions' ENGLISH marked owner-approved (`status = 'approved'` means
English only; French drafts stay pending in the fr-CA ledger). Saving answers now carries the REVISION the editor
loaded (`set_profile_prompts_checked`); a stale save is refused 409 `stale_edit`, never an overwrite. The answers
editor gained Move up / Move down. **Defect found and fixed:** `profile-prompts-set` passed the answers as `$2::jsonb`,
which the driver double-encoded, so every VALID save was refused 400 since 0126 — the earlier hosted checks had only
exercised refusals. Now `$2::text::jsonb`; hosted `profile_prompts_e2e.py` 15/15 (12 questions in order, distinct
picks, reorder persists, stale refused, removal persists, Bob restored).

**Discover — Chemistry Stories (§3).** One continuous story in the canonical order from `domain/story.dart`
(Photo 1 → Q1 → Photo 2 → Q2 → Q3 → Photo 3 → Photo 4, extra photos after Photo 4, missing items skipped, never a
stand-in), with chapter markers First Impression / Beyond the Photo / Let's Connect and a thin gold progress line.
SPARK replaces the hearts (the existing Like, never a chat unlock); three rotating answer-card layouts; ONE compact bar
below the story (Pass, Spark); ONE game-led Chemistry Invitation at the end ("Spark and invite to play" = the existing
invite-to-play, itself a like — a match still needs both, verified in `record_discovery_decision`, so no rewiring was
needed). Verification badge: none (none exists; rule 64). Preview mode marks waiting photos "only you can see this".

**Build Your Story (§4).** A new OPTIONAL onboarding step after Photos (profile flow is now 5 steps; nothing new is
mandatory; readiness unchanged) and You → Edit Profile → **Edit story** (also a You row). Shows the canonical slots
with empty ones named, opens My Photos (add/replace/remove/reorder, 0125) and the answers editor, previews the story,
and holds the Secret Spark section. Saves are server-side; leaving and returning loses nothing saved.

**Secret Spark (§5).** `0127` + `0128`: `app.secret_sparks` (own table, PRIVATE `secret-spark` bucket created on DEV,
one live per person, the same human review via a unified queue `media_review_queue_all`/`media_review_decide_any` —
the admin portal labels it), `app.secret_spark_grants` (per image VERSION, owner-made, revocable; a replacement or
removal revokes all; a block or an ended connection revokes by trigger). EVERY read goes through
`app.secret_spark_access` (identity, active connection with an open PERSISTENT conversation, both interactive, neither
restricted from messaging, no block, owner's current APPROVED image, active grant for THIS viewer and THIS version) and
gets a 60-second `no-store` link; one 404 for every refusal. Endpoints: `secret-spark-status|slot|confirm|remove|grant|
revoke|view|shared` (classified in `restriction.ts`/`ratelimit.ts`; remove/revoke never restricted). Discover shows only
a yes/no teaser flag (a lock and words, no image-derived anything). Connection screen: Share / Stop sharing (approved
image, unlocked chat, explicit tap only) and View (only when the server says shared). Privacy: both tables in the
inventory and export rules (never the other person's id), the bucket in the storage inventory, storage cleanup and
deletion planning extended, the cleanup worker allowlists the new bucket. Honest limits stated in-app: a shared photo
can still be photographed or screenshotted; revocation stops every later view, an issued link lasts ≤ 60 s.

**Evidence.** SQL: suites 620 (C1 re-pinned with a rule-58 note) and **630 new (40 checks)** — all suites PASS in the
container; it caught one real gap (trigger functions executable by client roles), fixed before DEV. Hosted on DEV:
**`secret_spark_e2e.py` 31/31** (waiting/approved/shared/stranger/revoked/closed chat/block/replacement/removal,
public and unsigned object URLs refused, bytes served only through the signed view), `profile_prompts_e2e.py` 15/15,
plus re-runs of the photo suites. Flutter: new `story_order_test` (4), `chemistry_stories_test` (10), updated tests
with rule-58 notes (5-step flow, Spark labels, invitation at the end); goldens for the full story scroll
(top/middle/lower/photos/end), story editor + Secret Spark section, preview, authorised reveal (synthetic image),
refused view, small phone at 200 % text. 66 new strings (fr-CA drafts, pending). **Not done by Claude:** emulator runs
(the owner runs the emulator), physical-device and iOS testing (deferred), independent pen test. **Open:** the
reviewer-secret path for Secret Spark review is not built (review is through the admin portal queue only).

### CR-070 — Photo publication policy: seamless upload on DEV for synthetic accounts; human review kept for real people, flagged, uncertain and reported photos (APPROVED by the product owner, 2026-12-05; BUILT on DEV)

**Problem.** Rule 82's CR-066 and CR-068 text made human approval mandatory for every photo ("every photo still waits
for a named human"; "Approval remains the ONLY route to another user seeing a photo"), borrowing rule 55's principle
that nothing unattended grants access. The owner's product direction is a seamless upload like other dating apps, and
on DEV the owner had to open the admin portal for every synthetic test photo.

**Decision (owner, 2026-12-05).** (1) On DEV, synthetic test fixtures become visible automatically. (2) PhotoGuard keeps
running on the device before upload. (3) Its result is never server authorisation. (4) Ordinary uploads feel immediate.
(5) Manual review stays for flagged, reported and uncertain photos. (6) Replace/remove at any time. (7) Server-side
privacy, access control, reporting and removal preserved. (8) **No unrestricted automatic publication for real users
until a trustworthy moderation mechanism exists.** (9) No separate PhotoGuard server. (10) My Photos design and Chemistry
Stories unchanged.

**What changed (0129).**
- `policy.photo_publication`: versioned, append-only policy data (rule 7), changed only through
  `policy.set_photo_publication` (approver + reason, audited). Two modes, **no third**: `human_review` (the seeded
  default — every environment starts here) and `synthetic_auto` (publishes a photo only when the account is
  **synthetic** by `app.is_synthetic_account`: every login identifier reserved for fiction, `.invalid` or 555-01xx).
  A real person's account is never synthetic, so **no mode publishes a real person's photo**; adding one needs a new CR
  naming the server-side moderation mechanism it relies on. DEV is at version 2 = `synthetic_auto` (approver: product
  owner, 2026-12-05).
- `app.publish_on_upload`, called by `media-confirm` after the upload is confirmed: publishes only when the mode is
  `synthetic_auto` **and** the account is synthetic **and** nobody has an open report about the person **and** the client
  did not hold it. The row records `published_by_policy` (the version), `reviewed_by = policy:photo_publication:vN`, and
  the publication is audited with its policy version in the same transaction (rules 44, 45). A failure leaves the photo
  waiting.
- **PhotoGuard's hold** (CR-068 amended): the client sends `hold_for_review` — one bit, true when PhotoGuard flagged the
  photo and the person uploaded it anyway, or when the check could not run (uncertain). It can only **add** review; it
  never publishes. The score is still never sent, stored or logged. A modified app that omits the bit changes nothing
  for a real person.
- **Reports**: a new report about a person sends their policy-published photos back to the admin review queue
  (`rereview_requested_at`); they stay visible until a human decides; Keep clears it, Reject takes the photo down and
  its object is deleted. A person with an open report is never auto-published. Human-approved photos are unaffected.
- `app.publish_waiting_synthetic()` published the synthetic photos already waiting when DEV switched (6 published).
- **Unchanged:** Secret Spark keeps mandatory human review; only `approved` photos are served to another person
  (`app.servable_media`); replace/remove (0124/0125); the admin portal review (CR-066) for everything still waiting;
  PhotoGuard model, threshold and licensing (CR-068); My Photos and Chemistry Stories UI. App copy ("Someone checks
  every photo…") is unchanged — it remains true for real people; changing it would need new fr-CA approval.

**Rules amended.** Rule 55 is about **verification** state and is unchanged; its "nothing unattended grants access"
principle no longer extends to photo publication **for synthetic DEV accounts only**. Rule 82's CR-066 sentence
"Approval remains the only route…" now reads: approval (by a human, or by `synthetic_auto` policy for a synthetic
account) is the only route. CR-068's "every photo still waits for a named human" now reads: every **real person's**
photo still waits for a named human.

**Tests.** SQL 640 (44 checks: default human_review; synthetic clear upload published, audited, recorded; real person,
held, null hold, stranger, unconfirmed and reported never published; report re-queue with keep/reject; backfill;
append-only policy; not client surface). Hosted `photo_publication_e2e.py` 18/18 on DEV. The existing hosted photo suites
(replace, order, media, review, security probe, new-user match/journey) test the human-review path and now send
`hold_for_review: true` (rule-58 notes). Flutter `photo_screening_test` asserts the hold bit (clear → no hold; flagged
used anyway, unavailable → hold).

**Remaining blockers to safe automatic publishing for real people** (none built): a **server-side** moderation signal
the server can trust (a classifier the server runs or a provider it calls — a new subprocessor needs a C17 entry, a DPA
and a privacy assessment first, and must not be a separate PhotoGuard hosting server per this decision); calibrated
thresholds on labelled, consented data (PhotoGuard's are uncalibrated); the weights' commercial licence (CR-068);
CSAM hash-matching obligations and a reporting route; an appeal for wrongly removed photos; reviewer staffing and SLA
for the flagged/reported queue; counsel on Quebec Law 25 / PIPEDA for automated decisions about a person's photo;
and CR-067 (signed personal media observed served from the CDN cache) resolved before real people's photos are served.

### CR-071 — No mandatory human approval of ordinary photos (product owner's FINAL decision, 2026-12-05; BUILT on DEV) — supersedes CR-070's DEV setting

**Problem.** CR-070 published only synthetic accounts' photos on DEV; an ordinary (e.g. gmail) account's photo still sat
in "Pending review" until an administrator approved it. The owner: "This is not the experience we approved."

**Decision (owner, 2026-12-05).** Remove mandatory human approval of every ordinary upload for ALL account types on DEV;
no gmail-versus-synthetic distinction; photos appear immediately in My Photos and, when eligible, Discover; PhotoGuard
keeps running on the device with its warning and replacement options; moderation stays for reported, flagged and
suspicious photos; "Pending review" only for a photo genuinely held; the same upload experience for Chemistry Stories
and Secret Spark with their own visibility rules; blocking, reporting, removal, privacy and server-side access control
preserved; client PhotoGuard is never authorisation; **unrestricted production publication stays disabled**; no
separate PhotoGuard server.

**What changed (0130).**
- `policy.environment` — which kind of environment this database is (`dev` / `beta` / `production`). Append-only, set by
  hand with approver and reason, audited, **never set by a migration**; unmarked counts as not-dev. DEV is marked `dev`
  (version 1, product owner, 2026-12-05).
- A third publication mode, **`dev_all_auto`**: publishes ANY account's unheld upload, only while the database is marked
  `dev` — refused when chosen elsewhere AND re-checked at every publication (re-marking a database stops it at once).
  DEV is at photo-publication version 3 = `dev_all_auto`. One decision (`app.policy_may_publish`) serves both kinds of photo.
- **Secret Spark**: `secret-spark-confirm` takes the same `hold_for_review` and calls `app.publish_secret_spark_on_upload`.
  `approved` means SHAREABLE, never visible: `app.secret_spark_access` still requires a grant after chat unlock. A report
  re-queues a policy-approved Secret Spark too; rejecting it on re-review also revokes every share.
- `app.publish_waiting()` published what was waiting (1 photo: the gmail account's). Nothing is waiting on DEV now.
- **Chemistry Stories** uses the profile photos, so it follows automatically; My Photos and the story editor show
  "Pending review" only for a photo whose state is still `pending_review` (held or reported).
- Copy: `photosWhy` and `secretRules` no longer promise that a person checks first ("Keep it you: no nudity and no one
  else's photos. Photos that break the rules are taken down." / "…A photo that breaks them is taken down."). True in
  every environment. French drafts updated; both stay PENDING owner review (neither was in the ledger).
- **Unchanged:** PhotoGuard model, threshold, licence status and warning/replace UI (CR-068); only `approved` photos are
  served to another person; blocking, reports, removal, deletion, signed media and the admin portal review (CR-066) for
  held and reported photos; My Photos and Chemistry Stories design.

**Rules amended.** Rule 55 governs verification only. CR-066: the admin review is for held, reported and re-reported
photos (and every photo outside DEV). CR-068/CR-070: PhotoGuard's hold adds review; outside a database marked `dev`
every photo still waits for a named human.

**Residual moderation risk on DEV (documented, accepted by the owner).** `hold_for_review` is sent by the client, so a
modified app — or a phone where the check is skipped — can publish an explicit or someone else's photo with no human
having seen it. Detection then depends on another person reporting it (which re-queues it) and on an operator acting.
There is no server-side classifier, no hash matching, and PhotoGuard's thresholds are uncalibrated. This is acceptable
only because DEV holds synthetic and test data.

**Before automatic publication may be enabled for real people (beta or production)** — none built: a server-side
moderation signal the server can trust (any provider is a new subprocessor: C17 entry, DPA and privacy assessment first;
not a separate PhotoGuard hosting server); calibrated thresholds on labelled, consented data; the PhotoGuard weights'
commercial licence (CR-068); CSAM hash-matching and a reporting route; an appeal for wrongly removed photos; reviewer
staffing and SLA for the held/reported queue; counsel on Quebec Law 25 / PIPEDA automated decisions; CR-067 (signed
personal media served from the CDN cache) resolved; and a new CR adding a mode for that environment — `dev_all_auto` can
never be used there, and a beta or production database must never be marked `dev`.

**Tests.** SQL 650 (36 checks) + 640 (CR-070) — all 64 suites PASS; hosted `photo_publication_e2e.py` 22/22 (dev_all_auto,
dev marker, Secret Spark approved-but-not-visible, held waits); existing hosted photo suites send `hold_for_review: true`
to keep testing the human path (rule-58 notes); `secret_spark_e2e` 31/31. Three goldens regenerated for the new copy.

### CR-072 — PhotoGuard: ordinary swimwear is not a violation; three bands; calibration before any threshold moves (product owner, 2026-12-05; BUILT on DEV)

**Problem.** An ordinary bikini photo got PhotoGuard's "might not meet our photo guidelines" note in My Photos, and the
note said "a person reviews every photo before anyone else sees it" — no longer true after CR-071.

**Investigation.** The app compared PhotoGuard's single score with one threshold, 0.15. That number is PhotoGuard's
`PHOTOGUARD_NSFW_APPROVE_BELOW` *evaluation default*; PhotoGuard's README says its thresholds are uncalibrated and need
labelled, consented data. The model (OpenNSFW2) outputs ONE "not safe for work" probability with no swimwear/nudity
distinction, and it was only ever scored on four benign fixtures (astronaut, landscape, gradient, checker). Its
false-positive rate on swimwear, gym or fashion photos has **never been measured**. PhotoGuard's
`private_training` set (manifest + rights) is **empty**. So the threshold was not raised: nothing justifies a number.

**What changed.**
- `lib/domain/photo_screening.dart`: three bands using PhotoGuard's own two existing defaults, **both unchanged**
  (`APPROVE_BELOW` 0.15, `REJECT_AT` 0.90) — PhotoGuard's API already means approve / review / reject by them:
  `clear` (< 0.15) uploads with no hold; **`uncertain` (0.15 to < 0.90) — e.g. swimwear — shows NO warning, uploads
  at once and is held for a person** (owner item 8: never published on the model's say-so); `likelyViolation` (≥ 0.90)
  shows the neutral note (choose another / use anyway → held). `unavailable` behaves as uncertain. `uncertain` is never
  called a violation anywhere; the model gives a likelihood, never a confirmed violation.
- Profile photos and Secret Spark use the same banding (same controllers' logic). Chemistry Stories UI unchanged.
- Copy `photoCheckBody`: "…If this photo is fine, you can still use it. A person will check it before others can see
  it." — true of THAT photo (used anyway = held); it no longer claims every photo is reviewed. French draft updated,
  pending owner review.
- `tools/photoguard/calibrate.py` (new): reads PhotoGuard's rights-checked manifest through PhotoGuard's own validator
  (adults only, current rights, hashes, labels `allowed` incl. swimwear/gym, `explicit_nudity`, `sexual_activity`,
  `ambiguous`, per-image scenario), scores with the SHIPPED model, and reports per-label/per-scenario score quantiles and,
  per candidate threshold, how often allowed and swimwear/gym/fashion photos would be held or warned and how often
  prohibited images would come out clear; it suggests values but **changes nothing**. It refuses on an invalid or thin
  set (today: `empty_dataset`). `--self-test` checks its arithmetic.
- Server unchanged: a held photo waits for a person (CR-071); production auto-publication stays disabled.

**What this does NOT do (and why).** It does not make the model *distinguish* swimwear from nudity — a single-score
model cannot; it only stops the mid-range from being treated as a violation. On DEV a swimwear photo therefore goes
live only after a person approves it in the admin portal (it shows a small "Pending review" chip, no warning). True
separation needs either calibration showing a usable gap, or a multi-class model (PhotoGuard's own training workflow
has exactly these four labels; NudeNet was omitted for its AGPL licence) — a model change is a new CR with licence review.

**Blockers (owner).** A consented, policy-labelled evaluation set in PhotoGuard's format (rights review, adults only,
enough swimwear/gym/fashion/lingerie and prohibited examples) — then run `calibrate.py` and decide thresholds from its
report; the OpenNSFW2 weights' commercial licence (CR-068).

**Tests.** `photo_screening_test`: band edges (0.1499 clear · 0.15 uncertain · 0.8999 uncertain · 0.90 likely), nonsense
scores never clear, thresholds pinned to PhotoGuard's defaults, an uncertain photo shows no warning / uploads / asks for
review; the note no longer says "every photo" (rule-58 note). `my_photos_test`: a held photo renders without the
SurfaceScope error the owner hit (regression; proved failing on the old screen). The device parity test now compares
bands. `calibrate.py --self-test` PASS.

### CR-073 — PhotoGuard removed from the app (product owner, 2026-12-05; BUILT on DEV) — supersedes CR-068's on-device screening and CR-072

**Decision (owner).** Temporarily disable PhotoGuard and simplify upload: no client-side AI screening, no warning screen,
thresholds or "Use this photo" override; remove the model and its dependencies where safe; keep six slots, main photo,
replace/remove/reorder, Secret Spark's private handling, and every server-side moderation, report, block and admin
removal capability; **do not change automatic publication** (handled separately); French review deferred.

**Removed from the app build.** Dependencies `tflite_flutter` 0.12.1, `image` 4.5.4 (only PhotoGuard used it) and the
`integration_test` SDK dev dependency (only the PhotoGuard parity test used it); the asset
`assets/models/photoguard_nsfw_f16.tflite` (≈11.8 MB); `lib/domain/photo_screening.dart`,
`lib/domain/tflite_photo_screening.dart`; `integration_test/photoguard_test.dart` + fixtures; `test/photo_screening_test.dart`;
the Android LiteRT GPU-delegate exclusion (`android/app/build.gradle.kts`) and the tflite_flutter Kotlin JVM pin
(`android/build.gradle.kts`); the five `photoCheck*` strings (en + fr drafts; none was in the French ledger).

**Changed.** `ProfileController` and `SecretSparkController` take no screener: pick → upload. `PhotosScreen`, `MyPhotosScreen`
and the story editor's Secret Spark section lose the held-photo note (`HeldPhotoNote` deleted); `profile_flow.dart`,
`you_routes.dart`, `main.dart` no longer wire it. `ProfileClient.uploadPhoto` and `SecretSparkClient.upload` confirm
with the media id alone — **no `hold_for_review`**. My Photos keeps its declared surface (the CR-072 crash fix).

**Unchanged (deliberately).** The server: `media-confirm` / `secret-spark-confirm` still accept `hold_for_review`
(it only adds review; hosted suites use it to exercise the human path), and a confirmation without it is decided by
the photo publication policy alone. **No publication rule changed:** DEV is `dev_all_auto` (CR-071), so an ordinary
upload is published there at once; outside a database marked `dev`, every photo waits for a named human. Reports, blocks,
admin review/removal, Secret Spark access, six slots, main photo, reorder, replace, remove. `tools/photoguard/`
(export, calibrate) remains outside the app build for a future decision. Copy: the remaining photo text
(`photosWhy`, `secretRules`) already states only the rules and that breaking photos are taken down — true without PhotoGuard.

**Remaining moderation restrictions / risk.** On DEV nothing screens a photo before it is published; detection depends on
a report (which re-queues it) and an operator. Outside DEV every photo waits for a person. Before automatic publication
for real people: a trustworthy server-side moderation signal, CSAM hash matching, appeals, reviewer staffing, counsel
(Law 25 / PIPEDA), CR-067 resolved, and a new CR for that environment's mode.

**Tests.** Flutter 904/904 incl. new `photoguard_removed_test.dart` (no runtime/image/integration_test dependency, no
model asset, no screening code or `hold_for_review` in `lib/`, no `photoCheck` strings; positive control on the upload
path); `photo_replace_test` replaces its held-replacement case with "a replacement uploads straight away" (rule-58
note); `my_photos_test` drops the held-note regression (rule-58 note). Hosted `photo_publication_e2e.py` 23/23 incl. "a
confirmation with NO hold field is decided by server policy alone".

### CR-074 — Unified profile experience: You tab → three destinations; one Edit Your Story editor (product owner's brief, 2026-12-05; BUILT on DEV)

**What changed (app only — no server, policy or monetization change).**
- **You tab** (`verification_status_screen.dart`): the person, then THREE destinations — **Edit your story** (primary,
  the one gold-filled element), **Safety & privacy**, **Membership & Connect Minutes** — and Help & support. The grouped
  profile/settings/safety rows moved, unchanged, to where they belong. The header's Edit opens the editor.
- **Safety & privacy** (`SafetyPrivacyScreen`, new): the CR-063 status banner → the five separate statuses (unchanged),
  Safety centre, Blocked accounts, Privacy and your data, then Notifications, Language, Region, Sign-in. No new
  verification, nothing biometric.
- **Edit Your Story** (`edit_story_screen.dart`, new; replaces `story_editor_screen.dart`): Back · title · Done, a
  subtle "x of 7 suggested" (4 photos + 3 answers — a suggestion, never a gate), **Edit | Preview** tabs.
  * Photos: `PhotoGridEditor` (extracted from My Photos and shared by both — one implementation): six slots, first =
    main, tap → View photo / Make main photo / Move earlier / Move later / Replace (only where the server allows it:
    waiting or not approved, 0124) / Remove; drag to reorder; Remove asks **"Update your photo?"** (owner copy) with
    Replace / Remove / Cancel, and removing the ONLY approved photo says the profile leaves Discover until another is
    approved (readiness needs one approved photo).
  * Questions: black answer cards with a gold quote mark; tapping opens the existing question editor (select, write,
    edit, replace, reorder, remove — 0126/0127, stale-edit safe). The 12 approved English questions are unchanged.
  * About you: ONLY the fields the server stores — Gender (private), Dating preferences (private: who, ages, distance),
    Comfort level (private), Interests (shown), Name (shown), Age (shown, read-only — the server computes it), About me
    (shown), Approximate distance (a band only, can be hidden). Each label matches what `discovery-feed` actually
    serves. No pronouns/work/education/height etc.: those fields do not exist and were not invented.
  * Secret Spark: the existing section, separate from the six public photos; add/replace/remove/withdraw per connection.
  * Preview: the REAL Discover story (`DiscoverScreen`, new `embedded` mode), built from **approved photos only** — a
    waiting or not-approved photo is never shown as if public; the editor says how many are waiting. Nothing can be
    sparked; a Secret Spark is only the lock teaser. (Age is not shown in the preview: the server computes it.)
- **Onboarding** keeps its order; its optional story step now uses the same editor in step mode (photo grid, questions,
  preview). The earlier photo step (owner-approved, 2026-12-04) is unchanged.
- **Membership & Connect Minutes** (`membership_screen.dart`, new): the plan from `entitlements-view` ("Free" when the
  server reports none; "Membership active" otherwise; an honest failure line — never a guess), what is included for
  everyone today (games, chat after mutual Keep Talking, calls), and Premium / Connect Minutes as "Not available yet".
  No price, purchase button, balance, Boost, Rose, tier or countdown. `AccountScope.entitlements` added (read-only).

**Recorded discrepancy (owner decision needed).** The brief's model (one subscription + **Connect Minutes**, no
Boosts) differs from `Milestones/Monetization-Design-DRAFT.md` (one subscription + optional **Profile Boosts**). The UI
names Premium and Connect Minutes but offers nothing; the draft is NOT edited and the pricing gate stays closed until
the owner confirms which model is current.

**Tests.** Flutter 926/926 (new `edit_story_test.dart`: full-order main photo, remove asks first, every About row's
screen and its shown/private label, Age read-only, completion never a gate, preview approved-only with the waiting
note, no Preview tab without a builder, Secret Spark never an image). Rule-58 notes: `account_surfaces_test` (You tab →
destinations + Safety & privacy; the same rows, gating, statuses, no-password and fr-CA 200 % checks),
`fr_layout_m11h_test` (approved French rows checked on Safety & privacy), `my_photos_test` (Remove → dialog),
`screens_golden_test` (old You-tab and story-editor goldens replaced by `profile-01` … `profile-09`). 59 new strings,
fr-CA drafts PENDING owner review.

### CR-075 — Mandatory profile completion: six public photos and three answered questions (product owner's APPROVED decision, 2026-12-05; BUILT on DEV)

**Decision (product owner).** "Every user must provide a minimum of 6 public photos and 3 answered profile
questions." Implemented across onboarding, Edit Your Story, profile completion and Discover eligibility.
**Supersedes** CR-074's "completion is a suggestion (4 photos + 3 answers), never a gate", and the one-approved-photo
readiness rule of 0036/0124. Secret Spark stays optional and separate; it never counts toward the six.

**Server (the enforcement — rule 6).**
- `0131_profile_minimums.sql`: `policy.profile_requirements` — the minimums as VERSIONED, APPEND-ONLY policy data
  (v1: 6 photos, 3 answers; capped by the six slots and three answers), never compiled in.
  `app.profile_requirements_status` — the person's counts and the policy version (rule 45): photos counted for
  ONBOARDING (approved + waiting), photos counted for DISCOVER (approved only), valid answers to active questions.
  `app.profile_completeness` (the one definition `app.discovery_feed` and Game Now's pairing already call) now also
  needs the minimums, with APPROVED photos only — so every Discover and Game Now path is enforced by one change, and a
  profile that drops below leaves Discover until it is restored.
  `app.profiles.onboarding_completed_at` + `app.complete_onboarding` — the SERVER records that onboarding finished,
  only with the minimums met (waiting photos count), idempotent. Existing profiles (three interests and a photo) were
  backfilled as finished, so they are DIRECTED to Edit Your Story rather than sent back through onboarding; dropping
  below later never un-finishes it.
- `0132`: a slot CLAIMED but never uploaded is not a photo (found on DEV: abandoned claims counted toward six).
- `0133`: a new photo takes the LOWEST FREE position. Before, it took `max + 1`, so removing any photo but the last
  from a full profile made the replacement fail (`media_limit_reached`) — exactly CR-075's "remove, then replace" path.
- Endpoints: `profile-readiness` now serves `requirements` (counts, minimums, met flags, policy version, finished);
  new `profile-onboarding-complete` (409 `profile_incomplete` below the minimums). Classified in `restriction.ts`
  (`profile.edit`) and `ratelimit.ts`.

**App.** Onboarding: the photo step shows "Photos: X/6" and offers Continue only once the server counts six (waiting
photos count); the story step (the same Edit Your Story editor) holds Continue until the server says six photos and
three answers are in; finishing asks the server to record it. Edit Your Story shows "Photos: X/6" and
"Questions: X/3" (the server's counts) and one honest line (finish / waiting for approval / hidden from Discover /
complete). Removing a photo at the minimum, or going below three answers, EXPLAINS that a replacement is needed to stay
in Discover — never blocks. Discover shows a "Finish your profile" prompt (outlined; Discover keeps its one filled
element) for a finished profile below the minimums. Nothing in the app decides: without the server's minimums nothing
counts as met (fail closed).

**DEV data.** All 1,297 eligible synthetic accounts: six approved photos and three answers (verified with
`app.profile_requirements_status`). Seeding touched synthetic accounts only; the one real account is unchanged by any
seed — it is now below the minimums and out of Discover until its owner adds photos and answers.

**Tests.** SQL: new `660_profile_minimums.sql` (policy data, onboarding vs Discover counting, drop below and restore,
rejected never counts, Secret Spark never counts, one definition, server-recorded finish, claim ≠ photo, gap refill,
not client surface — each refusal with a positive control); rule-58 updates to `230_profile_media.sql` and the shared
`fixtures.finish_profile`. Hosted: new `profile_minimums_e2e.py`; rule-58 updates to `profile_media_e2e.py` and
`new_user_match_e2e.py`. Flutter: `edit_story_test`, `location_step_test`, `profile_back_test`,
`photo_replace_test`, `profile_prompts_test`, `router_profile_race_test`; goldens `pb-photos-added-brand` and
`profile-01`…`09` regenerated. New strings carry fr-CA DRAFTS, pending owner review (deferred).

### CR-076 — Chemistry Theatre visual redesign (product owner's design spec and reference board, 2026-12-05; BUILT on DEV)

**Source.** `TWINNIN_CHEMISTRY_THEATRE_DESIGN.md` and `TWINNIN_ A Cinematic Connection Journey.png` (owner): "Less
Swiping. More Sparking." — Discover someone → explore their story → Spark → match → play → chemistry → both choose
Keep Talking → chat. Implemented in the existing app; no new project, no backend change.

**Built.**
- Tokens: obsidian, charcoal, bronze, bright gold, champagne, muted text, and the two ENERGY colours — rose and teal —
  used only where two people or their connection are represented, never as a state colour or button fill.
- `theatre_backdrop.dart`: thirteen PAINTED backdrops (paths, contours, opening, facet, points, arc, trail, filmstrip,
  quotes, stage, meet, intertwined, calm) — background only, no text, control, logo or data; glow by widening strokes,
  no blur; static. `BrandFrame.scene` / `BrandStepScreen.scene` replace the ruby waves. `theatre.dart`: chapter marker,
  section label, gold line, editorial heading, 18+ mark.
- Pages: Welcome (two paths; the supporting line returns — **supersedes CR-069**), country ("Before we begin",
  contours), sign-in ("Start your story.", providers as rows, lock note), OTP (six points lit per digit; the code
  length stays the server's 6-10), age ("When's your birthday?", arc; approved explanations unchanged), Build your
  story overview (shown once before the first photo; NOT a new step), Your Scenes (six slots, "Opening scene", "Add
  scene", "Continue building"), Choose your moments (all approved prompts as tiles with story numbers; wording
  unchanged), the unified editor (Build | Preview; Your Scenes, Your Moments, expandable About You / What You're Looking
  For / Story Order; CR-075's counts stay), Discover COVER (full-bleed hero, chapter marker, ≤3 interests, Open Story,
  Pass, Spark) opening the story IN PLACE, numbered chapters with a travelling crystal, scenes 3-4 / 5-6 as a two-frame
  composition, "Send a Spark?" (opaque sheet, says a Spark does not open chat), "You both sparked." (both photos, ribbons
  meet; chat-not-open and Icebreaker lines kept), the Play stage (rose/teal light, games as theatre tickets), the duo
  stage (players opposite each other in the shared chrome, rose/teal edges, gold only after the server's reveal), the
  outcome on the Theatre backdrop, Connections as constellations (solid line = chat unlocked, dashed = matched), chat
  (faint lines over the header only, restrained gold bubble), Secret Spark ("A little more, shared by choice."), the You
  header (real story progress, Preview story), muted champagne settings icons.

**Deliberately NOT followed (binding rules win; recorded, not silently dropped).**
- No verified badge beside a name (reference image) — rules 64/31; photo and identity verification are not MVP.
- The duo stage never shows the other person's pick or "answered" before the reveal — rule 29 / PL-30.
- Each game keeps its own renderer (rules 4, 79); only the shared surround and chrome changed.
- The Spark sheet is opaque, not translucent (rule 27).
- No shared-answers / conversation-themes panel on the reveal: no approved chemistry rule or data exists (rules 31, 77).
- Connections show only the two states the server reports (matched / chat unlocked); "invited / playing / awaiting
  decision" are not invented.
- Help & Guides keeps its existing content; no legal or policy topics were written (spec §23 forbids inventing them).
- "Invitation-only controls" do not exist since CR-061.
- No OTP resend countdown was invented.

**Copy.** New strings carry fr-CA DRAFTS pending owner review; owner-approved strings were not edited (the Play section
keeps the approved "IN PROGRESS"). Renamed (unapproved) strings: main photo → "Opening scene", Photos/Questions →
"Your Scenes"/"Your Moments", Edit tab → "Build", the prompt editor's title and save, the reorder hint.

**Tests.** Flutter 934/934 at the last full run, with rule-58 notes in the tests whose expectations changed (open the
cover first, confirm a Spark, numbered chapters, side-by-side scenes, prompt tiles, renamed copy, expandable chapters).
New goldens: `theatre-07/08/13/14`, `ds-01-story-cover`; onboarding, Discover and profile goldens regenerated.
Emulator, physical-device and iOS review: NOT run by Claude.

### CR-077 — Chemistry Field: the living background system (product owner's brief "Unique Living Background System", 2026-12-06; BUILT on DEV)

**Problem.** After CR-076 the main screens still stood on large areas of plain black, and Discover's loading state was a
flat grey block.

**Change (visual only — no screen function, navigation, copy, data or backend behaviour changed).** One reusable widget,
`TwinninChemistryBackground` (`lib/design/components/chemistry_background.dart`), painted (never an image, never text or
controls), ignoring pointers and excluded from semantics, with seven variants:
- `discover`: Chemistry Aurora. Rose from the upper left, teal from the lower right, a thin gold light where they
  overlap. It leans closer as the story is read.
- `play`: Duo Stage. The central gold glow is stronger while a game session is in hand.
- `connections`: Connection Constellation, with nearest-neighbour threads, some of them incomplete.
- `you`: Crystal Identity Field, a faceted halo behind the header.
- `onboarding`: Path to Connection. The paths come in from the side margins and run under the pinned action, never
  behind fields. They move closer with the flow's REAL step.
- `safety`: Protected Space, charcoal with a champagne arc. Never animated.
- `neutral`.

Inputs: variant, intensity, accent position, motion (null follows the platform), scroll progress, onboarding progress,
link (apart / playing / connected).

`TwinninScreen` gains a `background` slot and `BrandFrame` gains a `field`. Where the field is applied:
- the four root tabs, from the shell;
- the Discover story and the Play lobby, which paint their own so they can follow scroll and session state;
- the You tab;
- Safety & privacy, the Safety centre, safety resources, the restriction notice, Help and the account sub-screens;
- notifications (`neutral`);
- jurisdiction, sign-in, code, date of birth and the numbered profile steps.

When a field is beneath a scene, `TheatreBackdrop` steps aside (`opaque: false`).

**Loading.** `PhotoSkeleton` is a charcoal frame in the photo's shape with a very slow champagne shimmer. It replaces the
grey placeholder while a photo is still arriving and the grey feed-loading plane.

**Motion.** There is one 16-second drift controller per field, never one per row. The gold meeting point breathes
gently. Reduced motion renders the same composition still. No blur is used; glow is drawn as widening strokes, as in
CR-076.

**Discover controls.** The Pass/Spark row is no longer a black band: the aurora continues behind it, deepened toward the
bottom for contrast.

**Deliberately NOT followed (binding rules win).**
- **Connection rows are not translucent.** Rule 27 forbids translucency behind body text. Rows stay opaque charcoal with
  a subtle inner highlight and the low-opacity gold edge, and the constellation shows in the gutters.
- **No "game in progress" mark on a connection row.** `connections-list` does not report per-match game state, and an
  invented state is forbidden. Rows keep the two states the server reports: matched (now a dim, incomplete line) and
  chat unlocked (a solid gold line).
- **No real profile images were added to Connections.** The rows already show the person's approved photo through
  `PersonAvatar` where one exists; the goldens use initials because fixtures carry no images.

**Tests.**
- New `test/chemistry_background_test.dart`:
  - every variant paints, kept as `goldens/field-*.png`;
  - a tap beneath the field still lands, with a positive control;
  - semantics are untouched;
  - the drift runs (positive control), is still under reduced motion, stops when reduced motion is switched on, and
    never runs on `safety`.
- `flutter_test_config.dart` turns the drift off so `pumpAndSettle` and the goldens see the still composition.
- New goldens: `field-applied-connections` and `field-applied-play`. The affected screen goldens were regenerated.

Emulator, physical-device and iOS review: NOT run by Claude (the owner runs the emulator).

---

## CR-078 — Discover landing: the First Impression (owner's brief, 2026-12-06)

**Status:** BUILT on DEV under the owner's brief ("Discover screen redesign — Chemistry Field + First Impression"),
which asked for implementation without routine visual approval. App only: no backend, matching, eligibility, filter,
copy-of-record, monetization or moderation change.

**What changed (`lib/features/discovery/discover_screen.dart`).**
- **Header:** the screen title is now warm ivory editorial serif (`BrandGold.ivory`, the existing display face, no new
  font). The Filters capsule is 52 dp high and opens the existing preferences.
- **Chemistry Trail:**
  - It shows chapter 1 of 3, and the active chapter is FILLED, not just coloured.
  - **Vertical** beside the card only when the screen is at least 380 dp wide, text is at most 130 %, and every word of
    the coming chapters fits its column. It is never broken mid-word; French chapter names are longer.
  - Otherwise it is **one compact line** above the card.
  - Screen readers hear one sentence: "Chemistry Story, chapter 1 of 3, First Impression."
- **Hero card:**
  - One tall portrait with a 30 radius, a muted-gold hairline, and a thin line of gold *light* beneath it (no drop
    shadow).
  - It shows the first APPROVED photo, cropped toward its upper part.
  - A scrim covers the lower third only.
  - Name and age are in ivory serif, followed by the distance BAND and at most three interests plus a "+N more" tag.
  - The whole card opens the story, announced as "Open {name}'s story". The filled "Open Story" button is removed, so
    Spark is the one filled accent.
- **Pass and Spark:**
  - Circles below the card, never over the photo.
  - Pass: 76 dp, charcoal with a gold X. It is announced as "Pass on this profile" and never shown in red.
  - Spark: 88 dp, metallic champagne-to-gold with a soft pool of gold light. It is announced as "Send {name} a Spark".
  - A Spark still goes through the existing confirmation sheet and the existing like. It never opens chat (rules 16,
    78).
- **States:**
  - **Loading** (`DiscoverLoading`) keeps the header and trail and shows a charcoal skeleton card. The skeleton has
    faceted planes, blocks for name, distance and three interests, and a ~2 s shimmer that is still under reduced
    motion. The shell now treats loading as edge to edge, so nothing jumps when the person arrives.
  - **Photo unavailable** (`PhotoUnavailable`) is a dark faceted field with a neutral silhouette, replacing the stand-in
    field everywhere a person's photo fails.
  - **Empty** keeps the aurora and the approved copy, and adds "Try again" (the same feed load with the same
    preferences; nothing is widened).
  - **Error** (`DiscoverError`, moved from the shell) is a compact, opaque charcoal panel with a muted-gold glyph, the
    approved wording and Try again. No server code is shown.
- **New copy:** `discoverChapterOf`, `discoverOpenStoryOf` and `discoverPassProfile`. The French drafts are unreviewed
  and listed in `PENDING-TRANSLATIONS.md`.

**Deliberately NOT followed (binding rules win).**
- **No verification badge** beside the name, although the reference image shows one. No verified state exists for any
  account (photo and identity verification are not in MVP), and a rolled-up badge is forbidden (rule 64).
- **No translucent chips or Filters fill.** They are opaque charcoal (rule 27).
- **No focal-point cropping.** The server sends no focal data, so the crop simply favours the upper part of the photo.
- **"+N more"** (approved copy) is used rather than a bare "+N".

**Tests.**
- New `test/discover_landing_test.dart`, 11 tests:
  - the trail's announcement;
  - vertical vs compact, with a positive control;
  - the card opens the story, with a positive control;
  - Pass records the pass;
  - Spark only opens the confirmation;
  - three interests, a count, and no badge;
  - the actions sit below the card at 48 dp or more;
  - a failed photo shows the silhouette;
  - loading keeps the trail;
  - no overflow at 320 dp and 200 % text in English and French.
- New goldens: `discover-landing`, `-small`, `-200`, `-fr`, `discover-loading`, `discover-empty` and `discover-error`.
  The affected Discover and story goldens were regenerated.

Emulator, physical-device and iOS review: NOT run by Claude (the owner runs the emulator).

### CR-078 amendment — story first (owner, 2026-12-09)

The owner decided to retire the cover: "on click of discover profile it opens the story mode, lets not do that, lets
keep the story screen directly."

- **Discover now opens ON the person's Chemistry Story.** There is no cover, and no "open story" tap. The removed
  parts are the cover's hero card, the trail beside the card, the large Pass and Spark under the card, and the
  `discoverOpenStoryOf` copy.
- **What stays from CR-078:**
  - the warm-ivory editorial title in the story header, beside Filters;
  - the "Pass on this profile" label on the story's Pass control;
  - the metallic champagne-to-gold Spark;
  - the dark faceted photo-unavailable silhouette;
  - the loading frame (trail and skeleton card) and the empty and error states.
- **Unchanged:** Spark still confirms on the sheet, and nothing on Discover opens a chat.
- **Tests:** `discover_landing_test.dart` was rewritten for the story-first screen, with a rule-58 note. The cover's
  golden and the "open story" taps in the other tests were removed, each with a rule-58 note.

### CR-078 amendment 2 — the story restructured (owner, 2026-12-09)

The owner gave the story's structure: the same content, arranged as three chapters.

- **Each chapter opens with the three-node Chemistry Trail.** That chapter's node is filled, and the chapter's name
  sits beneath in gold capitals. A screen reader hears it as ONE heading, for example "Chemistry Story, chapter 2 of
  3, Beyond the Photo."
- **A muted down arrow** separates the chapters. It is decoration only.
- **First Impression:**
  - the hero photo, with the name, age and distance band directly UNDER it (the owner's 2026-12-04 rule, kept);
  - interests as ONE line, for example "Cooking • Hiking • Wine". A shared interest is shown in gold and announced
    "in common";
  - "IN THEIR WORDS" over the bio;
  - Question 1.
- **Beyond the Photo:** Photo 2 · Question 2 · Photo 3, narrower and set off-centre · Question 3 · Photo 4. Photos 5
  and beyond sit in pairs.
- **Canonical order change (`storyOrder`, used by Discover, the editor and the preview):** Question 3 now follows
  Photo 3. The old order was Q2 → Q3 → P3.
- **Answers are open passages.** The question is in gold and the answer beneath it, and each keeps its Spark. Answers
  1 and 3 are in localized quotation marks (“…”, « … »); the person's words are never translated.
- **Let's Connect:**
  - the Secret Spark teaser, when one exists;
  - "Start with a game, {name}";
  - the four steps: You both Spark ↓ Play together ↓ Both choose Keep Talking ↓ Chat unlocks;
  - "Spark and invite to play".
- **New copy:** `storyInTheirWords`, `storyQuoted`, `storyFlowBothSpark`, `storyFlowPlay`, `storyFlowKeepTalking` and
  `storyFlowChat`. The French drafts are unreviewed and listed in `PENDING-TRANSLATIONS.md`.
- **Tests:** the following were updated for the new order, quoted answers and unpaired Photos 3 and 4, each with a
  rule-58 note: `story_order_test`, the canonical-order and skip tests in `chemistry_stories_test`, and
  `profile_prompts_test`. The goldens were regenerated.
- **Follow-up (owner, 2026-12-09): "remove the dots, just keep the chapter name" and "remove the down arrow too".**
  - Each chapter heading is now its NAME alone, in gold capitals, and is still announced as one heading.
  - The trail of dots is gone everywhere, including the loading frame, which now names "FIRST IMPRESSION" above the
    skeleton card. The arrows between chapters are gone too.
  - The turn between chapters is marked by extra space. The arrows inside the four "how it works" steps under Let's
    Connect stay.
  - The loading-trail test was replaced, with a rule-58 note.
- **Follow-up (owner, 2026-12-09): "remove the arrows in the steps too".** The four Let's Connect steps are now plain lines with space between them and no arrows.

### CR-078 amendment 3 — Discover / Chemistry Story brief (owner, 2026-12-09)

Built from the owner's brief, sections 1 to 5. The brief arrived truncated partway through section 5, and the rest is
pending.

- **One vertically scrolling story.** It was already in place: no tap-to-open, no cards, no swipe, and no details
  screen.
- **Story progress bar:**
  - a 2.5 dp muted dark-gold track with a brighter metallic-gold fill and a faint glow at the leading edge;
  - no circles, diamonds, steps or numbers;
  - computed from the actual scroll position as a fraction of the story's own scroll extent, with no hard-coded
    heights, so it fills by the end of Let's Connect;
  - it resets for each person and follows a restored position.
- **Defect found and fixed.** During the cross-fade to the next person, the outgoing story still laid out and pushed
  ITS progress onto the new person's bar. Each story now reports its scroll only while it is the person on screen.
  This is covered by the "resets for the next person" test.
- **Chapters are section labels:** "— FIRST IMPRESSION", with a drawn gold dash, never numbered. A screen reader hears
  the name as a heading; the `discoverChapterOf` copy was removed.
- **Background (Discover variant):**
  - it no longer drifts, and moves only as a slight parallax with the scroll;
  - burgundy upper-left and teal lower-right;
  - two barely visible champagne curves that lean together like the halves of the Twinnin heart;
  - five tiny fixed gold points of light.
  - Other variants are unchanged.
- **First Impression:** the portrait is in the 20-radius frame with a gold hairline, the name and age sit beneath it,
  then the distance band, then **at most five** key interests.
- **Tests:**
  - `discover_landing_test`: progress follows the scroll (empty, growing, full, no marker); it resets for the next
    person, with a positive control; labels are dashed and never numbered; at most five interests.
  - `chemistry_background_test`: Discover never drifts; the drift control now uses Play, with a rule-58 note.

### CR-078 amendment 4 — mockup review applied, decisions kept (owner, 2026-12-09)

The owner reviewed a two-screen mockup. They instructed: build its differences except where they conflict with
decisions already made.

- **Built:**
  - **Field:** a stronger rose/teal field that wraps the story's edges (rose down the left, teal up the right) and stays
    behind content.
  - **Hero:** a wider, taller hero (4:3 portrait, at most 66 % of the window) that reaches closer to the screen edges.
  - **Prompts:** three controlled styles rotating by position — a dark framed card, editorial with no card, and a gold
    accent line. Answers are set in serif and are no longer quoted, so the `storyQuoted` copy was removed.
  - **Shared-interest cue:** "You both enjoy {interest}" with a gold line beneath, shown ONLY when the server marks an
    interest as shared (new copy `storySharedInterest`).
  - **Secret Spark:** a rose-tinted opaque card with PAINTED brand crystal-heart artwork, never derived from the photo.
  - **Progress bar:** thicker (4 dp) with round ends.
- **Decisions kept (A–G):**
  - A. the name stays under the hero;
  - B. nothing is drawn over a photo, and each Spark sits beside or below its item;
  - C. no down arrows;
  - D. the four steps, now compact with small gold numerals inside the gold-edged invitation card;
  - E. "— LET'S CONNECT", then Secret Spark, then the invitation;
  - F. no card overlaps a photo;
  - G. "IN THEIR WORDS" stays over the bio, which is set as a larger serif italic quote.
- **Icons:** only system concepts (location, Spark, game, lock, filters, navigation). Interests are text-first chips
  again, with a gold edge when shared.
- **Six-photo order (`storyOrder`):** P1 · name/age/location · interests · cue · In their words · Q1 · P2 · Q2 ·
  P3+P4 (pair) · Q3 · P5+P6 (pair) · Let's Connect. Photos beyond six follow, paired. Missing items collapse with no
  blank space.
- **Tests:** `story_order_test` (the six-photo order and the extension rule), the six-photo composition test with its
  pairs, and the cue that appears ONLY with a server-shared interest (with a positive control). Rule-58 notes were
  added.

---

## CR-079 — About You: structured profile details (owner's brief, 2026-12-09) — DRAFT, awaiting decisions

**Problem.** The owner's brief adds Basics, Relationship, Family, Lifestyle and Background details to You → Edit Your
Story, and a public "At a glance" summary in Discover → Beyond the Photo. Most of these fields are new personal data
outside the frozen M0 taxonomy (M0 §10), and several are sensitive.

**Already in the schema (reuse; never duplicate):**
- `app.profiles.gender_identity`, `gender_self_describe` and the hidden `matching_category` (M0 10.1);
- `app.profile_preferences.seeking_genders` (M0 10.3, "Interested in");
- the declared DOB, from which age is derived (rule 14).

**Conflicts between the brief and M0 (frozen):**
- **Gender identity.** M0 10.1 has NINE options (woman, man, non_binary, genderqueer, genderfluid, agender, bigender,
  two_spirit, self_describe), and calls Two-Spirit's absence "a visible gap". The brief lists four.
- **Gender changes** are rate-limited to once per 90 days and audited (M0 10.4).
- **Interested in** includes an explicit `everyone` (M0 10.3).
- **Looking for** (M0 10.5 `profiles.intent`) uses exactly the brief's five values. It is displayed but NOT a hard
  eligibility filter in MVP, and it is not built yet.
- **Trans status** (M0 10.2 `trans_visibility`) is a separate optional display attribute (rule 20 / F2). It is not built
  yet, and the brief does not mention it.

**Sensitive data.**
- Orientation, religion, ethnicity and relationship style (sex life) are SENSITIVE: express consent under Québec Law
  25, and opt-in consent under several US state regimes (M0 C7).
- Every new personal-data column also needs a `privacy.table_inventory` classification (suite 420), an
  `privacy.export_rules` rule (suite 450) and a retention class. No retention period may be invented (rule 52).

**Proposed change.**
- A forward migration adds nullable columns, each with its own `*_public` flag. A value is served to another person
  ONLY by the server, and ONLY when its flag is on.
- "Use for matching only" is offered ONLY where the matching engine already consumes the field: gender identity (via
  the matching category) and Interested in. Every other field is Show / Hide, so no unsupported privacy state is
  invented.
- The editor gets an About You section with Basics, Relationship, Family, Lifestyle and Background rows, plus one
  picker per field.
- `discovery-feed` serves only public values. "At a glance" renders when there are at least two of them.
- No onboarding step is added (rule 19).

**Affected:**
- M0 §10, the frozen taxonomy (amended by this CR, never edited);
- `app.profiles`, `app.update_own_profile`, `discovery-feed`;
- `privacy.table_inventory` and `privacy.export_rules`;
- the Edit Your Story and Discover story screens;
- the C17 register (no new processor).

**Status: BUILT on DEV (2026-12-09), following the owner's decisions on the draft.**

**Decisions (owner, 2026-12-09):**
1. **Keep M0's gender options.** Genderqueer and bigender were added to the server's set, and onboarding and the
   editor now share ONE list. The 90-day change limit is enforced by a trigger and audited WITHOUT values.
2. **Build the sensitive fields fully now.** Orientation, religion, ethnicity and relationship style are built.
   - They are PRIVATE BY DEFAULT and offered hidden in the picker.
   - Each is served only when its own flag is on.
   - "Prefer not to say" can never be shown.
   - **STILL OPEN, never reported done:**
     - Law 25 express-consent design and a privacy assessment for the sensitive categories;
     - US state opt-in (M0 C7);
     - adding them to the counsel handoff.
     - Cannabis is also treated as sensitive in the picker.
3. **"Looking for" is required for Discover.** It is `policy.profile_requirements` v2 (`require_intent`), read by
   `app.profile_completeness`. It is never an eligibility filter between two people (M0 10.5). Synthetic DEV
   accounts were seeded by `tests/hosted/seed_profile_details.py`, synthetic only. **The owner's real account must set
   "Looking for" in the app to reappear in Discover.**
4. **Trans status (M0 10.2)** was added under gender identity: not shown by default, never a matching input.

**As built:**
- **Server:**
  - migration 0134 adds `app.profile_details` and `app.set_profile_details`, the ONLY writer, which replaces the whole
    set;
  - `app.own_profile_details`, and `app.public_profile_details`, the ONLY public read;
  - `app.profile_intent_status`;
  - privacy inventory and export rules, plus the export of `gender_identity_changed_at`.
- **Endpoints:** `profile-details` and `profile-details-set`, both new and classified in the restriction and
  rate-limit maps. `discovery-feed` serves public details only. `profile-readiness` reports `intent_required` and
  `intent_set`. `profile-upsert` handles M0 options and the 90-day refusal. `preferences-update` accepts only real
  matching categories.
- **App:**
  - About You shows five collapsed groups (Basics, Relationship, Family, Lifestyle, Background). Each row shows label ·
    value · visibility · chevron.
  - One picker per field, plus gender and "Interested in" pickers. Each save is re-read from the server.
  - Height is in ft/in for the US and cm elsewhere.
  - The banner says when "Looking for" is the only thing missing.
  - Discover → Beyond the Photo → "At a glance" shows only public values, and only when there are at least two.
- **Fixtures:** `fixtures.finish_profile` sets "Looking for" (rule 58). Suites 230 and 660 set it where they build a
  profile step by step, each with a rule-58 note.

**Finding, not changed (the owner's brief says "do not alter current matching rules").** `app.discovery_feed` checks
"Interested in" in ONE direction: the actor's preference against the subject's category. M0 10.3 requires BOTH, and
Game Now already checks both. It did not matter while the app never sent "Interested in". Now that it does, someone
can see a person who is not interested in their gender. **A fix needs the owner's go-ahead.**

**Evidence:**
- SQL 670 (29/29), 420 (20/20) and 450 (43/43), run on hosted DEV inside a rolled-back transaction;
- hosted E2E `tests/hosted/profile_details_e2e.py`, 21/21 (real sign-ins, Alice's real feed checked against the
  database);
- Flutter: `test/about_you_test.dart` 16/16, and the full suite, 996 passed;
- Deno: 97 passed.
- NOT RUN: suites 230 and 660 (local only; Docker is not running).
- Emulator: NOT run by Claude (the owner runs it).

### CR-079 amendment — Profile Details redesign; "Looking for" prompted, not blocking (owner, 2026-12-10)

The owner's brief, implemented without a design checkpoint (as instructed).

- **"Looking for" is PROMPTED, NOT BLOCKING.** This SUPERSEDES the 2026-12-09 "required for Discover".
  - Migration 0135 adds `policy.profile_requirements` v3 (`require_intent = false`). It is append-only, and v1 and v2
    are kept as the record.
  - Nobody leaves Discover for missing it. The editor shows ONE gold "Complete your profile / Add what you're looking
    for" callout while it is unset; the callout opens the Looking For sheet and disappears once it is set.
  - Suite 670 D1 and the hosted E2E now assert "not required", each with a rule-58 note.
- **Edit your story is focused on the Chemistry Story.**
  - It keeps photos, questions, About you (Name, About me, Interests), the "What you're looking for" settings, Secret
    Spark, Preview and the CR-075 counts.
  - The five long-form groups are REMOVED.
  - **Profile Details** opens from a sliders icon in the header (beside Done) and from ONE summary row. The row shows
    PUBLIC values only, with age always public and lifestyle values labelled, for example "31 · Man · Smoking: Never",
    plus "x of 17 details completed".
- **Profile Details panel.** Essentials (Age, Gender identity, Pronouns, Orientation, Interested in, Trans status),
  Relationship, Lifestyle and Background are shown as compact two-column tiles, falling back to ONE column at large text
  or narrow widths. Each tile shows a label, its value, and an eye + "Public" or a lock + "Private".
  - **Deliberate deviation:** the brief shows Age with a lock, but age is shown with the name under every photo in
    Discover. It is therefore honestly marked **Public**.
- **Field → select.** Every tile opens a BOTTOM SHEET: options, a self-description where the field has one, and
  Visibility as two explicit choices (Show on my story / Keep private).
  - The sheet saves when it CLOSES (Done, swipe or a tap outside), once, and only if something changed.
  - A NEW sensitive value starts private; "prefer not to say" stays locked private.
  - A self-description without words is not saved, and the person is told.
  - The gender sheet lists M0's options, and a 90-day refusal is explained.
  - Trans status has its own sheet and is never touched by a gender save.
  - Age opens an explanation only.
- **Bug found and fixed:** the model's typed readers cast blindly, so opening any single-choice sheet would have
  crashed. They now answer "not set" for a value of another shape.
- **Unchanged:** the schema, privacy enforcement (`app.public_profile_details`), matching, M0 gender options and the
  90-day rule, At a glance in Discover, and the open privacy items for the sensitive fields.
- **Copy:** ten keys from the 2026-12-09 pickers that are now unused were removed; seventeen new keys have unreviewed
  French drafts.
- **Tests:**
  - `about_you_test.dart` was rewritten for the panel and sheets, with a rule-58 note: 16 tests, including
    one-save-on-close, nothing sent when unchanged, PUBLIC-only summary, the prompt shown only while unset, and two
    columns vs one;
  - the `edit_story_test` row test was updated (rule 58);
  - goldens: `about-you-editor-top`, `about-you-editor`, `about-you-panel`, `about-you-sheet-drinking`,
    `about-you-sheet-gender` and `about-you-at-a-glance`.

### CR-079 amendment 2 — field classification: essentials vs optional, Visible / Matching only / Private (owner, 2026-12-10)

The owner's field-classification brief, implemented without a design checkpoint (as instructed). Matching, game and chat
flows are unchanged.

- **Six classifications, never conflated.** Each structured field records `requiredToProvide`, `requiredPublic`,
  `sensitive` and `recommended` (`DetailSpec`, `domain/profile_details.dart`); `canShowPublicly` is true for all of
  them, and `matchingOnly` is false (gender identity and "Interested in" are the matching-only fields and live outside
  the list). `countsTowardEssentials` is `requiredToProvide`.
- **Profile essentials, not "x of 17".** "x of 17 details completed" is REMOVED. The panel and the editor's summary row
  say **"Profile essentials n/6"** (or "Profile essentials complete", with a check), plus "Still to add: …" naming what
  is missing. The six, each from a SERVER fact: display name, age (from the declared date of birth), gender identity,
  "Interested in" (always answered — none chosen is "Everyone"), "Looking for", and an approximate location (readiness
  `has_location`, never the cell). Photos, questions and interests keep their own CR-075 counters and are never counted
  again. Optional fields are never counted, never a percentage, never a warning. No count is shown until every input
  has been read.
- **"Looking for" is an essential, ALWAYS PUBLIC once supplied, and still PROMPTED, NEVER BLOCKING.**
  - **Migration 0136:** a trigger sets `intent_public` to exactly "a value is set", whatever a caller sends (rule 6).
    Existing rows were aligned: on DEV, 272 rows held a hidden value, ALL on synthetic accounts (measured with
    `app.is_synthetic_account` before the migration). No real person's hidden choice was published, and no other
    environment exists.
  - Its sheet has NO visibility choice; it explains that it is shown whenever set.
  - Policy v3 is unchanged: nobody leaves Discover for missing it, and nothing is defaulted. The callout reads
    "Complete your essentials / Add what you're looking for".
  - **New profiles are asked for it during setup.** Onboarding's Build Your Story step (the same editor) now shows the
    same callout and sheet. This adds no screen and no required tap: Continue still waits only for the CR-075 minimums
    (rule 19 noted; the owner directed it).
- **Statuses.** Tiles say **Visible** (eye), **Matching only** (sliders), **Private** (lock) or **Recommended** (plus,
  only when unset). "Not set" appears only in the person's own editor.
  - Age is Visible, with no toggle ("Based on your date of birth").
  - Gender identity reads "Matching only" by default; its sheet offers "Show on my story" / "Matching only".
  - "Interested in" is always Matching only.
- **Layout.**
  - ESSENTIALS: Age, Gender identity, Pronouns, Interested in, Looking for. Essentials carry a gold edge and gold label.
  - "Add more about you" (with its supporting line), then four groups: RELATIONSHIP (Relationship style, Children, Want
    children), LIFESTYLE (Smoking, Drinking, Cannabis), BACKGROUND (Height, Job, Education, Hometown, Languages) and
    OPTIONAL IDENTITY (Orientation, Religion, Ethnicity).
  - Sensitive tiles are understated: a black fill and muted value.
- **Trans disclosure is NESTED in the gender sheet** as "More about my gender → Show that I'm trans". It is OFF unless
  turned on, never changed by choosing an identity, never counted and never a matching input. The separate tile and
  sheet are removed.
- **Sensitive fields:** orientation, relationship style, religion and ethnicity.
  - **Cannabis is no longer sensitive**, per the brief's classification. A NEW cannabis value is now offered public,
    like the other lifestyle fields; existing values keep their visibility.
  - The FIRST time a sensitive field is set, the sheet explains, before the options, that it is optional, private unless
    chosen, and changeable later.
  - Their consent design and privacy assessment stay OPEN (DEV only).
- **At a glance (Discover)** now uses natural words ("Non-smoker", "Social drinker", "No children", "Wants children",
  "English + Hindi"), in high-signal order: intent and relationship style, lifestyle, family, work and languages, then
  identity and the rest.
  - It shows at most ten facts, so it is never every field.
  - It shows from ONE public value (it is omitted when there is none).
  - The smoking icon follows the answer.
- **Unchanged:** M0's nine gender options plus "prefer not to say", the 90-day rule, the location model, the privacy
  enforcement in `app.public_profile_details`, and the open one-directional "Interested in" finding.
- **Copy:** 20 keys added, with unreviewed French drafts; "Complete your profile" became "Complete your essentials"
  (never fr-reviewed); 8 unused keys removed. The pending register is at 397.
- **Tests:**
  - Suite 670 now has 33 checks: D5 (hidden is coerced public) and D6 (positive control: unset is never public).
  - The hosted E2E now has 22 checks, adding "sent as hidden is stored PUBLIC".
  - `about_you_test.dart` now has 22 tests, with a rule-58 note.
  - Goldens: the six About You goldens were regenerated, plus `about-you-panel-optional` and
    `about-you-sheet-gender-trans`.

## CR-080 — "Interested in" both ways; no request until the profile essentials are complete (owner, 2026-12-10)

**Owner's instruction (2026-12-10):** "go ahead and fix the two-direction Interested in check, also provide a check
until the profile details is complete user cant send request". It closes the CR-079 finding, and it is the separate
approval the field-classification brief required before any new hard gate.

1. **Two-way "Interested in" (0137).** `app.discovery_feed` checked only the viewer's preference against the subject's
   matching category. M0 10.3 requires both directions, and Game Now (`app.game_now_compatible`) already applied both.
   - The subject's `seeking_genders` must now include the viewer's category too. None stated is "everyone".
   - A viewer without a category is never assumed to fit (fails closed).
   - Age and distance stay one-directional in Discover, as before; they were not part of this decision.
2. **No request without the six essentials (0137, 0138).**
   - **What counts:** `app.profile_essentials(user)` is the ONE definition. Each column is a server fact: display name,
     age, gender identity, "Interested in", "Looking for" and a location cell. "Interested in" is a preferences row,
     where none chosen means "everyone"; the location is a fact, never the cell.
   - **What is gated:** the check lives INSIDE the domain functions, so every path is covered:
     `app.record_discovery_decision` refuses `like` and `invite_to_play`, and `app.game_now_enter` refuses joining Game
     Now, with SQLSTATE TWE01. The endpoints answer **403 `profile_essentials_incomplete`**. The refusal is about the
     caller's OWN profile, never the subject's.
   - **Never gated:** a pass, accepting or answering, invitations inside an existing match, Keep Talking, chat, calls,
     date plans, and every safety path.
   - **Policy, not code:** the switch is `policy.profile_requirements.require_essentials_to_send`, v4 (append-only;
     v1–v3 kept as the record). `app.may_send_requests` FAILS CLOSED without a policy row.
   - **NOT a Discover gate:** v3 stands, and nobody is removed from Discover for a missing essential.
   - **0138 correction:** the age essential is the profile's SHOWN age (rule 14's derived copy), not
     `declared_birth_date`. The hosted positive control found 133 eligible SYNTHETIC legacy accounts with an age on the
     profile but no declared date. They showed an age everywhere yet were refused, so the server and the app
     disagreed. Eligibility is unchanged and still rests on the declared date. The real DEV account holds both.
3. **The app.**
   - **Readiness** now reports the person's own `essentials` fact by fact, plus `may_send_requests` (fails closed).
   - **Discover:** while the server says no, a Spark or the invitation opens "Finish your profile essentials first",
     naming what is missing, with "Complete my profile" (which opens Edit Your Story) and "Not now". A Pass is
     untouched. A server refusal turns the same explanation on, and it is cleared after the profile is reopened and the
     server is asked again.
   - **Game Now:** the refusal is explained the same way.
   - **Profile Details** counts the server's essentials when present, so the panel and the gate can never disagree.
4. **Copy:** 4 new keys (unreviewed French drafts). The English names Game Now by its UI title, "Play now".
5. **Tests:**
   - **Suite 680** (new, runs on DEV): 20 checks.
     - Two-way positive and negative cases, plus "no preference is everyone".
     - Like, `invite_to_play` and Game Now refused, while a pass is not.
     - Each essential checked on its own, each refusal paired with a positive control.
     - Policy append-only; no client grants.
   - **Suite 480** gives the drill's likers the essentials through the new `fixtures.give_essentials` (rule 58). The
     same function is installed on DEV.
   - **`request_gate_e2e.py`** (new, hosted): 10 checks through the gateway, with Bob restored in `finally`.
   - **`new_user_match_e2e.build_profile`** now sets "Looking for" through `profile-details-set` and asserts
     `may_send_requests` (rule 58). The suites built on it use the same helper.
   - **`request_gate_test.dart`** (new): 7 tests.
   - **Not runnable here:** suites 130, 240, 410 and 550 seed their own policy and run only in the local container
     (Docker is not running). Reviewed by reading: every user who sends a like or joins Game Now already has the six
     essentials, or the suite writes its rows directly, so the new check never runs.

## CR-081 — Spark Profile: the "About you" step redesigned as the Neon Heart (owner brief, 2026-12-10)

**Status:** BUILT on the client (visual only). No migration, endpoint, API contract or stored value changed.

- **What changed:** the profile step's layout and look. It is headed "Create Your Spark Profile" with the flow's real
  "Step n of m". The order is name, then gender, then the Spark Line. The Spark Line is a prompt selector (arrows,
  swipe and chips) over one answer field that grows with its text. There is a collapsible Preview, and Continue
  responds to a press. The backdrop is a new painted scene, `TheatreScene.heart`. It is gold on the upper curves and
  pink-magenta on the sides, and it dims across the reading column. It lights up once on entry and is excluded from
  semantics. Two backdrop-only tokens were added: `BrandGold.neonPink` and `BrandGold.amber`.
- **What did not change:**
  - Continue still needs a name and a gender (plus the self-description when that option is chosen).
  - The limits are still 40, 500 and 60.
  - The gender list, its order and its stored values are the same, and gender is still "Used for matching and is not
    shown as a label".
  - The line is still the one `bio` field. A prompt is its opening phrase, exactly as the old starters wrote it. An
    existing line that does not open with a prompt is kept whole, "in your own words".
  - A prompt is never chosen if the answer would no longer fit.
- **Departures from the brief, by rule:**
  - Fields are opaque, not translucent (rule 27).
  - There is no blurred glow or drop shadow. Focus is a reserved gold ring.
  - The painted silhouettes were left out: drawn by hand they read as shapes, not people, and the logo already shows
    two faces in a heart. A licensed illustration would be needed to add them.
- **Verification:**
  - `test/spark_profile_test.dart` (24 tests): small phone, 200% text, keyboard open, tablet, reduced motion and
    48 dp targets.
  - The `pb-about-brand` golden was regenerated.
  - No emulator run: the owner runs the emulator.
- **Copy:** 15 new keys with unreviewed fr-CA drafts, added to the pending register.

## CR-082 — Edit profile / Edit your story split; height and lifestyle are profile essentials (owner, 2026-12-10)

**Owner's instructions (2026-12-10):** "point Edit profile straight to profile details, and edit your stories to
stories remove profile details from stories", then "make height and lifestyle section as mandatory".

1. **You tab: two destinations, no overlap (client only).** This amends CR-074's "ONE editor".
   - **Edit profile** opens **Profile Details** directly (`openProfileDetails`).
   - **Edit your story** opens the story: photos, answers, About you (name, about me, interests), what you're looking
     for, Secret Spark, story order and Preview. Its Profile Details summary row and header icon are removed.
   - The CR-080 essentials gate's "Complete my profile" (Discover and Game Now) now opens Profile Details, where every
     essential is added.
   - Kept on the story: the "Looking for" prompt while it is unset (CR-079: prompted, never blocking).
2. **Height and lifestyle are essentials (0139).** `app.profile_essentials` gains `height_set`, `smoking_set`,
   `drinking_set` and `cannabis_set`, so there are TEN essentials. They are required by the same 0137 gate:
   - **Gated:** a Spark and joining Game Now (403 `profile_essentials_incomplete`).
   - **Never gated:** Discover visibility (policy v3/v4 stand), a pass, and everything 0137 never gated.
   - **Mandatory to PROVIDE, never to SHOW.** Each keeps its own visibility switch, private by default.
   - **"Prefer not to say" is an answer** for smoking, drinking and cannabis.
   - The return type changed, so the function was dropped and recreated; 0137 and 0138 are not edited (rule 53).
     `app.may_send_requests` is unchanged.
   - **Open owner decision:** height has no "Prefer not to say" in 0134's schema, so a person must state a height to
     send a request. Nothing was invented to soften that.
3. **The app.**
   - `profile-readiness` reports `height`, `smoking`, `drinking` and `cannabis`, deployed to DEV as v72.
   - `ProfileEssentials` and `Essential` carry the four new facts, and the panel counts "n/10".
   - On Profile Details, Height sits in Essentials. Lifestyle is a required section directly below, above "Add more
     about you". Its tiles carry the essential emphasis.
4. **Copy:** `detailsAddMoreBody` no longer says optional details describe "your lifestyle". Its French draft was
   unreviewed and is updated as a draft. The pending register stays at 416.
5. **Tests:**
   - **Suite 680** has 24 checks (B13–B16 added): each new essential refuses on its own, "Prefer not to say" counts
     (positive control), and none of the four is public by default.
   - **Fixtures:** `fixtures.finish_profile` and `fixtures.give_essentials` set height and lifestyle (rule 58), and
     are reinstalled on DEV.
   - **On DEV:** suites 480 (65), 670 (33) and 680 (24) pass.
   - **Hosted:** `request_gate_e2e.py` passes 15/15, adding the four per-essential refusals and the "Prefer not to say"
     control. `new_user_match_e2e.py` passes 96/96 (its `build_profile` sets the four).
   - **Flutter:** 1031 tests pass. About You goldens regenerated.
   - **Not executed:** suite 660 seeds its own jurisdiction policy and runs only in the local container.
   - **Updated, not run:** `new_user_journey.sh` drives the emulator.

## CR-083 — Profile Experience redesign: Profile Dashboard, Dating Preferences, Account Settings (owner brief, 2026-12-10)

**Source:** the owner's brief `TWINNIN_Profile_Experience_Redesign_Prompt.md`, with reference screenshots used for
structure only. This supersedes CR-082 §1 ("Edit profile → Profile Details"); the details panel is now Account
Settings → Personal details.

1. **Profile Dashboard (the You tab).**
   - **Header:** the brand. On the right, a filter icon opens **Dating Preferences** and a gear opens **Account
     Settings**. Both icons have 48 dp targets, tooltips and spoken labels.
   - **The person:** the photo in a thin gold ring, or the initial placeholder; never a fabricated photo. A pencil on
     the photo opens **Edit Story**. Below it: the name, the Spark Line exactly as stored (or an "Add your Spark Line"
     invitation), and the server's photo/question counts (CR-075).
   - **"Manage Your Profile":** an Edit Story card (muted magenta tint, `BrandGold.storyPanel`) and a Dating
     Preferences card (warm gold `heroPanel`). They sit side by side on phones and stack at narrow widths or large
     text.
   - **Then one grouped list:** Safety & privacy, Account Settings, Membership (the existing entry, with no promotion
     or price because the pricing gate is closed) and Help & support (still one tap away).
   - **Shown only where they are real:** the restriction card (SF-09) and eligibility gating.
   - **Omitted because nothing real backs them:** metrics (no honest one exists — rules 25 and 31), any verified badge
     (rule 64) and Premium promotion.
2. **Dating Preferences (new screen; grouped rows of existing preferences only).**
   - The rows are "Interested in", age range, maximum distance, hide my distance, and comfort level. Each opens its
     EXISTING editor with that editor's own save behaviour.
   - Each row shows the STORED value. Where a value cannot be read, the row says "Couldn't load" rather than a guess.
   - Omitted because they don't exist: flexible filters, subscriber filters, and sensitive attributes as filters.
3. **Account Settings (new screen).**
   - **Profile:** Personal details (the Profile Details panel).
   - **App:** Notifications, Language, Region.
   - **Safety:** a link to Safety & privacy.
   - **Account:** Sign-in, with sign-out behind the no-password explanation.
   - These account rows moved here, unchanged, from Safety & privacy, which keeps the status banner, safety and
     privacy requests.
   - Omitted because they are not implemented: pause profile, last-active, and AI switches.
4. **Edit Story.**
   - The pencil, the card and Discover's "Finish your profile" all open the SAME editor.
   - Dating preferences and comfort are no longer repeated inside it; they live on Dating Preferences.
5. **Defect fixed: preferences opened on defaults.**
   - **The problem:** the Preferences screen always opened at 18–99 / 25 km whatever was stored, and Save wrote those
     values back.
   - **Server:** `profile-details` now also returns the caller's OWN stored `preferences` (age range, distance,
     hide-distance). It is the same row `preferences-update` writes; there is no schema change. Deployed to DEV as v3
     and checked live on synthetic Bob.
   - **App:** `openPreferences` opens on the stored values.
6. **Copy:** 25 new keys with unreviewed fr-CA drafts. The pending register is now 441.
7. **Tests:**
   - `test/profile_dashboard_test.dart` is new, with 27 tests:
     - real content only; the invitation; the pencil opening Edit Story and the header re-reading afterwards;
     - stored values and "Couldn't load"; each row opening its editor; nothing invented;
     - 320×568, 200% text, 130% text and tablet layouts with no overflow; fr-CA at 200%;
     - card stacking; 48 dp targets and labels.
   - `account_surfaces_test.dart` was rewritten for the new structure (rule 58), with every earlier check kept, plus
     tests that the three destinations stay separate.
   - `fr_layout_m11h_test` gains Account Settings.
   - Goldens: `profile-01` and `profile-08` regenerated; `profile-10-account-settings` and
     `profile-11-dating-preferences` added.
   - Emulator: not run (the owner runs it); reviewed through golden renders.

## CR-084 — Consented real photos on DEV test accounts (owner, 2026-12-10)

**Owner's decision (2026-12-10):** "use these photos for all the test account — Ammu pictures for female accounts and
the other two for male accounts". The owner confirmed: "yes, they consented, record it".

- **What this permits.** DEV may hold photos of THREE named, consenting adults: Ammu, Ravi and Subh. This is a
  recorded, scoped exception to rule 59 ("no real personal information"); nothing else about rule 59 changes.
  - It is DEV only, never beta or production.
  - It covers photos only: no names, dates of birth, locations or any other detail of these people. The accounts stay
    synthetic (`.invalid` addresses, synthetic names and bios).
  - The photos are removable on request, by the person or the owner.
- **Where the photos go.** Only synthetic, eligible DEV accounts:
  - Ammu's 6 photos on each of the 29 accounts whose gender identity is `woman`.
  - Ravi's 6 photos on one `man` account.
  - Subh's 6 photos on the other `man` account.
  - The 1,356 synthetic accounts with no stated gender are untouched. The owner's own real account is never touched.
- **How the photos are handled.**
  - HEIC files are decoded, orientation is applied, and every byte of metadata (EXIF GPS, device, time, ICC, XMP) is
    discarded by re-encoding a fresh image.
  - Each image is resized to at most 1440 px.
  - The originals stay on the owner's machine; nothing is committed to the repository.
- **Third parties.** Subh's photo 1 shows a second, identifiable person who is not one of the three, so it was left
  out. Small public-place bystanders in other photos were accepted.
- **Mechanism.** `tests/hosted/seed_consented_photos.py` is the same mechanism as `seed_profile_photos.py`:
  - Each target account's live synthetic photos are removed through `app.remove_media` (they become `removed`) and
    their objects are deleted.
  - The new photos are uploaded to the private bucket and approved through `app.review_media` by
    `seed-consented-photos`.
  - Every copy is listed in `tests/hosted/consented_photos_manifest.json` (account ids and storage paths only). The
    `--remove` mode takes every copy down through the same path.
- **Residual risks.**
  - Signed media was observed served from the CDN cache (CR-067, still DRAFT), so a removed photo may stay cached for a
    while.
  - Platform logs never carry image content.
- **Extension (owner, 2026-12-11): "update and distribute gender to all accounts and then attach images".**
  - **Genders.** 1,226 synthetic fixtures with gender `prefer_not_to_say` became `woman` (588) or `man` (638). Where the
    fixture's name reads as one, it decides (Ada, Di, Bea, Ana… → woman; Bo, Cy, Ben, Ivo, Hal… → man). Otherwise the
    two alternate. The matching category is derived as `profile-upsert` derives it.
  - **Audit.** Each change passed the M0 10.4 gender-change trigger and is audited without values. The previous values
    are in the manifest, and `--restore-genders` puts every one back.
  - **Never changed:** the 130 `cat_a` fixtures (the hosted game suite's own isolation category), the synthetic
    accounts with no profile, and any real account.
  - **Photos.** Every eligible synthetic `woman` account carries Ammu's photos. Eligible `man` accounts alternate Ravi
    and Subh.
  - **Storage.** For these accounts the photos are re-encoded at 800 px (still with no metadata) to keep DEV storage
    inside the free tier. The first 31 accounts keep their 1440 px copies.

## CR-085 — Video selfie verification (manual review), optional AI-training contribution and one-time reward: FRAMEWORK BUILT DISABLED (owner, 2026-12-11)

**Owner's instruction (2026-12-11), as pasted:**
- **Build:** "Implement the UI, feature flags, and backend framework now using synthetic test data."
- **Withhold:** "Do not collect real biometric training data, issue rewards, or deploy to production before approval."
- **Keep intact:** CR-073 (PhotoGuard stays removed), age assurance and the privacy rules.
- **Reverses:** CR-027 decision C (photo verification out of MVP), **for photo verification only**. Identity verification
  stays out.

**What is built (0140, DEV):**
1. **Two separate consents** (`app.verification_consents`).
   - `video_verification` is required to verify. `ai_training` is optional, needs a live verification consent, and is
     never a condition of verifying.
   - Each records its notice version.
   - Records are append-only: only one withdrawal is ever written, and nothing is deleted except by account deletion.
2. **Guided capture and manual review** (`app.photo_verification_attempts`).
   - The capture is five server-chosen prompts, centre first. The server names the object key in the PRIVATE
     `verification-captures` bucket, and only allow-listed technical metadata is kept.
   - The reviewer holds `verification.review`, which is OWNER ONLY by trigger. They compare the capture with up to
     three approved photos through 120-second signed links.
   - **Every decision deletes the capture.** "Photo verified" is its own concept (rule 64): an approved attempt under
     a live consent.
3. **The training store** (`app.training_contributions` and the PRIVATE `training-captures` bucket). A copy is made
   only on approval, only with the optional consent, and only while every key is in place.
4. **The reward** (`app.training_rewards`).
   - One per person, ever.
   - Redeeming grants a **non-renewing month** (`grant_entitlement(…, 'promotion', ends_at = +1 month)`), audited.
   - **Never revoked** by a withdrawal.
5. **Withdrawal is never blocked** (rule 57).
   - `verification-withdraw` is a protected endpoint and works with every switch off.
   - It deletes what it covers at once. Withdrawing verification also withdraws training.
6. **The three gates, all CLOSED, each needing two keys:**

   | Gate | Key 1 (switch, OFF) | Key 2 |
   |---|---|---|
   | Verification | `video_verification` | a database marked `dev`, or a recorded `video_verification` approval |
   | Training | `ai_training_collection` | a recorded `ai_training` approval naming D1, C16 (with a retention period), C17 and the jurisdictions |
   | Reward | `training_reward` | training available AND a `premium` entitlement in the catalogue |

   `policy.biometric_approvals` ships **empty**. There is no `premium` entitlement, because the pricing gate is not
   opened.
7. **Privacy registers.**
   - Every new table is inventoried, with its export rule and its deletion path.
   - Both buckets are inventoried and reached by the account-deletion cleanup.
   - Settings are versioned, append-only policy data.
8. **Endpoints.**
   - `verification` (status, consent, start, upload, confirm, redeem), classified `profile.edit` under restriction.
   - `verification-withdraw` (protected).
   - `admin-verification` (queue, decide).
   - All deployed to DEV.
9. **Admin portal.** A "Video verification" tab (owner only): the capture beside the approved photos, the prompts in
   order, a synthetic capture marked as such, approve, and reject with a reason code.
10. **App.**
    - "Photo verification" is its own row on Safety & privacy.
    - The screen covers: not available, the two consents (the reward line only while offered), the guided capture,
      pending, verified ("says nothing about your age or identity"), rejected with a reason sentence, withdrawal and
      redemption.
    - **There is no camera in this build.** The only capture source is SYNTHETIC: a bundled abstract image of nobody,
      and the screen says so. Real capture is wired only once verification is approved to collect real video.
11. **Copy.** 52 keys with unreviewed fr-CA drafts; the admin tab is English-only, like the Users tab.

**Verification:**
- **Suite 690** (new, on DEV, rolled back): 45 checks, covering shipped-closed, the two consents, the capture, the
  owner-only review, every key, the reward, withdrawal with every switch off, and append-only.
- **Suites 420, 430, 440 and 450** still pass.
- **`verification_e2e.py`** (new, hosted, synthetic Bob and the run's own operators): 29/29. The switch was opened for
  the run only, restored in `finally` and verified.
- **Deno:** 97 passed.
- **Flutter:** 1076 tests pass, including the new `video_verification_test.dart`. Two goldens were added.

**OPEN, none reported done:**
- **D1:** the biometric opinion, including counsel's question whether a human comparing a video to photos is
  "verification by biometric characteristics" under Quebec's IT framework law.
- **C16:** the retention period.
- **C17:** the register entries for any training processor.
- **Jurisdiction approvals and the CAI biometric-database declaration** before any training store holds real data.
- **Counsel:** whether a Premium reward for biometric data keeps consent freely given (Quebec Law 25; BIPA's
  "otherwise profit" clause).
- **The pricing gate:** for a `premium` entitlement.
- **A real camera capture source.**
- **The "Photo verified" card on Account status:** it still reads the eligibility endpoint's "Not offered yet". It
  should read `photo_verified` once verification opens.
- **The DEV switch `video_verification` was NOT opened** (the permission was declined in-session). Opening it is the
  owner's decision.

## CR-086 — In-app camera capture for video verification (automatic selfie + guided video); both consents live (owner, 2026-12-11)

**Owner's instructions (2026-12-11):**
- "Both consent options should be present like we are running a prod model, nothing should be due for later."
- The in-app camera takes a selfie automatically once the lighting and angle are right, then a guided video from every
  angle.
- The pasted guided-capture spec.
- This is **the new CR that CR-073 requires** for an on-device face model.

1. **Both consents are offered as in production (0141).**
   - The optional AI-training consent can be **recorded** whenever verification is open (`training_offered`), and the
     reward line is shown beside it.
   - **Recording a consent collects nothing.** *Using* captures for training still needs the switch AND a recorded
     D1/C16/C17 approval (empty).
   - Rule 58: suite 690 B3 was rewritten with a note.
2. **Two-part capture (0141, 0142).**
   - Each attempt holds a SELFIE (`image/png` or `image/jpeg`) and the VIDEO (`video/mp4`). Both are server-named in the
     private bucket, and an attempt is confirmed only with both parts.
   - Both reach the review, the withdrawal and the deletion lifecycle.
3. **The camera** (`guided_capture_screen.dart`, `capture_backend.dart`, `guidance.dart`).
   - "Open camera" requests the camera permission only at that moment.
   - The front camera is preferred; **Flip camera** and a camera selector cover every camera.
   - A face-sized oval guides one instruction at a time: light, one face, closer/back, centre, look straight, eyes
     open. The oval turns green once the face is held, then the **selfie is taken automatically**, once.
   - The selfie is decoded and re-encoded **on the device**, so no camera metadata (EXIF) is uploaded.
   - **The video:**
     - a straight-ahead **baseline**;
     - then the **server's directions in the server's order**, each followed by a return to centre;
     - movement is measured relative to the baseline (±16° turns, +11°/−9° tilts) and must be held 450 ms;
     - only the current direction is highlighted (it stands still under reduced motion);
     - a lost or second face pauses the step;
     - one continuous recording, **without audio**, at ~480p, within the 25 MB limit.
   - The finish screen reads "Capture complete — checking your video" and never says "verified".
   - Each failure is explained with a retry: no camera, permission denied, permission blocked, camera in use, failure,
     too large.
   - Camera tracks stop on flip, retry, finish and leaving the screen.
   - Desktop and web have no on-device guidance, so each step is confirmed by hand there.
4. **On-device face detection is Google ML Kit** (C17 **X18**, registered before the dependency).
   - Frames never leave the device through ML Kit; the SDK may send usage metrics, and that is open before beta.
   - It **only guides** the capture. Its output is never sent and never an approval signal (rule 6, CR-073); a human
     decides.
   - `photoguard_removed_test` still passes: no TFLite or screening code is in the app.
5. **The order of directions.** The owner's example order (left, right, up, down) is replaced by the server's random
   order, which is the anti-replay property and is unchanged.
6. **Dependencies:** `camera`, `google_mlkit_face_detection`. iOS `NSCameraUsageDescription` added.
7. **Open:**
   - The MP4 container keeps the platform's technical fields (no location; the app has no location permission for the
     camera).
   - The ML Kit metrics opt-out.
   - Head-angle signs (ML Kit's convention) are verified on the owner's emulator or device. If "left" registers as
     "right", one constant flips them.

## CR-087 — Verification captures KEPT and LABELLED for AI training by consent; DEV-only erase (owner, 2026-12-11)

**Owner's instructions (2026-12-11):**
- "Make sure the video and images are saved in database and each shows which are allowed for AI dataset training and
  which are not, like for consent."
- "Provide an erase button in the verification screen for my testing."

1. **Kept (0143).**
   - A decision **no longer deletes** the capture (this supersedes CR-085's "every decision deletes the capture").
   - The selfie and the video stay in the private bucket, recorded on their attempt.
   - Withdrawing verification deletes every one at once (rule 57), and the deletion lifecycle reaches them.
   - **No retention period is set** (C16 open, rule 52), so none runs.
2. **Labelled.** `app.verification_captures` lists every kept part with `training_allowed`.
   - It is TRUE only under a live training consent given no later than the capture.
   - It is computed live, so a training withdrawal flips the labels at once and keeps the captures.
   - **A label is not a use:** training use still needs every key.
   - The person's status counts what is kept and what is allowed. The admin queue shows the label, and a new "Kept
     captures" table (owner only, audited) lists each part with its label and a 120 s link.
3. **DEV-only erase (0144).**
   - `app.verification_dev_erase` refuses (TWV14) on any database not marked `dev`, and the status offers it only there.
   - It withdraws the caller's consents (append-only), deletes their capture objects and training copies, and removes
     their attempts, which also resets the daily limit.
   - It is audited. It touches only the caller's own rows.
   - The app shows "Erase my photo and video (test)" only where the server offers it.

**Verification (CR-086 + CR-087):**
- **Suite 690:** 64 checks on DEV, rolled back. New sections I (two parts), J (kept and labelled, withdrawal flips and
  deletes) and K (erase; refused outside dev). The rule-58 notes cover D5/D6/I5.
- **Suites 420, 430, 440 and 450** pass.
- **`verification_e2e.py`:** 38/38 hosted. It covers two parts, kept, labelled, the training-withdrawal flip, the
  erase, and withdrawal deleting. The owner's DEV switch is restored to its prior value.
- **Flutter:** guidance 10, guided capture 8, verification screen 14. Goldens regenerated.
- **CR-086 addendum (owner, 2026-12-12): "don't mirror the image".** The front-camera preview is shown UNMIRRORED (Android
  mirrors it by default; it is flipped back), and face positions are measured on the same unmirrored picture. A
  debug-build-only readout under the camera frame shows the camera's own numbers (preview size, sensor rotation, frame
  size, face box); nothing is logged or sent. **Emulator finding:** the emulator's webcam passthrough delivers a
  portrait slice that is not centred on the laptop webcam, so a person centred in front of the laptop appears right of
  centre. The detector confirmed it in the raw frame (face at x = 0.69). It is the emulator's framing, not the app's;
  a real phone camera does not do this.

### CR-085 addendum — Photo verification screen restructured (owner brief, 2026-12-12)

UX/content only. No change to verification logic, consents, notice versions, retention, withdrawal, review or the
reward rule. The main screen is now: "Show it's really you" + one sentence; the REQUIRED consent ("Required") with
"How verification works ›"; a separate OPTIONAL section "Help build a safer Twinnin" with the training consent
(unchecked by default), "Optional · Get 1 month Premium after an approved contribution" and "How will my data be
used? ›"; Continue. Every disclosure previously on the screen (`verifyIntroBody`, `verifyWhat*`,
`verifyBiometricNote`, `verifyWithdrawNote`; `verifyTrainingBody`, `verifyTrainingRetention`, `verifyRewardNote`) is
kept unchanged in the two sheets. Continue depends on the required consent only. A consent already recorded shows
ticked and is not untickable there (withdrawal stays its own button). Seven new strings; their fr-CA are unreviewed
drafts on the pending register. Tests: `test/video_verification_test.dart` 18 (4 new); golden
`profile-12-verification-consent` regenerated.
