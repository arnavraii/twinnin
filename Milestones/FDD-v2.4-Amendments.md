# FDD v2.4 — Amendments A, B, C and D

## Amendment A - Canada + USA Launch (v2.1)

> This amendment revises the v2.0 baseline for nationwide Canada and United States launch. It is additive: v2.0 requirements not named here are unchanged. Approved alongside the revised M0 Product & Scope Lock; no M1 work or application development begins before that approval is recorded.

### A1. Jurisdictional scope and release gating (amends section 2)

The product is nationwide in Canada and the United States from initial public launch. Technical availability and launch readiness are distinct: the application is built and tested for every province, territory and state, while each jurisdiction becomes publicly available only after passing its own compliance and operational readiness gates.

Every jurisdiction holds exactly one server-resolved release state.

| State | Registration | Discovery / play |
|---|---|---|
| dev | Blocked | No |
| internal | Staff only | Staff only |
| closed_beta | Invite only | Within beta cohort |
| public | Open | Yes |

- A user in a non-public jurisdiction cannot register and is offered waitlist capture with locale and coarse region only.
- Cross-jurisdiction matching occurs only between jurisdictions in public state, or between two jurisdictions in the same closed_beta cohort.
- Moving a jurisdiction backward is a supported operation, not an incident: it suspends new registration and discovery while preserving existing accounts, data-rights flows and support access.
The section 2 scope table gains two rows: Jurisdictions - MVP: Canada + USA nationwide, jurisdiction-gated release; Later: additional countries. Languages - MVP: en-CA, en-US, fr-CA; Later: additional locales.

The ten per-jurisdiction readiness gates are defined in M0 section 7.3 and are incorporated by reference.

### A2. Localization (new functional area, 5.16)

Three locales ship in MVP: en-CA, en-US and fr-CA. fr-CA is Canadian/Quebecois French, not fr-FR; vocabulary, register and legal terminology differ, and fr-FR copy reads as foreign in Quebec.

- Locale is user-selectable and defaults from device settings. In jurisdictions where a locale is legally required, that locale must be available and complete regardless of what any individual user selects.
- Localization surface: interface copy; onboarding and age-assurance flows including provider-hosted screens; all game prompts and any game art containing text; legal copy including terms, privacy notice, consent text and biometric notices; push, email and in-app notifications; store listings, screenshots and keywords; support macros and help content; moderation and enforcement notices; error and empty states.
- User-generated content is never machine-translated. Users write to each other in whatever language they choose and the product does not translate it.
- Professional human translation with a Quebecois French reviewer. Machine translation may be used for internal drafts only and never ships.
- Legal copy and biometric consent text require legally-reviewed translation rather than general translation: a consent notice that is invalid in French is an invalid consent.
- Locale switching must not require reinstall or logout.
- French text runs roughly 15-25 percent longer than English. Every layout absorbs this without truncation or reflow breakage, and the French variant of each core screen and game surface is reviewed as a design, not spot-checked as a string swap.

### A2.1 Prompt parity

Two players in one session may be in different locales. Both must be answering the same question.

- A prompt is a locale-independent record with a stable identifier and version; locale affects rendering only.
- A prompt version is servable only when every required locale for the session's participants has a reviewed translation at that version. A prompt whose French translation is missing or stale is not servable to a session containing a French-locale player.
- A translation revision that changes meaning increments the prompt version; a typographical fix does not.
- Chemistry scoring compares answers at the prompt level, never at the rendered-string level.

### A3. Age assurance (amends 5.1)

Age assurance remains mandatory before any dating interaction. Methods become configurable per jurisdiction rather than fixed.

- The 18+ floor applies in both countries with no jurisdictional variation.
- A user's jurisdiction is resolved server-side to state or province granularity before any interaction, and is never self-asserted. Sub-national granularity is required because biometric law, age-verification statutes and drinking age are all sub-national.
- Resolution signals in precedence order: store or billing region; coarse device geolocation captured at verification; IP geolocation as corroboration only; user-declared region, never sufficient alone.
- All signals are recorded. Where signals conflict, the strictest applicable policy among the candidate jurisdictions applies and the account is flagged for review.
- A strong-signal change triggers re-resolution. If the new jurisdiction requires an assurance method the user has not satisfied, dating interactions are suspended until they do; existing connections, chat history and data-rights access are preserved.
- Permitted methods and the escalation threshold are per-jurisdiction configuration, not branching code.
- Where a biometric method is used, jurisdiction-valid written consent is obtained before capture, a retention and destruction schedule is published and enforced, and the data is never sold or profited from.
- At least one non-biometric assurance method must be configured and operable. It serves jurisdictions where biometric risk is unacceptable and is the accessibility fallback.
- Biometric privacy requirements are evaluated before any facial verification method is selected, not after.
- Raw government identity documents are not retained by default; only the assurance outcome and a provider reference are stored.

