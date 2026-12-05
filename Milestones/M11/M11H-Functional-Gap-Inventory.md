# Functional completion — gap inventory (2026-11-25)

**Direction (product owner, 2026-11-25):** finish core functionality in DEV first. Independent pen test and
monetization implementation move to the later-work register. No beta environment, billing, production integration or
real participant. Real-user release gates stay as they are.

**Decisions recorded the same day:**
1. The M11-G third checkpoint (§11) is ACCEPTED.
2. The six M11-G fr-CA strings are APPROVED as product-owner editorial approval (ledger, 2026-11-25). One edit:
   `dateSampleVenue` = "Lieu de démonstration — vérifiez les détails avant de vous y rendre".
3. Verified HTTPS invitation links are APPROVED: the existing 64-character token, carried in the fragment, with paste
   fallback. Built and tested on DEV **without new hosting or public activation**.
4. Android development testing uses the emulator only. Physical devices are tested by the owner at the end.

**Method:**
* The requirement source is FDD v2.6 §5 and §9, read against the M1 screen inventory (`M1-Screen-Inventory.md`).
* The as-built source is the schema (106 migrations), the 70 Edge Functions and the Flutter client.
* Each row is one of:
  * **BUILT**
  * **GATED** (intentionally off, or blocked by a legal or provider gate)
  * **MISSING** (a defect against approved scope, built here)
  * **DECISION** (missing, and the spec does not fix the behaviour, so a product decision is needed first)

**Status after checkpoint 1 (2026-11-26):** every MISSING row below is BUILT except the admin invitation console
panel. Every DECISION row is still open. See `M11H-Checkpoint.md` §2–§3. The audit also found four gaps not listed
below:
* `comfort_ceiling` had no write path;
* provisioning always recorded `en-CA`;
* the in-game Safety control was inert;
* `games-state` did not name the counterparty.

**Status after the product owner's decisions (2026-11-26, checkpoint 2 — `M11H-Checkpoint.md` §7):**
* DECIDED and BUILT: in-call games (decision 5); reactions, four fixed text reactions after the reveal (decision 3);
  the Game Now player-found push; the admin invitations console panel.
* DECIDED, nothing to build: turn-based stays as built (decision 4); level names stay English (decision 1); the four
  timings are approved (decision 2).
* Still open: the waitlist (ON-11/12), blocked on C16 retention.
* Found by the states audit and fixed: edit profile and interests did nothing on a failed read; edit profile,
  interests and preferences said nothing on a refused save; the full-screen game surface had no Safety handler.

## 1. Inventory

