# Twinnin — Project Governance

> **Working name: Twinnin** (CR-022, 2026-10-31; previously "Narrate"). It is an **internal
> wordmark only** — final logo, splash branding and store assets stay blocked pending
> **CIPO + USPTO trademark clearance** (D-M2-37). The frozen M0–M4 baselines still say
> "Narrate" and are **not** edited: a frozen baseline records what was approved at the time.

**Read this before any other action in this repository.**

## Controlling documents

| Document | Authority | Use |
|---|---|---|
| `Milestones/MILESTONE-TRACKER.md` | **Sequence** | What to build next. Names the active milestone. Governs where it and the .docx disagree. |
| `Docs/Dating_Chemistry_App_Design_Milestones_v2.4.docx` | **Sequence (source)** | Milestone definitions and exit gates. M1/M2 order (CR-008); M7 exit gate (CR-018); **M5/M11/M12 criteria (CR-025, CR-027)**. |
| `Docs/Dating_Chemistry_App_FDD_v2.6.docx` | **Requirements** | What the app must do. Amendments A-G. Reference while designing/building each feature. |
| `Docs/Dating_Chemistry_App_TDD_v2.7.docx` | **Architecture** | How to build it. Amendments A-G. Reference when implementing. |
| `Milestones/M0-Product-Scope-Lock.md` | **Scope** | Frozen MVP scope, jurisdiction strategy, localization, taxonomy. |
| `Milestones/M1/` | **UX** | APPROVED, frozen. IA, navigation, screens, states, journeys. `M1-Screen-Classification.md` is what M3 plans from. |
| `Milestones/M2/` | **Visual** | APPROVED, frozen. Brand, tokens, motion, game visual language, anti-patterns. |
| `Milestones/M3/` | **Screens** | APPROVED, frozen. Surface classes, Rule 1 and Rule 2, hi-fi screen decisions. |
| `Milestones/M4/` | **Games** | APPROVED, frozen. 16 aspects x 5 renderers, chemistry rule framework, prompt catalogue model, D-M4-01 to -20. |
| `Implementation/` | **THE CODE** | M5 implementation. 9 migrations, domain layer, CI gates, SQL + unit tests. |
| `Milestones/M5/M5-Exit-Report.md` | **ACTIVE** | The M5 exit report: 12 criteria, 15 deliverables, the three defects found and fixed. Implementation approved; **M5 still open.** |
| `Milestones/M5/M5-Hosted-Verification-Plan.md` | Executed | The eight post-provisioning verification items. |
| `Milestones/M5/M5-Hosted-Verification-Record.md` | **Evidence** | 8/8 items, 35 hosted checks. Read before assuming platform behaviour. |
| `Milestones/M8/M8A-Checkpoint.md` | **ACTIVE** | M8-A as built: connection, block, report, the call-eligibility boundary, the evidence, and what is deliberately not done. |
| `Milestones/M8/M8D-Provider-Decision.md` | **DECIDED (rev 2)** | The calling provider comparison. **Rev 1's Twilio EOL claim was WRONG — Twilio reversed it 2024-10-21 and Video is active; Twilio is restored to the comparison.** Separates **media residency** (LiveKit can pin to Canada) from **metadata/project-data residency** (US or EU only — never claim all LiveKit data is in Canada). Recommended **LiveKit**, fallback **Daily** — **SELECTED 2026-11-15**. The ten contractual questions are still OPEN and none may be reported as answered without written vendor evidence. **Still no account, no Scale tier and no region pinning**; what was built is in `M8D-Checkpoint.md`. |
| `Milestones/M9/M9D-Checkpoint.md` | **APPROVED, FROZEN — M9 COMPLETE** | M9-D: per-jurisdiction safety resources (M0 C10) as versioned policy data, offline; trusted-contact one-time confirmation, fail-closed. The M9 exit gate rerun. |
| `Milestones/M11/M11E-Checkpoint.md` | **ENGINEERING COMPLETE; M11-E OPEN** | M11-E: release guards (CR-044), the kill-switch drill and CR-055, the beta spec/runbooks, the provider matrix, CR-049's nine preconditions as they stand. |
| `Milestones/M11/M11F-Remaining-Scope-Check.md` | **RUN — see M11F-Checkpoint §11** | M11-F carried and new security/QA items; the §4 DEV items were run 2026-11-20. |
| `Milestones/M11/M11-Legal-Privacy-Readiness-Checklist.md` | **PREPARED** | Every open legal/privacy item sorted: official sources to gather, business decisions, legal/privacy review, provider agreements. Records no approval. |
| `Milestones/Monetization-Design-DRAFT.md` | **DRAFT — design only** | Approved direction (one monthly subscription + optional Profile Boosts) and a proposed architecture on M10-A. Nothing built; prices unapproved; pricing gate not opened. |
| `Milestones/M11/M11E-Scope-Check.md` | **APPROVED** | M11-E: CR-049's nine preconditions and every production integration as measured; what engineering can do without provisioning; what only owners decide. |
| `Milestones/M11/M11C-Checkpoint.md` | **ENGINEERING COMPLETE (C-E1–C-E4 FROZEN); M11-C OPEN** |
| `Milestones/M11/M11-Counsel-Handoff.md` | **READY — NOT SENT; counsel NOT engaged** | M11-B + M11-C: enclosures and every open decision sorted by owner (counsel, privacy leadership, Trust & Safety, product owner). | M11-C engineering: readiness report, gate integrity, verification workflows, provenance; fact sheets for counsel. |
| `Milestones/M11/M11C-Scope-Check.md` | **APPROVED** | M11-C: the ten release gates for the ON/QC candidates as measured, what engineering can do without legal values, and what only counsel and named owners can decide. |
| `Milestones/M11/M11B-Checkpoint.md` | **ENGINEERING COMPLETE (phases 1–4 FROZEN); M11-B OPEN** | M11-B phase 1: the inventory as data (`privacy` schema, suite 420), the deletion blockers removed and those deliberately kept, register X15–X17, counsel pack, export design. |
| `Milestones/M11/M11B-Scope-Check.md` | **APPROVED** | M11-B: the personal-data inventory as measured, what deletion and data rights lack, the engineering that can proceed now vs the decisions only named legal/privacy owners can make. No retention period is ever assumed. |
| `Milestones/M11/M11D-Checkpoint.md` | **PASS / FROZEN (2026-11-19) — §11** | M11-D: the fr-CA review inventory, ledger and gates; bilingual layout QA; what only a named reviewer can close. |
| `Milestones/M11/M11G-Checkpoint.md` | **§1–§10 APPROVED; §11 ACCEPTED (2026-11-25)** |
| `Milestones/M11/M11H-Checkpoint.md` | **ACTIVE — functional completion; checkpoints 1–3 PASS; final DEV-readiness (§9) and real FCM 33/33 on the emulator (§10) AT REVIEW (2026-11-26). ALL 151 M11-H fr-CA strings are FINAL (product-owner editorial) and their review is FROZEN — a new approval cycle only for genuinely new text** | Priority change: finish the app in DEV. Gap inventory in `M11H-Functional-Gap-Inventory.md`. | M11-G as built on DEV: CR-057 invitations, CR-058 `closed_beta` gates, the beta feature set as measured, onboarding and exit criteria for approval. |
| `Milestones/M11/M11G-Scope-Check.md` | **APPROVED (2026-11-24) — controlled preparation only** | M11-G closed beta: dependencies as measured (CR-049 P1–P9, 0/10 gates for ON and QC, providers, iOS), engineering gaps G-E1–G-E6 (invite-only is NOT enforced; `closed_beta` needs no evidence), proposed sequence G-0–G-6, exit-criteria categories with NO invented thresholds. Nothing built or created. |
| `Milestones/M11/M11F-Checkpoint.md` | **ENGINEERING PASS / FROZEN (2026-11-24, §13); beta-readiness items OPEN** | M11-F: first checkpoint PASS / FROZEN (game-suite isolation, CR-050, SF-09 on refusal, admin browser check); §4 the security checkpoint and the controlled venue run. |
| `Milestones/M11/M11F-Load-Latency.md` | **ACTIVE — at approval** | First DEV load + latency measurement: stages, p50/p95/p99, the Postgres-connection bottleneck, rate limits under load, modeled (not measured) US latency, options. |
| `Milestones/M11/M11F-Security-Plan.md` | **ACTIVE — §7 at approval** | Risk-based security plan: automated tier vs independent pen test (assessor selection begun, §6); findings F1–F5 and their remediation (CR-051 + hardening, §7). |
| `Milestones/M11/M11A-Checkpoint.md` | **APPROVED, FROZEN** | M11-A as built: CR-047 account restriction beside eligibility, the matrix as policy data, behaviour A, SF-09, independent appeals, reporter acknowledgement. |
| `Milestones/M11/CR-049-Beta-Environment-DRAFT.md` | **DRAFT — not approved, not activated** | The closed-beta environment: preconditions P1–P9, isolation, Canadian hosting, access, retention, incident response, rollback. Authorizes nothing. |
| `Milestones/M11/M11-Scope-Check.md` | **APPROVED** | M11 sub-phases A–G with the mandatory safety, privacy and operational gates first; the rule-3 beta-environment CR; decisions needed. Nothing implemented. |
| `Milestones/M10/M10-Exit-Report.md` | **APPROVED, FROZEN — M10 COMPLETE (DEV scope)** | The M10 exit gate as run: criteria, results, what was not rerun and why, and the exact status of CR-047 (approved, not implemented) and the pricing/packaging gate (not opened). |
| `Milestones/M10/M10D-Checkpoint.md` | **APPROVED, FROZEN** | M10-D as built: support cases as a validated state machine, safety-lead escalation, privacy-safe diagnostics, no search, help never gated, consumer AC-13. Runbooks in `M10D-Support-Runbooks.md`. Also 0079 and the harness isolation fix. |
| `Milestones/M10/M10C-Checkpoint.md` | **APPROVED, FROZEN** | M10-C as built: a metric catalogue, core-flow metrics derived from authoritative state, small-cell suppression (closed ISO-week cells, no totals — 0079), experiment flags as versioned policy data that can never touch a protected area, assignment stored nowhere. No vendor. |
| `Milestones/M10/M10B-Checkpoint.md` | **APPROVED, FROZEN** | M10-B as built: operators separate from consumers, role permissions checked server-side on every call, audited report reads and decisions, the internal admin web tool. Enforcement is **CR-047** (a separate gate, never `is_interactive()`), raised and not implemented. |
| `Milestones/M10/M10A-Checkpoint.md` | **APPROVED, FROZEN** | M10-A as built: protected capabilities that can never be gated, an empty entitlement catalogue, a locked store source, a server-only resolver, audited grants. |
| `Milestones/M10/M10-Scope-Check.md` | **ACTIVE — M10 scope, approved** | Four parts; M10-A provider-independent entitlements first. Pricing/packaging/storefront is a separate gate. |
| `Milestones/M9/M9C-Checkpoint.md` | **APPROVED, FROZEN** | M9-C as built: date notifications, calendar and trusted-contact share (device hand-offs), the safety check-in (D-M9-03 B) and private, final feedback. Two spec conflicts resolved toward the safer rule; production contact delivery fails closed. |
| `Milestones/M8/M8D-Checkpoint.md` | **ACTIVE** | M8-D as built: the call lifecycle, server-minted short-lived tokens scoped to one room and one participant, per-call E2EE the provider never holds, the privacy defaults enforced by the GRANT rather than by client behaviour, and what is deliberately not done. **No LiveKit account, no Scale tier, no Canadian region pinning, no production calling** — development ran against a self-hosted server. **Media residency and metadata residency are never collapsed.** |
| `Milestones/M8/M8C-Checkpoint.md` | **ACTIVE** | M8-C as built: device-token lifecycle, quiet hours in the recipient's stored timezone, the payload that structurally cannot carry content, suppression re-checked at delivery, and **why no push actually sends** (C17 X5 open). |
| `Milestones/M8/M8B-Checkpoint.md` | **ACTIVE** | M8-B as built: the persistent conversation, the authoritative `can_send`, idempotent send, cursor history and resume, the branded mutual outcome bound to the server state, and what is deliberately not done. |
| `Milestones/M8/CR-042-UX-Amendment.md` | **BINDING** | The amended onboarding order (D-UX-02 / rule 14). M1/M3 baselines are unedited; this governs where they differ. |
| `Milestones/M5/CR-027-UX-Amendment.md` | **BINDING** | The nine amended screen families. M1/M3 baselines are unedited; this governs where they differ. |
| `Milestones/M5/CR-027-Impact-Analysis.md` | Reference | CR-027 analysis incl. Apple/Google platform requirements as at 2026-10-31. |
| `Milestones/M5/M5-Threat-Model.md` | **BINDING** | Seven product-specific threats and which controls are actually verified. |
| `Milestones/M5/M5-C17-Register.md` | **BINDING** | Cross-border register. A new subprocessor is an entry BEFORE it is a dependency. |
| `Milestones/M5/M5-Implementation-Progress.md` | Superseded | Interim record, kept for the audit trail. |
| `Milestones/M5/M5-Dev-Provisioning-Runbook.md` | **ACTIVE** | Dev provisioning. Authorized; needs the product owner's credentials. |
| `Milestones/M5/M5-Final-Architecture.md` | **ACTIVE — build from this** | The architecture after the six conflicts were resolved. Five binding rules, access paths, stores, platform settings, build order, exit criteria. |
| `Milestones/M5/M5-Gate-Resolution.md` | **ACTIVE** | Gate closure, the D-M5 register, and what must be approved before implementation starts. |
| `Milestones/M5/M5-Location-Data-Minimization.md` | **BINDING** | Per-purpose location precision and retention, and the threat model. **Blocks the first location migration.** |
| `Milestones/M5/M5-Canadian-Region-Verification.md` | **Evidence** | Eight capabilities verified. Read before assuming any platform behaviour. |
| `Milestones/M5/M5-Architecture-Decision-Gate.md` | Record | The gate as presented. **§13.5 superseded; §8 log-residency claim and §14 cost figure corrected.** |
| `Milestones/M6/M6-Exit-Delta-3.md` | **ACTIVE — the current M6 status** | **12/12 MET. M6 complete, at the approval gate.** The schema/access decision, the hosted two-user E2E, and the paired authorization controls. Read this first. |
| `Milestones/M6/M6-Exit-Delta-2.md` | Superseded in part | The 11/12 delta. CR-031 as implemented, the harness freeze, and the hosted blocker as it then stood. |
| `Milestones/M6/M6-Harness-Integrity.md` | **BINDING** | The verification harness's own integrity pass, **frozen**. Nine verification defects against six product defects. **Read §1 before trusting any harness result.** |
| `Milestones/M6/M6-Exit-Delta.md` | **Superseded in part** | The M6 final-exit delta. **10/12 met**; criterion 6 blocked on CR-030, criterion 8 **reopened** by CR-031, criterion 12 proven locally but **not hosted**. |
| `Milestones/M6/M6-Exit-Report.md` | **SUPERSEDED IN PART** | The first M6 exit report. Three criteria rows and all totals are superseded by the delta; kept unedited as the record of what was reported at the time. |
| `Milestones/M6/M6-D-M5-07-Density-Study.md` | **BINDING evidence** | D-M5-07. 35 measurements across seven densities. **3 km is confirmed and unchanged**; no resolution fixes rural; per-jurisdiction resolution is rejected on evidence. Recommends **CR-030**. |
| `Milestones/M6/M6-Android-Validation.md` | **Evidence** | Six device checks. 6 PASS · 1 FAIL · 1 RECORDED. **Touch targets fail at 44.2 dp against Android's 48 dp** (CR-031). Read §6 before trusting any device harness. |
| `Milestones/M6/M6-Onboarding-Measurement.md` | **BINDING** | Two measurements that are **not a before-and-after**. The 33 taps / 28 screens baseline is preserved; 5 screens / 4 taps covers the implemented eligibility segment only. |
| `Milestones/WORKSTREAM-Prompt-Catalogue.md` | **Content** | Active parallel workstream. Authoring pipeline, where AI may assist, quality gates, thresholds. |
| `Milestones/SCHEDULE-REFORECAST.md` | **Planning range only** | CR-006 closed. Remaining critical path 31-44 wk. **Never a commitment or a tracking baseline.** |

