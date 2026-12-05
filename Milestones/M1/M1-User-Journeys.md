# M1 — User Journeys & Flows

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | For M1 final approval | 2026-10-15 | Product / Design / Engineering |

M1 scope items **2** (all primary user journeys), **6** (Discover and Game Now) and **7**
(match → game → connection → chat/call → date planning). Screen IDs refer to
`M1-Screen-Inventory.md`.

---

## 1. Primary journeys

Seven. J1–J3 are the acquisition spine; J4 is the differentiator; J5–J7 are the value payoff.

| # | Journey | Entry | Success | Funnel stage (M0 §6.2) |
|---|---|---|---|---|
| J1 | First run to verified | Install | Age-verified, jurisdiction resolved | Onboarding |
| J2 | Verified to discoverable | ON-21 complete | 2–6 approved photos, preferences set | Onboarding |
| J3 | Discover to match | DS-01 | Mutual like | Discovery |
| J4 | Match to completed game | DS-05 / PL-06 | Chemistry result | Games |
| J5 | Game to connection | PL-26 | Bilateral Keep Talking | Connection (**north-star**) |
| J6 | Connection to conversation | PL-29 | First message, optionally a call | Connection |
| J7 | Conversation to confirmed date | CN-04 | Date confirmed, calendared | Dates |

Two secondary journeys carry disproportionate risk and are specified alongside them:

| # | Journey | Why it matters |
|---|---|---|
| J8 | Game Now, cold start | The only path that works at zero match density (M0 §7.6) |
| J9 | Jurisdiction change | Must preserve the relationship graph while suspending interaction (FDD A3) |

---

## 2. J1 — First run to verified

```
ON-01 Splash
  ├─ force update ──────────────► SY-04 (terminal until updated)
  ├─ maintenance ───────────────► SY-03
  └─ ok
ON-02 Welcome
ON-10 Resolving your region          ◄── BEFORE account creation (walkthrough defect D-2)
  ├─ non-public ────────────────► ON-11 Waitlist ──► ON-12 TERMINAL   [2 taps total]
  └─ public / closed_beta
ON-03 Sign up / log in
  └─ log in ────────────────────► [existing session path] ──► root
ON-04 Account (email or phone + password)   ◄── F6 merge
ON-06 Verification code
ON-08 Date of birth                  ◄── stays with credentials: one field, stops under-18s early
  └─ under 18 ──────────────────► ON-09 TERMINAL

   ── PROFILE BUILD (J2) ──  progressive onboarding, D-UX-02

ON-13 Age check explainer            ◄── AFTER profile build
  ├─ biometric method required by jurisdiction
  │     ON-14 Biometric consent  ◄── full screen, pre-capture, never a sheet
  │       ├─ decline ───────────► ON-17 Choose a different method
  │       └─ accept ────────────► ON-15 Face check ──► ON-18 Pending
  └─ ON-17 Non-biometric method ──► ON-16 Document capture ──► ON-18 Pending
ON-18 Pending
  ├─ pass ──────────────────────► discoverable; DS-01 unlocked
  ├─ escalate ──────────────────► ON-20 ──► ON-16
  └─ fail ──────────────────────► ON-19 Retry ──► ON-21 Support / appeal
```

**Gate order (unchanged in logic, corrected in screen order).** G1 declared age, G2 jurisdiction
resolved, G3 jurisdiction is `public`, G4 assurance satisfied. G2 and G3 now run before account
creation, which is what the logic always implied; previously six taps of credentials were spent
before a non-public region was discovered. See `M1-Walkthrough.md` §4 D-2.

**Design obligations**

- ON-10 is the first point at which the product can refuse a user, and it now comes before any
  credential is created. It must not look like an error — a non-public region is a "not yet",
  not a rejection.
- ON-13 states plainly what is captured, what is kept and for how long, **before** ON-14. A
  consent screen that is the first mention of biometrics is a consent obtained by surprise.
- The non-biometric path (ON-17) is reachable from ON-13 and from ON-14's decline, never hidden
  behind a failure. M0 C4 makes it a right, not a fallback.
