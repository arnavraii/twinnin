# Functional completion — checkpoint 1 PASS WITH FOLLOW-UPS · checkpoints 2–3 PASS · final DEV-readiness (§9) AT REVIEW (2026-11-26)

**Scope:** the product owner's priority change (2026-11-25). Finish the functional application in DEV first; the
independent pen test and monetization move to the later-work register. Gap inventory:
`M11H-Functional-Gap-Inventory.md`.

**Unchanged:**
* No beta environment, billing, production integration or real participant.
* No release gate recorded; no legal value invented.
* Physical devices are tested by the owner at the end (emulator only).

## 1. Decisions recorded (2026-11-25)

1. The M11-G third checkpoint is ACCEPTED.
2. The six M11-G fr-CA strings are APPROVED as product-owner editorial approval, in the ledger.
   `dateSampleVenue` = "Lieu de démonstration — vérifiez les détails avant de vous y rendre". The four French goldens
   showing it were regenerated and inspected.
3. **Verified HTTPS invitation links** are approved with the 64-character token and paste fallback. Built on DEV with
   no hosting (§3.3).
4. Android development testing uses the emulator only.

## 2. What was missing, and is now built

| Requirement | Gap found | Built | Evidence |
|---|---|---|---|
| **Comfort ceiling** (AC-05, rule 15) | `comfort_ceiling` had **no write path anywhere**, so every account was capped at Icebreaker and escalation could never work | 0108: `app.set_comfort_ceiling` (Spicy refused, audited). You → Comfort level | SQL 530 C1–C5 · hosted 56/56 · Flutter |
| **Intensity escalation** (FDD 5.9, PL-23/24) | `intensity_level` never left Icebreaker | 0109: a private, final "go up one level?" per participant after a level completes. The level rises only on two yeses, within the ceiling read *now*. The answer is the constant `recorded`; the other person's view is identical before and after (TDD E2). The audit records the raise, never a decision | SQL 540 (31) · hosted escalation 40/40 · Flutter 7 |
| **Game Now** (FDD 5.5, PL-04–07, PL-10) | Nothing existed | 0110/0111: pool, pairing with eligibility never weaker than Discover's (both ways, blocks, passes, preferences, distance), a private player-found card. A non-start is revealed only at a fixed deadline (rule 29). A session at Icebreaker with no match | SQL 550 (31) · hosted 44/44 (incl. the real 45 s window) · Flutter 5 |
| **Unmatch** (FDD 5.4, CN-13/14) | Only block ended a pairing | 0107: `app.unmatch` ends the connection, conversation, match, live call, invitations and unfinished sessions. No block, the other person not told, one answer whatever existed | SQL 530 U0–U13 · hosted · emulator |
| **Blocked accounts and unblock** (SF-05) | Block was one-way | 0107: own list; unblock restores nothing, audited | SQL 530 B1–B8 · hosted · emulator |
| **Language** (AC-07, FDD A2) | System locale only; **provisioning always recorded `en-CA`**, so French devices got English prompts and notifications | Server locale write; in-app switch without reinstall or logout; provisioning sends the device's shipping locale; the server copy is synced on launch | SQL 530 L1–L4 · hosted · emulator · Flutter |
| **Region status** (AC-10) | No surface | Read-only, the person's own jurisdiction in their language; changing it is a Help request | hosted · emulator |
| **Edit profile, interests, photos, dating preferences after onboarding** (AC-02–04) | Reachable only during onboarding or from Discover | You-tab rows open the **existing approved** screens, prefilled from the server | Flutter |
| **Privacy and your data; delete account** (AC-08, AC-14) | Only via a generic Help request | A dedicated entry opening a `data_rights` **request**, preselected and editable. Execution switches stay OFF (C16) | Flutter |
| **Sign out** | **Did not exist** | Revokes this device's push token, revokes the session server-side, clears the stored session, and rebuilds the app from nothing | Flutter · emulator |
| **Report/Block from the game room** (FDD 5.8) | **Every stage's Safety control was `() {}` — inert** | Opens the same Report and Block, with the session as the report's context (CR-051), and safety resources | Flutter · hosted (report with `session_id`) |
| **Admin data-rights controls** | Endpoints existed; no console controls | A panel on `data_rights` cases; the server refuses while switches are off or the role lacks the permission | syntax check only — **NOT RUN in a browser** |
| **Admin invitation issue/revoke** | Functions only | `admin-invitations` endpoint (token returned once, never logged; list shows states only) | deployed; **console panel NOT BUILT**; refuses everyone until Beta Operations is assigned |

**Two defects found by the full SQL regression and fixed forward (0111):**
* The two new policy tables had no RLS (suite 010).
* Game Now's pool expiry read the clock twice (suite 550 P3, intermittent).

## 3. Decisions needed

### 3.1 New French (94 app strings + 15 admin strings), pending editorial approval

`l10n/fr-review/Twinnin-frCA-m11h-approval.xlsx`. **Nothing is recorded as approved.**

Intensity-level names (Icebreaker, Romantic, Flirty, Chemistry) stay English, like the Play tab and the game titles.
Translate them or not?

### 3.2 Provisional configuration (policy rows, review-due 2027-01-31). Confirm or change