Use **FDD v2.6**, **TDD v2.7** and **Milestones v2.4**. Earlier versions are retained only as superseded baselines.
The `*-v2.4-Amendments.md` files in `Milestones/` are the same amendment text in Markdown.

Working model, per milestone, in order:

    Milestone -> FDD requirements -> TDD implementation -> Test -> Approve -> Next milestone

## Hard rules

1. **Never work ahead of the active milestone** (one recorded exception: **CR-028**, rule 69).
   The active milestone is named at the top of
   `Milestones/MILESTONE-TRACKER.md`. Work that belongs to a later milestone is out of scope
   even if it is trivial, adjacent, or already obvious. Say so and stop.

2. **Never change FDD or TDD architecture without approval.** If implementation reveals that a
   spec is wrong, incomplete, or infeasible: stop, write the proposed change to
   `Milestones/CHANGE-REQUESTS.md` (problem, proposed change, affected sections, milestone
   impact), and ask. Do not implement while it is unapproved.

3. **M5 implementation is AUTHORIZED** (gate approved 2026-10-15); **M6 engineering is
   authorized under CR-028** (see rule 69). Code lives in
   `Implementation/`. **Only the dev environment is authorized to exist** — `ca-central-1`,
   synthetic fixtures only, no real users, no production personal data, no biometric or
   document data, no production credentials, lowest/free tier, no PITR. Staging is created
   only when M5 integration testing requires it.
   **PRODUCTION PROVISIONING IS PROHIBITED. AGE-ASSURANCE VENDOR SELECTION IS PROHIBITED**
   pending the legal/provider gate (M0 C3). `TWINNIN_ASSURANCE_PROVIDER` may only be
   `stub`, and the stub throws if it is ever run in production.
   **M6 is COMPLETE, APPROVED and FROZEN (2026-10-31). M7 — Game Engine — is the ACTIVE milestone;
   its scope check is recorded in the tracker and must be acknowledged before implementation.**

4. **No generic components for game surfaces.** FDD 5.7 and 6: each of the five MVP games has a
   distinct renderer and interaction model. Never satisfy a game requirement with a shared
   question/answer screen, a generic card list, or bordered-box layout. If a game's visual design
   is not yet approved, the game is not ready to implement.

5. **A milestone is not complete without** its acceptance checklist passing, plus analytics
   instrumentation, error/empty/offline states, safety handling, and accessibility consideration
   for every surface it delivers (Milestones 6).

6. **Server-authoritative always.** Never trust a client for age, match status, game score,
   consent, booking confirmation, entitlement, jurisdiction, locale-gated content, release state
   or content ceiling (TDD 12, B1).

## Jurisdiction and localization rules

These come from M0 and apply from M1 onward.

7. **Jurisdictional difference is data, not code.** Age assurance, retention, content ceilings,
   drinking age, required locales and release state are rows in policy tables resolved at
   runtime. A conditional on country or state in application code is a defect (TDD B1, B2).

8. **One app, one backend.** One Flutter codebase for iOS and Android; one PostgreSQL/Supabase
   backend for both countries. No per-country deployments, no per-country codebases.

9. **Three locales ship: en-CA, en-US, fr-CA.** French is MVP and not deferrable. A surface is
   not complete until it is complete in every required locale. Never ship machine translation.
   Never machine-translate user-generated content. Design for 15-25% French text expansion.

10. **Prompt parity.** Prompts are locale-independent records with stable ids and versions.
    A prompt version is servable only when every required locale for the session's participants
    has a reviewed translation at that version. Scoring compares prompt ids, never rendered
    strings (FDD A2.1, TDD B3).

11. **Cross-border rules.** Per-user rules (assurance, consent, data rights, locale, currency)
    follow each user's own jurisdiction. Per-pair rules (content ceiling, date types, drinking
    age) take the **stricter** of the two. Effective intensity is
    `min(ceiling(A), ceiling(B), mutually accepted level)` (FDD A4).

12. **No biometric capture without jurisdiction-valid consent recorded first**, and never select
    a facial verification method before the biometric legal evaluation completes (M0 C3, CR-003).

13. **Canadian primary data region** (M0 C8, CR-004), subject to M5 platform capability
    verification. Single primary region, not multi-region. Never state or imply that Canadian
    storage removes a privacy assessment: Quebec Law 25's obligation attaches to transfer out of
    Quebec, not out of Canada (C8a). Cross-border processing and international subprocessors are
    documented independently of the primary region (C17).

## UX rules settled in M1

14. **Progressive onboarding** (D-UX-02, FDD B1; **ordering clause AMENDED by CR-042,
    2026-11-14** — `Milestones/M8/CR-042-UX-Amendment.md`). The approved order is
    **jurisdiction -> account -> DOB / age eligibility -> profile -> interests / photos /
    location -> discoverability**: jurisdiction resolves before account creation, the
    account is built before age eligibility, and **the profile is built after it**.
    Eligibility is required before discoverability or any interaction. The declared date of
    birth is authoritative in `app.users.declared_birth_date`; `app.profiles.birth_date` is
    a **derived display copy** that is never independently mutated. An unverified account is **inert and invisible**: no
    discoverability, likes, matching, Game Now, play, chat, calls or date plans. Enforce at the
    service boundary, never in the client. Abandoned unverified accounts are deleted on a
    **policy-driven** schedule — never hardcode a retention period.

15. **Comfort is a ceiling, never a starting level** (D-UX-08, FDD B2). Every new pairing starts
    at Icebreaker. `reachable_ceiling = min(both comforts, both jurisdiction ceilings)`. Only an
    established connection's replay may carry a level forward.

16. **Three conversation scopes**, immutable: `temporary_match`, `temporary_game`, `persistent`
    (FDD B3). A connection creates a new persistent conversation; it never mutates a temporary
    one. Calls and date planning check for a persistent conversation **and** an active connection.

17. **Date plans hold multiple options with per-user votes** (FDD B4). A plan confirms only when
    both users have voted for the same option. Never overload a single `venue_ref`.

18. **Four root tabs** — Discover, Play, Connections, You (D-UX-01). Dates live inside a
    Connection. Turn-based has equal prominence with Live (D-UX-05). One blocking-interstitial
    family with severity variants (D-UX-09).

19. **Approved onboarding baseline is 33 taps / 28 screens to first candidate.** Recorded for
    guardrail monitoring, not accepted as adequate. Do not add steps to onboarding without a
    change request, and do not cite structural validity as justification for the length.

20. **F1, F6 and F8 are applied; F2 and F5 are explicitly rejected.** Never fold trans visibility
    under gender identity (F2), and never remove the welcome screen that explains the game
    differentiator before signup (F5). **CR-069 (owner, 2026-12-02):** the Welcome screen stays, but its
    sub-headline — the one line naming games — is removed by owner decision; the screen no longer states the
    differentiator before signup.

## Visual rules settled in M2 (APPROVED, frozen)

21. **`ground.0` is exclusive to Class A Theatre** (D-M3-08, binding, resolved at M3 approval;
    **reaffirmed at the M6 checkpoint, CR-029**). **No exception, including navigation chrome
    and including a severity-3 blocking interstitial.** Class B navigation chrome — the
    dark-mode tab bar included — uses the appropriate Class B mode surface (`ground.2` with a
    hairline top edge). A chrome exception was proposed and **rejected**.
    `M2-Surface-Language.md` §5 gives severity 3 `ground.0`; **that cell is stale and M3
    controls.** A severity-3 Class C blocking surface recovers its visual weight through the
    approved **Workshop vocabulary** — vignette, severity glyph, typography and composition,
    and blocking behaviour — **never through `ground.0`. Never introduce an exception to the
    Class A ground rule.**

