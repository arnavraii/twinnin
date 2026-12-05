# M1 — UX Decisions Requiring Approval Before M2

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **All nine decided 2026-10-15** | 2026-10-15 | Product owner |

M1 scope item **12**. Decisions M1 cannot settle on its own authority, each of which constrains
M2's component work or changes the screen inventory.

## Outcomes — all nine decided 2026-10-15

| # | Decision | Recommendation | Outcome |
|---|---|---|---|
| D-UX-01 | Dates as a root tab | No — strip inside Connections | **Approved as recommended** |
| D-UX-02 | Verify before or after profile build | Verify first | **MODIFIED — progressive onboarding.** Account and basic profile first; age assurance required before discoverability or any interaction. Unverified users cannot appear in Discover, like, match, use Game Now, play, chat or call. Abandoned unverified profiles get retention/deletion handling, with no prematurely hardcoded period |
| D-UX-03 | Tab labels under French expansion | Icon + label, shrink one step | **Approved** — icon + localized label with adaptive typography |
| D-UX-04 | Game Now availability model | Explicit toggle with auto-expiry | **Approved** — explicit Ready to Play toggle with automatic expiry |
| D-UX-05 | Turn-based parity in the IA | Equal placement in Play | **Approved** — Live and Turn-Based get equal IA prominence |
| D-UX-06 | Keep Talking disclosure depth | State the full capability change | **Approved** — explains exactly what mutual acceptance unlocks |
| D-UX-07 | Greeting on match | Keep, clearly temporary | **Approved** — temporary match greeting retained, modelled explicitly per CR-007 C-2 |
| D-UX-08 | Intensity default at onboarding | Ask at PB-14, default Icebreaker | **Approved** — onboarding selection is the user's maximum comfort **ceiling**; every new pairing starts at Icebreaker |
| D-UX-09 | Blocking-interstitial family | One designed family | **Approved** — one system with severity variants |

**D-UX-02 was the one material change, and the reasoning stands up.** My recommendation placed
verification first to keep the gate model clean and avoid holding a partial unverified profile. I
flagged it at the time as the recommendation I most expected to be overturned, on abandonment
grounds, and that is what happened. The data-handling objection is answered by a retention and
deletion policy rather than by sequencing, which is the better trade: a policy is cheap, and
front-loading the highest-friction step in the product is not.

The consequences are recorded in `M1-Walkthrough.md` §4 D-2 (which also corrected the related
defect of resolving jurisdiction *after* account creation), `M1-UX-Architecture.md` §5.1 and
`M1-User-Journeys.md` §3.1.

---

## Original analysis

Retained for the record. Nine decisions, each with a recommendation; five were marked as
blocking M2.

| # | Decision | Recommendation | Blocked M2 |
|---|---|---|---|
| D-UX-01 | Dates as a root tab | No — strip inside Connections | **Yes** |
| D-UX-02 | Verify before or after profile build | Verify first | **Yes** |
| D-UX-03 | Tab labels under French expansion | Icon + label, shrink one step | **Yes** |
| D-UX-04 | Game Now availability model | Explicit toggle with auto-expiry | No |
| D-UX-05 | Turn-based parity in the IA | Equal placement in Play | **Yes** |
| D-UX-06 | Keep Talking disclosure depth | State the full capability change | No |
| D-UX-07 | Greeting on match | Keep, clearly temporary | No |
| D-UX-08 | Intensity default at onboarding | Ask at PB-14, default Icebreaker | No |
| D-UX-09 | Blocking-interstitial family | One designed family | **Yes** |

---

## D-UX-01 — Is Dates a root tab?

**Options.** (1) Four tabs, dates inside Connections with a pinned Upcoming strip. (2) Five tabs
including Dates. (3) Four tabs, dates reachable only from a chat thread.

**Recommended: option 1.**

A Dates tab is empty for every new user and for most users on any given day — date planning
requires a connection, which requires a completed game and a bilateral decision. Spending a root
slot on a surface that is empty for the overwhelming majority of sessions weakens the three tabs
that carry the product. Option 3 is too deep: a confirmed date with a safety check-in must be
reachable at app open, not three levels down. The Upcoming strip (CN-02) gives one-tap access
without the empty-tab cost.

**Consequence if changed later:** adding a fifth tab after M2 invalidates the tab bar component,
the French label strategy in D-UX-03, and every screen's bottom inset. Cheap now, expensive at M3.

---

## D-UX-02 — Verify before or after profile build?

**Options.** (1) Verify first: ON → PB. (2) Build first: PB → ON. (3) Split: minimal profile,
verify, then finish.

**Recommended: option 1, verify first** — with low confidence, and this is the decision most
worth challenging.

The case for verifying first is that it is honest and cheap: a user who cannot be verified has
not spent fifteen minutes writing prompts and cropping photos first. It also keeps the gate model
clean — nothing is created before eligibility is established, which matters when the jurisdiction
may be non-public.

The case against is real: verification is the highest-friction step in the product and placing it
before any investment maximises abandonment. Sunk-cost effects are well established in onboarding
funnels, and option 3 is the conventional answer for exactly this reason.

I recommend option 1 anyway because option 3 creates a partially-built profile belonging to an
unverified user in a possibly non-public jurisdiction — a data-handling question under three
privacy regimes (M0 C5–C7) for a conversion gain we cannot yet size. **If closed-beta data shows
verification abandonment is the dominant funnel loss, this should be revisited as a change
request.** Flagging it as the one recommendation here I would most expect to be overturned.