| Setting | Provisional value | Why it is needed |
|---|---|---|
| `escalation_settings.rounds_per_level` | 3 | "level complete" (M1 §5.2) is not defined anywhere |
| `game_now_settings.pool_minutes` | 10 | how long availability lasts |
| `game_now_settings.decide_seconds` | 45 | the fixed card window; a non-start is revealed only when it ends |
| `game_now_settings.repeat_block_hours` | 24 | a pair that did not start is kept apart |

### 3.3 Verified invitation links (decision 3) — built on DEV, not activated

* **Android:** an `autoVerify` HTTPS intent filter on `/invite`. The host is a build property; the DEV default is
  `invite.twinnin.invalid`, which resolves nowhere.
* **Native code:** it passes Dart only a 64-hex token from the fragment, never the URL, and never logs it.
* **Dart:** it holds the token in memory and redeems it the moment the server asks. A refused token lands on the paste
  screen with the neutral refusal.
* **Not built:**
  * the iOS side (Associated Domains), with the rest of the iOS native channels on macOS;
  * the domain and its `assetlinks.json` / `apple-app-site-association`, with CR-049.

### 3.4 Still needing a product decision before it is built

* **In-game reactions and replies** (FDD 5.8, PL-22): rule 29 forbids emoji, so the vocabulary is undefined, and so
  is the free-text unlock.
* **Turn-based as an explicit mode** (PL-11, PL-31–33): play is already asynchronous, server-held and resumable. Not
  built:
  * the mode choice;
  * the "turn ready" push;
  * the PL-33 disconnect handling.

  These need the turn deadline and renderer rest states decided.
* **"In-call games":** no requirement found in FDD v2.6, TDD v2.7 or M1–M4.
* **Waitlist** (ON-11/12): it captures a contact, so it is blocked on C16 retention.
* **Player-found push notification** (FDD 5.14): Game Now is in-app only.

## 4. Verification

| Run | Result |
|---|---|
| SQL suites, local (55 suites, 111 migrations) | **all PASS** after the 0111 fixes; new suites 530 (37) · 540 (31) · 550 (31) |
| DEV migrations applied | 0107–0111 |
| Hosted (DEV, real JWTs) | account management **56/56** · escalation + game-room report **40/40** · Game Now **44/44** |
| Flutter, full | **735/735** (+ account surfaces 12, escalation and safety 7, Game Now 5, invite links 21) |
| Deno | **97/97**; fmt / lint / check clean on every new function |
| Emulator `android_qa.sh m11h` | **25/25 PASS**. Settings restored and read back; all 10 frames inspected, each showing only Twinnin |
| DEV build | `Implementation/builds/twinnin-dev-2026-11-26.apk`: release-mode, DEV target, scanned for secrets (none) |

**First runs that failed, and why:**
* The emulator journey failed five times on HARNESS defects, each fixed:
  * a one-way, flinging `scroll-to`;
  * the Language row's detail follows the device locale (en-US);
  * "Français" was mangled through Windows argument passing.
* One test's draft was wrong and was corrected with the reason recorded in the file (rule 58): 540 M6 expected a
  Romantic prompt, but the session level is a ceiling (0030).
* Two real defects were fixed forward in 0111 (see §2).

**CI gates, every one by name (all PASS):**
calling_privacy · calling_privacy_selftest · firebase_allowlist · flags_never_decide · fr_review · harness_integrity ·
logging_rule · matching_coverage · migration_lint · notification_payload · race_regression ·
rollback_recovery_container · safety_never_paywalled · schema_qualification · sql_suites_container.
The first gate run stalled on `calling_privacy_selftest` because a stdin was left attached; it was re-run with stdin
closed.

**NOT RUN:**
* Physical Android and iOS: deferred by decision.
* The admin console additions in a browser.
* Escalation driven through the five renderers on the emulator: proven by SQL, hosted and widget tests only.
* The iOS invitation-link side: not built.
* Pen test and monetization: later-work register.
* Production-sized load, Google Places production, CR-053 (b).

## 5. Intentionally disabled or gated (unchanged)

* Calls OFF for beta (R-1, policy data).
* Sample venues, labelled.
* Trusted-contact delivery OFF.
* Push sender runtime not in production.
* Age-assurance vendor: stub only.
* Biometric: none.
* Photo and identity verification: not in MVP.
* Premium: deferred.
* Legal text (SY-13): none approved.
* Data-rights execution switches: OFF.
* Google Places production: not activated.
* LiveKit production: not activated.

## 6. Later-work register

* Independent penetration test.
* Monetization (subscription and Profile Boosts; pricing gate unopened).
* Physical-device testing (owner, at the end).

## 7. Checkpoint 2 (2026-11-26) — the product owner's decisions, built

**Verdict on checkpoint 1:** PASS WITH FOLLOW-UPS (product owner, 2026-11-26).

**Decisions recorded:**
1. Level names stay English. The French pairs were handed over for batch review in
   `l10n/fr-review/Twinnin-frCA-m11h-review-batches.md` (now 151 pairs). **None is approved** and nothing is in the
   ledger.
2. The four timings are APPROVED, still as policy rows (0113): escalation after 3 completed rounds · Game Now search
   10 min · card 45 s · non-start cooldown 24 h.