22. **Nocturne is not dark everywhere** (D-M2-38, binding). The daylight system is first-class.
    Treatment is chosen **by context**: theatre surfaces (game stage, reveal, chemistry, calls)
    take Nocturne's darkest expression; discovery, profiles, utility, account and date planning
    are evaluated for brighter treatment first. **No surface outside the theatre class may use
    `ground.0` in dark mode.** At most **one** accent-filled element per screen. Variation comes
    from photography, typography, whitespace, scale, lighting, motion, composition and
    game-specific material — never from adding accent colour. Collapsing into black backgrounds
    with ember buttons is a defect. See `Milestones/M3/M3-Surface-Luminance-Strategy.md`.

22. **Three shape roles only** — bleed `0`, pill `height/2`, object `radius.object` 20. There is
    **no general-purpose card**. `radius.object` is permitted for exactly four content types: a
    playing card, a venue, a date option, a message bubble.

22. **Depth is light falloff, never a drop shadow** in dark mode. Grouping is light, proximity or
    rhythm — never a border. A hairline only where a real edge exists.

23. **Each game differs on all four axes** — composition, gesture, material, reveal path. A
    renderer failing any of the four distinctness tests does not ship.

24. **A mismatch gets no negative treatment** — no red, no shake, no error sound, no ✗. Different
    answers are content, not failure. Punishing disagreement teaches strategic answering and
    destroys the chemistry signal.

25. **No gamification layer** — no streaks, XP, levels, trophies or leaderboards. It would reward
    volume over attention and make declining an escalation feel like losing points.

26. **Token pairing constraints are binding:** `ink.lo` never on `ground.3`; `accent.ember`
    carries text only at ≥ 24 pt (use `accent.ember.text` below); daylight accent text uses
    `accent.ember.deep`; text over media always sits on a scrim token.

27. **Never translucent** behind body text, consent copy or a blocking interstitial. Translucency
    makes contrast content-dependent.

28. **No spring, bounce or overshoot** curves. One exception: the chemistry-score numeral settle.

29. **No emoji** in UI, reactions or affordances. **No progress indicator** while waiting on
    another player. **No "waiting for them to accept"** state on a private consent decision — its
    duration leaks the answer.

30. **Full anti-pattern list:** `Milestones/M2/M2-Anti-Patterns.md`, AP-1 to AP-22.

31. **Never fabricate scoring precision** (FDD C1, TDD B18 — binding). No numeric chemistry
    dimension may be displayed unless a **documented rule** produced it from a **sufficient
    number of relevant responses**. Relevance is counted **per dimension**, not per round — a
    five-round single-game session can yield zero relevant responses for a dimension. Where
    evidence is insufficient, render an explicit **unavailable** state; never hide it, never show
    zero, never interpolate, default or carry forward. Where a band can be justified but a
    numeral cannot, render the **qualitative band**. Every displayed value states its basis. The
    server decides `presentation` (numeric / qualitative / unavailable); the client never does.

32. **Chat is not a game surface** (FDD C3). It preserves its originating game and carried
    intensity level, opens with a quiet context line, and offers restrained contextual actions
    (Play Again, Plan a Date) as quiet controls. No stage, no light pool, no game material, no
    score, no game chrome.

33. **Date options are an editorial list** (FDD C2), not a stack of bordered containers. One
    emphasised option may carry a media band; the rest are ruled rows. Unselected options stay
    visible and votable.

34. **Never hardcode the catalogue size in consumer copy** (FDD C4). "Games built for two", not
    "Five games" — in every locale, including store listings and notifications.

35. **Prompts are locale-independent source records with per-locale renderings** (FDD D1, TDD
    B20 — binding). **Never build parallel English and French prompt libraries.** A source record
    carries no text; text lives only in renderings tied to a specific source version. Scoring
    compares **option keys**, never rendered strings. Relevance and safety class are tagged once
    on the source, and **every rendering is cleared against the safety class independently**.
    Servability is checked at **round construction**, not render time. A rendering over its
    character budget cannot reach `reviewed`; a `machine_draft` can never reach `reviewed` without
    a human. Retire a source, never delete it.

36. **Chemistry bands are neutral** (FDD D2). The low-alignment band is **"Different takes"** —
    never `state.danger`, never a downward glyph, never worded as a deficit. All evidence and
    numeric-eligibility thresholds are **provisional configuration** with a review-due marker,
    never compiled into code. **No session-level numeric chemistry score at MVP** unless a
    separately documented and validated rule is approved.

37. **Reduced motion: copy inherits the job motion was doing.** Where full motion can be
    evocative, reduced motion must be literal — state the answers and the resulting state in
    words rather than describing the animation.

38. **Contact shadow is light occlusion, not UI elevation** (D-M4-13). A soft shadow beneath a
    physical object inside a Theatre stage is permitted. Drop shadows on UI surfaces in dark mode
    remain prohibited.

39. **Prompt authoring is never automated end-to-end.** AI may assist drafting; **human review
    is mandatory before `reviewed` status**, with extra scrutiny for fr-CA and for higher-intensity
    content. Never mass-generate and approve prompts. See
    `Milestones/WORKSTREAM-Prompt-Catalogue.md`.

40. **The M5 gate is APPROVED and implementation is authorized** (2026-10-15). Six TDD
    conflicts resolved in FDD/TDD v2.5 (Amendment E, CR-019). All D-M5 decisions settled;
    D-M5-07 approved as modified (see rule 51). **Production infrastructure and the
    age-assurance vendor remain withheld.**

41. **Four renderers still need production art.** Would You Rather, Red/Green Flag, Guess Me and
    Who Is More Likely are at placeholder art. **Do not infer their effort from Chemistry Cards** —
    card stock was the most tractable of the five materials.

42. **The domain layer is the only writer of authoritative state** (FDD E1 / TDD E1). RLS is
    **defence in depth and never the sole control** over an authoritative mutation — it can express
    who may write a row, not whether a transition is legal. No client write path exists to game,
    matching, chemistry, consent, verification, entitlement or policy state. Realtime is a
    **transport for server-authored changes**; a client never writes a row another client consumes
    as game state (TDD E2).

43. **Location: minimum precision per purpose, and no history** (FDD E2 / TDD E4). There is **no
    persistent exact user coordinate** and **no location history table**. Discovery and Game Now
    use a coarsened cell; served distance is **banded, computed from the cell and never from a
    precise distance**; jurisdiction stores an identifier only; venue search is transient and
    prefers a user-chosen area. Never serve a counterparty coordinate at any precision. Adding
    precision or history requires a CR with a privacy assessment. See
    `Milestones/M5/M5-Location-Data-Minimization.md`.

44. **Audited events are durable database records, not log lines** (FDD E3 / TDD E5). For
    verification-state changes, consent, biometric notices, policy edits, release-state changes,
    deletion and destruction, and entitlement changes, the audit row is written **in the same
    transaction** — if the audit write fails, the change does not happen. Append-only.
    **Operational logs are never the audit ledger, and they never carry personal data** — user
    identifiers only, never profile content, prompt text, answers or messages. This is mandatory,
    not hygiene: **platform logs are stored outside Canada.**

45. **Every policy-derived decision records its policy version** (FDD E4 / TDD E6). Age-assurance
    outcomes, session and pairing ceilings, discovery eligibility, drinking-age gating,
    release-state checks and retention class all persist the policy id and version that produced
    them. A decision that cannot name its policy version is a defect. Policy is read only through
    the resolver, cached with a version token that every write advances.

46. **Age-assurance artefacts never enter the application datastore** (FDD E5 / TDD E7). Biometric
    templates, document images and liveness captures stay with the provider or in a separate store
    with its own short lifecycle, **excluded from the primary backup and PITR set**. The
    application database holds only a minimum, non-reversible verification result plus its consent
    record and audit trail, so that destruction is genuine and cannot be undone by a restore.

47. **Platform behaviour verified at M5 — do not assume otherwise.** Functions deploy **globally by
    default** and must be **pinned to `ca-central-1`** wherever personal data is touched. Read
    replicas serve read-only REST traffic only — **not auth, storage or realtime** — so a replica
    is never a remedy for interactive latency, and a US replica needs a CR anyway. PITR is a
    **priced add-on**, shortest viable window. Personal media is **signed and non-cached**.

48. **M7 cannot exit on placeholder renderers** (CR-018). All five renderers must carry
    implemented approved production visual and material treatment and pass the four-axis
    distinction requirement under the monochrome, text-removed test, in addition to two-user E2E.

49. **Prompt catalogue readiness is coverage and quality, never a count** (CR-020). There is no
    prompt-count KPI; the minimum is set from the first Would You Rather tranche's measured
    rejection, localization-attrition and throughput rates. **Inter-reviewer agreement** on
    independently reviewed samples is tracked for intensity, safety classification and
    dimension relevance.

50. **The logging rule.** Operational logs must NEVER contain private messages, game
    answers, prompt responses, dating-preference payloads, user location values,
    biometric or ID information, access tokens, private date addresses, report narratives
    or credential-bearing media URLs. **Use opaque ids and correlation ids.** Enforced by
    `Implementation/supabase/functions/_shared/log.ts` (deny-by-default on field names
    plus value-shape checks; throws in dev, drops and annotates in production) and by
    `tests/ci/logging_rule.sh` (no direct `console.*`, no spreading an object into a log
    call, no logging a raw error). This is load-bearing, not hygiene: **platform logs are
    stored outside Canada**, so a logged answer is also an international transfer of
    intimate personal data.

51. **Location resolution is configurable** (D-M5-07 as modified). ~3 km is the **initial
    test configuration**, not a permanent assumption. Never hardcode a cell size in a
    schema, constraint, query or business rule. **Never expose a raw cell identifier to
    another user** — serve a band key. The active configuration's privacy/utility must be
    **validated before M6 exit**.

52. **PITR retention is operational backup policy and is kept distinct from application
    and legal retention policy** (D-M5-03). Application retention lives in
    `policy.retention`, per jurisdiction and data category, and a null period means the
    period is not legally established — the job refuses to run rather than assume one.
    Never conflate the two.

53. **Migrations are forward-only.** Never edit an applied migration; correct it with a new
    one. Destructive DDL is the final step of an expand/contract sequence, in its own
    migration. Personal-data tables carry purpose and retention class from the migration
    that creates them. Enforced by `tests/ci/migration_lint.sh`.

54. **PostGIS is deferred until a demonstrated use case requires it** (TDD F1, CR-021).
    **Never introduce it to conform to an earlier architectural assumption.** Minimization
    means no persistent exact user coordinate exists, so there is no user geometry to
    index — and an unused spatial extension on tables holding no coordinates is an
    invitation to store one. Any later introduction must state the use case, the data it
    needs, and the precision and retention that purpose justifies under FDD E2.

55. **Verification is a validated state machine, not a column** (TDD F4). Transitions are
    checked against `app.verification_transitions`, which also names the actor types
    permitted to cause each edge. A transition absent from the table is refused. **A user
    may never verify themselves, and an unattended job may never cause a transition into
    `verified`** — nothing unattended grants access. (This rule governs VERIFICATION, not photos. Photo publication is
    governed by **CR-070/CR-071**: ordinary photos are published by policy without a human, ONLY in a database marked
    `dev`; held and reported photos go to a human; production auto-publication stays disabled.)

56. **An assurance outcome is never taken from a request body** (TDD F5). It is read back
    from the provider by reference; the user and method class come from the recorded
    attempt. The provider reference is **server-held and never returned to a client**, and
    an attempt is consumed exactly once so duplicate deliveries are inert.

57. **Consent withdrawal is never blocked** (TDD F6). Where policy is undefined, take the
    **privacy-protective** branch and revoke. Artefact destruction on withdrawal is
    unconditional and is brought forward to the withdrawal SLA. This is the one place where
    failing closed would mean failing the user.

58. **Never weaken a test to make an implementation pass.** When a test exposes a defect,
    fix forward through a migration or a change. When the **test** is wrong, document why
    in the test file before changing it. Compliance obligations are evidenced by counts and
    confirmations, never asserted — marking an artefact destroyed on an unconfirmed
    response is the compliance equivalent of fabricating precision.

