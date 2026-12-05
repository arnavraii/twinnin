# TWINNIN — UI/UX Redesign and Match-to-Chat Implementation Guide

**Status:** Product direction approved; **implementation and verification pending**. This document is a specification, not evidence that the features are already built.  
**Audience:** Claude working in the **existing** TWINNIN Flutter/Supabase repository.  
**Purpose:** Complete the black-and-metallic-gold redesign inspired by the product owner's Hinge, Bumble and PURE references, **and implement the newly approved Match → Play → Chemistry → mutual Keep Talking → Chat rule**. Preserve everything else that already works.

> **Execution instruction:** Continue screen by screen without routine design approvals. The visual redesign is largely frontend-only; **the chat-unlock rule is an explicitly approved functional exception and must be enforced on the server**. Never claim completion based on a mockup or a disabled button. Stay on synthetic DEV accounts and Android emulators. Do not create a beta/production environment.

## 1. Product vision and non-negotiable flow

TWINNIN is an adults-only (18+) game-first dating app: **Play. Connect. Feel the Chemistry.** It is not a conventional swipe-first app. Reference screenshots illustrate good patterns—large photography, progressive onboarding, clear navigation, well-organized account and safety pages—but **must not be copied pixel-for-pixel**, including competitor wording, art, trademarks or proprietary interactions.

**Approved primary connection journey:**

1. Two eligible people mutually like one another using the existing matching system.
2. A **match** appears, but private text chat is **locked** for this newly matched pair.
3. Either person can invite the other to one of the **five existing free multiplayer games**.
4. Both participants finish a valid shared game; show the existing chemistry result.
5. Each independently chooses **Keep Talking** (or the existing neutral alternative).
6. Only after **both** choose Keep Talking, and all normal safety/eligibility checks still pass, the server unlocks **free persistent chat**.

A match, invitation, accepted invitation, started game or one-sided Keep Talking decision **never unlocks chat on its own**. Do not reveal a private decline, undecided state or which person declined. Existing unlocked conversations must remain unlocked; do not delete or retroactively lock them.

**Game Now is a separate path.** It pairs eligible people for games under existing Game Now rules; do **not** silently create a mutual-like match merely because Game Now paired them. Preserve its existing mutual Keep Talking and connection-creation semantics. Map the current behavior before making changes and explicitly test both paths.

## 2. Visual system — black and metallic gold

Reuse the approved TWINNIN/Narrate-derived centralized Flutter tokens and existing components; do not build a conflicting second theme.

| Token | Reference | Usage |
|---|---|---|
| Primary background | `#090909` | Main canvas |
| Surface | `#1C1C1E` | Cards, panels, dropdowns |
| Secondary surface | `#252525` | Inputs and selected rows |
| Deep bronze | `#9A6E00` | Gradient shadow |
| Metallic gold | `#D4A017` | Primary actions and highlights |
| Bright gold | `#EBC84A` | Active accents and progress |
| Champagne | `#F5E5AE` | Softer highlights |
| Primary text | `#F7F4EE` | Text on dark surfaces |
| Secondary text | `#B8B1A3` | Supporting text |

Gold is an accent, not a blanket fill. Use restrained metallic gradients, subtle shadows, readable typography, spacious cards and prominent **approved** profile photos. Use a serif only sparingly for major headings; use readable sans-serif for controls and body. Keep logo as a placeholder until the owner supplies an asset; background art is replaceable and must not contain baked-in text or controls.

### Visual acceptance criteria

- Consistent visual hierarchy, icon language, spacing, card radius, button height and active states throughout onboarding and four main tabs.
- One obvious primary action per screen; no cluttered clusters of buttons.
- Contrast, safe areas and accessible touch targets (prefer at least 48 dp); support existing English/fr-CA strings without changing approved copy.
- No clipping, overflow, keyboard obstruction or hidden controls on small/medium Android emulators at normal and enlarged text scales.
- Distinguishable loading, empty, pending, locked, disabled, error and restricted states.
- Respect reduced-motion preferences; never fabricate profile data, badges, completion percentages or availability.
- Photos visible to other users must be approved under existing server rules.

## 3. Screens and design requirements

### P0 — Four daily-use tabs

#### 3.1 Discover