3. Reactions: four fixed TEXT reactions, after the reveal only; free text only in the persistent chat.
4. Turn-based stays as built: no mode selector, deadline or turn push.
5. In-call games are required.

### 7.1 Built

| What | How | Evidence |
|---|---|---|
| **In-call games** | `calls-game` (state / invite) over `app.invite_in_call` and `app.call_game_state` (0113). The ordinary invitation and session path, with the call recorded beside it. The call surface offers "Play a game" on a CONNECTED call. The invitee accepts in the call. The same five renderers run on the stage, with Mute, Back to call and End call kept under it. **A game never reads or writes the call** (media key, room, token or state). Leaving a game returns to the call. The session outlives the call and resumes from Play | SQL 560 I0–I12 · hosted in-call 67/67 · Flutter · emulator |
| **Reactions** | `games-reactions`, `app.react_to_round`, `app.round_reactions` (0113): one per person per round, replaceable, **refused before the reveal**. Shared stage chrome: after the reveal, one row with the other person's reaction and a React control. The control opens a solid panel with all four reactions | SQL 560 R0–R6 · hosted · Flutter, including the layout test below · emulator |
| **Game Now push** | `game_now.found` (0112). Sent to both people at pairing, before anyone decides. The template names nobody and no game. **It is withdrawn at delivery** once the card is no longer open for its recipient. A tapped push opens Play and then Game Now | SQL 560 N0–N4 · SQL 280 amended · hosted |
| **Admin invitations console** | Issue (the link path is shown once), state list and revoke with a reason. Shown only to a role holding `beta_invitations.*`, which nobody holds | **browser-checked** on the loopback fixture, en + fr |
| **Escalation through a real renderer** | Red Flag, Green Flag on the emulator: round 3 completes a level, reactions go both ways, the private question, two yeses, and the stage then names Romantic | emulator `m11h2` |

### 7.2 Defects found and fixed

* **The full-screen game surface had no Safety handler.** Checkpoint 1 wired it only into the lobby's copy, so Safety
  stayed inert during actual play. Fixed, and pinned by a test.
* **The reaction strip broke a renderer twice.** The first version overflowed Red Flag, Green Flag by 143 px. A
  sideways-scrolling row then hid two reactions off-screen. Found on the emulator. Now:
  * one row, plus a panel;
  * `test/reaction_layout_test.dart` drives all five renderers to their reveal at 411×914 and 360×760 and requires no
    overflow, with every reaction on screen.

  Red Flag, Green Flag's reveal labels now scale down rather than overflow; they are unchanged wherever they fit.
* **The stage provides no surface scope**, so the first strip would have crashed on screen. Found by a widget test.
* **States audit:**
  * Edit profile and Interests did nothing on a failed read; they now open "couldn't be loaded" with Try again.
  * Edit profile, interests and preferences said nothing on a refused save; each now states it, announced.
* **Admin console:**
  * The one-time invitation link line did not follow a language switch.
  * A refused data-rights step was reported off-screen.

  Both found in the browser and fixed.

**Tests corrected, each with its reason in the file (rule 58):**
* 540 O5 and 550 G4 asserted *provisional* timings, now approved.
* 280's class list gained `game_now.found`.
* The m11h2 "no waiting" check was too broad: it caught the call's own M8-D media line.

### 7.3 Verification

| Run | Result |
|---|---|
| SQL suites, local (56 suites, 113 migrations) | **all PASS**, including new 560 (30 checks) |
| DEV migrations applied | 0112–0113 |
| Hosted (DEV, real JWTs) | in-call games + reactions + push **67/67** · Game Now **44/44** · escalation **41/41** |
| Flutter, full | **761/761** |
| Deno | **97/97** (log deny list now covers the reaction family) |
| Admin console in a browser | issue · one-time link · revoke · role hiding · French · data-rights steps and refusals, on the loopback fixture |
| Emulator `android_qa.sh m11h2` | **PASS, 0 failures**: escalation through Red Flag, Green Flag; reactions both ways; in-call game offer, accept, stage over a live call, Back to call (call still connected), call ended (game still active), resume from Play. Settings restored; frames inspected, Twinnin only |
| DEV build | `Implementation/builds/twinnin-dev-2026-11-26b.apk`: release mode, DEV target, scanned (no service-role key, database URL or management token; no review session) |

**CI gates, every one by name (all PASS):**
calling_privacy · calling_privacy_selftest · firebase_allowlist · flags_never_decide · fr_review · harness_integrity ·
logging_rule · matching_coverage · migration_lint · notification_payload · race_regression ·
rollback_recovery_container · safety_never_paywalled · schema_qualification · sql_suites_container.
`rollback_recovery.sh`, the host variant, is not one of the gates. It cannot run here (no host `psql`, exit 127); its
container variant is the gate, and it passes.

**NOT RUN:**
* Physical devices (deferred by decision).
* Production push delivery: the sender runtime is not in production, and the push was proven at queue and template
  level only.
* Video calls with real remote media on the emulator: the partner is API-only and never joins the media room.
* iOS.
* Pen test and monetization (later work).

### 7.4 Remaining

* **French:** 151 pairs await batch approval (decision 1).
* **The waitlist** (ON-11/12) is blocked on C16 retention.
* **The in-call call bar** stacks three full-width controls under the stage. It fits on the emulator, but it is the
  largest call on stage height; a one-row layout needs French length checks first.