| Area | Requirement | Status | Notes |
|---|---|---|---|
| Registration and login | Email and phone, OTP, Google; session refresh | BUILT | Token refresh retries once (`api_transport.dart`) |
| | **Sign out** | **MISSING** | No sign-out exists anywhere in the client |
| | Invitation-only access | BUILT | CR-057/059. Verified HTTPS links: decision 3, **MISSING → building** |
| Age assurance | Declared DOB and eligibility (CR-027) | BUILT | |
| | Step-up and biometric vendor | GATED | Rule 3: stub only; no vendor selection |
| Profile setup | Profile, interests, 2–6 photos, location | BUILT | |
| | **Edit profile, manage photos after onboarding** (AC-02, AC-03) | **MISSING** | The screens exist inside onboarding only; there is no route back from You |
| | **Dating preferences from You** (AC-04) | **MISSING** | Reachable from Discover only |
| | **Comfort and intensity** (AC-05) | **MISSING** | Set in onboarding; not editable afterwards |
| Discovery and matching | Feed, like, pass, mutual match, match screen | BUILT | |
| | **Unmatch** (FDD 5.4, CN-13/14, T7) | **MISSING** | No backend or client; only block ends a pairing |
| Games | Five renderers, invite → accept → ready → round → reveal → Keep Talking | BUILT | M7 |
| | **Intensity escalation** (FDD 5.9, PL-23/24, P2) | **MISSING** | `intensity_level` never leaves Icebreaker; there is no request or response path. Acceptance criterion 4 |
| | **Live vs turn-based** (FDD 5.6, §9 criterion 2) | **DECISION** | Sessions are already asynchronous and server-held, which is what turn-based needs. No mode choice, no turn deadline and no disconnect handling (PL-33). M4 describes the turn-based rest states, but no expiry |
| | **Game Now** (FDD 5.5, PL-04–07, §9 criterion 2) | **DECISION** | No pool, no pairing, no player-found card. Spec gap: pool lifetime, accept window, radius |
| | **In-game reactions and replies** (FDD 5.8, PL-22) | **DECISION** | Not built. Rule 29 forbids emoji, so the reaction vocabulary must be decided. The free-text unlock progression is unspecified |
| | "In-call games" | **DECISION** | No requirement found in FDD v2.6, TDD v2.7 or M1–M4. Not built without a spec |
| Chat and connections | Persistent chat, read state, archive, connection profile | BUILT | M8-B |
| Calls | Request/accept, E2EE, mute, camera, end, report | BUILT | Off for beta by R-1 (policy data); production LiveKit is GATED |
| Date planning | Options, votes, confirm, cancel, calendar, directions, safety check-in, feedback | BUILT | Counter-proposal is "add an option" (rule 17) |
| | Venue search | BUILT (DEV) | Google Places production is GATED |
| | Booking | BUILT (state model and deep-link fallback) | No booking partner: FDD 5.12 permits that |
| Notifications | Preferences, quiet hours, device tokens, FCM | BUILT | The production sender runtime is GATED (rule 80) |
| | Session recovery | BUILT, partly | 401 refresh. Rule 79's expiry observation stays open; checked in Phase C |
| Safety | Block, report, restriction notice and appeal, safety resources, check-in | BUILT | Trusted-contact delivery is GATED (off) |
| | **Blocked accounts list and unblock** (SF-05) | **MISSING** | Block is one-way; there is no list and no unblock |
| | Safety centre (SF-06) | BUILT, partly | Resources and Help exist. There is no single "Safety" entry on You |
| Support | Help and support cases | BUILT | M10-D |
| Account and settings | **Language** (AC-07, FDD A2) | **MISSING** | The system locale only; no in-app switch |
| | **Privacy and your data** (AC-08), **delete account** (AC-14) | **MISSING (entry)** | A request can be made today only by opening a Help `data_rights` case. Execution switches stay OFF (GATED, C16) |
| | Region status (AC-10) | **MISSING** | No surface states the current jurisdiction |
| | Premium (AC-12) | GATED | Monetization is deferred by decision |
| | Legal text (SY-13) | GATED | No approved terms or privacy text exists; never invented |
| Admin console | Moderation, restrictions, appeals, support, diagnostics, analytics, flags | BUILT | |
| | **Data-rights operator actions** (verify identity, request deletion, export) | **MISSING (UI)** | The endpoints exist; the console has no controls. Switches are OFF, so they refuse until decided |
| | **Beta invitation issue/revoke** | **MISSING** | The functions exist; there is no endpoint and no console UI. No operator holds the role |
| | Flag start/stop | to verify in Phase C | |
| Waitlist (ON-11/12) | Out-of-region waitlist | **DECISION** | Not built. It captures personal data (a contact) with no approved retention period (C16), so it is blocked on counsel |

## 2. Build order (Phase B)

**Within the approved spec, so routine:**

1. Sign out.
2. The You tab: edit profile, photos, preferences, comfort, language, region status, a privacy-and-data entry and a
   delete-account entry (both as requests), blocked accounts with unblock, and a safety entry.
3. Verified invitation links (decision 3).
4. Unmatch (backend and client).
5. Intensity escalation, private and bilateral (backend and client).
6. The admin console's data-rights controls, and invitation issue/revoke.

**Built with provisional configuration (policy rows marked provisional, never compiled in) and listed for owner
confirmation rather than blocking:**

7. Turn-based mode: a turn expiry and the PL-33 disconnect path.
8. Game Now.

**Needs a decision before it is built:** the reaction vocabulary and the free-text unlock progression (PL-22),
"in-call games" (no spec), and the waitlist (C16).

## 3. Later-work register (by decision, 2026-11-25)

* Independent external penetration test.
* Monetization implementation: subscription and Profile Boosts. Pricing gate unopened.
* Physical-device testing, by the owner, at project end.
