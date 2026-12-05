# M1 — State Model

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | For M1 final approval | 2026-10-15 | Product / Design / Engineering |

M1 scope item **8**: empty, loading, error, offline, safety and permission states. Screen IDs
refer to `M1-Screen-Inventory.md`.

Per Milestones §6, no surface is complete without its states. This document defines the state
families once so M2 designs six patterns rather than 156 one-off treatments.

---

## 1. State families

| Family | Definition | Default pattern |
|---|---|---|
| **Empty** | Succeeded; nothing to show | Illustration + one-line explanation + **at least one onward route** |
| **Loading** | In flight, outcome unknown | Skeleton matching final layout; spinner only where no layout is predictable |
| **Error — recoverable** | Failed; retry is meaningful | Inline, retained input, explicit retry |
| **Error — terminal** | Failed; retry is not meaningful | Full screen, states why, offers a different route |
| **Offline** | No connectivity | Persistent banner + per-surface degradation (§4) |
| **Permission** | OS capability withheld | Primer before prompt; rationale + settings deep link after denial |
| **Safety** | Blocked, reported, restricted, moderated | Neutral, non-attributing, never paywalled |
| **Jurisdiction** | Gated by region or assurance posture | Treated in `M1-Jurisdiction-And-Assurance-UX.md` |

**Governing rule:** an empty state that does not offer an onward route is a defect. This is the
single most load-bearing state rule in the product, because at MVP density most users will meet
an empty state before they meet a person (M0 §7.6).

---

## 2. Empty states

| ID | Surface | Condition | Onward routes |
|---|---|---|---|
| DS-06 | Discover | No eligible candidates in range | Game Now · widen filters · turn-based |
| DS-07 | Discover | Exhausted for now | Game Now · notify me · adjust preferences |
| PL-07 | Game Now | No one available **(expected case at MVP density)** | Turn-based invite · notify me · Discover |
| PL-01 | Play hub | No invites, no sessions | Game Now · browse catalog · Discover |
| CN-01 | Connections | No connections | Play · Discover |
| CN-03 | Connections | Matched but never played | Invite to play |
| CN-05 | Chat | Just connected, no messages | Suggested opener · replay a game |
| CN-02 | Upcoming dates | No confirmed plans | Hidden entirely — not an empty strip |
| DT-04 | Venue suggestions | No venues in range | Custom date · change type · change area |
| SF-05 | Blocked accounts | None | Plain confirmation, no route needed |
| AC-09 | Consent records | None yet | Plain statement |

**PL-07 carries the heaviest design burden in the inventory.** It is the most likely first-run
outcome for an early user in a low-density jurisdiction, and it is the moment the differentiator
either converts to turn-based or loses the user. It is specified as a destination, not an error:
no apology framing, no "nobody wants to play with you" reading, and turn-based presented as
equivalent rather than consolation (M1-UX-Architecture P5).

---

## 3. Loading states

| Pattern | Where | Rule |
|---|---|---|
| **Skeleton** | DS-01, DS-02, CN-01, CN-04, PL-01, DT-04 | Matches final layout so there is no reflow jump |
| **Determinate progress** | PB-02 photo upload, ON-15/16 capture upload | Show real progress; never fake it |
| **Indeterminate, bounded** | PL-05 searching, ON-18 assurance pending | **Must state what is happening and offer an exit.** No infinite spinner |
| **Optimistic** | Chat send, like/pass, reactions | Render immediately, reconcile on ack, surface failure inline |
| **Blocking** | ON-10 jurisdiction resolve | The only permitted full-screen block in onboarding; short by design |

**Two surfaces may run long and must survive backgrounding with a completion notification:**
ON-18 (age assurance) and PB-04 (photo moderation). Neither may trap the user on the screen.

---

## 4. Offline and degradation

A persistent banner (SY-01) is necessary but not sufficient — each surface degrades differently.