### A4. Cross-border and cross-jurisdiction matching (amends 5.3, 5.4)

Distance-based eligibility ignores the national border. Vancouver-Bellingham, Windsor-Detroit, Toronto-Buffalo and Montreal-Plattsburgh pairs are first-class, provided both jurisdictions are in public release state.

Two classes of rule resolve differently for a pair spanning jurisdictions.

| Class | Resolution | Examples |
|---|---|---|
| Per-user | Each user governed by their own jurisdiction | Assurance method, biometric consent and retention, data-rights regime, privacy notice, required locale, currency |
| Per-pair | The stricter of the two applies to the shared surface | Content intensity ceiling, permitted date types, drinking-age gating, jurisdiction-specific content restrictions |

The per-pair rule mirrors the existing consent model in 5.9. Jurisdiction ceiling and consent ceiling compose: effective level = min(ceiling of A's jurisdiction, ceiling of B's jurisdiction, mutually accepted level).

### A5. Date planning and booking (amends 5.12)

- Alcohol-oriented date types and venue suggestions are gated on the legal drinking age of the venue's jurisdiction, applied to both users on the plan rather than only the proposer. The drinking age is 21 in every US state, and 18 in Alberta, Manitoba and Quebec against 19 in the rest of Canada, so the 18+ product floor does not by itself make these date types lawful.
- Before a cross-border plan is confirmed, both users see a clear notice that the venue is in another country and that crossing requires valid travel documents and a border crossing.
- The product states the travel requirement and gives no advice on eligibility, admissibility or document validity, and must not imply that either user is able to cross.
- Venue prices display in the venue's local currency. No in-app currency conversion.
- Calendar entries, reminders, directions and check-ins resolve in each user's own timezone and locale.
- Crisis lines, support resources and law-enforcement escalation routing are per-jurisdiction configuration. 911 serves both countries, so the immediate emergency surface needs no branching.
- Moderation of a cross-border report applies the stricter standard of the two jurisdictions.

### A6. Premium and entitlements (amends 5.15)

- Subscription products are priced and billed in CAD and USD, store-native, with tax and banking configured for both storefronts.
- Core safety and reporting features remain unpaywalled in every jurisdiction.

### A7. Notifications (amends 5.14)

- All scheduled notifications - turn ready, date reminders, safety check-ins - resolve in the recipient's local timezone with quiet hours honoured, across six or more timezones per country.
- Notification copy is localized to the recipient's locale, not the sender's.

### A8. Core business rules (amends section 7)

The following are added to the existing rules, which otherwise stand.

- No user interaction of any kind occurs before the user's jurisdiction is resolved.
- No registration is accepted in a jurisdiction that is not in public release state.
- No biometric capture occurs without jurisdiction-valid consent recorded before capture.
- Biometric artefacts are destroyed on the published schedule, and destruction is auditable.
- Effective intensity level never exceeds the minimum of both jurisdictions' ceilings and the mutually accepted level.
- No alcohol-oriented date type is offered where either user is below the drinking age of the venue's jurisdiction.
- No prompt version is served unless every required locale for that session has a reviewed translation at that version.
- No cross-jurisdiction pairing is created unless both jurisdictions are in public state, or both in the same closed_beta cohort.

### A9. Analytics (amends section 8)

- New events: jurisdiction_resolved, assurance_method_selected, assurance_escalated, locale_selected, cross_border_candidate_shown, cross_border_connection_created.
- Every funnel metric is reportable by jurisdiction and by locale from M6 onward. Without this, a healthy aggregate can conceal a broken French funnel or a jurisdiction where verification is failing.
- New guardrails: age-assurance completion rate by jurisdiction and method; French-versus-English funnel delta at each step.
- North-star metric: Weekly Connected Pairs - distinct pairs who completed a game and both chose Keep Talking within a rolling seven-day window.

### A10. MVP acceptance criteria (amends section 9)

Added to the existing criteria.