- Make approved portrait photos the visual focus; show only allowed name, age, bio, interests and other backend-permitted information.
- Use an elegant full-profile view with a clear **Invite to Play** action; do not introduce Roses or replace game-first discovery with swiping.
- Keep eligibility, mutual discovery, location privacy, account restrictions, jurisdiction suspension, blocking and photo approval exactly server-authoritative.
- When mutual likes produce a match, display an **It's a Match** state and **Play a game to unlock chat** CTA; do not imply messaging is already available.

#### 3.2 Play

- Lead with a **Game Now / Find a Player** hero, then **Continue Playing**, then distinctive cards for the five existing games.
- Make game introductions, choices, reveals, reactions, escalation and chemistry results visually cohesive. Do not change questions, answers, level names, game titles, scoring, timing or consent rules.
- Preserve session restoration, report/block inside games, privacy of choices and call/game synchronization.
- Clearly distinguish games invited from a mutual-like match from games initiated through Game Now, without changing the existing Game Now rules.

#### 3.3 Connections and chat

- Show photo/avatar, name and **actual** connection state in the list. Distinguish **new match / chat locked**, **game in progress**, **chemistry / decision pending**, and **chat unlocked**, as supported by authoritative server state.
- For locked matches, replace the chat composer with an informative locked-state card and **Choose a Game / Invite to Play** action; keep prior permitted history and safety actions available where relevant.
- Once unlocked, show normal persistent free chat; group games, voice/video calls and date planning into compact accessible controls.
- Preserve call feature switch, E2EE, in-call games, no-phone-number policy, blocking, reporting, unmatch, restrictions and jurisdiction rules.
- **UI lock is not authorization.** The server must refuse message creation, message-send APIs, alternative client calls and any other chat-write path until the approved unlock condition is satisfied.

#### 3.4 You

- Replace a long list with a profile header, real photo, edit/preview action, and completion indicator **only if derived from actual required profile data**.
- Organize **Edit Profile**, **Dating Preferences**, **My Photos**, **Account Status**, **Safety Centre**, **Settings & Privacy**, and **Help & Support**.
- A **Membership & Boosts** row may be shown only as clearly unavailable/design-only if there is already an appropriate screen; no live purchase CTA.
- Keep actual age eligibility and photo moderation status distinct from photo/identity verification, which must not appear completed if unavailable.

### P1 — Supporting journeys

#### 3.5 Safety Centre

Group existing report/block, blocked accounts, safety resources, date check-in, trusted-contact status, Help, appeals and data-rights request entry points. Protected safety/support/data-rights paths must remain available and free even when chat is locked, an account is restricted, or a jurisdiction is suspended. Do not invent verified crisis resources or activate delivery.

#### 3.6 Onboarding, authentication and profile creation

Preserve the approved Welcome screen and the existing authentication, age assurance, invitation and jurisdiction enforcement. Use the already-requested **Country** and dependent **Province/Territory or State** dropdowns on one screen, using the existing catalogue (13 Canadian provinces/territories and 50 US states). Keep gender options and stored values unchanged but present them in a collapsible dropdown. Polish profile, interests, preferences, comfort, photo and permission screens. No invented verification or permission grants.

#### 3.7 Chemistry and game transitions

Use tasteful gold accents and restrained motion for reveals. Make the private **Keep Talking** decision and resulting connection state clear without disclosing who declined or is undecided. Do not claim the chemistry score proves real-world compatibility.

### P2 — Safe later visual enhancements

#### 3.8 My Journey (optional, private)

Show only real completed/ongoing games and existing milestones. Do not create public activity scores or invented achievements. If data is absent, record the gap instead of faking it.

#### 3.9 Membership and Profile Boosts — visual concept only

Future direction: one affordable monthly Premium subscription plus optional one-time Profile Boosts. Games, chemistry and mutually unlocked text chat remain free; preserve the separate previously agreed call/Connect Minutes concept. **No pricing, checkout, SKUs, billing SDK, entitlement changes or activation now.** No unsupported effectiveness claims.

#### 3.10 Help and guides

Style existing approved content into accessible categories (getting started, games, matching, chat/calls, safety, account/privacy). Do not rewrite content or invent services.

#### 3.11 Photo management

