# M1 — Screen Inventory

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | For M1 final approval | 2026-10-15 | Product / Design / Engineering |

M1 scope item **3**. The complete set of screens for the MVP defined in M0 v1.0 §3.

**161 entries** across 10 areas (was 156; the six additions and the reclassifications are listed in `M1-Screen-Classification.md` §6). Of these, **71 are P0 unique screens** — the number to plan M3 and M4 against.  Each carries a stable ID used by every other M1 deliverable,
by the low-fidelity prototype, and by M2/M3 design files.

**Counting rule.** A screen is one navigational destination. Locale variants and jurisdiction
policy variants are **not** separate screens (M1-UX-Architecture §5) — they are states of the
same screen and are enumerated in `M1-State-Model.md`. Game round surfaces are counted once per
game, because FDD 5.7 requires a distinct renderer and interaction model per game and they are
not variants of a shared screen.

Legend — **Ctx**: R root tab · S sheet · F full-screen context · I blocking interstitial · T terminal.

---

## ON — Onboarding & Identity (21)

| ID | Screen | Ctx | Notes |
|---|---|---|---|
| ON-01 | Splash | F | Resolves session, release state, force-update |
| ON-02 | Welcome / value proposition | F | Leads with the game differentiator, not the feed |
| ON-03 | Sign up or log in | F | |
| ON-04 | Email entry | F | |
| ON-05 | Phone entry | F | |
| ON-06 | Verification code | F | |
| ON-07 | Password set | F | Passkeys are post-MVP (M0 §3.1) |
| ON-08 | Date of birth entry | F | |
| ON-09 | Under 18 — registration ended | T | Terminal. No retry loop, no waitlist (M0 §4.1) |
| ON-10 | Resolving your region | F | Server-side resolution interstitial (FDD A3) |
| ON-11 | Not available in your region — waitlist | F | Captures locale + coarse region only |
| ON-12 | Waitlist confirmed | T | |
| ON-13 | Age check explainer | F | Method-agnostic shell; states what will and will not be kept |
| ON-14 | Biometric consent | F | **Jurisdiction-conditional. Never a sheet** (§3.3). Pre-capture, explicit |
| ON-15 | Face check capture | F | Provider-hosted or in-app; must be localized |
| ON-16 | Document capture | F | Escalation path |
| ON-17 | Choose a different method | F | Non-biometric alternative; always reachable from ON-13 |
| ON-18 | Checking — pending | F | May be long-running; backgroundable |
| ON-19 | Check failed — retry | F | |
| ON-20 | Additional verification needed | F | Escalation per jurisdiction threshold |
| ON-21 | Verification support / appeal | F | |

## PB — Profile Build (18)

| ID | Screen | Ctx | Notes |
|---|---|---|---|
| PB-01 | Display name | F | |
| PB-02 | Photos — grid | F | Enforces 2–6 (FDD 5.2) |
| PB-03 | Photo crop & reorder | F | Primary photo selection |
| PB-04 | Photo review pending | F | Moderation queue state (TDD 13) |
| PB-05 | Photo rejected | F | Reason, policy link, replace |
| PB-06 | Gender identity | F | 9 options + self-describe (M0 §10.1) |
| PB-07 | Self-describe + matching category | F | **The matching category is required** — without it the user is undiscoverable (M0 §10.1) |
| PB-08 | Trans visibility | F | Optional, user-controlled, skippable (M0 §10.2) |
| PB-09 | Who you want to meet | F | Multi-select incl. `everyone` |
| PB-10 | Age range & distance | F | |
| PB-11 | Relationship intent | F | Displayed, not a hard filter (M0 §10.5) |
| PB-12 | Interests | F | Controlled taxonomy, 60–100 tags |
| PB-13 | Prompts & bio | F | |
| PB-14 | Comfort level | F | Default intensity ceiling, user-set |
| PB-15 | Notifications primer | F | Precedes the OS prompt |
| PB-16 | Location primer | F | Explains coarse use; exact location never shared (FDD 5.3) |
| PB-17 | Profile preview | F | As others will see it |
| PB-18 | You're in | F | Entry to Discover |

## DS — Discover (10)

| ID | Screen | Ctx | Notes |
|---|---|---|---|
| DS-01 | Discover feed | **R** | Card stack; pass / like / invite to play |
| DS-02 | Full profile | F | Paged photo story (FDD 5.2) |
| DS-03 | Filters | S | |
| DS-04 | Invite to play — game picker | S | |
| DS-05 | It's a match | F | **Play is the primary action** (FDD 5.4) |
| DS-06 | No one nearby yet | R | Empty state; routes to Game Now and turn-based |
| DS-07 | You're all caught up | R | Exhausted-for-now state |
| DS-08 | Report or block | S | From profile |
| DS-09 | Why am I seeing this? | S | Eligibility explainer; no exact distance |
| DS-10 | Preferences shortcut | S | From empty states |

## PL — Play (34)