- A user in a public jurisdiction completes onboarding using the assurance method configured for that jurisdiction, and a user in a non-public jurisdiction is correctly blocked and offered the waitlist.
- The full onboarding, game, connection and date-planning path completes in fr-CA with no untranslated string, truncation or layout break.
- A two-user session with mismatched locales serves both players the same prompt version, each in their own language, and scores correctly.
- A cross-border pair matches, plays, connects, and receives the cross-border notice before confirming a date plan.
- A user moving between jurisdictions is re-resolved, and is suspended from dating interactions if the new jurisdiction's assurance requirement is unmet.
- Biometric consent is recorded before capture and the destruction schedule executes verifiably.
- An alcohol-oriented date type is correctly withheld from an 18-to-20-year-old pair proposing a US venue.

### A11. Open decisions (amends section 10)

Closed by the revised M0: launch geography; dating-preference taxonomy; language scope. Still open, with owning milestones recorded in M0 section 13: product name and brand (M2); age-assurance provider and per-jurisdiction thresholds, which require the biometric evaluation first (M5); non-biometric method selection (M5); storage region posture (M5); calling provider (M8); venue and booking partners (M9); premium packaging and CAD/USD price points (M10); per-prompt moderation rubric in both languages (M4); first-wave jurisdiction list and order (M11).

## Amendment B - M1 resolutions (v2.2)

> Approved 2026-10-15 with M1. Resolves CR-007 C-1 to C-4 and records approved UX decision D-UX-02. Additive: nothing in v2.0 or Amendment A is withdrawn except where named.

### B1. Progressive onboarding (amends 5.1, 5.2, 5.3)

Age assurance is required before discoverability or any interaction with another user, but no longer before account creation or profile construction.

- Order: jurisdiction resolution, then account creation with declared date of birth, then profile construction, then age assurance, then discoverability.
- Jurisdiction resolution occurs BEFORE account creation. A user in a non-public jurisdiction reaches the waitlist without creating credentials, consistent with the rule that no account is created in a non-public jurisdiction.
- A declared date of birth under 18 ends registration at account creation, before any profile investment.
- An account that has not satisfied age assurance is UNVERIFIED. An unverified account may be created, may build and edit a profile, may upload photos, may set preferences and interests, may reach account settings, language, privacy and data-rights flows, legal text, support and account deletion, and may start or resume age assurance.
- An unverified account must NOT be discoverable, must not appear in any other user's discovery feed, and must not be able to like, pass, match, enter the Game Now availability pool, play a game with any user, send or receive messages, request or receive calls, or create or participate in a date plan.
- Any attempt to take a gated action from an unverified account presents a verification prompt rather than failing silently or appearing to succeed.
- Abandoned unverified accounts and their profile data are deleted on a defined schedule. The schedule is configuration derived from the multi-regime retention reconciliation and is NOT fixed in advance of it; no retention period is hardcoded in application code or product copy before that reconciliation is approved.
- The user is told that an unfinished account is removed after a period, with the period rendered from policy.

### B2. Intensity ceiling versus starting level (amends 5.9 and the section 4 workflow; resolves CR-007 C-1)

- The comfort level collected during onboarding is the user's MAXIMUM permitted escalation ceiling. It is never a starting level.
- Every new pairing starts at Icebreaker, without exception.
- The reachable ceiling for a session is the minimum of: user A's comfort ceiling, user B's comfort ceiling, user A's jurisdiction content ceiling, and user B's jurisdiction content ceiling.
- The effective level at any moment is the minimum of that reachable ceiling and the level both users have actually accepted. Raising it always requires a fresh bilateral approval; it is never raised automatically.
- A connected pair replaying a game carries forward the highest level they have mutually accepted, which is the one case where a session does not begin at Icebreaker. This applies only to an established connection, never to a new pairing.

### B3. Temporary match conversation (amends 5.4, 5.8, 5.11; resolves CR-007 C-2)

The greeting offered at match is retained and becomes an explicitly modelled conversation scope rather than an undefined message.

- Three distinct conversation scopes exist: TEMPORARY MATCH, scoped to a match before any connection; TEMPORARY GAME, scoped to a game session; and PERSISTENT, scoped to a connection.
- A temporary match conversation is created when a matched user sends a greeting. It is not a persistent conversation and must never be converted into one by any path other than the connection being established.
- The interface states that the conversation is temporary, and what would make it permanent.
- On connection, the pair gains a persistent conversation. Whether the temporary match conversation's history carries into it is a product decision recorded for M8; the default is that it does, since discarding a conversation the users can see would read as data loss.
- If no connection is established, the temporary match conversation is closed and retained or deleted under the retention policy for its scope. It is not kept indefinitely, and its closure is not represented to either user as the other party having ended something.
- A temporary match conversation does not unlock calls, date planning or any other connection capability. The capability boundary remains at mutual connection.