Present real pending/approved/rejected review states. Preserve existing on-device PhotoGuard as a **non-authoritative pre-upload warning**, with server-side human approval unchanged. No new model, hosting, automatic approval, face matching or biometric verification in this task. PhotoGuard licensing has already been treated as approved by the product owner; do not reopen that workstream.

## 4. Approved functional change — Match → Play → Chat

**This section overrides the earlier README's blanket 'frontend only' restriction, but only for this specific product change.** Before coding, inspect the current match, connection, game-session, Keep Talking, message-write and Game Now implementation; reuse existing invariants and APIs where possible. Record any required frozen-scope change request and migrations under existing project rules; the product direction is approved, but do not bypass repository change-control procedures.

### 4.1 Authoritative eligibility to unlock

For a newly created mutual-like match, the server must verify:

- The two participants are the actual members of the match/connection.
- A **shared completed game** qualifies under the existing game-completion and evidence rules.
- Both participants independently and validly selected **Keep Talking** for the qualifying flow.
- The connection is still permitted under the existing age, restriction, block, jurisdiction, deletion and safety rules.

Unlock is a server-side, atomic, idempotent state transition. Retried requests, concurrent decisions and duplicate callbacks must not create multiple conversations or unlock early. Do not trust Flutter-only flags, client-provided results or local timestamps. Use existing consent/decision records where authoritative; avoid inventing parallel sources of truth.

### 4.2 UI states and actions

| State | Presentation | Available actions |
|---|---|---|
| Mutual match, no completed game | **Play a game to unlock chat** | Choose/invite game, profile and protected safety actions |
| Invitation/game pending | Game status without disclosing private decline | Resume/participate or allowed neutral exit |
| Game completed, chemistry visible | Existing result and private Keep Talking decision | Decide; permitted game/safety actions |
| One/both decisions not mutually affirmative | Neutral waiting/closed state; no identity of decliner | Existing allowed next steps, safety actions |
| Mutual Keep Talking + all safety checks pass | **Chat unlocked** | Free persistent messaging and existing connection features |
| Existing previously unlocked conversation | Remains unlocked | All previously permitted actions |
| Blocked/restricted/suspended/ineligible | Existing neutral/safety-preserving states | Protected actions only; no unauthorized messaging |

The UI may use provisional English copy for **new** strings, but do not alter existing approved translations. Record new fr-CA items for final editorial review, which the product owner has deferred; do not claim unreviewed strings are approved.

### 4.3 Backward compatibility and migration

- Preserve all existing unlocked conversations and their message history, including across deployment, login and device restart.
- Do not remove old connection records or convert old chats into locked chats.
- Apply the new lock only to the appropriate **new** mutual-like matches, using a deterministic server rule rather than client app version.
- Preserve Game Now's distinct pairing and mutual-consent path. No automatic mutual-like match from a Game Now session.
- Keep calls, games, date planning, block/report, Help and safety access consistent with current approved rules; do not inadvertently enable a capability by creating a match.

### 4.4 Required focused functional verification

Use synthetic DEV accounts and emulator clients. Verify at minimum:

1. Mutual-like match exists but chat is locked; a direct message API attempt is refused.
2. Sending/accepting a game invitation alone does not unlock chat.
3. Partial, abandoned, mismatched or uncompleted games do not unlock chat.
4. A valid completed game plus **only one** Keep Talking decision does not unlock chat.
5. Both valid Keep Talking decisions unlock chat exactly once; messaging works afterward.
6. Decline/timeout produces neutral copy and does not leak who decided what.
7. Concurrent/repeated decisions and retries are idempotent.
8. Existing unlocked chats remain readable and writable where still authorized.
9. Blocking, restriction, ineligibility, jurisdiction suspension and unmatch still deny disallowed actions and preserve protected paths.
10. Game Now still follows its own existing connection/consent rules, with no spurious match or duplicate conversation.
11. Reopen app, sign out/in, and resume sessions without losing the authoritative lock/unlock state.
12. Existing games, calls and in-call games remain usable under their current rules.

Do not describe the feature as complete until both backend enforcement and UI states pass the relevant checks.

## 5. Hard constraints and deferred work

