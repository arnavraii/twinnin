# M1 — Information & Navigation Architecture

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | For M1 final approval | 2026-10-15 | Product / Design / Engineering |

Covers M1 scope items **1** (information architecture), **4** (navigation architecture) and
**5** (Dating / Connected / Couples mode transitions). Journeys and flows are in
`M1-User-Journeys.md`; screens in `M1-Screen-Inventory.md`.

Governed by M0 v1.0 (frozen), FDD v2.1 and TDD v2.1. No visual design decisions are made here —
those are M2. No application code exists.

---

## 1. Architectural principles

Six principles that the rest of M1 derives from. Each traces to a frozen requirement.

| # | Principle | Source |
|---|---|---|
| P1 | **The game is a context, not a destination.** A live game has another person waiting in it. It takes over the screen, suppresses tab navigation, and cannot be left by accident. | FDD 5.7, 6 |
| P2 | **Consent decisions are private by construction.** Escalation and Keep Talking are never shown as pending-on-the-other-person, never attributed when declined, and never surfaced as a notification the other party can infer. | FDD 5.9, 5.10, 5.13 |
| P3 | **No interaction with another person before jurisdiction and age assurance pass.** Under progressive onboarding (D-UX-02) a user may create an account and build a profile first, but an unverified account is invisible and inert: no discoverability, likes, matching, Game Now, play, chat or calls. Jurisdiction is resolved before account creation. | M0 §4.1, FDD A3, D-UX-02 |
| P4 | **Safety is reachable in one gesture from any surface containing another person.** Never behind a submenu, never paywalled. | FDD 5.13, 5.15 |
| P5 | **Turn-based is a first-class mode, not a failure state.** Low-density jurisdictions make it the default path, so its surfaces get equal design weight. | M0 §7.6, FDD 2 |
| P6 | **Every surface exists in two languages and four jurisdictional postures.** Layout is designed for the longest variant, not the English one. | M0 §8.4, FDD A2 |

---

## 2. Information architecture

### 2.1 Top level

Four root destinations. A fifth was considered and rejected — see D-UX-01 in `M1-Open-Decisions.md`.

| Tab | Purpose | Contains |
|---|---|---|
| **Discover** | Find people | Card feed, full profile, filters, invite-to-play entry |
| **Play** | The differentiator | Game Now, invites in/out, active live and turn-based sessions, game catalog |
| **Connections** | People you have connected with | Connection list, upcoming-dates strip, chat threads, calls, date planning |
| **You** | Self and system | Profile, preferences, notifications, privacy and data rights, locale, premium, safety centre, jurisdiction status, help, legal, account |

**Why Play is a root tab rather than an action inside Discover.** Game Now has no counterpart in
Discover — it is a pool you join, not a person you choose — and turn-based sessions are
long-lived objects a user returns to over hours or days (P5). Both need a stable home. Burying
them inside Discover would make the product's differentiator a secondary action behind a feed.

**Why Dates is not a root tab.** Date planning requires a connection, so the tab would be empty
for every new user and for most users on any given day. Instead: date objects live inside the
owning Connection, with an **Upcoming strip** pinned to the top of Connections once a plan is
confirmed, plus direct deep links from notifications and calendar entries. This keeps a confirmed
date one tap from app open without spending a root slot on an empty surface.

### 2.2 Hierarchy