| ID | Screen | Ctx | Notes |
|---|---|---|---|
| PL-01 | Play hub | **R** | Game Now, invites, active sessions |
| PL-02 | Game catalog | F | |
| PL-03 | Game detail | F | How to play, duration, intensity |
| PL-04 | Game Now — availability | F | Join the pool |
| PL-05 | Game Now — searching | F | Must be honest about wait, not a fake spinner |
| PL-06 | Game Now — player found | F | Accept / decline (FDD 5.5) |
| PL-07 | Game Now — no one available | F | **First-class surface** (P5); routes to turn-based and Discover |
| PL-08 | Invite sent | F | |
| PL-09 | Invite received | F | |
| PL-10 | Invite expired or declined | F | Non-attributing |
| PL-11 | Choose mode — live or turn-based | F | Where supported (FDD 5.6) |
| PL-12 | Lobby & ready check | F | Both players, game, duration, intensity, ready state |
| PL-13 | Session shell | **F** | Immersive; tab bar suppressed; explicit-exit only |
| PL-14 | Round — Would You Rather | F | Distinct renderer (FDD 5.7) |
| PL-15 | Round — Red Flag / Green Flag | F | Distinct renderer |
| PL-16 | Round — Guess Me | F | Distinct renderer |
| PL-17 | Round — Chemistry Cards | F | Distinct renderer |
| PL-18 | Round — Who Is More Likely | F | Distinct renderer |
| PL-19 | Answer locked — waiting | F | Shared across games |
| PL-20 | Reveal | F | Per-game choreography; one navigational destination |
| PL-21 | Score update | F | |
| PL-22 | In-game chat & reactions | S | Reactions early, free text on unlock (FDD 5.8) |
| PL-23 | Escalation request | S | **Private** (P2) |
| PL-24 | Escalation response | S | **Private**; declining is never penalised or attributed |
| PL-25 | Level complete | F | |
| PL-26 | Chemistry result | F | Session score, highlights, progression |
| PL-27 | Keep Talking decision | F | **Private, bilateral**; states what connecting unlocks (§4.3) |
| PL-28 | Keep Talking — waiting | F | Must not imply the other's answer |
| PL-29 | You're connected | F | Celebration; entry to chat |
| PL-30 | Session closed | F | **Non-attributing** (T6) |
| PL-31 | Turn-based — your turn | F | |
| PL-32 | Turn-based — waiting for them | F | |
| PL-33 | Partner disconnected | F | Live only; offers convert-to-turn-based or end |
| PL-34 | Leave game? | S | Confirmation stating the consequence to the other player |

## CN — Connections, Chat & Calls (14)

| ID | Screen | Ctx | Notes |
|---|---|---|---|
| CN-01 | Connections list | **R** | |
| CN-02 | Upcoming dates strip | R | Pinned above the list when a plan is confirmed (§2.1) |
| CN-03 | Matched, not connected | R | Limited row: play, no chat |
| CN-04 | Chat thread | F | Delivery and read state (FDD 5.11) |
| CN-05 | Chat — just connected | F | Empty state; suggests a game or an opener |
| CN-06 | Message actions | S | Copy, report |
| CN-07 | Request a call | S | Voice or video |
| CN-08 | Call request received | I | Accept / decline; unsolicited calls are blocked (FDD 5.11) |
| CN-09 | Call — voice | F | Mute, speaker, end, report |
| CN-10 | Call — video | F | Camera controls, end, report |
| CN-11 | Call ended / missed | F | |
| CN-12 | Connection profile | F | |
| CN-13 | Unmatch? | S | States what is lost; irreversible (T7) |
| CN-14 | Connection ended | F | |

## DT — Dates (19)

| ID | Screen | Ctx | Notes |
|---|---|---|---|
| DT-01 | Plan a date | F | Entry from a Connection |
| DT-02 | Date type | F | Dinner, coffee, drinks, movie, activity, outdoors, custom |
| DT-03 | Date type unavailable | S | Drinking-age gate; **both users, venue jurisdiction** (M0 §4.1) |
| DT-04 | Venue & activity suggestions | F | |
| DT-05 | Venue detail | S | Price in the **venue's** currency (FDD A5) |
| DT-06 | Date & time | S | |
| DT-07 | Review & send proposal | F | |
| DT-08 | Cross-border notice | **I** | Blocking, pre-confirmation. States the travel requirement; gives no admissibility advice (FDD A5) |
| DT-09 | Proposal sent | F | |
| DT-10 | Proposal received | F | Accept / counter / decline |
| DT-11 | Counter-propose | F | Creates a new immutable version (TDD 11) |
| DT-12 | Date confirmed | F | Only on bilateral acceptance of the current version |
| DT-13 | Date detail | F | Manage, cancel, change |
| DT-14 | Add to calendar | S | |
| DT-15 | Directions & rideshare | S | Deep links |
| DT-16 | Share with a trusted contact | F | Opt-in; only user-approved details (FDD 5.13) |
| DT-17 | Safety check-in | I | Scheduled; recipient-local time (FDD A7) |
| DT-18 | How did it go? | F | Private post-date feedback |
| DT-19 | Date cancelled | F | |

## BK — Booking (4)