1. **Visual changes:** do not change business logic, API contracts, database schema or entitlement behavior **except as strictly required by section 4**.
2. **Game content:** no changes to questions, answers, titles, level names or approved content. Product owner will redesign wording later.
3. **Safety/privacy:** preserve age assurance, release/jurisdiction gating, block/report, private storage, moderation, appeals, Help and data rights. A locked chat must never lock safety features.
4. **Photo moderation:** keep server-side human approval and existing PhotoGuard warning behavior; no automatic approvals.
5. **Monetization:** defer subscription/Boost purchases, new prices and independent external penetration testing. Preserve launch-readiness gates.
6. **Environment:** DEV only, synthetic accounts only; no real-user beta, production credentials, paid hosting or external provider activation.
7. **Devices:** Android **emulator-only** throughout development. Physical Android/iOS testing is **DEFERRED / NOT RUN** for the product owner's final testing.
8. **Branding/assets:** original TWINNIN assets only. No competitor content copied into the app. Keep official logo placeholder pending asset.
9. **Localization:** preserve approved English/fr-CA text. Defer new French editorial approvals to the final content pass; track new strings honestly.
10. **Integrity:** no fake user data, secret leakage, silent offline fixture fallback, weakened security or unapproved production actions.

## 6. Implementation sequence for Claude

1. **Inspect** the current repository, `CLAUDE.md`, milestone/change-request rules and this README. Compare against actual code; mark each item **implemented / partially implemented / missing**. Do not reimplement completed work.
2. **Centralize visual components** and polish the existing Welcome, authentication and onboarding UI where needed.
3. **Redesign P0 screens** in order: Discover → Play → Connections → You, followed by P1 and safe P2 screens. Continue without routine visual approvals.
4. **Implement section 4** as a focused functional change, integrating server-side chat gating and the locked/unlocked UI with existing game and consent systems. Do not substitute a visual-only lock.
5. **Run lightweight visual checks** for styling changes; run **targeted backend, authorization and emulator regressions** for the chat-unlock change. Avoid broad unrelated campaigns, but preserve required repository CI gates and do not claim they passed unless run.
6. **Emulator evidence:** only capture TWINNIN when it has focus. Never screenshot/log personal account choosers, launcher, notification shade or unrelated apps.
7. Fix visual regressions and functional defects within approved scope; record unrelated defects rather than silently expanding the project.
8. Continue to the next screen automatically. Stop only for a genuinely new product decision, safety/security risk, destructive change, cost or change beyond this approval.
9. Build a **DEV-configured Android APK** after implementation, with no embedded secrets or silent offline test fallback.

## 7. Screen-by-screen visual checklist

- [ ] Uses centralized black-and-metallic-gold tokens.
- [ ] Has clear title, primary action and information hierarchy.
- [ ] Has adequate spacing, contrast and accessible touch targets.
- [ ] Loading, empty, error, pending, locked, disabled and restricted states are visually truthful.
- [ ] Fits small and medium Android emulators, including enlarged text and keyboard.
- [ ] Existing English/French strings render without rewriting them.
- [ ] Preserves real backend-derived states and all protected actions.
- [ ] Has a TWINNIN-only emulator screenshot.

## 8. Completion and reporting

**Visual DONE:** the four main tabs and critical supporting journeys use the approved design consistently, render cleanly on Android emulators, and have no known visual blockers.

**Match-to-chat DONE:** the new server-authoritative match/game/chemistry/mutual Keep Talking/chat rule is implemented and passes the focused checks in section 4.4. Existing chats and Game Now behavior remain intact.

**Final handoff:** provide a concise table of screens changed and files touched; completed vs pending functionality; visual screenshots; targeted tests **PASS / FAIL / NOT RUN**; CI gate status by name where run; known defects; deferred dependencies; and the latest DEV APK path. Do not present planned work as implemented or unrun checks as passed.

**Not part of DONE:** billing, independent pen testing, production or beta activation, legal sign-off, physical-device/iOS validation, final French editorial review or game-content redesign. Keep these visible as deferred gates.

---

**Final instruction to Claude:** Update the **existing** TWINNIN project; do not start a new Flutter app. Implement the approved UI/UX redesign and the **one explicit functional change** (Match → Play → Chemistry → mutual Keep Talking → Chat). Preserve every other established behavior. Continue without intermediate visual approvals; return when the implementation and targeted verification are complete, or when a genuinely blocking decision is required.
