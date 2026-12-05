# TDD v2.4 — Amendments A, B, C and D

## Amendment A - Canada + USA Launch (v2.1)

> This amendment revises the v2.0 baseline for nationwide Canada and United States launch. It is additive: v2.0 requirements not named here are unchanged. Approved alongside the revised M0 Product & Scope Lock; no M1 work or application development begins before that approval is recorded.

### B1. Technical objectives (amends section 1)

- One Flutter codebase for iOS and Android. Unchanged.
- One PostgreSQL/Supabase backend serving both countries. There are no per-country deployments and no per-country codebases.
- Jurisdictional difference is expressed as data, not code. Age assurance, retention, content ceilings, drinking age, required locales and release state are rows in policy tables resolved at runtime. Branching on country or state in application code is a defect.
- Jurisdiction, locale and release state are server-authoritative and never trusted from the client, consistent with section 12.

### B2. Jurisdiction policy model (new)

A jurisdiction is a country plus a sub-national region - state, province or territory. Sub-national granularity is mandatory because biometric law, age-verification statutes and drinking age all vary below the country level.

Policy dimensions per jurisdiction: age floor; permitted assurance methods and escalation threshold; biometric consent requirement; biometric retention and destruction period; drinking age; required locales; data-rights regime; content intensity ceiling; applicable statute references; release state.

- A JurisdictionResolver service resolves a user's jurisdiction from the signal precedence in FDD A3, records every signal, and applies the strictest applicable policy where signals conflict.
- Resolution occurs before any interaction is permitted and is re-evaluated on a strong-signal change. Transitions are audited.
- Policy rows are versioned with an effective-from date so that a consent or verification can be evaluated against the policy in force when it was taken.
- Release state is enforced at the API layer on registration, discovery and pairing, not only in the client.

### B3. Localization architecture (new)

- Three locales: en-CA, en-US, fr-CA. Locale is a user attribute; required locales are a jurisdiction attribute. The two are independent.
- All localizable content - prompts, UI strings, legal copy, notification templates - is stored as a locale-independent record plus one translation row per locale, with a review status. Content identity never carries a language.
- Prompt parity: a prompt version is servable to a session only when every required locale for that session's participants has a reviewed translation at that version. The game engine checks this at round construction, not at render time.
- Scoring, chemistry dimensions and answer comparison operate on prompt and option identifiers, never on rendered strings.
- A meaning-changing translation revision increments the prompt version; a typographical fix does not.
- Layout must absorb roughly 15-25 percent French text expansion. Widget and golden tests run in both languages.

### B4. Age assurance adapter (amends sections 2 and 12)

- The provider adapter returns only the assurance outcome and a provider reference to core services. Raw identity documents are not retained by default.
- The permitted-method matrix is read from jurisdiction policy. Adding a jurisdiction or changing a threshold is a data change.
- Biometric consent is a first-class record: user, jurisdiction, policy version, consent text reference, grant timestamp, revocation timestamp and destruction due date. Consent is recorded before capture; capture without a valid consent row is rejected at the service boundary.
- A scheduled, idempotent destruction job enforces the retention schedule and writes an auditable destruction record. The schedule is the earlier of purpose satisfaction and the statutory maximum; the applicable maximum per jurisdiction is set from the biometric legal evaluation and is not hardcoded ahead of it.
- At least one non-biometric method is implemented and operable independently of any biometric provider, so a jurisdiction can be served without biometric capture.
- Provider selection follows the biometric legal evaluation. Adapter interfaces are designed to be provider-agnostic and multi-provider, since method availability varies by jurisdiction.

### B5. Cross-border matching (amends section 6)

- Geospatial eligibility operates on distance alone and does not partition on country. Indexes and the geospatial cell strategy must not assume single-country extents.
- The eligibility query intersects per-pair policy: effective content ceiling is the minimum of both jurisdictions' ceilings, composed with the consent ceiling.
- Pairing is rejected unless both jurisdictions are in public state, or both are in the same closed_beta cohort.
- Exact coordinates are never exposed to another client, unchanged from section 6. Cross-border pairs make this more sensitive, not less.

### B6. Data residency and cross-border processing (amends sections 2 and 15)

Decided posture (M0 D-b): a Canadian primary data region, subject to verification that the selected managed platform provides every capability this document depends on in that region. This is a single primary region, not multi-region; multi-region storage remains a section 15 growth-stage option and is deliberately not built in MVP.