## 8. Checkpoint 3 (2026-11-26): fr-CA final import, and the next engineering pass

**Verdict on checkpoint 2:** PASS (product owner).

### 8.1 fr-CA

**The 109 are IMPORTED and verified.** The source is `Twinnin-frCA-M11H-FINAL-APPROVED-109.xlsx`; the copy in
`l10n/fr-review/` is byte-identical to the one imported. Import counts:

| | Count |
|---|---|
| Rows | 109 |
| App strings | **94** |
| Admin strings | **15** |
| APPROVE | 59 |
| EDIT | 50 |
| Ledger entries | 109, `product_owner_editorial` (not linguistic certification) |
| Technical mismatches | **0** |
| Placeholder mismatches | **0** |
| Read-back mismatches | **0** |

How the import was checked:
* The importer is `tests/l10n/fr_m11h_import.py`. It validated every key in its OWN resource: arb files for app
  strings, and `admin/i18n.js` read through node for admin strings.
* It checked English byte-identity and the placeholders before writing, and refuses on any mismatch.
* Level names and game titles stay English.
* A re-verification afterwards matched all 109 against the shipped files and the ledger.

**The 42 new pairs are separate and NOT approved:** `l10n/fr-review/Twinnin-frCA-m11h-new-42.md`.
* Their straight apostrophes were aligned to the owner's typographic style (’) before review.
* The old batches file is marked superseded.

### 8.2 Engineering

| What | Result | Evidence |
|---|---|---|
| **Compact in-call controls** | One row (Mute · Back to call · End call) on an ordinary phone; two rows when narrow or the text is large. Every control keeps its full label and the 48 dp floor | Flutter (en/fr × 360/411 dp × 100/200 %) · emulator frame |
| **In-call journey with REAL DEV media** | The partner's media joins the room through the LiveKit CLI. The SFU reports **2 participants, device audio live, partner video**; the device's status reads "End-to-end encrypted". The media is unchanged during the game and after Back to call | emulator `m11h2`, 33 checks, **0 failures** |
| **Notification delivery (hosted)** | The **hosted dispatcher** (job secret, stub provider) hands an open card's push to the provider for both people. It **withdraws** the push of a person who already answered, and still sends the other's | hosted in-call **82/82** |
| **Push routing** | A tapped `game_now.found` opens Play, then the Game Now card read from the server; a chat push still opens Connections | Flutter |
| **Call recovery** | A second start on a live call returns the SAME call; a reconnect rejoins the same room | M8 calls suite **128/128** on DEV |

**Defects found and fixed:**
* **Game Now kept polling after its screen was torn down without its route completing**, as sign-out does. The
  controller now detaches on teardown, and a person still searching leaves the pool once.
* **DEV runs no notification scheduler,** so 1,557 due rows had built up. The hosted test now runs the worker as a
  scheduler would; it never changes what the worker selects.
* The French Game Now test asserted the old drafts. It now asserts the approved copy, still at 200 % with no overflow.

### 8.3 Verification

| Run | Result |
|---|---|
| CI gates, all 15 by name | **all PASS**: calling_privacy · calling_privacy_selftest · firebase_allowlist · flags_never_decide · fr_review · harness_integrity · logging_rule · matching_coverage · migration_lint · notification_payload · race_regression · rollback_recovery_container · safety_never_paywalled · schema_qualification · sql_suites_container |
| Flutter, full | **793/793**, including the new 200 % French layout QA for the M11-H screens (20) |
| Hosted | in-call + reactions + push + dispatcher **82/82** · calls **128/128** · Game Now **44/44** · escalation **41/41** |
| Emulator `m11h2` (real DEV media) | **0 failures** |
| DEV build | `builds/twinnin-dev-2026-11-26c.apk`, scanned clean |

**NOT RUN:**
* **Real FCM delivery to the emulator.** It needs an interactive Google sign-in from the owner to impersonate the DEV
  sender; the attempt waited on that sign-in and was stopped. Proven: the hosted dispatcher to the stub provider, and
  routing on tap.
* **Rendering of remote video on the device.** The CLI participant holds no per-call E2EE key, so its frames are
  undecodable by design. Measured at the SFU only.
* Physical devices, iOS, the pen test and monetization.

## 9. Final DEV-readiness (2026-11-26)

### 9.1 fr-CA: all 151 M11-H strings approved and FROZEN

* **The 42 newer pairs** were approved by the product owner: 4 edits, 38 as drafted. The edits:
  * `reactionSurprised`;
  * `reactionSeeYourPoint` (now « vous »);
  * `callGameChoose`;
  * admin `invIntro`.
* Imported by `tests/l10n/fr_m11h_new42_import.py`:

  | | Count |
  |---|---|
  | App strings | 18 |
  | Admin strings | 23 |
  | Push template | 1 row, as 2 ledger items (title and body) |
  | Ledger entries | 43, `product_owner_editorial` |
  | Mismatches | 0 |

* **The 109 were re-verified unchanged.**
* The fr_review inventory was refreshed from DEV, adding the push template; the gate passes.
* **The editorial review of the M11-H strings is FROZEN.** A new approval cycle starts only for genuinely new text.