### B4. Date options and voting (amends 5.12; resolves CR-007 C-3)

A date plan supports multiple proposed options with per-user votes, rather than a single venue reference per proposal.

- A date plan holds one or more DATE OPTIONS. Each option carries its own venue or activity, date and time, and notes.
- Each user may record one vote per option. Votes are visible to both users: this is a coordination mechanism, not a private consent decision, and is deliberately unlike the escalation and Keep Talking decisions.
- An option becomes the SELECTED OPTION when both users have voted for it. A plan is Confirmed only when a selected option exists.
- Either user may add an option at any time before confirmation. Adding an option does not invalidate existing votes on other options.
- Changing an option's venue or time creates a new option rather than mutating the existing one, and invalidates only the votes on the option it replaces.
- A single-option plan remains valid and is the common case: the model must not force a user to propose alternatives.
- Drinking-age gating and the cross-border notice apply per option, evaluated against that option's venue jurisdiction.

### B5. Game Now with no available player (amends 5.5; resolves CR-007 C-4)

- Where no eligible player is available, the product presents a first-class surface whose purpose is to offer turn-based play, not an error or an empty state.
- This is an expected outcome rather than an exception: nationwide availability means low local density is normal, particularly before a jurisdiction's user base builds.
- The searching state must not simulate activity. No fabricated nearby counts, no indefinite indicator without an exit.
- Availability in the pool is an explicit user action with automatic expiry after an idle period, not an implicit consequence of having the application open.
- Turn-based play is presented as an equivalent mode rather than a lesser alternative, and receives equal prominence in the interface.

### B6. Drinking-age pre-filter (amends 5.12)

- Alcohol-oriented date types are shown disabled, with an inline reason, where either user is below the drinking age of either user's home jurisdiction.
- The authoritative check remains against the chosen option's venue jurisdiction, applied to both users.
- Venues in a jurisdiction stricter than both home jurisdictions are omitted from suggestions rather than failing after selection.
- The pre-filter is conservative by construction: it can only withhold an option that would have been refused, or one a more permissive venue jurisdiction would have allowed. It can never permit an unlawful suggestion.

## Amendment C - M3 revisions (v2.3)

> Approved 2026-10-15 at M3 review. Adds a binding requirement on chemistry scoring presentation, plus three surface revisions. Additive: nothing earlier is withdrawn except where named.

### C1. Chemistry scoring must not fabricate precision (amends 5.10)

BINDING PRODUCT AND TECHNICAL REQUIREMENT. This governs every surface that presents a chemistry result, and the engine that produces one.

- No numerical chemistry dimension may be displayed unless it is produced by a DOCUMENTED scoring rule operating on a sufficient number of relevant responses. Both conditions are required: a documented rule, and sufficient relevant evidence.
- Each dimension declares, in the scoring specification, the minimum number of relevant responses it requires and the rule that converts those responses into its value. A dimension with no such specification is not displayed at all.
- Relevance is per dimension. A round that produces no evidence for a dimension does not count toward that dimension's minimum, however many rounds the session ran.
- Where evidence is insufficient, the dimension renders an explicit UNAVAILABLE state - for example 'Not enough yet' - and states that nothing has been measured. It is never hidden silently, never shown at zero, and never interpolated, defaulted or estimated.
- Where evidence is sufficient for a judgement but not for a precise number, the dimension renders a QUALITATIVE band from a documented, ordered set of bands rather than a numeral.
- Any displayed value states its basis in the interface - the count of relevant responses behind it. A value whose basis cannot be stated is not displayed.
- The session-level result follows the same rule. Where the session-level minimum is unmet, it renders qualitatively or as unavailable rather than as a numeral.
- Presentation must not imply measurement precision the evidence does not support. Two-digit integers, percentages and decimal values derived from a handful of binary choices are prohibited for exactly this reason.
- The existing requirement stands: chemistry results are entertainment and product signals, not scientific claims, and must be labelled as such.
- Progression copy must be truthful about what would improve the result - naming the dimensions that lack evidence rather than implying that more play raises a score.

### C2. Date option presentation (amends 5.12 and B4)