```
Root (tabs)
├── Discover
│   ├── Feed (card stack)
│   ├── Full profile ──┬── Invite to play → game picker
│   │                  ├── Report / block
│   │                  └── Photo story (paged)
│   └── Filters [sheet]
├── Play
│   ├── Game Now ──── availability → searching → player found → lobby
│   ├── Invites (received / sent)
│   ├── Active sessions
│   │   ├── Live (resume → session context)
│   │   └── Turn-based (your turn / waiting)
│   └── Catalog → game detail
├── Connections
│   ├── Upcoming dates strip
│   ├── Connection list
│   └── Connection
│       ├── Chat thread ──┬── Call request → call context
│       │                 └── Message actions [sheet]
│       ├── Their profile
│       ├── Dates
│       │   ├── Plan a date → type → venue → time → review → send
│       │   ├── Proposal received → accept / counter / decline
│       │   └── Confirmed date → manage / calendar / directions / trusted contact / check-in / feedback
│       └── Unmatch / block
└── You
    ├── Profile (view / edit)
    ├── Preferences (dating, discovery, intensity default)
    ├── Notifications
    ├── Privacy & data (data-rights requests, consent records)
    ├── Language
    ├── Premium
    ├── Safety centre (blocked list, resources, emergency)
    ├── Jurisdiction status
    ├── Help & support
    ├── Legal
    └── Account (deactivate / delete)

Outside the tab hierarchy — full-screen contexts (see 3.2)
├── Onboarding & identity (pre-root)
├── Game session
├── Active call
├── Age assurance / re-assurance
└── Blocking interstitials (cross-border notice, force update, maintenance, restriction)
```

### 2.3 Objects and their relationships

The IA is built on six user-visible objects. Naming them explicitly prevents the screen inventory
from drifting into duplicate surfaces for the same thing.

| Object | Where it lives | Lifespan |
|---|---|---|
| **Candidate** | Discover | Session-scoped; not persisted as a relationship |
| **Invite** | Play | Expires (FDD 5.6) |
| **Session** (game) | Play, then its own context | Live: minutes. Turn-based: days. |
| **Connection** | Connections | Until unmatch or block |
| **Date plan** | Inside a Connection | Versioned; immutable proposals (TDD 11) |
| **Report / block** | Safety centre; initiated anywhere | Permanent record |

---

## 3. Navigation architecture

### 3.1 Model

**Persistent bottom tab bar** at root, four items, with badge counts on Play and Connections.
Each tab holds its own navigation stack, preserved across tab switches. Platform back behaviour
follows convention per M0: Android hardware/gesture back pops the current stack then exits;
iOS uses edge-swipe and a leading back affordance. No cross-tab back stack — switching tabs never
creates a back relationship between them.

### 3.2 Full-screen contexts

Five contexts leave the tab hierarchy entirely. This is the most consequential navigation
decision in M1, and it follows from P1.

| Context | Tab bar | Dismissal | Why |
|---|---|---|---|
| **Onboarding & identity** | Hidden | None — only completion or exit to a terminal state | P3: nothing else is reachable |
| **Game session** | Hidden | **Explicit confirm only** | P1: another person is waiting. Accidental dismissal would forfeit a live round |
| **Active call** | Hidden, replaced by call controls | End call, or minimise to a persistent return affordance | A call must survive navigation without being abandoned by it |
| **Age assurance / re-assurance** | Hidden | Cancel returns to a suspended state, not to discovery | FDD A3: suspension preserves the account but not interaction |
| **Blocking interstitial** | Hidden | Acknowledge, or no path forward | Cross-border notice, force update, maintenance, account restriction |

**Game session dismissal rules.** Leaving a live session requires a confirmation that states the
consequence to the other player. Backgrounding the app does not forfeit — the session attempts
reconnect per TDD 8 — but a foreground dismissal does. Turn-based sessions are freely
dismissible, because no one is waiting in real time; that asymmetry is the practical difference
between the two modes and must be visible in the UI, not just in the engine.

### 3.3 Sheets vs screens

| Pattern | Used for | Not used for |
|---|---|---|
| **Bottom sheet** | Filters, message actions, report entry, game picker, intensity escalation request/response, venue detail, date-time picker | Anything that must survive app backgrounding, anything with its own sub-navigation |
| **Full screen** | Everything with sub-steps, everything in 3.2, anything containing a legal or consent commitment | Simple single-decision interactions |

**Consent and legal commitments are never sheets.** Biometric consent, terms acceptance and the
cross-border notice get full screens, because a sheet reads as dismissible and a dismissed
consent is not a consent (M0 §8.5).

### 3.4 Entry points from outside the app