59. **Development uses no real personal information, no biometric data and no production
    credentials.** Fixtures are synthetic, addressed on the reserved `.invalid` TLD, and
    never exercise a biometric or document method.

60. **Never assume hosted parity with local.** The local suites prove the schema and the
    policies; they cannot prove the platform applies them identically, because PostgREST,
    Storage, Auth, Realtime and function placement are layers that do not exist locally.
    After provisioning, run `Implementation/tests/hosted/` and **record the observed
    configuration** (`M5-Hosted-Verification-Plan.md`). **An `unknown` result is not a
    pass.**

61. **A hosted deviation is a change request, never a silent accommodation.** If the
    platform behaves differently from the approved architecture: stop, record the observed
    behaviour precisely, raise a CR with options and a recommendation, and wait for
    approval. Never adapt the architecture to match what the platform happens to do, and
    never relax a suite to make a hosted run pass.

62. **An exit criterion is never weakened or marked N/A because other work is complete.**
    Counsel's biometric opinion (C3) and the retention periods (C16), and the vendor's
    written DPA answer for the C17 register, remain **required for M5 exit** regardless of
    how finished the engineering is. Engineering completeness has no bearing on a legal
    opinion or a contractual statement about where data rests.

63. **Age ELIGIBILITY is the interaction gate, not verification** (CR-027, FDD G1 /
    TDD G1). `app.is_interactive()` reads `age_eligibility_state` and nothing else. An
    account that is not `eligible` is **inert and invisible** — no discoverability, likes,
    matching, Game Now, play, chat, calls or date plans. The assurance-attempt state
    machine still exists but is **step-up only** and is never the gate.

64. **Five concepts, never one generic `verified`** (FDD G2). Age eligible · account
    verified · photo verified · identity verified · additional verification required. Each
    is independent and **none implies another**. **Age eligibility NEVER establishes
    identity.** Photo and identity verification are **not in MVP** (CR-027 decision C): no
    column, no table, no workflow — and they are reported as named unimplemented
    capabilities, never as `false`, so their absence cannot read as a negative. Never ship
    a single rolled-up `verified` boolean or badge.

65. **No biometric method in standard onboarding, in any jurisdiction** (CR-027). Facial
    age estimation and face-to-document matching are **not** standard requirements.
    Biometric methods stay behind the jurisdiction/policy/provider abstraction, require a
    policy row **and** a live prior consent record, and are reachable only via step-up
    (`additional_required`). **Any future activation of biometric processing requires the
    applicable legal and privacy review first — a mandatory pre-activation gate.** Do not
    select or integrate a biometric vendor merely because the architecture supports one.

66. **Platform age signals are policy inputs, never compliance** (FDD G4 / TDD G2).
    A **trusted, available** signal asserting the user does not meet the jurisdiction
    minimum is a **HARD BLOCK**. Never implement that as equality between a declared DOB
    and a platform age value — consult only the signal's own assertion. An **unavailable**
    signal is **not** a negative signal: continue through the configured policy. A band at
    or above the minimum makes the user eligible for dating, while separately
    age-restricted features keep their own rules. **Never expose a signal to another
    user.** Persist the returned value **only** where policy permits — Google Play's terms
    prohibit long-term storage of age data. Trust is **derived server-side**, never
    accepted from a client.

67. **Eligibility fails closed and is never self-asserted.** A jurisdiction with no
    configured requirement row cannot establish eligibility. Only the **service** may
    transition a user into `eligible`; a **user** never may, and an unattended **job**
    never may. There is no `ineligible -> eligible` edge — a block is cleared by passing a
    check, routed through `additional_required`, never by fiat. Removing eligibility
    requires a stated reason.

68. **Platform requirement, statute and our own policy are three different things**
    (CR-027). Never treat one as evidence of another. Google Play **mandates Restrict Minor
    Access for dating apps** and Child Safety Standards self-certification; Apple states
    that developers may have **separate obligations** to confirm users are adults. Neither
    discharges a statutory duty, and neither replaces our own 18+ product rule.

69. **M6 engineering is AUTHORIZED under a recorded governance exception** (CR-028,
    2026-10-31). M5 is at **11 of 12 exit criteria MET with no engineering work
    outstanding**; it stays administratively open **solely** for the written Supabase DPA
    response. **The DPA criterion is not complete, waived or N/A and must never be
    reported as such.** The exception is specific to a non-engineering external
    dependency and **never** licenses carrying an unresolved engineering or security
    requirement into a later milestone. **If the DPA response conflicts materially with
    the approved architecture, affected work stops and a CR is raised.**
    **M6 is now COMPLETE, APPROVED and FROZEN (2026-10-31), and M7 is the active
    milestone.** The exception has served its purpose and is spent: it never licensed
    carrying an unresolved engineering or security requirement forward, and M6 carried
    none. **The DPA criterion is still not complete, waived or N/A.**
    Still prohibited: production infrastructure, biometric vendor
    integration, and production users or data.

70. **L1 and D1 are different questions** (CR-028). **L1** is the **non-biometric**
    sufficiency question — is declared DOB + account verification + applicable trusted
    platform age signals and controls legally sufficient in a given jurisdiction? It is a
    **mandatory M11 jurisdiction-public-readiness requirement**. **D1** is the
    **biometric** opinion, deferred unless biometric verification is proposed for
    activation. Never substitute one for the other; CR-027 decision E conflated them and
    is corrected here.

71. **M3 is the visual source of truth, and generic Flutter is a defect.** Never render an
    approved composition as a Material `Card`, a bordered container, a stack of repetitive
    rounded rectangles, a default Material component or a generic form layout. Reusable
    primitives **may** implement the design system, but **must not flatten distinct
    approved compositions into one generic component** — that is rule 4's prohibition
    generalised past game surfaces. Every colour, size, radius, duration and easing comes
    from a token (`M2-Design-Tokens.md` §8); the client hardcodes none of them.

72. **Android and iOS are the shipping products; desktop and web are review conveniences**
    (CR-028). The Flutter client is developed to run on Chrome and Windows desktop for
    rapid visual review and on Android for real mobile behaviour, and must stay
    iOS-compatible from the first commit even though iOS compilation happens later on
    macOS. **Never let a desktop or web affordance drive a mobile UX decision** — no
    hover-only affordance, no mouse-only gesture, no layout that assumes a pointer or a
    wide viewport. **Do not build M6 invisibly:** stop at the first running
    visual-fidelity checkpoint and present evidence.

73. **The domain layer reaches PostgreSQL directly, and the domain schemas are NEVER on
    the client-facing Data API** (decided 2026-10-31 at the M6 gate; evidence in
    `M6/M6-Exit-Delta-3.md` §2). `db_schema` is **`public,graphql_public`**. Neither
    `app` nor `policy` is exposed, and **`policy` is internal at any grant level** —
    release-state internals, assurance rules and retention configuration are not client
    surface. Server-side database access goes through
    `supabase/functions/_shared/db.ts`, a **server-only connection** whose string never
    reaches a client; **new work never uses `serviceClient()`**, which survives only for
    the four M5 functions named in CR-032.
    **Why this is a rule and not a preference:** exposing `app` would give
    `authenticated` direct REST writes to `profile_preferences` and `profiles`, straight
    past the domain validation — RLS can express *whose* row it is, never whether a
    transition is legal (rule 42). `M5-Final-Architecture.md` §3 does permit **direct
    client READS** of profile and settings under RLS; that path is opened **deliberately,
    with designed grants and its own tests**, by the milestone whose client actually reads
    those tables — never as a side effect of how the server talks to its database.
    Any change here requires a CR with the six access-path questions answered on evidence.

74. **A negative test must reach the boundary it claims to test.** M5's hosted
    verification passed 35/35 against a project that **could not serve a single domain
    endpoint**, because "an unauthorized client write is refused" passes trivially when
    the schema is not published at all. **A test that passes because its target is
    unreachable is indistinguishable from one that passes because authorization refused
    it.** Every security negative is therefore **paired with a positive control** proving
    the path is live, and authorization negatives are run **with the schema in hand** —
    `Implementation/tests/hosted/authorization.sh`. An `UNKNOWN` is never a pass, and
    neither is an unreachable target.

75. **The two approved branded outcome strings are catalogued, not yet rendered**
    (M6 final approval, 2026-10-31). `twinninMutualOutcome` — "You're both Twinnin!" —
    and `buzzedOffDisclosedOutcome` — "You've been buzzed off." — exist in the string
    catalogue and are referenced by **no** widget; `test/branded_outcome_copy_test.dart`
    fails if that changes. **Do not create a screen early to use them.** Bind each to its
    correct domain state and implement when that state enters the active milestone.
    **The mutual string may render only on an AUTHORITATIVE SERVER result of mutual** —
    never inferred client-side because two local states look positive (rule 6).
    **The disclosed-ending string must NEVER render for Keep Talking or any other private
    mutual-consent decision**, where it would reveal which participant declined: the
    private non-mutual outcome keeps the M4 model — identical copy, animation, timing and
    notification regardless of who declined or whether both did, so that **no UI
    difference becomes a side channel**. Its treatment is playful, never punitive: no red
    or `state.danger`, no failure buzzer, no warning haptic, no shake, no negative score,
    no humiliation animation. **"Twinnin" is never translated**; the surrounding fr-CA
    copy needs human review for tone, not literal translation, and is deliberately
    unauthored until then. A negative test proving the disclosed string cannot render for
    a private Keep Talking result is required when those screens are built.
    **CR-034 is APPROVED (2026-11-01): copy and artwork are separate, and rule 29
    stands unamended.** The strings themselves carry **no pictograph** — `You're both
    Twinnin!` and `You've been buzzed off.` — and `test/branded_outcome_copy_test.dart`
    scans both values for any emoji codepoint, so a glyph cannot return to the
    catalogue. The sparkle and spark concepts live on as **approved brand artwork**:
    Nocturne-system, token-driven, **never a text emoji anywhere** (string, label,
    tooltip, notification body or store listing), with accessibility semantics, and
    **never the sole carrier of meaning** — each sentence must read correctly with
    the mark absent. Animated artwork honours reduced motion, where copy inherits the
    job motion was doing (rule 37). The positive outcome gets **no casino or confetti
    treatment** (rule 25); the disclosed ending stays non-punitive (rules 24, 36).