**Validation:**
* Localization generation.
* Placeholders (0 mismatches).
* Bilingual layout:
  * the reaction strip and panel on all five renderers, en and fr, at 411×914 and 360×760;
  * the M11-H screens at 100 % and 200 %.
* Flutter **803/803**.

### 9.2 The verification gaps

| Gap | Status | Evidence / blocker |
|---|---|---|
| **Remote ENCRYPTED video during in-call games, on emulator clients** | **DONE** | `tests/hosted/m11h3_video.sh`: **two real app clients**, one on each emulator, each signed in as its own person and holding the per-call key. 0 failures on the second run:<br>• the SFU had 2 participants with 2 audio and 2 video tracks, before, during and after the game;<br>• both apps read "End-to-end encrypted";<br>• **each app rendered the other's decrypted video full-screen** (frames v1-*, inspected);<br>• the game opened on both over the live video call;<br>• Back to call returned to the video;<br>• the game outlived the call. |
| **Real FCM delivery on the emulator** | **NOT DONE: blocked on credentials** | The DEV sender is keyless and impersonates `twinnin-fcm-sender`. Google now requires an interactive re-authentication (`gcloud auth login`) by the owner. Done short of that:<br>• the hosted dispatcher, queue and delivery-time withdrawal (82/82);<br>• tap routing (Flutter). |
| **Navigation, recovery and error states** | **Fixed where found; not exhaustive** | Fixed this round: Game Now teardown polling; the earlier states-audit items.<br>Verified on the emulator: a cold restart resumes an in-call game at its open round; calls rejoin and reconnect (calls 128/128). |

### 9.3 Defects and observations recorded, not fixed

* **Native crash, once, in WebRTC's microphone thread.** `libjingle_peerconnection`, thread `AudioRecordJava`, a
  libc++ hardening assertion (index out of range).
  * It happened on the first two-emulator run, in the caller's app, seconds after a video call started.
  * It did not reproduce on the rerun, and it has never been seen in single-emulator runs.
  * It is in the bundled WebRTC library, not Twinnin code, and was seen with two emulators capturing the same host
    microphone.
  * It is **open, intermittent and unconfirmed on hardware**; the owner's physical-device pass should watch for it.
* **Low contrast of the call status line over very bright video.** "End-to-end encrypted." over the emulated camera
  scene (M8-D surface, `FullBleedMedia`). This is a visual-design question on an approved surface; it was not changed.
* ~~**A DEV prompt option reads "A quiet night in, just the two"**~~ — WITHDRAWN (owner, 2026-11-26; §10). It is the stored text, a prompt-catalogue
  content issue, not an app defect.
* **Harness rule broken, then fixed.** The first two-emulator run captured one frame ungated, after the app had died,
  and recorded the launcher. The frame was deleted, and every capture in `m11h3_video.sh` is now gated on Twinnin
  holding focus.

### 9.4 Final verification

| Run | Result |
|---|---|
| Flutter | **803/803** |
| CI gates, all 15 by name | **all PASS** (§9.5) |
| Emulator, two real clients (`m11h3_video.sh`) | **0 failures** (second run; the first run had the native crash above) |
| Emulator `m11h2` (real media via CLI) | 0 failures (§8) |
| Hosted | in-call / push / dispatcher 82/82 · calls 128/128 · Game Now 44/44 · escalation 41/41 |
| DEV build | `builds/twinnin-dev-2026-11-26d.apk`, scanned clean |

**NOT RUN:**
* Real FCM to a device (credentials).
* Physical devices.
* iOS.
* Pen test and monetization.

### 9.5 CI gates, every one by name (2026-11-26, on the final tree)

All 15 exited 0, so all 15 **PASS**:
* calling_privacy
* calling_privacy_selftest
* firebase_allowlist
* flags_never_decide
* fr_review
* harness_integrity
* logging_rule
* matching_coverage
* migration_lint
* notification_payload
* race_regression
* rollback_recovery_container
* safety_never_paywalled
* schema_qualification
* sql_suites_container

`rollback_recovery.sh` (the host variant) is not a gate. It cannot run here because there is no host `psql`; its container twin above is the gate (§6).

## 10. Functionality first: real FCM and call stability (2026-11-26, emulator only)

Product owner, 2026-11-26:
* Functional verification only.
* Game prompt wording, approved content and titles are **not** changed. The "A quiet night in, just the two" observation in §9.3 is **withdrawn** from the decisions list, because the owner will redesign game content personally.
* No monetization, pen test or beta.

### 10.1 Real Firebase Cloud Messaging on the Android emulator: 33/33 PASS

`tests/hosted/m11h_fcm_emulator.sh` reruns M8-C's two suites on the current build:
* `fcm_device.py`: **20/20**;
* `fcm_suppression.py`: **13/13**, block tests included on a fresh pair.

How it sends:
* The deployed `notifications-dispatch` code runs **locally** with `TWINNIN_PUSH_PROVIDER=fcm`.
* It uses a short-lived token from impersonating `twinnin-fcm-sender`. No key exists, and the token is never printed or written to disk.

Evidence:
* FCM's own message ids (`projects/twinnin-513703/messages/0:…`).
* `dumpsys notification` read back from Android.

Proven:

