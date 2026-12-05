# Twinnin — counsel engagement package (M11-B) — FINAL FOR HANDOFF (2026-11-20)

**For:** the product owner's initial outreach to privacy counsel / a privacy consultancy. **Prepared by
engineering; no one is appointed Privacy Officer or Legal Contact by this document.** It states facts and
asks questions; it proposes no retention period and claims no legal conclusion. CR-054's category names are
an internal vocabulary, **not** a legal finding.

## 1. What we are asking counsel to do

1. **C16 — retention**: a period, legal basis and trigger for each data category (§4 register R-1…R-28), per
   first-wave jurisdiction (each Canadian province/territory and US state in the first wave).
2. **Erasure exceptions**: what must, may or must not be kept when a person deletes their account (E-1…E-6).
3. **Shared records**: what happens to the other person's copy (S-1…S-3).
4. **Data rights**: access, portability, correction, deletion — per regime, with deadlines and identity
   verification (D-1…D-4).
5. **Québec Law 25**: the privacy-impact assessment, the privacy officer's role, consent wording for sensitive
   categories, breach notification (Q-1…Q-5).
6. **Processors**: review of the cross-border register and the DPAs/terms we still need (P-1…P-6).

**Deliverable we need back** — for each answer, in a form we load as versioned policy data (never code):
`category · jurisdiction · period · legal basis · trigger · on account deletion (delete / retain /
pseudonymise) · on expiry (delete / pseudonymise / review)`, with a decision reference we record.

## 2. Materials enclosed

`M11B-Counsel-Fact-Pack.md` (the facts) · `M5/M5-C17-Register.md` (cross-border register X1–X17) ·
`M11B-Export-Design.md` (how an access/export request would be handled) · the inventory of every personal
table (`privacy.table_inventory`, exportable as a sheet on request) · CR-054 (category names).

## 3. How our systems behave until counsel answers

No retention period exists; every deletion and retention job **refuses** to run (tested). Account deletion is
a lifecycle — request, plan, execute — that refuses while any category lacks an approved disposition, while a
legal hold applies, if it would destroy a retained category, if append-only evidence holds the person's
rows, or while photos remain in storage. The audit ledger is never edited. Nothing runs against a real
person: no real-user environment exists.

## 4. Decision register (final, 2026-11-19)

Owner for every row: **to be appointed** (Privacy Officer / Legal Contact unassigned). Status: **OPEN**. Each
answer is loaded as versioned policy data with its decision reference; until then the system refuses.

### 4.1 Retention — one row per CR-054 category (28)

For each row counsel is asked, **per first-wave jurisdiction**: the period, its legal basis, what starts the
clock, what happens on **account deletion** (delete / retain / pseudonymise) and on **expiry**
(delete / pseudonymise / review). Rows generated from the live inventory (`privacy.table_inventory`).

| ID | Category | What it holds (tables · subject · on account deletion today) | Notes |
|---|---|---|---|
| **R-1** | `abandoned_unverified_account` | the abandoned-account lifecycle | a lifecycle, not a table: unverified accounts never completed; job refuses today |
| **R-2** | `account` | the account record — privacy.deletion_requests, privacy.identity_verifications, privacy.legal_holds, users · user · deleted_row/not_linked |  |
| **R-3** | `age_eligibility` | append-only eligibility evidence — age_eligibility_evidence · user · refused_append_only | append-only; REFUSES account deletion today (E-3) |
| **R-4** | `assurance_artefact` | provider-side artefacts (never in the app DB, rule 46) | provider-side only (rule 46); none in the app database |
| **R-5** | `assurance_consent` | assurance consent records — assurance_consents · user · cascade |  |
| **R-6** | `assurance_result` | assurance attempts and minimum outcomes — assurance_attempts, assurance_results · user · cascade |  |
| **R-7** | `audit_event` | the append-only audit ledger — audit.events · user · not_linked | append-only ledger; never touched by deletion (E-1) |
| **R-8** | `call_metadata` | call lifecycle metadata — calls · shared · cascade |  |
| **R-9** | `connection` | connections — connections · shared · cascade | shared; cascades today (S-3) |
| **R-10** | `date_planning` | date plans, options, votes, acknowledgements, bookings — date_bookings, date_option_acknowledgements, date_plan_option_votes, date_plan_options, date_plans · shared · cascade | shared; attribution cleared on deletion (0089), plan cascades via the connection (S-3) |
| **R-11** | `date_safety` | check-ins and private date feedback — date_checkins, date_feedback · third_party/user · cascade | includes a third party's details on check-ins |
| **R-12** | `discovery_activity` | likes and passes — discovery_decisions · shared · cascade |  |
| **R-13** | `entitlement` | entitlement grants — entitlement_grants · user · cascade |  |
| **R-14** | `game_answers` | game answers — game_answers · shared · cascade | shared, intimate; cascades today (S-2) |
| **R-15** | `location_cell` | coarse discovery cell — user_location_cells · user · cascade |  |
| **R-16** | `match_and_game` | matches, invitations, sessions, rounds, Keep Talking — game_invitations, game_rounds, game_sessions, keep_talking_decisions, matches · shared · cascade | shared; cascades today (S-2) |
| **R-17** | `messages` | conversations, participants, messages — conversation_participants, conversations, messages · shared · cascade/not_linked | shared; cascades today — refused unless disposition = delete (S-1) |
| **R-18** | `notification_delivery` | notifications, device tokens, preferences — device_tokens, notification_preferences, notifications · user · cascade |  |
| **R-19** | `operational` | operational records such as throttling windows — rate_counters · user · cascade |  |
| **R-20** | `operational_logs` | platform operational logs (ids only, rule 50) | platform logs (X1/X2), ids only (rule 50); platform retention applies |
| **R-21** | `operator_account` | internal staff accounts — operators · operator · not_linked | internal staff accounts |
| **R-22** | `operator_reference` | staff ids on approved configuration — chemistry_rules, notification_templates, policy.drinking_age, policy.flags, policy.safety_resources, policy.versions, prompt_option_renderings, prompt_renderings, prompt_sources · operator · not_linked | staff ids on approved configuration |
| **R-23** | `platform_age_signal` | platform age-range assertion (rule 66) — platform_age_signals · user · cascade | Google Play limits storage of age data (E-4); 0 values stored on DEV |
| **R-24** | `profile` | profile, preferences, interests — profile_interests, profile_preferences, profiles · user · cascade |  |
| **R-25** | `profile_media` | profile photos and their review state — privacy.storage_cleanup_tasks, profile_media · user · cascade/not_linked | photo bytes in Storage — removed only by explicit cleanup tasks (0092) |
| **R-26** | `safety_case` | reports, reviews, additions, blocks, restrictions — account_restrictions, report_reviews, user_blocks, user_report_additions, user_reports · shared/user · cascade | cascades on deletion today — refused unless disposition = delete (E-2) |
| **R-27** | `support_case` | Help & support requests and threads — support_cases, support_messages · user · cascade |  |
| **R-28** | `trusted_contact` | a third party's contact details — trusted_contacts · third_party · cascade | third party's details; purged at purpose end (E-5) |