- ON-18 may be long-running. It must survive backgrounding and notify on completion.
- **ON-09 is terminal and final.** No retry, no waitlist, no "come back when you're 18" account
  hold (M0 §4.1).

---

## 3. J2 — Profile build to discoverable

```
PB-01 Name ──► PB-02 Photos (2–6)
                 ├─ PB-03 Crop & reorder, set primary
                 ├─ PB-04 Review pending   ◄── non-blocking; user continues
                 └─ PB-05 Rejected ──► replace
PB-06 Gender identity
  └─ self-describe ──► PB-07 Label + REQUIRED matching category
PB-08 Trans visibility [skippable]
PB-09 Who you want to meet ──► PB-10 Age & distance ──► PB-11 Intent
PB-12 Interests ──► PB-13 Prompts & bio ──► PB-14 Comfort level
PB-15 Notifications primer ──► OS prompt
PB-16 Location primer ──► OS prompt
PB-17 Preview ──► PB-18 Profile saved, one step left ──► ON-13 age assurance (J1 tail)
                                                             └─ pass ──► DS-01
```

**Progressive onboarding (D-UX-02).** The profile is built before age assurance. Until assurance
passes the account is **unverified**: it exists, it can be edited, and it is invisible and inert.

**Design obligations**

- Photo moderation (PB-04) is asynchronous and must not block profile completion. Discoverability
  requires ≥2 **approved** photos, so a user can finish onboarding and still not be discoverable —
  PB-18 must say so honestly rather than implying they are live.
- PB-07's matching category is the product's only hidden-but-required field. It needs an
  explanation that does not read as the product second-guessing the user's identity: it exists so
  others searching can find them, and it is never displayed.
- Permission primers (PB-15, PB-16) precede the OS prompt so a denial is recoverable. Both are
  skippable; neither blocks discoverability.

### 3.1 The unverified state

| Permitted | Blocked |
|---|---|
| Create and edit the profile, upload and replace photos, set preferences and interests | Appearing in Discover (DS-11) |
| View own profile as others would see it (PB-17) | Liking, passing, matching |
| Account settings, language, privacy and data rights, legal, support | Game Now, playing with anyone |
| Delete the account | Chat, calls, date planning |
| Start or resume age assurance | — |

Tapping any blocked action raises **ON-22 Verify to continue**. The Discover and You tabs carry
their own unverified postures (DS-11, AC-15) rather than showing empty versions of themselves.

**Retention.** An abandoned unverified account and its profile data are deleted on a defined
schedule. The schedule is **policy, not copy**, and is not fixed here: M0 C16 reconciles retention
across PIPEDA, Law 25 and the applicable US state regimes, and hardcoding a period before that
reconciliation would state an obligation we have not established. AC-15 tells the user that an
unfinished account is removed after a period, and renders the period from policy.

---

## 4. J3 and J8 — Discover and Game Now

### 4.1 Discover (item 6, first half)

```
DS-01 Feed
  ├─ pass ──────────────────► next card
  ├─ like ──────────────────► PENDING (invisible) ──► if reciprocal ──► DS-05 It's a match
  ├─ tap ───────────────────► DS-02 Full profile (paged photo story)
  │                             ├─ DS-04 Invite to play ──► §5
  │                             ├─ DS-08 Report or block
  │                             └─ DS-09 Why am I seeing this?
  ├─ DS-03 Filters
  ├─ no candidates ─────────► DS-06 No one nearby yet
  └─ exhausted ─────────────► DS-07 You're all caught up
DS-05 It's a match
  ├─ PRIMARY: Play ─────────► DS-04 game picker ──► §5
  └─ secondary: Say hi ─────► temporary greeting, NOT persistent chat
```

Both empty states route onward rather than dead-ending: **DS-06 → Game Now (PL-04) or widen
filters (DS-10)**; DS-07 → Game Now or turn-based invites. Exact location is never shown
anywhere in this flow (FDD 5.3); DS-09 explains eligibility in terms of preferences and an
approximate range only.

### 4.2 Game Now (item 6, second half) — journey J8