| Check | Result |
|---|---|
| Registration | PASS: 142-char token, re-registered in this run |
| Real FCM | accepted with a provider message id |
| Arrival | while backgrounded · after process death (`am kill`) · in the foreground with no banner |
| Notification text | title `New message from Bo`, no body, the message's words absent |
| Delivery behaviour | idempotent re-dispatch · tap opens and routes |
| Quiet hours | defer in the stored zone, then release |
| Revoked device | receives nothing; re-registration restores delivery |
| Block | suppresses; the stale deep link is refused |

**Rule 80 boundary, quoted whole:** "FCM application / provider behaviour — REAL DEV PROOF. Production hosted sender runtime — PENDING."
* This run used the local sender.
* The hosted DEV dispatcher stayed on the stub provider. The script refuses to run if it reports `fcm`.

**Isolation.** The real sender claims the oldest due rows across DEV.
* Before it runs, the hosted stub drains the backlog, including the fresh pair's own setup notifications.
* The run refuses to start if any other row falls due inside its 30-minute window.
* The device token is revoked, with a reason, at the end.

**Found and fixed: test harness only, no app defect.**
1. **Stale cached token.** The first run got 4 real message ids, and nothing arrived (8 failures).
   * The device harnesses reinstall with `install -r`, which keeps the SDK's cached token.
   * The run now starts from cleared app data.
2. **Dropped emulator connection.** On the second run (6 failures), the emulator's Google Play services had **lost its idle connection to Google** without noticing.
   * The connection was dropped by the emulator's NAT, and the next heartbeat was up to 29 min away.
   * Bouncing the network reconnected it, and the queued Twinnin message arrived at once (`Successful broadcast to ca.twinnin.twinnin … priority=HIGH`).
   * This is the emulator's network, not the app. A real handset's heartbeat is **untested** (physical devices deferred).
3. **Pair setup notification.** On the third run (4 failures), the fresh pair's own "You and Bo are connected" notification, added since M8-C, was the extra row the title and body checks read.
   * It is now drained before the run.
   * The M8-C checks themselves are unchanged.
4. **Ungated captures.** The M8 script captured the launcher and the notification shade, which breaks the capture rule.
   * Those frames are now **skipped, never taken**.
   * No check depended on a frame, because delivery is read from `dumpsys notification`.
5. **Teardown refused.** The first teardown omitted the revoke reason the schema requires and was refused. It now states one.

### 10.2 The intermittent native WebRTC abort: investigated, not reproduced

Signature from §9.3:
* SIGABRT in `AudioRecordJava`, inside `libjingle_peerconnection_so.so`;
* a libc++ hardening assertion, `span` index out of range.

Library versions:
* `livekit_client` 2.13.2;
* `flutter_webrtc` 1.6.3;
* native `io.github.webrtc-sdk:android:150.7871.04`.

Results:
* `m11h3_video.sh` now checks for a crash at each stage: call start, game open, back to call and end call.
* It keeps the full crash buffer as evidence, which holds no personal data.
* **5 consecutive runs:** each was a video call between two real app clients, plus an in-call Guess Me game, Back to call and End call.
* **0 crashes · 0 failures** in those 5 runs.
* **Total: 1 abort in 7 two-emulator runs.**
* No public report matches the signature.

Assessment:
* The abort is in the bundled WebRTC audio-capture path. Two emulators were sharing the host microphone when it happened.
* It is **not a demonstrated Twinnin defect**, so no change was made.
* A dependency upgrade without a reproduction would be a change without evidence.
* It stays **open, intermittent and unconfirmed on hardware**. The owner's physical-device pass should watch for it.

### 10.3 What remains untested
* The production hosted FCM sender runtime (not built; rule 80).
* FCM heartbeat behaviour on real handsets.
* Physical devices and iOS.
* Pen test and monetization: deferred.

### 10.4 CI gates after this work, every one by name

All 15 **PASS**:
* calling_privacy
* calling_privacy_selftest
* firebase_allowlist
* flags_never_decide
* fr_review
* harness_integrity
* logging_rule
* matching_coverage
* migration_lint
* notification_payload
* race_regression
* rollback_recovery_container
* safety_never_paywalled
* schema_qualification
* sql_suites_container

Flutter was **not rerun**, because no app code changed in §10 (test scripts only). The last run, 803/803, stands for the unchanged app. The build `twinnin-dev-2026-11-26d.apk` is unchanged.

## 11. CR-060: single-operator mode (approved 2026-11-26; built on DEV)

The product owner is the only operator and chose: "No outside approver, just me".

**Built:**
* `0114` adds the `owner` role.
* `0115` adds:
  * the owner's permissions: every permission any role holds (17), plus `data_rights.request_deletion`, for 18 in total;
  * the two designation triggers, amended to admit `owner` only;
  * `app.sole_operator_exception`, evaluated live;
  * `support_cases.appeal_independent`;
  * `independent` in the appeal and lift audit entries;
  * `applied_by_me` on the operator's case view.
* The console warns "You applied this restriction. Your decision will be recorded as not independent."

**Unchanged:**
* every other role's refusals;
* D-6: the export permissions stay ungranted;
* every data-rights execution switch stays OFF (C16);
* the release-gate approvers;
* the person's notice: nothing about who decided.