- Date options are presented as an editorial list, not as a stack of equally weighted bordered containers. Structure comes from photography, whitespace, typography and separators.
- The selected or mutually voted option may receive stronger emphasis, including a larger media treatment. Every other proposal is a ruled row with an inset thumbnail and no container of its own.
- Unselected options remain visible and remain votable; emphasis never removes them.
- Per-user votes stay visible to both users on every option (Amendment B, B4).

### C3. Persistent chat context (amends 5.11)

- A persistent conversation preserves and displays its originating context: the game the pair played to reach connection, and the intensity level carried forward.
- The thread opens with a quiet, non-interactive context line naming that game and the date the connection was made.
- Restrained contextual actions are offered adjacent to the composer - at minimum Play Again and Plan a Date - as quiet controls, not accented or promotional ones.
- Chat is NOT a game surface. It carries no stage, no light pool, no game material, no score and no game chrome. The contextual actions are entry points to other surfaces, nothing more.
- Messaging itself stays conventional and quiet enough to be usable for long sessions.

### C4. Product copy must not hardcode catalogue size (amends 6)

- Consumer-facing copy must not state the number of games in the catalogue. Wording is future-proof - for example 'Games built for two' rather than 'Five games'.
- This applies to onboarding, store listings, marketing copy and notifications, in every locale.
- The catalogue size remains a scope fact in the specifications; it is not a product claim in the interface.

## Amendment D - M4 resolutions (v2.4)

> Approved 2026-10-15 at M4 review. Defines the prompt catalogue as locale-independent versioned source records with localized renderings, and settles the chemistry band neutrality and provisional-threshold requirements.

### D1. Prompt catalogue structure (amends 5.7 and A2.1)

The prompt catalogue is a set of LOCALE-INDEPENDENT, VERSIONED SOURCE RECORDS with localized renderings. Independent English and French prompt libraries are prohibited.

- A prompt source record carries no text. It carries identity, version, game type, intensity level, option structure, dimension relevance, safety classification and status.
- Option slots are locale-independent and carry a stable option key. Scoring and answer comparison use the option key, never a rendered string.
- Each locale has its own rendering of a specific source version, with its own review state. A rendering belongs to one source version; it is never shared across versions.
- Dimension relevance is tagged ONCE on the source. A dimension absent from a source's relevance set contributes zero evidence for that prompt.
- Safety classification is assigned ONCE on the source, and EVERY rendering is cleared against that classification independently. Register and connotation differ between languages: a prompt that is playful in one language may read as crude in another. A rendering that lands harder than its class is rewritten, never reclassified.
- A source version is servable to a session only when it is approved and not superseded, its safety class permits the session's intensity level, both users' jurisdiction ceilings permit that level, and a reviewed rendering exists at that source version for every required locale of both participants, including every option slot.
- Servability is checked at round construction, not at render time.
- Character budgets are enforced per game and per locale at authoring time. A rendering exceeding its budget cannot reach reviewed status.
- A machine-drafted rendering can never reach reviewed status without a human reviewer.
- A meaning-changing edit to a rendering returns that rendering to review and makes the prompt unservable in that locale until re-reviewed. A meaning-changing edit to the source concept, to its safety classification or to its relevance creates a new source version, and all renderings must be re-reviewed at that version. A typographical fix changes neither.
- A source may be retired but never deleted. Retiring hides it from serving and preserves answered history.
- Stored answers reference the source identity and source version, so an answer remains interpretable after the catalogue moves on.
- A source with no reviewed rendering in a given locale remains servable to sessions that do not require that locale. This lets the catalogue grow without blocking play, and makes readiness per locale a measurable count.

### D2. Chemistry presentation - band neutrality and provisional thresholds (amends 5.10 and C1)

- Qualitative bands must be NEUTRAL. A band describing low alignment is phrased as a difference, not a deficit - for example 'Different takes' rather than wording that implies having little in common is a poor outcome. No band is styled as an error, and the danger colour is never used for a band.
- This follows the non-punitive mismatch philosophy already required for reveals: disagreement is content, not failure, and the chemistry surface must not contradict the reveal surface.
- ALL evidence thresholds and numeric eligibility thresholds are EXPLICITLY PROVISIONAL pending closed-beta validation. They are recorded as configuration, reviewed against observed data, and are not product commitments.
- No session-level numeric chemistry score ships at MVP unless a separately documented and validated session rule is approved. Absent such a rule, the session result renders qualitatively or as unavailable.
- The fail-safe stands unchanged: no documented rule and sufficient relevant evidence means no displayed result. Never zero, never inferred, never interpolated, never fabricated.