| Surface | Offline behaviour |
|---|---|
| DS-01 Discover | Cached cards remain viewable; like/pass **disabled**, not queued — a queued like against stale eligibility could pair a blocked user |
| DS-02 Profile | Cached content; actions disabled |
| PL-04/05 Game Now | Unavailable; availability is a live pool |
| **PL-13 live session** | **SY-02 Reconnecting** — the high-stakes case. The other player is waiting. Attempt reconnect per TDD 8; on timeout offer convert-to-turn-based or end with an explanation of what the partner sees |
| PL-31 turn-based | Fully viewable; answers queue and submit on reconnect — the mode's core advantage |
| CN-04 Chat | History viewable; sends queue with a clear pending indicator |
| CN-07/09/10 Calls | Unavailable |
| DT-13 Date detail | Confirmed plan, time, address and directions **must remain available offline** — a user standing outside a venue with no signal is the exact case this serves |
| SF-06/07 Safety | Emergency resources and numbers **must render offline**. Non-negotiable |

The last two rows are the only hard offline-availability requirements in the product, and both
exist because the user may be physically on a date when they need them.

---

## 5. Error states

| Class | Pattern | Examples |
|---|---|---|
| **Inline recoverable** | Field-level, input retained | ON-04/05 invalid, ON-06 wrong code, PB-13 too long |
| **Surface recoverable** | SY-05 with retry, context preserved | Feed load failure, chat history failure |
| **Action failed** | Toast or inline, action reversible | Message send failed, like failed |
| **Terminal** | Full screen, different route offered | ON-09 under-18, ON-19 assurance failed after retries → ON-21 appeal |
| **System** | Blocking interstitial | SY-03 maintenance, SY-04 force update, SY-11 session expired |

**Error copy rules.** Never blame the user. Never expose provider names, internal codes or
jurisdiction logic. Never imply a safety or moderation outcome. Always state the next action.

---

## 6. Permission states

Five OS permissions, each with a three-stage model: **primer → OS prompt → denied state.**

| Permission | Primer | Needed for | If denied |
|---|---|---|---|
| Notifications | PB-15 | Turn ready, messages, call requests, date reminders, safety check-ins | SY-09. App fully usable; turn-based and date reminders degrade materially — state that plainly |
| Location | PB-16 | Distance eligibility | SY-08. **Discovery cannot function.** Offer manual region entry as a reduced-accuracy fallback; never block the app outright |
| Camera | At point of use | Age assurance capture, video calls, photo capture | SY-06. Age assurance → route to ON-17 non-biometric. Video call → voice only |
| Microphone | At point of use | Voice and video calls | SY-07. Calls unavailable; chat unaffected |
| Photos | At point of use | Profile photo upload | SY-10. Offer camera capture instead |

**Rules.** The primer always precedes the OS prompt, so a denial is recoverable rather than
permanent. No permission is requested during onboarding except notifications and location, and
neither blocks completion. Every denied state offers a settings deep link. **A camera denial
never blocks age assurance** — it routes to the non-biometric path, which M0 C4 makes mandatory
precisely so that this is possible.

---

## 7. Safety states

| ID | State | Rules |
|---|---|---|
| SF-03 | Report submitted | Acknowledge receipt only. **No outcome promise, no timeline, no notification of action taken against the other user** |
| SF-04 | Block confirmation | States the scope: discovery, play, chat, calls, date planning — synchronous across all (FDD 7) |
| CN-14 | Connection ended | Neutral. Never reveals who ended it where the flow does not already make it obvious |
| PL-30 | Session closed | **Non-attributing.** Never reveals who declined Keep Talking |
| PL-24 | Escalation declined | Private. No notification to the requester, no "declined" state, no chemistry penalty |
| SF-08 | Moderation notice | States what was actioned and why, in plain language, with the appeal path |
| SF-09 | Account restricted | States scope and duration if bounded, and the appeal path |
| SY-12 | Suspended — jurisdiction | **Not a safety state.** Must be visually and tonally distinct from SF-09, or users will read a house move as an enforcement action |

The distinction in the last row matters: a restriction is something the user did, a suspension is
something the world did. Conflating them in design would be a trust failure.

---

## 8. State coverage requirement

Every screen in the inventory declares, before M2 accepts it:

1. Its empty state, or an explicit statement that it cannot be empty.
2. Its loading pattern from §3.
3. Its recoverable and terminal error treatments.
4. Its offline behaviour from §4.
5. Any permission dependency and its denied state.
6. Its behaviour in the suspended jurisdiction posture.

A screen missing any of the six is not complete (Milestones §6).

---

## 9. Status

M1 deliverable 4. No M2 work, no scaffolding, no application code, no infrastructure.