- Capability verification precedes commitment and is an M5 gate: managed PostgreSQL, Auth, object storage, Realtime, point-in-time recovery and tested restore, connection pooling, and any feature other sections of this document rely on must be available at feature parity in the chosen Canadian region. Where a capability is absent, the gap is raised as a change request before any alternative is adopted.
- Canadian primary storage must not be represented, internally or to users, as eliminating applicable privacy assessments. Quebec Law 25's assessment obligation attaches to transfer out of Quebec, not out of Canada, so a Canadian region outside Quebec triggers it exactly as a foreign region would. PIPEDA transparency obligations continue. US state privacy obligations are unaffected by storage location.
- Cross-border processing and international subprocessors are documented independently of the primary region, in a subprocessor register maintained from M5. A Canadian primary region does not make the system domestic: age assurance, push delivery, crash and analytics reporting, calling, media CDN, email and SMS, and support tooling are all candidates for processing outside Canada.
- The subprocessor register records, per subprocessor: purpose, data categories, processing locations, retention, and transfer basis. It is reflected in the privacy notice per locale and per jurisdiction, and is reviewed whenever a provider is added or changed.
- Serving US users from a Canadian primary region is validated against the section 16 latency SLOs during M11. Where an SLO is missed, the first remedies are CDN and edge caching, query tuning and connection pooling; a change of primary region requires a change request.
- No infrastructure is provisioned before M5.

### B7. Payments (amends section 2)

- Subscription price points are data: product, currency, store, amount. CAD and USD at launch.
- Billing remains store-native through Google Play Billing and StoreKit; entitlement is derived from verified store receipts server-side, never from the client.

### B8. Notifications (amends section 2)

- Scheduling workers resolve delivery time in the recipient's timezone and honour quiet hours. Timezone is stored per user, not inferred at send time.
- Templates are selected by the recipient's locale.

### B9. Data model additions (amends section 5)

Added to the v2.0 entity set. Existing entities are unchanged except where noted.

| Entity | Representative fields | Notes |
|---|---|---|
| jurisdictions | code, country, region, name, release_state, updated_at | Country plus sub-national region; release state gates registration and pairing |
| jurisdiction_policies | jurisdiction_code, age_floor, drinking_age, assurance_methods, escalation_threshold, biometric_consent_required, biometric_retention_days, required_locales, data_rights_regime, intensity_ceiling, statute_refs, effective_from | Versioned by effective_from; the single source of jurisdictional difference |
| user_jurisdiction | user_id, jurisdiction_code, resolved_from, signals, resolved_at, previous_code | Effective jurisdiction with full signal audit; append-only history |
| biometric_consents | user_id, jurisdiction_code, policy_version, consent_text_ref, granted_at, revoked_at, destruction_due_at, destroyed_at | Consent precedes capture; destruction is auditable |
| locales | code, name, status | en-CA, en-US, fr-CA |
| game_prompts | id, game_type, intensity_level, prompt_key, version, status, mode_flag | Locale-independent; mode_flag reserved for future Couples audience |
| content_translations | content_id, content_type, locale, body, status, translated_by, reviewed_by, reviewed_at | Review status gates servability |
| jurisdiction_release_log | jurisdiction_code, from_state, to_state, gates_passed, approved_by, changed_at | Ten-gate record; supports backward transitions |
| price_points | product, currency, store, amount, active_from | CAD and USD |
| profiles (amended) | + gender_identity, trans_visibility, matching_category, locale | Taxonomy per M0 section 10; matching_category required when gender_identity is self_describe |
| users (amended) | + timezone | Notification scheduling |

Constraint and index additions: matching_category is NOT NULL when gender_identity is self_describe; a translation row is unique per content and locale; a servable prompt version requires a reviewed translation for every required locale, enforced in the engine and asserted by test; indexes on user_jurisdiction by user and resolved_at, on jurisdiction_policies by code and effective_from, and on content_translations by content and locale; gender_identity changes are rate-limited to once per 90 days and audited.

### B10. Privacy and security (amends section 12)