### 4.2 Erasure exceptions, shared records, rights, processors, Québec

| ID | Decision needed | Options / notes | Blocks today |
|---|---|---|---|
| **E-1** | Audit ledger vs erasure | erase ids / pseudonymise / keep under a basis and period — **not assumed exempt** | Any audit disposition other than retain |
| **E-2** | Safety reports and blocks about a deleted person | keep (how long) / delete; must a block survive re-registration? | Deletion of anyone with safety records |
| **E-3** | Age-eligibility evidence (append-only) | keep as proof / erasable on request | Deletion of every eligible account |
| **E-4** | Platform age signals | keep nothing / availability only / value for a period — provider terms first | `platform_age_signal` disposition |
| **E-5** | Trusted-contact details (third party) | delete at purpose end (current) — anything owed to the contact? | `trusted_contact` disposition |
| **E-6** | Legal holds | who may place and release; what triggers one | Hold procedure (mechanism built) |
| **S-1** | Messages when one person deletes | keep the other person's received copy / delete both / pseudonymise the sender | `messages` |
| **S-2** | Shared games and answers | keep the other player's own answers / delete the session | `match_and_game`, `game_answers` |
| **S-3** | Shared date plans and connections | keep for the other person / delete | `date_planning`, `connection` |
| **D-1** | Identity verification for an operator-executed request | method and evidence to record (recorded as given today — no method is chosen) | Operator entry (switch off) |
| **D-2** | Export contents | **Built default (counsel to confirm or change):** the person's OWN rows only — messages they sent, their own answers, likes, Keep Talking decision, reports they made; never the other participant's messages or answers, likes or reports ABOUT them, counterpart ids, secrets, operator content or a third party's contact details; the audit ledger excluded pending E-1. Each exclusion is named in the export itself | Export delivery |
| **D-3** | Response deadlines per regime | PIPEDA / Law 25 / US state laws | Support targets (72 h provisional) |
| **D-4** | Export lifetimes | how long a built export is kept (`object_ttl`) and how long a delivery link lives (`link_ttl`) — both **NULL**, so nothing can be built or delivered; format built: machine-readable JSON (`twinnin-export-v1`) | Export build and delivery |
| **D-5** | Who may request deletions | **DECIDED (product owner): Safety Lead only** — enforced in the database (no other role can be granted it); **not granted** until privacy/legal authorization | Grant + switch |
| **D-6** | Who may request exports and issue export links | **DECIDED (product owner): Safety Lead only**, as two SEPARATE permissions (`request_export`, `issue_export_link`) — enforced in the database; **not granted** until authorized | Grants + switches |
| **P-7** | The private `data-exports` bucket | not created on DEV; created as part of turning export on (private, never public, objects removed at expiry) | Export build |
| **P-1** | Turning on Storage cleanup | the step is built (explicit, audited tasks; failures block completion) and **off** | Deletion of anyone with photos |
| **P-2** | FCM, LiveKit provider-side records | what each retains; how to request deletion | Production readiness |
| **P-3** | Platform logs and backups | log retention (X1/X2); backup window vs erasure (rule 52) | Production readiness |
| **P-4** | DPAs / written terms | Supabase (open M5 criterion), Google (FCM, Maps), LiveKit | Production; C17 |
| **P-5** | Twilio / SendGrid (candidates) | only if selected — terms before integration | Trusted-contact delivery |
| **P-6** | CR-053 placement | function execution outside `ca-central-1` (refused) — PIA treatment | Q-1 |
| **Q-1** | Law 25 PIA | scope: every C17 transfer | Québec release; CR-049 |
| **Q-2** | Privacy officer | a named individual (not appointed) | All sign-offs |
| **Q-3** | Consent wording | sensitive categories (preferences, intimate answers, location) | Québec release |
| **Q-4** | Breach notification | process and owner | Beta (CR-049) |
| **Q-5** | HMAC re-registration control | only after R and Q-1 approve it (CR-047) | Not built |

### 4.3 How a decision clears a block

A disposition row per category and jurisdiction (with `decision_ref`) lets the deletion plan pass that
category; a period plus a retention target lets the retention job run (dry run first); a switch turns on only
with a recorded decision. Each step is audited. Nothing is enabled by this document.