```
PL-01 Play hub ──► PL-04 Availability
PL-05 Searching
  ├─ found ─────────────────► PL-06 Player found ──┬─ accept ──► PL-12 Lobby
  │                                                └─ decline ─► PL-05 (resume)
  ├─ no one available ──────► PL-07
  │     ├─ switch to turn-based ──► PL-02 Catalog ──► invite by turn-based
  │     ├─ notify me when someone's free
  │     └─ go to Discover
  └─ user leaves pool ──────► PL-01
```

**PL-05 and PL-07 are the two highest-risk surfaces in the product.** At MVP density in a
nationally-available market, Game Now finding nobody is the expected case, not the exception
(M0 §7.6). Three obligations follow:

1. **PL-05 must not fake activity.** No simulated "12 people nearby", no indefinite spinner. It
   states what it is doing and offers an exit.
2. **PL-07 is a designed destination, not an error.** It is the single most likely first-run
   outcome for an early user and it must convert them to turn-based rather than lose them.
3. **Turn-based must be presented as equivalent, not lesser.** Copy frames it as "play at your
   own pace", never "nobody available, try this instead" (P5).

---

## 5. J4–J7 — Match to confirmed date (item 7)

The full spine. Each arrow is a state transition in `M1-UX-Architecture.md` §4.2.

### 5.1 Match → game

```
DS-05 It's a match  ─or─  PL-06 Game Now accepted
      │
DS-04 / PL-02 Game picker ──► PL-03 Game detail
PL-11 Choose mode: live or turn-based
      │
PL-08 Invite sent ──► (recipient) PL-09 Invite received
      ├─ decline / expire ──► PL-10 (non-attributing)
      └─ accept
PL-12 Lobby & ready check   ◄── both players, game, duration, intensity, ready state
      └─ live starts only when BOTH ready (FDD 5.6)
```

### 5.2 Game session

```
PL-13 Session shell  [tab bar suppressed · explicit exit only]
  │
  └── per round:
      PL-14…PL-18 Round (one distinct renderer per game — FDD 5.7)
            │
      PL-19 Answer locked — waiting
            │
      PL-20 Reveal ──► PL-21 Score update
            │
      PL-22 Chat & reactions [sheet, available throughout]
            │
      ├─ level complete ──► PL-25
      │     └─ escalation offered ──► PL-23 request / PL-24 response  [PRIVATE]
      │            ├─ both accept ──► next level at the new intensity
      │            └─ either declines ──► continue at current level, NO penalty,
      │                                    NO attribution, no chemistry impact
      └─ game complete ──► PL-26 Chemistry result

  interruptions:
      SY-02 Reconnecting ──► resume from server snapshot (TDD 8)
      PL-33 Partner disconnected ──► convert to turn-based | end
      PL-34 Leave game? ──► states the consequence to the other player
```

**Escalation is the product's consent mechanism and the easiest thing to get wrong.** PL-23 and
PL-24 are private on both sides: the requester is not told who declined, the decliner is not
identified, and the effective level silently remains at the lower accepted level. There is no
"waiting for them to accept" state visible to the requester, because that state itself leaks the
answer by its duration.

### 5.3 Game → connection

```
PL-26 Chemistry result  ◄── session score, highlights, progression, next actions
      │
PL-27 Keep Talking?  [PRIVATE — states what connecting unlocks]
      │
PL-28 Waiting        ◄── must not imply the other's answer or that one was given
      ├─ bilateral yes ──► PL-29 You're connected ──► CN-04 Chat
      └─ otherwise ─────► PL-30 Session closed
                              └─ non-attributing; offers Play again / Discover
```

PL-27 is where the north-star metric is won or lost (M0 §6.1). It must state the capability
change at T5 — persistent chat, calls, date planning — or users decline from not understanding
what they are choosing.

### 5.4 Connection → conversation

```
PL-29 ──► CN-04 Chat thread
            ├─ CN-05 Just connected (empty state: suggests an opener or a replay)
            ├─ CN-06 Message actions ──► SF-01 Report
            ├─ CN-07 Request a call ──► (recipient) CN-08 Call request
            │       ├─ decline ──► CN-11
            │       └─ accept ──► CN-09 voice | CN-10 video
            │                        └─ end ──► CN-11
            ├─ replay a game ──► §5.2 at the carried-forward intensity (T9)
            └─ CN-13 Unmatch? ──► CN-14
```