76. **The identity trust boundary** (CR-033, resolved 2026-11-01 — approved with
    modification). **RLS is defence in depth. It does not assume safety against a caller
    that already has arbitrary SQL execution and can therefore manufacture trusted session
    context.** Identity is a session GUC; `set_config` changes it, and
    `tests/sql/150_identity_context.sql` §I **asserts that as true** rather than leaving it
    implied. The approved trust chain is
    **Flutter → authenticated authoritative domain/API layer → controlled server-side
    database connection/context → PostgreSQL / RLS**. **Flutter never receives a general
    SQL channel, and never the ability to set database request identity.**
    `app.current_user_id()` reads the **legacy `request.jwt.claim.sub` GUC only** — the
    JSON `request.jwt.claims` object is **not read**, and making it read that object is a
    change of identity source, **never hardening**. Its contract is fail-closed and tested:
    absent or empty identity resolves to `null` and every own-row policy denies; a
    malformed value raises `22P02`; a service-role context resolves to `null` **without
    raising**; with conflicting sources the legacy GUC wins. Absent, malformed or untrusted
    identity **never** resolves to a user, a default, a fallback or a previous value. The
    **known open gap** is that a JSON-claims-only context (legacy GUCs off) denies
    silently — a loss of availability, not of confidentiality — asserted in §K so it stays
    visible. **`app.request_user_id()` is approved in direction only and is NOT built**:
    it arrives when a milestone actually requires the request-identity path, independently
    specified and tested, and `current_user_id()` references are **never** replaced
    automatically. Migration proceeds deliberately **per table / policy / access path**
    with explicit grants, paired positive and negative authorization tests, hosted
    verification and a documented caller context (rule 73's deliberate-opening principle).

77. **The chemistry evidence gate, and relevance as a property of the PROMPT**
    (M7, accepted 2026-11-01; FDD C1 / TDD B18 / FDD D1 / TDD B20). **No relevant
    evidence is NOT zero compatibility**, and the two are never collapsed:
    `app.chemistry_presentation()` returns **`evidence_eligibility`** (what the evidence
    alone supports) **and** **`presentation`** (what the server permits to render), plus
    an **`unavailable_reason`** distinguishing `insufficient_evidence` from
    `no_approved_rule` and `no_approved_bands`. **The client reads `presentation` and
    never infers eligibility.** In the unavailable state there is no value to return and
    none is returned — no band, no numeral, no zero, no interpolation, no carry-forward.
    **Relevance is tagged per PROMPT, never per GAME**: a Would You Rather session yields
    lifestyle evidence only if the prompts actually answered are tagged lifestyle-relevant,
    and the per-game tendency table in M4 §2 is an authoring aid that is deliberately
    absent from the schema. **No evidence is an ABSENT ROW, never a zero-weight row** —
    `app.relevance_weight` has no `none` label. A round is evidence only when **both**
    participants answered it. **D-M4-12 is OPEN: `app.chemistry_rules` and
    `app.chemistry_dimension_bands` ship EMPTY**, so every dimension currently resolves to
    `unavailable` with reason `no_approved_rule`; **never invent a scoring formula, a
    band boundary or a compatibility percentage to make the engine look finished.** A rule
    is not evidence: a fully approved rule on a dimension with no relevant responses stays
    `unavailable`. Prompt parity is evaluated at **round construction** and there is **no
    fallback to another locale** mid-round — `app.servable_prompt_sources()` returns the
    empty set, which stops the round rather than serving one player a prompt the other
    cannot read; a pending fr-CA rendering does **not** block a session whose participants'
    own locales are satisfied (D-M4-19). Every "must not render" rule carries a **paired
    positive control**: a permanently empty catalogue or a permanently unavailable engine
    must never satisfy the tests.

78. **The game session lifecycle, and Keep Talking as a private decision**
    (M7, approved 2026-11-01; FDD B3 / C1 / M1 PL-27, PL-30). The authoritative chain is
    **invite -> accept -> session -> both ready -> round -> both answer -> reveal ->
    complete -> Keep Talking**, reached only as
    **Flutter -> authenticated domain API -> domain functions -> PostgreSQL**. An
    invitation creates **no session**; acceptance does, and **every new pairing starts at
    Icebreaker** with no parameter to say otherwise (rule 15). The mutually permitted
    intensity **and** both participants' age eligibility are **re-checked at every round
    construction** — stored is not current — and a construction that cannot proceed
    **fails explicitly rather than silently changing game state**. A round is never built
    before **both** participants are ready, and `games-round` returns the **open** round
    to the second caller rather than building a second one. An identical answer retry is
    **idempotent**; a different one is **refused**, because an answer locks on commit.
    **KEEP TALKING IS A PRIVATE MUTUAL-CONSENT DECISION.** `app.record_keep_talking()`
    returns **`mutual` only on an authoritative both-said-yes**, and one
    indistinguishable **`closed`** for every other state — they declined, both declined,
    the caller declined, **or they have not decided yet**. There is **no `pending` value,
    no counterparty field, no timestamp**: on a private consent decision the length of a
    wait is the answer (rule 29), and PL-30 is non-attributing. The decision is **final
    once recorded**, and **neither the decision nor the outcome is ever logged** — rule 50
    now denies `keep`, `keep_talking` and `option_key` by name, because **an option key is
    the answer itself** and platform logs leave Canada. A **mutual outcome creates
    nothing**: connections and persistent conversations are M8 (rule 16). Rule 75 binds
    the copy to this result — "You're both Twinnin!" renders **only** on a server
    `mutual`, and "You've been buzzed off." **never** on `closed`.
    **Accepted on hosted evidence, 2026-11-01**: 69/69 checks against the Canadian DEV
    project with real Auth JWTs, nine deployed functions, migrations through 0027 and
    `db_schema` unchanged. Two corrections are preserved with it. **`no_data_found` in
    PL/pgSQL is SQLSTATE `P0002`, not `02000`** — HTTP error classification is therefore
    tested **independently of the direct domain-function tests**, because a suite that
    calls a function never sees a status code. And **logging controls classify a field by
    its MEANING, never by its name**: `option_key` is the answer, `keep` is a private
    consent decision, and the deny list covers the semantic families — choice, selection,
    vote, consent, decision — not the one name that broke. The paired negative control
    proving **opaque operational identifiers stay loggable** is permanent, or the rule
    would make the game path undiagnosable instead of safe.
    **A mid-round eligibility rule must never strand an already-started round** without an
    explicit product and state-machine design for resolving that condition. That design is
    `app.abandon_unplayable_session()` (0028): the still-eligible participant closes such a
    session as **`abandoned`, never `complete`**, so it reaches **no Keep Talking decision**
    — an account that is not age eligible is inert, and a connection to it is what rule 14
    forbids. The half-answered round is **left untouched** and was never evidence (rule 77).
    The permitting condition is **"this session cannot continue"**, which covers a lost
    eligibility **and** a dropped ceiling, so success is never a test of a counterparty's
    eligibility state (rule 64); a session that **can** be played is refused, because
    leaving a playable game is a separate product decision that is **not** settled here.
    **The M7 backend foundation is CLOSED to speculative expansion** (product owner,
    2026-11-01): backend behaviour changes from here **only as a renderer requires it**.

79. **The renderer contract, and what the shared stage does NOT share**
    (M7, Chemistry Cards approved 2026-11-01). The stage is shared and a renderer
    is not. **Shared:** the Theatre surround, the light pool, the vignette, the
    chrome, the prompt typography, the six named beats and their timings, the
    intensity system, the server lifecycle, the waiting behaviour, the
    accessibility foundations and the reduced-motion framework. **Never shared:**
    composition, gesture, material and reveal path — the four axes are each
    renderer's identity, and a renderer that differs only in content is not a
    renderer (rule 4, M2 §2.6). **No renderer imports another renderer**, and
    `test/renderer_distinction_test.dart` fails if one does: the cheapest way to
    build renderer two is to reach for renderer one, and the test exists because
    that is the likely failure and not a hypothetical one. The four-axis test
    gates shipping per game (D-M4-01) and M7 cannot exit without it for all five
    (rule 48). Its silhouette half is run on a device through
    `TWINNIN_SILHOUETTE`, a dev-only build flag that renders the stage greyscale
    with every text layer invisible — a test that needs a screenshot edited
    afterwards is not one anybody can re-run.
    **Chemistry Cards' approved interaction is the pattern for a committing
    gesture, not for the gesture itself:** choice -> ownership -> hand -> pass ->
    centre capture -> waiting -> reveal, where **selection alone never commits**,
    an undo stays available until the commit, the destination is **Theatre light
    and never a drop-zone component**, and **the visible destination and the
    actual capture region are the same region** — a renderer must never show
    capture and then reject the release (regression-covered). Every gesture has a
    **non-gesture equivalent** that takes the **same authoritative path**: one
    `onAnswer` call site per renderer, asserted by counting it, so an accessible
    route can never become a shortcut around domain state.
    **A game stage is Class A Theatre and stays dark regardless of system
    appearance** (D-M2-38). **The server owns waiting and reveal**: a renderer
    polls for them and never simulates them locally.
    **Observation, carried forward and not solved here:** a DEV review token
    expires after an hour and the client falls back to sign-in, which would
    discard an active game context. M7 is not expanded to handle it; it is
    recorded for the authentication/session-resume validation gate, so that
    production token expiry cannot silently destroy a game in progress.

80. **M8 — Connection + Communication is APPROVED, COMPLETE and FROZEN**
    (2026-11-15). **M8-A PASS · M8-B PASS · M8-C PASS · M8-D PASS.** Accepted
    totals: SQL 258 · Flutter 412 · Deno 39 · hosted calling 128 · real FCM
    33/33 per device · CI gates PASS.
    **M8-C's evidence boundary is quoted in full or not at all: "FCM
    application / provider behaviour — REAL DEV PROOF. Production hosted sender
    runtime — PENDING."** Local keyless impersonation proves real FCM, provider
    and device behaviour; it does **not** prove the production sender runtime,
    and the first sentence is **never** cited without the second when describing
    production readiness.
    **M8-D's preserved properties:** E2EE · short-lived room-scoped tokens ·
    server-authoritative call eligibility · recording OFF · transcription OFF ·
    no call-content logging · a block removing call eligibility · a call ending
    without destroying the connection or the chat. **Never re-prove the E2EE
    render by weakening E2EE.**
    **Three testing findings are binding on anyone who touches push:** FCM
    **accepting** a message is not delivery — the installation-id path returned
    real message ids and delivered nothing; a **force-stopped** app receives no
    broadcasts on any Android, so `am kill` is what a cold-delivery test must
    reproduce; and **quiet hours DEFER rather than drop**.
    **Production dependencies are carried forward and never weakened or marked
    complete:** the production keyless FCM sender runtime · Google/FCM DPA and
    C17 production requirements · LiveKit's ten contractual questions ·
    production LiveKit tier and Canadian region pinning · the Supabase DPA ·
    outstanding human-reviewed fr-CA. **They do not invalidate M8's completed
    DEV and application evidence**, and **LiveKit Scale is not purchased and
    production Cloud Run is not deployed merely because M8 closed.**
    **The completed core flow is preserved** — onboard -> profile -> discover ->
    match -> play -> mutual Keep Talking -> persistent connection -> chat ->
    notifications -> encrypted voice/video calling — and **completed M7/M8
    functionality is not reopened** without a concrete defect, an approved CR or
    a later milestone's requirement.
    **M9 is the active milestone. Its scope check must be approved before any
    implementation begins.**


81. **M9-A — core Date Planning is APPROVED, COMPLETE and FROZEN**
    (2026-11-15). `Milestones/M9/M9A-Checkpoint.md`. **M9-B — venue discovery,
    booking-state abstraction and external deep links — is the ACTIVE
    milestone; M9-C is NOT authorized.** M9-B uses **DEV venue data** and
    **creates no Google Places credentials until its provider gate is returned
    and approved**, and **cannot close without explicitly revisiting the M3
    §2.6 emphasised-option media band.**
    **Selecting a venue never creates or implies a reservation**, only the
    minimum approved venue reference is stored, and **no provider dataset is
    cached beyond its permitted terms**. The UI may never read **Reserved**,
    **Booked** or **Confirmed reservation** unless authoritative booking-provider
    state establishes it: **a confirmed Twinnin date means only that both
    participants agreed to the plan.**
    **Confirmation is computed server-side from DISTINCT votes inside one
    transaction**, and there is no `confirmed` parameter anywhere in the stack
    for a client to send (rule 6). An option confirms only when every
    participant has voted for it, it is **currently** eligible — re-evaluated at
    confirmation, never trusted from the snapshot — and, where the venue is in
    another country, **both** participants have acknowledged the travel notice.
    **Drinking age is VERSIONED, APPEND-ONLY POLICY DATA** in
    `policy.drinking_age`, never application branching (rule 7). Gating is by
    the **VENUE's** jurisdiction and applies to **BOTH** participants — never
    the proposer alone, never either person's home jurisdiction, and the 18+
    account floor establishes nothing. Age is computed **at the time of the
    date**, each gated option **retains the policy row and minimum age applied**
    (rule 45), and a jurisdiction with no configured rule **fails closed**. The
    refusal names **the rule, never the person**: it must never disclose which
    participant is too young, because the surface is shown to both.
    **ALL 64 LIVE DRINKING-AGE ROWS ARE `dev_fixture` AND ARE NOT LEGALLY
    VERIFIED.** The Canadian values rest on secondary sources (CCSA 2017, an
    archived 2006 Health Canada page); the thirteen provincial and territorial
    statutes are uncited. **Never represent a fixture row as verified** —
    `policy.drinking_age_verified()` answers this mechanically, and verification
    is required before production.
    **The cross-border notice states that travel documents are required and
    gives NO admissibility, eligibility or legal-entry advice** (FDD A5),
    checked in both locales by a test over the copy itself. **Booking status is
    separate from plan status** and nothing may imply a reservation exists
    without provider confirmation. **No persistent coordinates, no location
    history, no "near me"** — `app.venues` has no coordinate column and
    `dates-venues` takes no location (rules 43, 54). Venue prices display in the
    **venue's** currency with **no in-app conversion**, and every date and time
    resolves in **each participant's own timezone and locale**.
    **THE ALCOHOL CLASSIFICATION IS SEPARATE FROM THE DATE TYPE.** A type is a
    label for a kind of evening; the rule is about **buying or drinking alcohol
    at a venue**. `app.classify_alcohol` decides from **three inputs, strictest
    wins**: the type (`drinks` is restricted by definition and **cannot be
    disabled**), the **venue** where the server knows it serves, and a
    **structured declaration** for `custom` only. **Never keyword matching,
    never a classifier, and the free-text note is NEVER read.** An undeclared
    `custom` option is **REFUSED**, not assumed — assuming no is the bypass and
    assuming yes gates a picnic. **A client declaration may only RAISE the
    classification, never lower one**, and the **venue overrides it**.
    Confirmation **re-classifies**, so a venue later known to serve alcohol
    stops a plan confirming. **The venue override applies ONLY where a
    declaration is the basis**: a coffee at a licensed venue is **not** gated,
    because the rule covers buying alcohol and not being present where it is
    sold — **never widen the classification past the statute it represents.**
    **One open limitation is recorded rather than patched:** **150 English
    strings project-wide have no French** — a ratchet test prevents that backlog
    growing, and it is never closed by machine translation (rule 9).

82. **M9-B — Google Places (New) on DEV, with M9-B.1 hardening — APPROVED
    DECISIONS** (product owner, 2026-11-18; `Milestones/M9/M9B-Checkpoint.md` §0).
    **No "Anywhere" in Google mode. The area is USER-SELECTED, never detected — no
    device coordinates, no location permission, no location field in the path.** A
    kind-of-place selector exists. **Search uses minimal fields; details are fetched
    later; only the emphasised option fetches a photo.** "Google Maps" **text**
    attribution is intentional where used, placed **before** the results it attributes.
    The provider/source reaches the client; the **real external launcher** is used;
    **failed links show feedback**; the **picker sits over the proposal** rather than
    replacing it. **The Google Place ID is the durable external ID. Jurisdiction and
    currency belong to Twinnin policy — from the chosen AREA, never from Google:
    Google's address can REFUSE a selection, never set one.** **Google's types are
    TRANSIENT**: they decide the M9-A venue override inside one transaction and are
    discarded; a deferred trigger refuses to commit a Google venue row holding a
    type-derived classification, and **confirmation treats a venue-established
    restriction as a floor**. Classification reads **all** of Google's types, never the
    primary type alone (the Harriet's Rooftop bypass). **The backend is never a Google
    proxy**: a client may not name a URL, method, endpoint, field mask or raw request.
    **Never cache Google display content, photo names or photo URLs.** Production uses a
    **separate project and a keyless service identity** behind a three-operation
    gateway (gate §3a) — **not built**. **Open:** device photo fetch exposing the IP to
    Google (C17 X12b), text vs logo attribution, Google data-processing terms.
    **Never edit M3 to record these** — M3 is a frozen baseline; the deviations live in
    the M9-B checkpoint.
    **M9-B PASS · M9-B.1 PASS / FROZEN · M9-C PASS / FROZEN (2026-11-18)**
    (`Milestones/M9/M9C-Checkpoint.md`). **M9 is complete except M0 C10 (per-jurisdiction
    safety resources), which is open and never reported complete.** Check-in timings are
    policy rows served by `app.checkin_settings()` — **the client compiles in none of them**.
    Contact delivery is under evaluation (Twilio SMS + SendGrid) and **not integrated**.
    **M9-D (2026-11-18): safety resources are VERSIONED, APPEND-ONLY POLICY DATA by
    country and province/state with a cited source — never UI strings; none is presented as
    verified (`policy.safety_resources_verified()` is false), and no crisis data is invented.
    They are never gated on eligibility, a purchase or `busy`, and they render offline. A
    trusted contact must AGREE before anything but the request can reach them: naming is not
    consent, an unconfirmed contact is never alerted, and the person is never told "is told"
    for one.** **M9 is PASS / COMPLETE / FROZEN (2026-11-18).** Resource rows stay
    `cited_unverified` until the **Trust & Safety / Compliance owner** reviews them — an
    official URL never promotes one; order: ON → QC → BC → AB → other provinces/territories,
    then US by launch priority. The contact's confirmation page and production delivery stay
    gated — the endpoint alone is not production-ready. **M10 is ACTIVE: M10-A only —
    provider-independent entitlement foundations; no SKUs, packages, prices, store billing or
    paywall decisions before their gate; admin is an internal web tool, never an in-app
    role.** **M10 is PASS / FROZEN (DEV scope, 2026-11-18). M11 scope APPROVED and M11 OPEN; M11-A
    PASS / FROZEN; M11-F PASS / FROZEN (2026-11-19); **M11-B ENGINEERING COMPLETE, M11-B OPEN for counsel and activation; M11-C ENGINEERING COMPLETE, M11-C OPEN; M11-E ACTIVE (engineering at approval)**; M11-C and G NOT started; **M11-D PASS / FROZEN
    (2026-11-19, `M11/M11D-Checkpoint.md` §11)**; M11-E needs CR-049, vendor answers and its own approval.** **The Canadian 9-8-8 French name and all crisis-resource source verification are a MANDATORY M11-C PRE-BETA GATE** — `ca-988` keeps `name_fr` NULL and `cited_unverified`, and the English fallback is never presented as verified French. A fr-review item may be CARRIED FORWARD only if blocked, with its destination gate and the decision recorded.
    **M11-B (2026-11-19): every base table is classified in `privacy.table_inventory` and
    `tests/sql/420` fails on an unclassified table, a person-referencing table marked not personal, or any
    change in what an account deletion does to a table.** Never add a cascade into shared data, audit
    records or safety evidence without an approved policy; never set a retention period without counsel;
    a deletion or retention job FAILS CLOSED on a missing period or disposition. **Account deletion is ONLY
    `privacy.request/plan/execute_account_deletion`** (never a raw DELETE): it re-plans at execution, deletes
    the auth identity first, never edits the audit ledger, and refuses while the `account_deletion` switch is
    off, a legal hold applies, a disposition is missing or not `delete` for anything the cascade reaches,
    append-only evidence holds rows, or photos remain in Storage. Switches turn on only with a recorded
    decision. **CR-054 is names only — never C16 legal approval.** **Storage objects are removed only by
    explicit, audited cleanup tasks** (never a cascade); a deletion is never reported complete while any
    object is not `removed`. The operator deletion entry point needs its switch, the
    `data_rights.request_deletion` permission (held by no role until decided), the person's own data_rights
    case and a verification recorded on it. **`data_rights.request_deletion` may only ever be granted to `safety_lead`
    (D-5, enforced by trigger) and is not granted.** **A data export holds the person's OWN rows only**, by
    `privacy.export_rules` — never another participant's data or id, never a secret, never operator content or a
    third party's details; every personal table needs a rule (suite 450). Export requests, execution and delivery
    have separate switches (OFF); no operator endpoint may call an execution, retention, build or claim function.
    **M11-C: Ontario and Québec are first-wave CANDIDATES, never approved launch jurisdictions until the owner says
    so; engineering never records a release gate as passed, never verifies a safety-resource or drinking-age row,
    and never invents a jurisdiction's policy values.** **A release gate is recorded ONLY through `policy.record_gate_pass` by an
    appointed, unrevoked approver for that gate, with evidence and a validity date; it counts only while valid, and
    `public` needs ten VALID gates computed live. A crisis resource or drinking age is verified ONLY through
    `policy.verify_safety_resource` / `policy.verify_drinking_age` by an appointed reviewer, as a new version. A policy
    version is `authoritative` only with an authority reference; everything else is `dev_fixture`.** **The compliance
    matrix never counts a fixture as a pass (`fixture_only`), and a jurisdiction is compliant only when every check
    passes; positive controls use synthetic, transaction-scoped data that is rolled back and never promoted.** **Never
    mark the counsel handoff sent or counsel engaged until that actually happens. M11-E is scope only: no beta
    environment, production project, production credential or external production integration is created or activated
    without CR-049's approval and its own recorded decision.** **A build never falls back to the offline fixture app
    outside a debug build with no target and no configuration (CR-044, `AppConfig.resolve`); a beta build may never
    point at the DEV project, carry a review session or hold a secret key; production builds are refused (rule 3).
    CR-049 P7 is satisfied by product-owner EDITORIAL approval — never described as linguistic certification. **CR-055 (built on DEV, 2026-11-20): the kill switch is the `suspended` release state —
    what it permits is policy data (`interaction_permitted`), never a conditional on its name. `app.restricted_for` answers
    for a suspended jurisdiction AFTER the protected check (never inside `is_interactive()`), so both participants are
    refused and the counterparty hears only the CR-050 neutral answer; `serve()` refuses the person's own request as
    `jurisdiction_unavailable` BEFORE the restriction gate — a suspension is never shown as a restriction (no SF-09).
    Suspending ends calls, abandons games and withdraws invitations and deletes NOTHING; reopening needs a stated reason
    and restores capability only. Registration is ONE decision, `policy.registration_permitted` — never read
    `registration_open` directly. It is drilled on DEV only; the beta environment must re-drill it. CR-055 is PASS / FROZEN.
    The client answers `jurisdiction_unavailable` with SY-12 (severity 2, D-M2-24) on its OWN signal — never SF-09, no
    appeal, never an enforcement detail, Help and safety resources one tap away.** **`calling_privacy.sh`: the vendor
    name never appears in SQL CODE; in a literal only where `REGISTER_LITERALS` lists it with a reason (the privacy
    register must name its processors); `calling_privacy_selftest.sh` must catch every injected violation.** **Every
    checkpoint reports ALL `tests/ci` gates by name — never a subset presented as "n/n".** **Round construction is serialised per session (0099): `games-round` serves the open
    round to a concurrent caller; the race probe runs in every game regression (`race_regression.sh`) — never drop it.**
    **CR-056 (0100): no client role may EXECUTE `is_interactive`, `is_participant`, `has_live_biometric_consent`,
    `policy.resolve` or `policy.pair_ceiling`; RLS uses the caller-bound `app.rls_caller_is_participant` /
    `app.rls_caller_is_interactive`, which take no user argument — never re-grant an original to a client role.**
    **CR-061 (approved 2026-11-27) REMOVED server-side beta invitations (CR-057) and the invitation screen (CR-059):
    who joins the closed beta is decided by STORE DISTRIBUTION (Play closed testing, TestFlight), not the server.
    Dropped in 0117 after 0116 switched provisioning off them; `beta_operations` survives only as an inert enum value
    that a trigger lets hold NOTHING, and no role may hold a `beta_invitations.*` permission. Honest consequence: a
    `closed_beta` jurisdiction admits anyone with a build. Re-adding a server-side invitation gate needs a new CR.**
    **CR-058: `closed_beta` needs its OWN valid passes (`policy.beta_gate_status`); a public pass never stands in for a
    beta one or vice versa; requirements live in `policy.release_state_required_gates`; legal, age, privacy, retention and
    safety gates are never removed from the beta set; narrowing (`suspended`) is never gated.**
    **CR-060 (approved 2026-11-26, single-operator mode): the `owner` role holds every permission any role holds plus `data_rights.request_deletion` (never the D-6 export permissions); the owner may decide an appeal on its OWN restriction ONLY while no other active operator holds `owner` or `safety_lead` (`app.sole_operator_exception`, evaluated live, never stored), and every such decision is recorded `independent = false` on the case and in the ledger — never present it as an independent review, never use a second login to manufacture independence, and retire test operators after a hosted admin run (`admin_dev.py --retire`).** Calls availability is POLICY DATA
    (`policy.feature_availability`): a call start/accept/token is refused 403 `calls_unavailable`, ending a call never is,
    and the client offers the call action only on `connections-list`'s `calls_available`. A sample venue always says so.
    Any table referencing `policy.named_approvers` is operator personal data (suite 420 G1).**
    **CR-062 (approved 2026-11-27): the admin USER DIRECTORY reverses M10-D's "no search" for `owner` ONLY (`users.read/
    correct/delete`, trigger-enforced). Every search and every record opened needs a REASON and is AUDITED (a search by
    query KIND and count, never the query). The record shows the login identifier in full and an age BAND — never the
    date of birth, messages, answers, decisions, location, date plans, trusted contacts or report narratives.
    Corrections are domain functions: name; bio CLEAR OR TRIM ONLY; locale; photo takedown; age eligibility REMOVED
    only (there is no path to `eligible`). A real account is deleted ONLY through the M11-B path (OFF until C16).
    `app.delete_test_account` is DEV-only (the endpoint checks the project) and SYNTHETIC-only, and it is the ONE
    exception to append-only age evidence (0119). Never widen that exception to a real account.**
    **CR-066 (approved 2026-11-28): PHOTO REVIEW in the admin portal — `media.review` is OWNER ONLY (trigger); the
    queue and every decision are AUDITED; human decisions go only through `app.review_media` (or the CR-070 re-review); images reach the page only as
    short-lived SIGNED links and the storage path never leaves the server; a rejection deletes the object and the
    delete's own outcome is reported, never assumed. Storage DELETEs carry NO content-type (a body-less JSON DELETE is
    refused — it silently broke every object delete before CR-066).** **CR-067 is a DRAFT: signed personal media was
    observed served from the CDN cache (rule 47 deviation) — nothing is changed until it is approved.**
    **CR-073 (product owner, 2026-12-05): PHOTOGUARD IS REMOVED FROM THE APP — no on-device model, no TFLite runtime,
    no warning screen, no thresholds, no "Use this photo" override, and the app sends NO `hold_for_review`. CR-068's
    on-device screening and CR-072's bands are SUPERSEDED (their records stay). Photo moderation is SERVER-SIDE ONLY:
    the publication policy decides (outside DEV every photo waits for a named human; DEV is `dev_all_auto`), plus
    reports (open report = no auto-publish; a report re-queues policy-published photos), blocks and admin removal.
    Never reintroduce client-side screening as an approval signal (rule 6); re-adding PhotoGuard needs a new CR.
    `tools/photoguard/` (export, calibrate) stays OUTSIDE the app build; `test/photoguard_removed_test.dart` fails if
    a model, the runtime or screening code returns.**
    **CR-070 (approved 2026-12-05): photo publication is VERSIONED, APPEND-ONLY policy data
    (`policy.photo_publication`) with exactly two modes — `human_review` (the default) and `synthetic_auto`, which
    publishes on upload ONLY for a synthetic account (`app.is_synthetic_account`), with no open report about the person,
    and no client hold (the app no longer sends one — CR-073). There is NO mode that auto-publishes a real person — adding one needs a new CR naming a
    trustworthy SERVER-side moderation mechanism. The server still accepts `hold_for_review` (it only ADDS review;
    the hosted suites use it to exercise the human path); the app sends none since CR-073. A report re-queues the
    person's policy-published photos for a human. Every policy publication records its version and is audited. DEV is
    `synthetic_auto`; never widen `is_synthetic_account` to make a real account publish.**
    **CR-071 (owner's FINAL decision, 2026-12-05) supersedes CR-070's DEV setting: NO MANDATORY HUMAN APPROVAL OF
    ORDINARY PHOTOS on DEV, for EVERY account type and for Secret Spark too (approved means SHAREABLE, never visible —
    a per-connection share after chat unlock is still the only way anyone sees a Secret Spark). The mode is
    `dev_all_auto`, refused unless the database is marked `dev` in `policy.environment` (append-only, set by hand, NEVER
    by a migration; unmarked = not dev) and re-checked at every publication, so re-marking a database stops it.
    Reported (open report) and re-reported photos still go to a human. Since CR-073 nothing screens a photo before it
    is published on DEV — the documented residual risk. "Pending review" shows only for a photo genuinely waiting. PRODUCTION AUTO-PUBLICATION STAYS DISABLED until the
    safeguards listed in CR-071 exist; never mark a beta or production database `dev`.**
    **Photo verification / face matching stay blocked (rules 12, 64, 65).**
    **CR-085 (owner, 2026-12-11): VIDEO SELFIE VERIFICATION is BUILT DISABLED (0140). Two SEPARATE consents
    (`video_verification` required to verify; `ai_training` optional, unchecked, never a condition); manual review by
    `verification.review` (OWNER ONLY, trigger); since CR-087 captures (an automatic SELFIE + the guided VIDEO, CR-086)
    are KEPT and each is LABELLED `training_allowed` live from the consent — a label is never a use; "Photo verified" is its own concept
    (rule 64). Three gates each need TWO keys — a switch (OFF) AND, for training, a `policy.biometric_approvals` row
    naming D1, C16 (+ period) and C17 (EMPTY); the reward also needs a `premium` entitlement (none — pricing gate closed).
    Withdrawal (`verification-withdraw`) is never blocked, deletes every capture, and an earned reward is never revoked.
    CR-086: the in-app camera (ML Kit on-device face detection, C17 X18) only GUIDES the capture — never an approval
    signal (rule 6, CR-073). Both consents are offered as in production; recording the training consent collects
    nothing. The DEV-only erase (0144) refuses outside a database marked `dev`. Never record a biometric approval or
    open training use or the reward without the owner's recorded decision and counsel's answers.**
    **CR-084 (owner, 2026-12-10): the ONE exception to rule 59 — DEV synthetic accounts may carry photos of three named,
    CONSENTING adults (Ammu on the `woman` accounts; Ravi and Subh on the two `man` accounts), metadata stripped, listed
    in `tests/hosted/consented_photos_manifest.json` and removable with `seed_consented_photos.py --remove`. Never their
    names or other details, never a real account, never beta or production, never anyone else's photo.**
    **CR-074 (2026-12-05): the You tab is THREE destinations — Edit your story (ONE editor for photos, answers, about
    you, Secret Spark and a Preview built from APPROVED photos only; its minimums are CR-075's), Safety & privacy (the CR-063 banner and statuses,
    safety, privacy and account rows) and Membership & Connect Minutes (the SERVER's plan; Premium and Connect Minutes
    "Not available yet" — no price, purchase, balance or Boost until the pricing gate opens; the brief's Connect Minutes
    model vs the draft's Boosts is an OPEN owner decision). Photo editing is ONE component (`PhotoGridEditor`); About you
    lists only fields the server stores, each labelled by what `discovery-feed` actually serves.**
    **CR-079 (owner, 2026-12-09): ABOUT YOU — structured details live in `app.profile_details`, written ONLY by
    `app.set_profile_details` (the whole set, validated) and read by another person ONLY through
    `app.public_profile_details`, which serves a value ONLY when its own `*_public` flag is on. Never a hidden value, the
    matching category, a date of birth or "Interested in". Gender identity stays on `app.profiles` (M0 10.1's options,
    one shared list, ONE change per 90 days, audited without values); "Interested in" stays `seeking_genders`; trans
    status is a separate display attribute, never a matching input (rule 20). Orientation, religion, ethnicity and
    relationship style are SENSITIVE: private by default; their consent design and privacy assessment are OPEN and never
    reported done. "Looking for" is PROMPTED, NEVER BLOCKING (owner, 2026-12-10, policy v3 `require_intent = false`
    — the switch stays policy data; never an eligibility filter between two people). "Looking for" is ALWAYS PUBLIC once set (0136
    trigger — never a toggle). PROFILE ESSENTIALS are six SERVER facts (name, age, gender identity, "Interested in",
    "Looking for", approximate location), counted "n/6" and never a DISCOVER gate; optional fields are NEVER counted or warned
    about. Statuses: Visible / Matching only (gender by default, "Interested in" always) / Private. Trans disclosure is
    the "Show that I'm trans" switch NESTED in the gender sheet — off by default, never inferred, never matching. The structured fields live on the
    PROFILE DETAILS panel (two-column tiles, Public/Private marks that tell the truth — age is PUBLIC), edited in bottom
    sheets that save ON CLOSE, never as long forms on Edit your story.**
    **CR-080 (owner, 2026-12-10): "INTERESTED IN" HOLDS BOTH WAYS in Discover (0137), as in Game Now — the subject's
    preference must include the viewer's category; none stated is "everyone". NO REQUEST UNTIL THE SIX ESSENTIALS ARE
    COMPLETE: a Spark (`like`/`invite_to_play`) and joining Game Now are refused 403 `profile_essentials_incomplete`
    (TWE01) inside the DOMAIN functions, by `app.may_send_requests` over `app.profile_essentials` (the ONE definition;
    "age" is the profile's shown age, 0138) and the append-only policy switch `require_essentials_to_send` (v4). NEVER
    gated: a pass, accepting or answering, invitations inside an existing match, chat, calls, dates and every safety
    path. It is NOT a Discover gate — nobody leaves Discover for a missing essential. The app explains from the
    server's readiness `essentials` or refusal (never its own guess) and offers "Complete my profile".**
    **CR-082 (owner, 2026-12-10): HEIGHT and the three LIFESTYLE answers (smoking, drinking, cannabis) are ESSENTIALS
    too — TEN in `app.profile_essentials` (0139), counted "n/10", required to SEND a request and never a Discover gate.
    Mandatory to PROVIDE, NEVER to SHOW: each keeps its own visibility switch, private by default; "Prefer not to say"
    is an answer. EDIT YOUR STORY holds no profile details (amends CR-074's "ONE editor"); "Complete my profile" opens
    Profile Details.**
    **CR-083 (owner brief, 2026-12-10): the You tab is the PROFILE DASHBOARD — three SEPARATE destinations: the photo's
    pencil and the Edit Story card open EDIT STORY; the filter icon and card open DATING PREFERENCES (existing
    preferences only, each showing its STORED value or "Couldn't load", never a default); the gear opens ACCOUNT
    SETTINGS (Personal details = Profile Details, notifications, language, region, Safety & privacy, sign-in). No
    metric, verified badge, Premium promotion, pause, last-active or AI switch is shown — none is real.**
    **CR-078 (2026-12-06; AMENDED by the owner 2026-12-09): DISCOVER OPENS ON THE STORY — no cover, no "open story"
    tap (the owner retired it). The header is the ivory title + Filters; Pass is "Pass on this profile"; Spark still
    confirms on the sheet. The story is THREE chapters, each headed by its NAME alone (no dots, no arrows;
    announced as ONE sentence); order P1 Q1 P2 Q2 P3 Q3 P4 (`storyOrder`), the name UNDER the hero. NO verified badge (rule 64). Loading, empty, error and
    photo-unavailable states keep the aurora and never show a grey block or an error code.**
    **CR-077 (2026-12-06): CHEMISTRY FIELD — main screens stand on ONE shared painted background,
    `TwinninChemistryBackground` (discover/play/connections/you/onboarding/safety/neutral): background only (no text,
    control or data, ignores pointers, no semantics), low opacity, ONE slow drift per field (never per row), still under
    reduced motion, never animated on safety, never a blur. It may reflect only a state the screen already knows. Rows
    and fields over it stay OPAQUE (rule 27). Tests run it still (`flutter_test_config.dart`).**
    **CR-076 (owner, 2026-12-05): CHEMISTRY THEATRE is the visual direction** (`TWINNIN_CHEMISTRY_THEATRE_DESIGN.md`).
    Backdrops are PAINTED layers (`theatre_backdrop.dart`) that never carry text, controls, logos or data; ROSE and TEAL
    mean two people and are never a state colour or a fill; gold stays an accent. Discover opens on the person's STORY (CR-078
    amendment); a Spark is confirmed on an opaque sheet that says it does not open chat. The duo stage
    shows who is playing and NEVER whether the other has answered (rule 29); renderers keep their own composition (rule
    79). No verified badge, no invented chemistry data or connection states. CR-076 supersedes CR-069's removed Welcome line.
    **CR-075 (owner's APPROVED decision, 2026-12-05): EVERY PROFILE NEEDS SIX PUBLIC PHOTOS AND THREE ANSWERED
    QUESTIONS.** The minimums are VERSIONED, APPEND-ONLY policy data (`policy.profile_requirements`), never compiled in.
    Discover and Game Now need them with APPROVED photos only, through the ONE definition `app.profile_completeness` —
    never restate it. Onboarding counts approved + uploaded waiting photos (a claimed slot with no upload is not a photo);
    the SERVER records the finish (`app.complete_onboarding`) and never un-records it: a profile that later drops below
    leaves Discover and is DIRECTED to Edit Your Story, never sent back through onboarding. Removing required content is
    EXPLAINED, never blocked. A Secret Spark never counts. The app shows the server's counts and decides nothing;
    without them nothing counts as met. Supersedes CR-074's "completion is a suggestion".
    **CR-063 (approved 2026-11-27) amends rules 64, 22 and 71 for the person's OWN You tab ONLY: a combined
    account-status banner ("Partially verified" / "Not finished yet", DERIVED from the separate statuses, which stay
    separate below it), bordered rounded status cards and setting rows, and the `YouPalette` tints. Never show that
    banner, or anything like it, to another user, on a profile, a card or in Discover (`test/you_tab_test.dart`).
    Twinnin has no passwords: never offer one.**
    **CR-064 (2026-11-27): there is NO offline demo — a build with no configuration refuses to start, debug
    included. Run the app with `Implementation/app/run_dev.ps1` (DEV, synthetic data only). Never reintroduce a fallback.**
    **CR-065 (2026-11-27): the premium black-and-gold identity (`BrandGold`, from the owner's reference project) is
    now APP-WIDE (owner, 2026-11-28): the app is DARK regardless of the system setting, through the shared tokens and
    components (filled pill = gold metal, back = gold-edged circle, active tab gold + filled glyph) — this supersedes
    rule 22's "not dark everywhere" for the app. Game renderers keep their own composition, material and light (rule
    79); semantic state colours stay. New UI uses the shared tokens/components, never a one-off colour. Never invent a legal
    URL: the Welcome legal footer shows only when TWINNIN_TERMS_URL and TWINNIN_PRIVACY_URL are both configured.**
    **Physical-device testing is DEFERRED to project end — emulator only; never ask for a phone. `device_ui.py` never reads, taps or prints a
    screen Twinnin does not hold.**
    **Functional completion (2026-11-25/26, M11H): ESCALATION is a private, final per-person answer; the level rises
    only on two yeses within the ceiling read NOW, the answer is the constant `recorded`, and the audit records the
    raise, never a decision (TDD E2). GAME NOW pairs only people Discover would show each other BOTH ways; a non-start
    is revealed only at the fixed deadline (rule 29). Escalation and Game Now timings are PROVISIONAL policy rows —
    never compiled in. UNMATCH records no block and tells nobody why; UNBLOCK restores nothing. Comfort is a SETTING
    (no onboarding step without a CR, rule 19). Sign-out revokes this device's push token first. Every stage's Safety
    control opens Report/Block with the session as context. (Invitation links were removed by CR-061.)
    A review session is adopted once per process.**
    **Product owner decisions (2026-11-26, M11H checkpoint 2): IN-CALL GAMES reuse the five games through the ORDINARY
    invitation/session path (`calls-game`, `app.invite_in_call`); a game never touches the call (media key, room, token,
    state) and ending a game never ends a call — the session outlives the call, resumable from Play. REACTIONS are the
    four fixed TEXT keys (`app.round_reaction`), only for a REVEALED round, shared stage chrome (never a renderer axis),
    one row that must never overflow a renderer (`test/reaction_layout_test.dart`); free text only in the persistent
    chat after mutual Keep Talking. The Game Now push (`game_now.found`) names nobody and no game, is sent to BOTH at
    pairing, and is withdrawn at delivery once the card is no longer open for its recipient. The four timings are
    APPROVED policy rows (3 rounds · 10 min · 45 s · 24 h), still never compiled in. Level names stay English. Turn-based
    stays as built (no mode selector, deadline or turn push).**
    **SY-12 copy offers a REQUEST for access, export or deletion — never the act — while those workflows are inactive.**
    **`fr_review.py inventory` fails closed: an unsuccessful DEV read never rewrites the inventory.**
    **A device capture needs Twinnin to hold WINDOW FOCUS (the notification shade does not change the top activity).**
    **The legacy hosted
    `e2e_matching.sh` is retired (`tests/retired/`); M6 matching coverage lives in `new_user_match_e2e.py`, held by
    `matching_coverage.sh`.** **Monetization DIRECTION (2026-11-20): one monthly subscription + optional paid Profile
    Boosts, for a separate milestone after M11 readiness — prices UNAPPROVED, no billing, pricing gate NOT opened.** Deletion probes on DEV run
    only inside a rolled-back transaction.
    **fr-CA (2026-11-19): approved by the PRODUCT OWNER as EDITORIAL APPROVAL — never described as
    independent linguistic certification**; specialist checks (Indigenous terminology, privacy/legal
    consent, official crisis-resource names) stay OPEN. The French gap ratchet is **0**: new English copy
    lands with approved French or not at all. **User-facing copy is never a literal in a widget**
    (the Play files are pinned by `test/play_copy_test.dart`; game titles stay English by decision).
    **fr-CA review is recorded ONLY in `l10n/fr-review/ledger.json`** — a named, registered human reviewer
    and a SHA of the exact English + French pair; an edit after review is STALE and fails CI. A database
    `status = 'reviewed'` with a label such as `authored-pending-fr-review` or `m7-*` is **not** review.
    Claude never registers a reviewer or writes a ledger entry on its own. **Game titles are not
    translated** until approved fr-CA game names exist. **CR-053:** a `503 region_not_pinned` is retried ONLY on `regionRetrySafeEndpoints`
    (read-only or idempotent by the server's contract), at most twice — never on a call start/accept,
    vote, like, report, block, invitation, Keep Talking or profile/media write; the server guard is
    never softened. **Device journeys tear down their own synthetic location cells**
    (`device_teardown.py`) — never clean discovery by hand. **`device_ui.py` never asserts a stale
    tree**: an unreadable dump is reported as unreadable.
    **CR-050:** to other users a RESTRICTED and an INELIGIBLE counterparty are indistinguishable
    (both listed read-only, both hidden from matches, the same refusals) — never reintroduce a
    difference. **SF-09 never interrupts a `ProtectedSurface`** (Help, the notice and appeal, safety
    resources, and data rights when built). **Hosted test isolation is by the suite's OWN data**
    (its own catalogue, a fresh pair) — never by changing server selection or validation.
    **Report passed, failed and NOT EXECUTED tests separately; not executed is never a pass.** **CR-047 is
    BUILT AS APPROVED on DEV:** `app.restricted_for` beside `app.is_interactive()` (never inside
    it); a restriction refuses only what `policy.restriction_capabilities` lists, and **never** a
    `never_restricted` capability (block, report, safety resources, check-in, trusted share, the
    notice and appeal, data rights, Help); **restriction capabilities live in their own catalogue
    and must never enter the entitlement catalogue**; every consumer endpoint is classified in
    `_shared/restriction.ts` (unlisted = refused); the restricted person is told
    `account_restricted`, everyone else only what a block tells them; the rationale, operator,
    report and reporter never reach the person, a log or the ledger; an appeal is decided only by
    a safety lead who did not apply the restriction. **No HMAC re-registration control.**
    **CR-049 is a DRAFT: no real-user environment exists or may be created until it is approved
    and its preconditions pass.** **Unassigned roles are not staffed readiness.** **CR-047 enforcement is a MANDATORY PRE-BETA
    SAFETY GATE** (M11), never optional. **A closed beta has real people, so it needs a CR lifting
    rule 3 for a beta environment** — nothing in M11 touches a real person before that CR and the
    privacy/legal gates. **Unexecuted hosted suites are never passes**; the hosted game-session
    suite passes 81/81 by its own isolation (M11-F). **An automated security run is never reported
    as a penetration test.** **CR-051: throttling is a THIRD gate in `serve()` beside eligibility and
    restriction, its numbers are policy rows, and a protected safety path is NEVER throttled; a
    repeat report while open is MERGED, never discarded; a report needs an interaction context and
    a stranger and a nonexistent id get ONE identical refusal.** Shared secrets are compared only
    through `_shared/secret.ts`. `deploy_function.py` takes `verify_jwt` from `config.toml` — never
    hard-code it. Test reports are closed through the audited review path, never deleted.
    **Inside Edge Functions `SUPABASE_DB_URL` is a DIRECT connection, not the pooler** (CR-052);
    `TWINNIN_DB_POOLER_URL` is now SET on DEV (CR-052 adopted, pool size 25); roll back only with
    `tests/hosted/pooler_mode.py rollback`, which verifies by connection holder. **The OS notification
    permission is NEVER requested at launch or during onboarding** — only from the Notifications toggle
    or the one-time offer after the first mutual match (never while restricted). **A device capture is
    taken only when Twinnin is the foreground app** — never another app's screen. A DEV setting switched for a
    test is restored in `finally` and verified. Protected-path 5xx under saturation is a RELEASE BLOCKER.
    **Load tests on shared DEV are bounded and circuit-broken**; a MODELED latency is never reported
    as a measured one, and DEV capacity is never presented as production capacity. A provider switch on DEV is recorded by secret DIGEST, restored in
    `finally` and verified independently — a key is never read, printed or committed. **CR-047 is APPROVED and NOT IMPLEMENTED** — never
    report enforcement as built; its HMAC re-registration control may not be built before C16
    retention and a privacy assessment are approved, and never infers identity across unrelated
    accounts. **CR-048:** the only support notification is the content-free `support.reply` —
    no case text, category, escalation status or id; authorization re-checked on opening.
    **The pricing/packaging gate is not opened** and is never marked complete by implication. **Analytics cells are closed ISO weeks, each suppressed on its own, with
    no totals of any kind — a suppressed cell must never be recoverable by subtraction (0079).**
    **Help & support is never gated** (`account.support` is protected): an operator reaches a
    person only through a request that person opened — **there is no search** — and diagnostics
    are states and counts of the requester's own account, audited with the case as purpose.
    **Test-environment defects are fixed by isolation, never by changing product limits** (the
    20-candidate feed). Enforcement is **CR-047 — a separate account-restriction gate; never
    overload or rewrite `app.is_interactive()`**, and nothing is built until its capability
    matrix is approved. **An experiment flag never decides a protected outcome** (safety,
    eligibility, consent, moderation, entitlement, pricing, location, intensity, chemistry —
    refused by trigger and by `tests/ci/flags_never_decide.sh`); a person who is not
    interactive is never in an experiment; assignment is computed, never stored. **Analytics
    are counts by jurisdiction and locale derived server-side — never per person, never
    client-reported — and a small cell is suppressed, never shown.** M9-C: the trusted contact is told only the
    approved neutral sentence, never the counterparty, never a location; quiet hours may hold
    the reminder but **never the escalation**; and **production contact delivery fails closed**
    until a provider is decided and entered in C17.

## Scope discipline

- Do not create files outside the active milestone's declared deliverables.
- Do not add dependencies, providers, or paid services before the milestone that requires them
  (Milestones 6).
- Treat M0 section 3 as frozen. Anything in 3.3 is out of scope and needs a change request.
- Prefer amending an existing deliverable over creating a new document.