- Three overlapping data-rights regimes are implemented: PIPEDA, Quebec Law 25, and the applicable US state regimes. Access, correction, deletion, portability and opt-out flows are driven by the user's data_rights_regime rather than built once for a single jurisdiction.
- Biometric artefacts and precise geolocation are treated as sensitive classes with their own retention, access-logging and destruction handling.
- The retention and deletion policy required by section 12 is reconciled across all applicable regimes, which do not agree on periods. Where they conflict, the shortest applicable retention and the strictest deletion obligation govern.
- Audited transitions now include jurisdiction resolution and change, biometric consent grant and revocation, biometric destruction, release-state change, and gender_identity change.
- The subprocessor register defined in B6 is part of the privacy programme and is maintained independently of the primary storage region.
- Threat model additions: jurisdiction spoofing to obtain a weaker assurance method or a higher content ceiling; VPN-based evasion of a non-public jurisdiction; consent replay; locale manipulation to obtain an unreviewed prompt.

### B11. Testing strategy (amends section 18)

- Jurisdiction matrix tests: for each release-state and policy combination, assert the correct assurance method, content ceiling, drinking-age gating and data-rights regime.
- Bilingual widget and golden tests for every core and game surface, asserting no truncation or layout break under French text expansion.
- Prompt parity tests: a session with mismatched locales serves one prompt version in two languages and scores identically; a prompt with a missing or stale translation is not servable.
- Cross-border eligibility tests including the per-pair ceiling intersection and the public-state requirement.
- Jurisdiction transition tests: a user moving jurisdictions is re-resolved, is suspended when the new requirement is unmet, and retains connections, history and data-rights access.
- Biometric consent and destruction tests: capture without consent is rejected; the destruction job is idempotent and auditable.
- Security tests for the threat-model additions in B10.

### B12. Technical definition of done (amends section 19)

Added to the existing criteria.

- No client can influence its own jurisdiction, locale-gated content, release state, assurance method or content ceiling.
- No jurisdictional behaviour is expressed as a conditional on country or state in application code.
- Every jurisdiction in public state has a complete policy row, a configured assurance method, reviewed translations for its required locales, and a ten-gate record with a named approver.
- Biometric destruction has executed verifiably at least once in a non-production environment before any biometric method is enabled in production.
- The full critical path passes in fr-CA on supported devices, not only in English.

## Amendment B - M1 resolutions (v2.2)

> Approved 2026-10-15 with M1. Implements FDD Amendment B: progressive onboarding, intensity ceiling semantics, the temporary match conversation scope, and the date option and voting model.

### B13. Account verification state (amends sections 5 and 12)

- users gains a verification_state: unverified, pending, verified, suspended, failed. It is server-authoritative and never trusted from the client.
- Discoverability requires verification_state = verified, in addition to the existing requirements of at least two approved photos and a resolved jurisdiction.
- Every interaction endpoint - discovery action, game invite, Game Now availability, answer submission, message send, call request, date plan creation and voting - rejects a request from an account that is not verified. Enforcement is at the service boundary, not in the client.
- An unverified account may read and write its own profile, preferences, interests and photos, and may exercise its data-rights and deletion flows.
- An unverified account is excluded from every other user's discovery query by the eligibility predicate, not by client-side filtering.
- A scheduled, idempotent job deletes abandoned unverified accounts and their profile data. The threshold is a policy value read from configuration, NOT a constant in application code, and is set from the multi-regime retention reconciliation rather than in advance of it.
- Deletion of an abandoned unverified account is audited, and removes profile media from object storage as well as relational rows.

### B14. Intensity ceiling (amends sections 5 and 9)

- The onboarding comfort selection is stored as a per-user ceiling, not a session starting level. Naming in schema and code must not suggest otherwise.
- game_sessions.level is initialised to the Icebreaker level for every new pairing, regardless of either user's ceiling.
- reachable_ceiling(session) = min(A.comfort_ceiling, B.comfort_ceiling, A.jurisdiction.intensity_ceiling, B.jurisdiction.intensity_ceiling), evaluated server-side at session creation and re-evaluated on any jurisdiction change.
- A CONSENT_WAIT transition may raise the level only to a value at or below reachable_ceiling, and only when bilateral positive consent_decisions exist for that level. The state machine rejects any other transition.
- For a session between users with an existing connection, the initial level may be the highest previously mutually accepted level for that connection. This is the only permitted exception to starting at Icebreaker, and it requires an active connection.

### B15. Conversation scopes (amends section 5; implements FDD B3)