No call is ever initiated without CN-08 acceptance (FDD 5.11). Both call surfaces carry
block/report without leaving the call.

### 5.5 Conversation → confirmed date

```
CN-04 ──► DT-01 Plan a date
DT-02 Date type
  └─ alcohol types shown DISABLED with an inline reason where either user is below the
     drinking age of either HOME jurisdiction        ◄── pre-filter, no wasted tap (defect D-1)
DT-04 Venue & activity ──► DT-05 Venue detail  [price in the venue's currency]
  └─ venues in a jurisdiction stricter than both home jurisdictions are OMITTED from the list,
     not failed after selection
  └─ residual case only ──► DT-03 unavailable
DT-06 Date & time ──► DT-07 Review & send
  └─ venue in another country ──► DT-08 CROSS-BORDER NOTICE  [blocking, both users]
DT-09 Proposal sent ──► (recipient) DT-10 Proposal received
  ├─ decline ──────────► plan closed
  ├─ counter ──────────► DT-11 new immutable version; prior acceptance invalidated (TDD 11)
  └─ accept ───────────► DT-12 Date confirmed   ◄── requires BOTH on the CURRENT version
DT-12 ──► DT-13 Date detail
            ├─ DT-14 Add to calendar
            ├─ DT-15 Directions & rideshare
            ├─ DT-16 Share with a trusted contact  [opt-in, approved details only]
            ├─ BK-01 Booking handoff ──► BK-02 status | BK-03 unavailable | BK-04 failed
            ├─ DT-17 Safety check-in   [scheduled, recipient-local time]
            ├─ DT-18 How did it go?    [private]
            └─ DT-19 Cancelled
```

**Drinking-age gating runs twice (defect D-1).** A conservative pre-filter at DT-02 against the
more restrictive of the two home jurisdictions, then the authoritative check at DT-04 against the
actual venue jurisdiction. The pre-filter can only hide a type that would have been refused
anyway, or at worst one a permissive venue jurisdiction would have allowed — the failure mode is a
missing option, never an unlawful suggestion.

**Three hard rules visible in this flow.** A plan is confirmed only on bilateral acceptance of
the *current* version — a counter-proposal invalidates any outstanding acceptance. Booking state
is distinct from plan state, so BK-04 leaves DT-12 intact. And no screen may imply a reservation
exists without authoritative provider confirmation (FDD 7).

---

## 6. J9 — Jurisdiction change

```
[strong signal change: new billing region, or sustained new geolocation]
      │
server re-resolves (FDD A3)
      ├─ same policy ──────────────► no user-visible change
      ├─ new policy, requirement met ──► AC-10 Region status updated, silent
      └─ new policy, requirement UNMET
            AC-11 Re-verification needed  [interstitial]
                  │
            SUSPENDED STATE
              reachable:     CN-01 (read-only), AC-*, SF-*, help, legal, data rights, delete
              not reachable: DS-*, PL-*, new messages, calls, new date plans
              preserved:     connections, chat history, confirmed plans (view-only), consents
                  │
            ON-13 → ON-18 re-assurance ──► restored
```

The design obligation is that this must not read as punishment. The user has moved house, not
broken a rule. Copy, tone and the preserved-state inventory all matter — a user who loses their
connections because they moved will not come back.

---

## 7. Cross-journey notes

- **Safety is reachable from every person-bearing surface** (P4): DS-02, PL-13, CN-04, CN-09/10,
  DT-13. One gesture, never behind a submenu, never paywalled.
- **Every journey has an offline posture.** Specified per surface in `M1-State-Model.md`.
- **J4 has two entries and one exit.** Discover-match and Game Now converge at PL-12 and never
  diverge again — a deliberate reduction that keeps the game flow single-path.
- **No journey ends at a dead end.** Every terminal and empty state offers at least one onward
  route, except ON-09 and ON-12, which are legally terminal by design.

---

## 8. Status

M1 deliverable 3. Flow diagrams rendered in the low-fidelity prototype. No M2 work, no
scaffolding, no application code, no infrastructure.