| ID | Screen | Ctx | Notes |
|---|---|---|---|
| BK-01 | Booking handoff | F | Deep-link to venue or provider |
| BK-02 | Booking status | F | **Never implies a reservation exists without partner confirmation** (FDD 7) |
| BK-03 | Booking unavailable here | S | No partner in this jurisdiction; plan still stands |
| BK-04 | Booking failed | F | Plan remains confirmed; booking state is separate (FDD 5.12) |

## SF — Safety & Moderation (9)

| ID | Screen | Ctx | Notes |
|---|---|---|---|
| SF-01 | Report — category | F | |
| SF-02 | Report — details | F | Bounded evidence capture (TDD 13) |
| SF-03 | Report submitted | F | No outcome promise, no timeline promise |
| SF-04 | Block — confirm | S | Synchronous across all channels (T8) |
| SF-05 | Blocked accounts | F | |
| SF-06 | Safety centre | F | Reachable in one gesture from any person-bearing surface (P4) |
| SF-07 | Emergency & support resources | F | Per-jurisdiction config (M0 C10) |
| SF-08 | Moderation notice | I | Enforcement action against this user |
| SF-09 | Account restricted | I | Scope of restriction, appeal path |

## AC — Account & You (14)

| ID | Screen | Ctx | Notes |
|---|---|---|---|
| AC-01 | You | **R** | |
| AC-02 | Edit profile | F | |
| AC-03 | Photos — manage | F | Reuses PB-02/03 patterns |
| AC-04 | Dating preferences | F | |
| AC-05 | Comfort & intensity | F | |
| AC-06 | Notifications | F | Granular, plus OS state (FDD 5.14) |
| AC-07 | Language | F | Switch without reinstall or logout (FDD A2) |
| AC-08 | Privacy & your data | F | Data-rights requests; regime-driven (TDD B10) |
| AC-09 | Your consent records | F | Including biometric consent and revocation |
| AC-10 | Region status | F | Current jurisdiction, what it affects |
| AC-11 | Re-verification needed | I | After a jurisdiction change (FDD A3) |
| AC-12 | Premium | F | Single SKU; CAD or USD (M0 S6) |
| AC-13 | Help & support | F | |
| AC-14 | Deactivate or delete | F | |

## SY — System & Cross-cutting (13)

| ID | Screen | Ctx | Notes |
|---|---|---|---|
| SY-01 | Offline | — | Persistent banner + per-surface degradation |
| SY-02 | Reconnecting — in session | I | High-stakes; the other player is waiting (P1) |
| SY-03 | Maintenance | I | |
| SY-04 | Force update | I | |
| SY-05 | Something went wrong | — | Generic recoverable error |
| SY-06 | Permission — camera | S | Rationale + settings deep link |
| SY-07 | Permission — microphone | S | |
| SY-08 | Permission — location | S | |
| SY-09 | Permission — notifications | S | |
| SY-10 | Permission — photos | S | |
| SY-11 | Session expired — sign in | F | |
| SY-12 | Suspended — action unavailable | I | Jurisdiction re-resolution (§5.1) |
| SY-13 | Legal — terms, privacy, consent text | F | Per locale, per jurisdiction |

---

## Totals

| Area | Count |
|---|---|
| ON Onboarding & Identity | 21 |
| PB Profile Build | 18 |
| DS Discover | 10 |
| PL Play | 34 |
| CN Connections, Chat & Calls | 14 |
| DT Dates | 19 |
| BK Booking | 4 |
| SF Safety & Moderation | 9 |
| AC Account & You | 14 |
| SY System & Cross-cutting | 13 |
| **Total** | **156** |

By context: **8** root/tab surfaces · **110** full-screen · **24** sheets · **10** blocking
interstitials · **2** terminal · **2** non-navigational (persistent banner, inline error).

### Priority and uniqueness

This document is the flat inventory. **`M1-Screen-Classification.md` is the companion that
classifies every entry P0/P1/P2 and unique vs state/variant/sheet/interstitial**, and it is the
document to plan from:

| | Count |
|---|---|
| Entries in this inventory | 161 |
| **P0 unique screens** | **71** |
| of which M3 owns | 61 |
| of which M4 owns (incl. 5 irreducible game renderers) | 10 |
| P0 sheets | 17 |
| P0 states / variants | 54 |
| Blocking-interstitial family | 1 family, 14 content variants |
| P1 deferred | 2 |

### Observations for M2 and M3

- **Play is 22% of the inventory** and contains all five distinct game renderers. It is the
  largest and highest-risk design area, consistent with M4 being the gated prototype milestone.
- **Onboarding and identity together are 39 screens — 25% of the product** before a user sees a
  single candidate. This is the direct cost of M0's jurisdiction and assurance model, and it is
  where funnel loss will concentrate (M0 §6.3 guardrail).
- **10 blocking interstitials** is high. Each one stops a user, so M2 should treat them as a
  single designed family rather than eleven independent screens.
- Only **8** surfaces are root-level. The IA is deliberately shallow at the top and deep inside.

---

## Status

M1 deliverable 2. No M2 work, no scaffolding, no application code, no infrastructure.