**DEV operators.** `admin_dev.py --owner` provisioned ONE owner login and deactivated all 19 synthetic operators left by earlier runs. Nothing was deleted, so their audit history stays attributed. `--retire` deactivates a test run's operators afterwards. While another safety lead is active, the exception is OFF by design.

| Evidence | Result |
|---|---|
| SQL 570 (new) | **24/24**: permissions and triggers · the exception live (on alone, off with another lead, never for a lead, never when inactive) · refused with another lead present (paired negative) · alone it upholds and lifts, recorded not independent on the case and in the ledger · views · not client surface |
| SQL 400–560 on a fresh database | all pass. Two assertions were updated with the reason in the file (rule 58): 440 A3 and 500 B1, both now "no role but owner" |
| Hosted `owner_e2e.py` with the owner's real Auth JWT | **19/19**: whoami lists every permission · every panel's endpoint answers · report → review → suspend → appeal → `applied_by_me` → uphold alone → recorded not independent → second appeal → lift → the person sends again · deletion refused by the OFF switch (`operator_entry_disabled`), not by permission |
| fr-CA | 1 admin string drafted (`l10n/fr-review/Twinnin-frCA-cr060-1.md`), pending editorial approval |

**Owner login:** `C:\Users\arnav\twinnin-dev-owner.json`, outside the repository and never printed. The earlier five role logins are deactivated.

**CI gates after CR-060, all 15 by name: all PASS.**
* calling_privacy
* calling_privacy_selftest
* firebase_allowlist
* flags_never_decide
* fr_review
* harness_integrity
* logging_rule
* matching_coverage
* migration_lint
* notification_payload
* race_regression
* rollback_recovery_container
* safety_never_paywalled
* schema_qualification
* sql_suites_container (every suite, 0 failures, including 570)

Flutter was not rerun, because no consumer-app code changed.

## 12. CR-061: beta invitations removed (approved 2026-11-27; done on DEV)

**Decision (product owner):** "remove and clean anything related to invitation". Google Play closed testing and Apple
TestFlight already decide who can install a closed-beta build. This is M11-G G-E1 option A, distribution only.
Supersedes CR-057 and CR-059. The record is in `CHANGE-REQUESTS.md` CR-061.

**Removed:**
* **Database:** 0116 switches provisioning off invitations and retires the permissions. 0117, the destructive drop,
  is registered in `DESTRUCTIVE-APPROVALS.md`. It drops:
  * `app.beta_invitations` (0 rows on DEV);
  * the issue, revoke and redeem functions;
  * `policy.invitation_required`;
  * the two policy columns.
* **Server:** `admin-invitations` was deleted from DEV (read back 404). `account-provision` (v71) calls
  `app.provision_user` with no invitation. `jurisdiction-resolve` (v69) no longer returns `invitation_required`.
* **Admin portal:** the Invitations tab, its code and its strings. 25 ledger entries for the deleted strings were moved,
  unedited, to `ledger.json` → `retired`. That approves nothing.
* **App:** removed the following. Sign-up goes straight from sign-in to date of birth.
  * the invitation screen and its 5 strings;
  * the `invitation` onboarding step;
  * `redeemInvitation`;
  * `invite_links.dart`;
  * the Android App Link intent filter, `MainActivity`'s invite channel and the `inviteHost` build property.
* **Tests:**
  * retired: suite 500 and `beta_invitation_e2e.py` (`tests/retired/README.md`, with the replacement coverage);
  * rewritten with rule 58 notes: 510 C4, 520 A1–A7, 570 A2/A6;
  * removed: `invitation_flow_test.dart`, `invite_links_test.dart`, and the m11g device section 3 and m11h
    link-log check;
  * updated: `calls_off_e2e` asserts the field is absent.

**Kept, inert:**
* the `beta_operations` enum value. A trigger now lets it hold nothing, and lets no role hold `beta_invitations.*`;
* audit rows and the sensitive event types, because the ledger is append-only;
* the logging rule's deny entries for invitation tokens. Removing a deny rule would weaken rule 50.

**Honest consequence:** a `closed_beta` jurisdiction now admits anyone who has a build. Age eligibility and the kill
switch still apply.

**Results:**

| Run | Result |
|---|---|
| SQL suites (container) | 117 migrations, 0 suite failures |
| Flutter | 780/780 (803 minus the 23 removed invitation tests) |
| `flutter analyze` | 0 errors |
| Deno check / fmt | PASS |
| `privacy_export_test` | 7/7 |
| hosted `account_provisioning` | 44/44 |
| hosted `calls_off_e2e` | 14/14 |
| hosted `owner_e2e` | 18/18 (the invitations-panel check removed) |

## 13. CR-062: the user directory in the admin portal (approved 2026-11-27; built on DEV)

**What the owner can now do:** a **Users** tab lets the owner find any account and work on it.
* **Search** by email, phone, user id or the start of a name. A reason is required.
* **Open** an account. It shows:
  * the login, as email or phone, in full;
  * account state and an age BAND;
  * the profile and photo states;
  * restrictions, activity counts and support cases.
* **Correct** an account:
  * the name;
  * the bio, which may only be cleared or trimmed;
  * the language;
  * take down a photo;
  * require a new age check.
* **Delete a test account**, on DEV and only for a synthetic account.

Every action is audited with its reason. The record of the decisions is CR-062 in `CHANGE-REQUESTS.md`.