Every deep link resolves against jurisdiction and assurance state before rendering its target,
and falls back to the nearest permitted surface rather than erroring.

| Source | Target | Fallback if not permitted |
|---|---|---|
| Push — match, invite, turn ready, game result | Play or the session | Play hub |
| Push — message, call request | Chat thread or call | Connections |
| Push — date proposal, change, confirmation, reminder, check-in | Date detail | Connection |
| Push — moderation notice, restriction | Notice interstitial | You |
| Calendar entry | Date detail | Connections |
| Universal link — profile share | Not supported in MVP | — |

---

## 4. Mode transitions

M0 §5 defines three modes. The user never sees the word "mode"; they experience a changing set of
capabilities attached to a person. This section defines the transitions and what each one must
show.

### 4.1 Relationship states, from the user's point of view

```
                 ┌──────────────┐
                 │  CANDIDATE   │  Discover
                 └──────┬───────┘
          like ─────────┤───────── invite to play
                        │
                 ┌──────▼───────┐
       ┌─────────│   PENDING    │  one-sided, invisible to the other
       │         └──────┬───────┘
       │                │ reciprocated
       │         ┌──────▼───────┐
       │         │   MATCHED    │  Connections (limited) — no persistent chat
       │         └──────┬───────┘
       │                │ invite accepted / Game Now pairing
       │         ┌──────▼───────┐
       │         │  IN SESSION  │  DATING MODE — game context
       │         └──────┬───────┘
       │                │ game complete
       │         ┌──────▼───────┐
       │         │   DECIDING   │  Keep Talking — private, bilateral
       │         └──┬────────┬──┘
       │   mutual yes│        │not mutual
       │         ┌───▼────┐   │
       │         │CONNECTED│  │  CONNECTED MODE — chat, calls, dates
       │         └───┬────┘   │
       │             │        │
       │      unmatch│        ▼
       └─────────────┴───► CLOSED / BLOCKED
```

### 4.2 Transition requirements

| # | Transition | Trigger | UX requirements |
|---|---|---|---|
| T1 | Candidate → Pending | Like or invite | No confirmation. No indication to the other user beyond their own feed. A like is never shown as "sent" in a way implying delivery (FDD 5.4) |
| T2 | Pending → Matched | Reciprocal like | Match celebration. **Play is the primary action**, greeting secondary (FDD 5.4) |
| T3 | Matched → In Session | Invite accepted, or Game Now pairing | Lobby with both players, game, approximate duration, intensity, ready state (FDD 5.6). Live starts only when both ready |
| T4 | In Session → Deciding | Game complete | Chemistry result, then the private Keep Talking decision. The result screen never pre-empts or implies the other's answer |
| T5 | Deciding → Connected | **Bilateral** yes | Connection celebration. Persistent chat unlocks here and nowhere else (FDD 5.11) |
| T6 | Deciding → Closed | Not mutual, or either declines | **Neutral, non-attributing copy.** The user is never told who declined (FDD 5.13). The surface offers Play again and Discover, not an explanation |
| T7 | Matched/Connected → Closed | Unmatch | Confirmation stating what is lost: chat history, date plans, call access. Irreversible |
| T8 | Any → Blocked | Block | Takes effect synchronously across discovery, play, chat, calls and date planning (FDD 7). Immediate, no undo prompt loop |
| T9 | Connected → Connected | Replay a game | Same catalog, no re-qualification. Intensity carries forward from the highest mutually accepted level and is **never raised automatically** (M0 §5.2) |

### 4.3 What changes at T5

The single most important capability boundary in the product. Before T5 the pair has a
game-scoped temporary chat; after it they have a persistent relationship.

| Capability | Matched / In Session | Connected |
|---|---|---|
| Game play | Yes | Yes |
| Chat | Temporary, game-scoped, does not survive the session | Persistent, with history |
| Voice / video | No | By mutual request only |
| Date planning | No | Yes |
| Intensity | Per session, Icebreaker–Chemistry | Carried forward |
| Profile access | Discovery view | Connection view |