- conversations.type takes one of three values: temporary_match, temporary_game, persistent. The column is constrained to that set.
- A temporary_match conversation references the match, not a connection. A persistent conversation references the connection. The schema must not allow a persistent conversation without a connection.
- A conversation's type is immutable. Establishing a connection creates a new persistent conversation; it never mutates a temporary one in place. This keeps the capability boundary auditable.
- Where match history carries into the persistent conversation, it is copied or re-parented by an explicit, audited operation, never by a type change.
- Each scope has its own retention rule. A temporary_match conversation that does not lead to a connection is closed and aged out under its own policy value.
- Call token issuance and date-plan creation check for a persistent conversation and an active connection, never merely for the existence of a conversation.

### B16. Date options and voting (amends sections 5 and 11; implements FDD B4)

This replaces the single venue_ref per proposal version. date_plan_versions is retained for the immutable-proposal semantics of section 11; the option set hangs off the plan.

| Entity | Representative fields | Notes |
|---|---|---|
| date_plan_options | id, plan_id, venue_ref, activity_ref, starts_at, notes, created_by, created_at, superseded_by | One row per proposed option. Editing an option creates a new row and sets superseded_by on the old one |
| date_plan_option_votes | option_id, user_id, vote, voted_at | At most one vote per user per option; unique on (option_id, user_id). Visible to both users - a coordination signal, not a private consent decision |
| date_plans (amended) | + selected_option_id | Set only when both users have voted for the same option; a plan is Confirmed only when it is non-null |

- Adding an option never invalidates votes on other options. Superseding an option invalidates only that option's votes.
- A plan with exactly one option is valid and is the expected common case. Nothing in the model or interface may require a user to propose alternatives.
- selected_option_id is computed and set server-side; the client never asserts it.
- Drinking-age gating and the cross-border determination are evaluated per option, against that option's venue jurisdiction and both users' ages.
- Booking state attaches to the selected option, and remains distinct from plan state.
- Indexes: date_plan_options by plan_id and superseded_by; date_plan_option_votes by option_id.

### B17. Testing additions (amends section 18)

- Unverified-account enforcement: every interaction endpoint rejects an unverified caller; an unverified account never appears in another user's discovery results.
- Abandoned-account deletion: the job is idempotent, audited, removes media as well as rows, and reads its threshold from configuration rather than a constant.
- Intensity: a new pairing always starts at Icebreaker whatever the ceilings; the state machine refuses a level above reachable_ceiling; a connected pair's replay may carry forward.
- Conversation scopes: a persistent conversation cannot exist without a connection; a conversation type cannot be mutated; a temporary match conversation unlocks neither calls nor date planning.
- Date options: a plan confirms only on a mutually voted option; superseding an option invalidates only its own votes; a single-option plan confirms normally; per-option drinking-age and cross-border evaluation.

## Amendment C - M3 revisions (v2.3)

> Approved 2026-10-15 at M3 review. Implements FDD Amendment C, principally the chemistry scoring evidence requirement.

### B18. Chemistry scoring evidence model (amends sections 5 and 9; implements FDD C1)

The scoring engine must be able to prove, per dimension, what evidence a value came from. A value that cannot state its basis is not returned to the client.

| Entity | Representative fields | Notes |
|---|---|---|
| chemistry_dimensions | code, display_order, min_relevant_responses, rule_ref, band_set_ref, status | The documented specification. A dimension with no rule_ref or no min_relevant_responses is never displayed |
| chemistry_dimension_bands | band_set_ref, ordinal, code, min_value, max_value | Ordered qualitative bands. Used where evidence supports a judgement but not a numeral |
| prompt_dimension_relevance | prompt_id, dimension_code, weight | Which dimensions a prompt produces evidence for. Absence means a round contributes nothing to that dimension |
| session_dimension_results | session_id, dimension_code, relevant_response_count, raw_value, band_code, presentation, computed_at | presentation is one of numeric, qualitative, unavailable - decided server-side, never by the client |

- relevant_response_count is computed from prompt_dimension_relevance, not from the round count. A five-round session may yield zero relevant responses for a dimension.
- The server decides presentation: numeric only where relevant_response_count meets the dimension's min_relevant_responses AND the rule produces a value at the declared precision; qualitative where a band can be assigned but a numeral cannot be justified; unavailable otherwise.
- The API returns the presentation mode and the relevant_response_count alongside any value, so the client cannot render a number without its basis. A client that receives unavailable has no value to display and must render the unavailable state.
- No interpolation, no default, no zero-fill, no carry-forward from another dimension or another session. An absent value is absent.
- The session-level result is computed by the same gate and carries its own presentation mode.
- Scoring rules and band sets are versioned. A stored result records the rule version that produced it, so a presented value remains explicable after the rule changes.
- Changing a rule or a minimum does not retroactively alter stored results; it applies to results computed after the change.