**Built:**
* **Database:** `0118_user_directory.sql` adds the permissions, an owner-only trigger, search, record, corrections and
  the synthetic test. `0119_test_account_evidence_delete.sql` lets a synthetic account's append-only age evidence go,
  only through the test delete.
* **Server:** `admin-users` v1, which checks the DEV project before any test delete.
* **Portal:** the Users tab, 72 strings, **English-only by product-owner decision** (2026-11-27). There is no French;
  `ledger.json` → `english_only` records the decision, and the exit gate lists the strings on every run.
* **Fixture:** `admin_fixture_server.py` has a users stand-in.

**Results:**

| Run | Result |
|---|---|
| SQL suites (container) | 119 migrations, 0 suite failures. Suite 580 adds 32 checks: permissions, search audit, record minimisation, corrections, the real-vs-synthetic delete and the evidence exception's limits. |
| `privacy_export_test` | 7/7. The scan now includes `admin-users`, and it caught a comment naming the execution function, which was then reworded. |
| hosted `users_e2e` | 15/15, run with the owner login on DEV. It leaves nothing behind. |
| browser, en, loopback fixture | search, results and the record view checked. One wrong column label ("Reporter → subject") was fixed to "Province or state". |

**Follow-up (2026-11-27, owner: "show all the users and update delete button on each"):** `0120_user_directory_list_all.sql`.
* `app.users_list` returns EVERY account, newest first, 50 a page, with the total. Each page needs a reason and is
  audited as `users.listed` (offset and count).
* Each row now says whether it is a test account.
* The Users tab has **Show all users**, Previous/Next, and on each row **Edit** (opens the record) and **Delete**. Delete
  appears only on a synthetic test account; a real account reads "Real account".
* Results: suite 580 B6–B8 pass. `admin-users` was redeployed. On DEV: 1,365 accounts in pages of 50, and a page
  without a reason is refused 400. `users_e2e` 15/15. Browser (fixture): the row buttons render as described.

**Follow-up (2026-11-27, owner: "drop the reason requirement for the list, also sort ... on created date and
login"):**
* `0121_user_list_sort_no_reason.sql`: the reason is optional for **Show all users** only. Search, opening a record,
  corrections and deletes still require one. The list can be sorted by **Created** or **Login** (email, else phone),
  ascending or descending, on the server, so the sort spans every page. An unknown sort is refused.
* **Defect, found and fixed the same hour:** 0121 was applied to DEV in the same command as the failing suite run.
  `audit_write` refuses an operator's sensitive event without a reason, so a list with no reason returned 500 on DEV for
  a few minutes. `0122_user_list_reason_default.sql` records the literal `no reason given (optional for the list, 0121)`
  in that case. The audit row is still written and still says no reason was given.
  * Lesson: apply to DEV only after the suite has passed, never chained in the same command.
* **Results:**
  * suite 580 B9–B13 pass: no reason needed, still audited, created ascending puts the oldest first, login ascending
    and descending are ordered, and an unknown sort is refused;
  * on DEV, all four sort orders return 50 of 1,365;
  * `users_e2e` 15/15;
  * browser (fixture): the arrows render and a click flips the order.

## 14. CR-063: the You tab rebuilt to the owner's reference design (approved 2026-11-27; built)

The record is CR-063 in `CHANGE-REQUESTS.md`: the rule amendments, the content corrections, and the build.

| Run | Result |
|---|---|
| Flutter | 787/787 (`you_tab_test.dart` is new; two suites rewritten with rule 58 notes; three goldens regenerated and inspected) |
| `flutter analyze` | 0 errors |
| fr_review | PASS. The 19 new French strings are DRAFTS, not approved. |
| Emulator | **Not run**: the product owner tests the app on the emulator themselves (2026-11-27) |

## 15. CR-064 (no offline demo) and CR-065 (Screen 1, black-and-gold Welcome) — 2026-11-27

The record for each is in `CHANGE-REQUESTS.md`. CR-065 is complete for Screen 1 and waits for the owner's approved
background artwork. Results: Flutter 795/795; analyze clean; fr_review PASS. Emulator evidence is in
`Milestones/M11/screens/`.

**CR-065 Screen 2 (2026-11-27):** the country step was rebuilt in black and gold, and the system-back defect was fixed (rule 72). Flutter 808/808. The record is in CHANGE-REQUESTS.md; emulator evidence is in `Milestones/M11/screens/country-cr065-*.png`.


**CR-065 location step (2026-11-28):** country and province/state combined into one screen with dependent selections; codes, `onChoose` and the server unchanged; five taps at this step (rule 19, owner's brief). Flutter 811/811; see CHANGE-REQUESTS.md CR-065.

**CR-065 app-wide redesign (2026-11-28):** every screen in the black-and-gold identity via shared tokens/components; the app is dark regardless of system setting; game renderers untouched. Flutter 811/811; evidence in `screens/redesign/`; see CHANGE-REQUESTS.md.

**CR-066 photo review (2026-11-28):** admin Photo review tab, owner only, audited; suite 590 PASS; hosted 16/16. Fixed the shared Storage DELETE defect (no object delete had ever succeeded). **CR-067 DRAFT:** signed personal media is served from the CDN cache — open, nothing changed.