M1 must make this boundary legible *before* the user reaches it — the Keep Talking decision
should state what connecting unlocks, or users will decline for lack of understanding rather than
lack of interest.

### 4.4 Couples Mode — IA provisions only

Not MVP (M0 §5.3). Three IA provisions so it is additive later, none of which produce a surface
now:

1. **Play's catalog is filtered by audience, not by connection state.** A catalog that asks "are
   these two connected?" would need restructuring; one that reads an audience flag does not.
2. **A Connection's detail surface has room for a third section.** Chat, Dates, and later Play
   Together. The IA reserves the slot; M2 must not design a layout that assumes two.
3. **Session history belongs to the Connection, not to Play.** Replay counts, streaks and
   per-pair progression attach to the relationship object so a future retention surface has
   something to render.

No Couples navigation, no Couples screens, no Couples copy in MVP.

---

## 5. Jurisdiction and locale as architectural dimensions

Every surface in the inventory exists in a matrix, not as a single artefact. This is restated
here because it governs the screen count.

| Dimension | Values | Effect on IA |
|---|---|---|
| **Release state** | `public`, `closed_beta`, non-public | Non-public: the app terminates at the waitlist. There is no discovery, no Play, no Connections — not even empty versions of them (P3) |
| **Assurance state** | unresolved, **unverified (profiled)**, pending, verified, suspended, failed | **D-UX-02 progressive onboarding:** an `unverified` account reaches the root tabs but is inert and invisible — Discover and You show their unverified postures (DS-11, AC-15), and any gated action raises ON-22. Only `verified` can be discovered or interact. `suspended` reaches Connections read-only and You, not Discover or Play |
| **Locale** | en-CA, en-US, fr-CA | Every surface, including provider-hosted assurance screens and store listings |
| **Jurisdiction policy** | content ceiling, drinking age, assurance method, required locales | Alters available intensity levels, date types, and assurance steps — never the navigation shape |

**Rule:** jurisdiction changes *content and availability*, never *navigation structure*. A user
in any `public` jurisdiction sees the same four tabs in the same order. This keeps one IA rather
than fifty, and keeps M2's component work bounded.

### 5.1 Unverified state navigation

Reachable: all four root tabs, in their unverified postures; profile build and edit; account,
language, privacy and data rights, legal, support, delete; the assurance flow.
Not reachable: being discovered, liking, matching, Game Now, play, chat, calls, date planning.
Any attempt raises **ON-22 Verify to continue**.

The unverified account carries a **retention schedule rendered from policy** (M0 C16), surfaced
at AC-15. No period is stated in design copy.

### 5.2 Suspended state navigation

A user re-resolved into a jurisdiction whose assurance requirement they have not met (FDD A3) is
suspended, not deleted. This is a real navigation state, not an error:

- **Reachable:** Connections (read-only history), You, Safety centre, Help, Legal, data rights, account deletion, and the re-assurance flow.
- **Not reachable:** Discover, Play, new messages, calls, new date plans.
- **Preserved:** connections, chat history, confirmed date plans (shown but not editable), consent records.

---

## 6. Traceability

Per-screen mapping is in `M1-FDD-Traceability.md`. Architecture-level mapping:

| This document | FDD / TDD / M0 |
|---|---|
| §2.1 four tabs | FDD 5.3, 5.5, 5.11, 5.12 |
| §3.2 game as full-screen context | FDD 5.7, 6; TDD 8 |
| §3.3 consent never in a sheet | FDD 5.9; M0 §8.5 |
| §4.2 T4–T6 private decisions | FDD 5.9, 5.10, 5.13 |
| §4.3 T5 capability boundary | FDD 5.8, 5.11, 5.12 |
| §4.4 Couples provisions | M0 §5.3 |
| §5 jurisdiction/locale matrix | M0 §7, §8; FDD A1, A2, A3 |
| §5.1 suspended state | FDD A3 |

---

## 7. Status

M1 deliverable 1. Exit gate for M1 is the approved clickable low-fidelity flow. No M2 work,
no scaffolding, no application code, no infrastructure.