**Consequence if changed later:** reorders 39 screens and changes which screens may exist for an
unverified user. Must be settled before M2.

---

## D-UX-03 — Tab labels under French expansion

**Options.** (1) Icon + label, label shrinks one type step in fr-CA. (2) Icons only. (3) Shorter
French labels chosen for length rather than accuracy.

**Recommended: option 1.**

Four tabs with labels is near the width limit before French expansion is considered
(`M1-Localization-Layout.md` §2). Option 2 harms discoverability for a product with a non-obvious
second tab — "Play" is not a self-evident icon. Option 3 trades comprehension for layout and
would be the first visible sign of French being treated as a second-class locale.

**Consequence if changed later:** the tab bar is the most reused component in the product.
Must be settled before M2.

---

## D-UX-04 — Game Now availability model

**Options.** (1) Explicit toggle, auto-expires after an idle period. (2) Implicit — available
whenever the app is foregrounded. (3) Scheduled availability windows.

**Recommended: option 1.**

Implicit availability produces invitations to users who are not actually ready to play, which
burns the scarcest resource at MVP density: a real person willing to start a game now. Explicit
intent also makes PL-06's accept/decline meaningful. Auto-expiry prevents a stale pool, which is
worse than an empty one — a match offer to someone who left an hour ago fails twice.

Option 3 is a plausible density answer later but adds a scheduling surface not in M0 scope.

**Consequence if changed later:** affects PL-04/05/07 and the Play hub; does not change the
component system. Can run into M2.

---

## D-UX-05 — Turn-based parity in the IA

**Options.** (1) Equal placement: mode chosen at invite, sessions listed together. (2) Turn-based
as a secondary section. (3) Turn-based offered only when live is unavailable.

**Recommended: option 1.**

M0 §7.6 and M1-UX-Architecture P5 make turn-based the primary mode in low-density jurisdictions
— which, at launch, is most of them. Option 3 is the status quo trap: it presents the mode that
will actually work as a consolation prize, guaranteeing the density problem reads as product
failure. Option 2 is the same mistake, softer.

The cost of option 1 is honest: two modes at equal weight is more design surface in M2 and M4.

**Consequence if changed later:** restructures the Play hub and the session list. Must be
settled before M2.

---

## D-UX-06 — How much does Keep Talking disclose?

**Options.** (1) State the full capability change — persistent chat, calls, date planning.
(2) Minimal framing: "keep talking?". (3) Show the other person's profile alongside.

**Recommended: option 1.**

PL-27 is where the north-star metric is won (M0 §6.1). A user declining because they did not
understand what they were choosing is a pure loss. Option 2 under-informs at exactly the wrong
moment. Option 3 risks re-litigating attraction at a decision meant to be about the conversation.

**Consequence if changed later:** copy and layout on one screen. Can run into M2.

---

## D-UX-07 — Greeting on match

**Options.** (1) Keep it, clearly marked temporary. (2) Remove it — Play only. (3) Keep it,
persistent.

**Recommended: option 1.** Option 3 is not available: FDD 5.11 unlocks persistent chat only at
bilateral Keep Talking. Option 2 is cleaner for the differentiator but removes the only path for
a user who is not ready to play, and at MVP density forcing a game as the sole path will cost
matches. The risk in option 1 is users mistaking a greeting for a conversation — managed with
explicit framing, not by removal.

**Consequence if changed later:** affects DS-05 and CN-03. Can run into M2.

---

## D-UX-08 — Intensity default at onboarding

**Options.** (1) Ask at PB-14, default Icebreaker. (2) Do not ask; always start at Icebreaker.
(3) Ask, default to the jurisdiction's ceiling.

**Recommended: option 1.**

Option 3 is wrong on consent grounds: defaulting to the maximum a jurisdiction permits is the
opposite of what FDD 5.9's consent model intends. Option 2 is defensible and simpler, but PB-14
already exists in the FDD flow ("Flirting Comfort Level") and setting a personal ceiling early
gives the escalation mechanism a meaningful floor to start from.

**Consequence if changed later:** one onboarding screen and the escalation default. Can run
into M2.

---

## D-UX-09 — Blocking-interstitial family

**Options.** (1) One designed family across all ten. (2) Individually designed. (3) Reuse the
generic error pattern.

**Recommended: option 1.**

Ten blocking interstitials (`M1-Screen-Inventory.md`) span very different registers: force
update, maintenance, cross-border notice, call request, safety check-in, moderation notice,
account restriction, jurisdiction suspension, re-verification, reconnecting. Option 3 is wrong —
several are not errors, and treating a safety check-in or a cross-border notice as an error is a
tonal failure. Option 2 produces ten inconsistent full-screen takeovers.

One family with defined severity tiers — informational, action-required, blocking — keeps them
coherent while letting SF-09 restriction and SY-12 suspension stay visually distinct, which
`M1-State-Model.md` §7 requires.

**Consequence if changed later:** ten screens and a shared component. Must be settled before M2.

---

## Also carried forward (not M1 decisions)

Named so they are not lost, but owned elsewhere:

| Item | Owner |
|---|---|
| Interest taxonomy final list (60–100 tags, ~8 categories) | M1 content deliverable, due before M3 |
| Visual language, motion, haptics, sound | M2 |
| Per-game interaction design and text safe areas | M4 |
| Per-prompt moderation rubric, both languages | M4 |
| Tab-bar icon set | M2, follows D-UX-03 |

---

## Status

All nine decisions resolved. M1 deliverable 8. No M2 work, no scaffolding, no application code, no infrastructure.