### B19. Testing additions (amends section 18)

- A dimension with relevant_response_count below its minimum returns presentation unavailable and no value, for every dimension and every game.
- A five-round single-game session returns unavailable for dimensions that game produces no evidence for - the regression this requirement exists to prevent.
- No code path can produce a numeric presentation without a rule_ref and a satisfied minimum.
- A client given an unavailable dimension renders the unavailable state and never a zero, a blank bar or a hidden row.
- Band assignment is deterministic and ordered; adjacent bands do not overlap.
- A stored result replays to the same presentation under its recorded rule version.

## Amendment D - M4 resolutions (v2.4)

> Approved 2026-10-15 at M4 review. Implements FDD Amendment D: the prompt catalogue source-and-rendering model, and the chemistry band neutrality and provisional threshold requirements.

### B20. Prompt catalogue model (amends sections 5 and 6; implements FDD D1)

This replaces game_prompts as a single text-bearing table. A prompt is a locale-independent source record; text lives only in renderings.

| Entity | Representative fields | Notes |
|---|---|---|
| prompt_sources | id, version, game_type, intensity_level, option_structure, safety_class, status, superseded_by, created_at, approved_at, approved_by | Carries NO text. status: draft, in_review, approved, retired |
| prompt_option_slots | source_id, slot_index, option_key, is_correct_for | Locale-independent. option_key is what scoring compares; is_correct_for used only by Guess Me |
| prompt_renderings | source_id, source_version, locale, prompt_text, char_count, status, translated_by, reviewed_by, reviewed_at | status: draft, machine_draft, in_review, reviewed. Unique on (source_id, source_version, locale) |
| prompt_option_renderings | source_id, slot_index, locale, label, char_count, status | Mirrors prompt_renderings for option labels |
| prompt_dimension_relevance | source_id, dimension_code, weight | Keyed to the SOURCE, not a rendering. Absence means zero evidence |
| game_character_budgets | game_type, locale, prompt_max, option_max | Enforced at authoring; a rendering over budget cannot reach reviewed |

- A servability view joins these: approved and not superseded, safety class permits the level, both jurisdiction ceilings permit the level, and a reviewed rendering exists at the source version for every required locale and every option slot.
- The game engine evaluates servability at ROUND CONSTRUCTION. A render-time check is too late: the round would already be committed.
- A database constraint prevents a rendering reaching reviewed status while its char_count exceeds the applicable budget, and prevents a machine_draft transitioning directly to reviewed.
- game_answers and session_dimension_results reference source_id and source_version, so a stored answer stays interpretable after the catalogue changes.
- Retiring a source sets status only. No delete cascade touches answered history.
- Indexes: prompt_sources by (game_type, intensity_level, status); prompt_renderings by (source_id, source_version, locale) and by (locale, status) for readiness reporting; prompt_dimension_relevance by source_id.
- Per-locale readiness is a reportable count, not an estimate: approved sources with a reviewed rendering in that locale, over approved sources.

### B21. Chemistry thresholds and bands (amends section 5; implements FDD D2)

- chemistry_dimensions.min_relevant_responses and any numeric eligibility threshold are configuration values flagged provisional, with a review-due marker tied to closed beta. They are never compiled into application code.
- chemistry_dimension_bands carries a neutral label per band. A band at the low end of alignment is labelled as a difference, not a deficit, and no band maps to the danger semantic colour.
- The session-level presentation gate returns qualitative or unavailable until an approved, documented and validated session rule exists. No numeric session value is returned by the API before then, so no client can render one.
- Changing a provisional threshold is a configuration change and does not retroactively alter stored results, which record the rule version that produced them.

### B22. Testing additions (amends section 18)

- A session whose participants require different locales is served exactly one source version, rendered per locale; a missing or stale rendering in either locale makes the prompt unservable to that session.
- Scoring compares option keys: two players answering in different languages with the same option key register as a match.
- A rendering over budget cannot reach reviewed status; a machine_draft cannot reach reviewed status without a reviewer.
- A retired source disappears from serving while its answered history remains queryable and interpretable.
- No API response carries a numeric session-level chemistry value while no approved session rule exists.
- No band label or colour maps to the danger semantic.
