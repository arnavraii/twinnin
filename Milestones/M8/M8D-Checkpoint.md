# M8-D — Calling: the checkpoint

**Status** Implemented and verified, hosted and on a device. **At the M8-D checkpoint,
awaiting approval.**
**M9 has NOT begun.** No Scale tier purchased, no LiveKit account created, no production
calling.

**One thing is not delivered and is not claimed: B's picture decrypted on A's screen.**
Two-way media is proven at the SFU — both participants publishing, each control read back
from the server — but the second participant is the vendor's CLI, which is not a Twinnin
client and does not hold the per-call key. It receives frames it cannot decrypt, which is
E2EE working. See §6.

---

## 1. The LiveKit configuration used

**A self-hosted LiveKit server running locally.** Apache 2.0, the vendor's own image,
version 1.13.11, development key pair. This is the "lowest appropriate LiveKit environment"
the instruction asks for, and it is lower than the free cloud tier:

* **No LiveKit account exists.** None was created.
* **No plan is purchased. Scale is NOT activated.** Region pinning is a Scale feature and
  is therefore not configured — it is part of the production path in §7, not this one.
* **No call data has reached LiveKit Cloud**, because nothing in this work talks to it.

Configuration is three function secrets on the Canadian DEV project — `LIVEKIT_URL`,
`LIVEKIT_API_KEY`, `LIVEKIT_API_SECRET`. The key pair is `devkey` / `secret`, which LiveKit
publishes in its own documentation, and `_shared/livekit.ts` **refuses to sign a token with
it when `TWINNIN_ENV` is production** — the same pattern as the assurance and push stubs, so
a development default cannot quietly become a production configuration.

## 2. The shape, and why it is this shape

    app.call_eligibility  ->  app.call_join_grant  ->  mintJoinToken()  ->  the client

One direction, and nothing flows back. **There is no code path on which a provider response,
a provider error, a webhook or a room state could make a call permitted.** The decision is
made and signed before the provider is involved at all.

`app` (0053) **names no provider and mints no credential**. A room is a `text` name the
schema generates; the JWT that admits somebody to it is signed in the edge layer from a
secret the database never holds. `tests/ci/calling_privacy.sh` keeps the vendor's name in
one backend file and the SDK import in one client file. If LiveKit were replaced tomorrow,
two files change and the domain layer does not.

**E2EE, stated precisely.** Media is encrypted with a 256-bit key the domain layer mints per
call and hands to the two participants over TLS. **The provider never receives it**, so the
SFU relays ciphertext it cannot read. That is not a claim that Twinnin could not decrypt —
our own layer mints the key — but the key is cleared when the call ends (by check
constraint), no media is stored anywhere, and the accurate sentence is "the provider cannot
read the call".

## 3. Three things that are structural rather than remembered

**1. Recording has nowhere to go.** `app.calls` has no recording reference, transcript,
egress target or media URL column, and no such table exists in `app` or `policy`. The join
grant sets `roomRecord: false`, so a client could not start an egress if it asked. The
server itself reports no egress service connected at all. A rule somebody must remember is
weaker than a schema with no field for it.

**2. The medium is a grant, not a convention.** A voice call's token may publish a
microphone and nothing else; a video call's may publish a camera and a microphone.
`screen_share` is in neither list. "Voice" is therefore not something a modified client can
ignore — the server will not accept the camera track.

**3. One live call per connection**, by partial unique index. Two people tapping at the same
instant produce one call, and the second tapper is told `is_initiator: false`, so their
client shows the incoming screen rather than starting a rival room.

## 4. Calling flows demonstrated

Every state the instruction names: start voice · start video · incoming · ringing · accept ·
decline · connected · mute/unmute · camera on/off · switch camera · speaker/earpiece · end ·
missed · ended · network interruption and reconnect · counterparty disconnect · connection
becomes blocked or ineligible.

Three are worth calling out because of how they are implemented:

* **A block ends a call in progress**, inside the block's own transaction (0054). Eligibility
  is re-read on every status poll and every token grant, so a blocked pair cannot rejoin or
  refresh — but two clients already in a media room hold valid tokens and the provider has no
  idea what a Twinnin block is. The call row is the authority both clients poll, so ending it
  there is what takes the call down, within one poll interval.
* **The end reason is derived, never supplied.** Declined when the recipient ends a ringing
  call, cancelled when the initiator does, completed from connected. A client cannot write a
  call history it did not live.
* **A counterparty leaving the media room does NOT end the call.** They may be reconnecting.
  Only the server decides, and the surface narrates the silence meanwhile.

**Reason disclosure.** `unavailable` is the collapsed ending and covers a block in either
direction and a loss of eligibility on either side. The blocker and the blocked user read
**byte-identical** call status — asserted, because a single differing field would be the side
channel. The branded disclosed-ending string never appears on a call surface; rule 75 binds
it to a private Keep Talking result, and `calls_test.dart` asserts that for every end reason
there is.

## 5. Security and privacy tests

| Required | How it is proven |
|---|---|
| unrelated user denied | 404, identical to a connection that does not exist |
| blocked pair denied | both directions, at start, at accept, and at re-grant |
| ineligible participant denied | counterparty ineligible → no token; the account is not served its own ring |
| **expired token denied** | an expired token forged with the REAL key, presented to the real server → 401 |
| **token cannot join another room** | the room is a SIGNED claim, so the only way to reach another room is to change it — a token with its room swapped is presented to the real server → 401 |
| reconnect | a fresh grant, never a refresh; re-runs eligibility, so a block mid-call stops it |
| call end leaves connection/chat intact | connection live, conversation sendable, a message still sends |
| no recording/transcription artefact | no column, no table, no audit row, and **the server itself reports no egress** |

The three refusals are measured against a **paired positive**: an unmodified payload re-signed
with the real key is accepted, so they are about the content and the expiry rather than about
the forging helper producing something malformed.

**Logging.** Three new denied families (`log.ts`): the join material (room, media key), **why
a call ended**, and anything that measures the call (duration, talk time, audio level).
`state` and `medium` stay loggable, because ringing/connected/ended is what makes a media
fault diagnosable and says nothing about why — the paired control asserts that.

## 6. Evidence

| | |
|---|---|
| SQL suites | **258 assertions, 0 failures**, 54 migrations, clean database |
| `tests/sql/290_calls.sql` | **9 assertion groups** — the boundary, collision and retry, the join grant, accept-after-block, a block mid-call, expiry, the notification, and what cannot exist |
| Flutter | **402 tests pass** (+36 over M8-C), analyzer clean |
| Edge-function unit tests | **39 pass** (+3) |
| `tests/hosted/calls_e2e.py` | **128 checks, 0 failures**, hosted, against a REAL SFU |
| M8-C regression | **96 checks, 0 failures** |
| M8-B regression | **123 checks, 0 failures** |
| M8-A regression | **67 checks, 0 failures** |
| M7 exit regression | **90 checks, 0 failures** |
| CI gates | logging · migration lint · safety-never-paywalled · notification-payload · schema qualification · firebase allowlist · harness integrity · **calling-privacy** — **all PASS** |
| Goldens | 2 new surfaces × 2 modes |
| Device | 6 frames, `hosted-evidence/m8d-calls/` |

**The device run** (`tests/hosted/calls_device.sh`) places a video call from the handset,
reads the call back from the database, and then measures everything at the SFU:

```
A, while it rings:   participants=1  audio=1 video=1 muted=0
after B answers:     participants=2  audio=1 video=2 muted=0
after Mute:          ada  audio:muted video:live
after camera off:    ada  audio:live  video:muted
after End call:      the device's media session is gone
```

A frame showing a dimmed microphone proves a widget rendered; a muted track at the SFU proves
the other person stopped being able to hear. B answers through the **deployed endpoint as
themselves** — an earlier version of the harness set `state = 'connected'` in SQL, which is a
fixture wearing the costume of evidence.

**What the device run does NOT show, precisely.** B's video rendered on A's screen. B is the
vendor's CLI; it is not a Twinnin client and does not hold the per-call key, so the handset
receives frames it cannot decrypt — which is exactly what the key is for. Proving *decrypted*
two-way video needs two Twinnin clients; a second emulator was attempted and would not boot
alongside the first on this machine. **This is the one open device item, and it is recorded
rather than claimed.**

### Defects found, and where

**In the product:**

1. **A refused accept left the call RINGING.** `app.accept_call` ended the call as
   `unavailable` and then raised — and the raise rolled back the very update that ended it,
   leaving a ringing call on a pair no longer allowed to talk. It failed in the safe-looking
   direction: a refusal *was* returned. Found by suite 290 §E, which asserts the resulting
   STATE rather than the error class. It now returns the ended state instead of raising.
2. **A video call showed no video.** The media adapter listened for `ParticipantConnected`
   and nothing else, so the surface rebuilt at the one moment a remote track is guaranteed
   not to exist and never again. Found on the device, against an SFU that was reporting two
   published video tracks. Fixed by listening for track subscription and mute events;
   regression in `device_regressions_test.dart`.
3. **The ending screen lost the counterparty's name** when somebody hung up before the first
   status poll — "Call ended." over nothing. Caught in a golden.

**In the harness, which is worth recording because three of them would have produced green
runs:**

4. **A gate that passed on its own documentation.** `calling_privacy.sh` checked for
   `roomRecord: false` in the raw file; deleting the real grant line left it passing on the
   doc comment that explains the default. Prose is now stripped first. Found by proving the
   gate could fail.
5. **An instrument that counted zero.** `lk_room.py` read the track kind as an integer enum
   while the server returns the name, so it reported `audio=0 video=0` for a room that
   demonstrably had a video track — every media assertion would have passed by measuring
   nothing.
6. **The egress check passed when the CLI was unreachable.** Rule 74 exactly. Reachability is
   now its own assertion and the egress check depends on it.
7. **`notifications_e2e.py` only passed in the afternoon.** It left a 22:00–07:00 quiet window
   set in America/Halifax and then expected an immediate claim. Found at 01:30 Halifax time,
   where the product was right and the harness was asking the wrong question. Each section now
   owns the state it depends on; quiet hours keep their own section and their own control.
8. **The device harness exceeded the ring deadline.** 34 seconds of SFU polling before the
   counterparty answered, against a 45-second ring. The server was right and the script was
   slow; the steps are now ordered by urgency.

**And one build issue:** the two native modules the SDK brings in will not compile under a
directory containing an ampersand on Windows — Kotlin's incremental cache cannot be closed.
`kotlin.incremental=false`, with the reason recorded in `gradle.properties`.

### Two tests amended, with reasons recorded (rule 58)

`tests/sql/280_notifications.sql` §H and `notifications_e2e.py` both pinned the notification
class enum to two values and failed when 0052 added `call.incoming` — which is the assertion
doing its job. Both are **re-pinned to the new complete set, not loosened**: the lists stay
exhaustive, so a fourth class fails too. There is still no class for a block, a report, a
Keep Talking decline, a **missed call** or an engagement prompt.

---

## 7. What is NOT done, and is not claimed

* **No production calling.** Scale is not purchased, no production tier is activated, and
  **Canadian region pinning is not configured** — pinning is a Scale feature. The production
  path is: activate the tier, enable Canadian pinning, verify the live project configuration,
  re-run the residency and routing evidence. None of it has been done and none is claimed.
* **The ten contractual questions are OPEN.** Five are not answered by any public document:
  what IP and device metadata is processed, session-analytics retention, whether telemetry
  can be disabled, support-access locations, and the AWS/Linode discrepancy between the DPA's
  own text and the published subprocessor list. The other five are documented but not
  contractually confirmed for us. **None may be reported as answered until written vendor
  evidence exists.**
* **C17 X11 is open**, as five separate entries — realtime media, signalling,
  metadata/telemetry, support, subprocessors — because the five have five different answers.
  **Media residency in Canada is a production target; metadata residency is US or EU only and
  is immutable at project creation.** That distinction is preserved in the register and must
  never be collapsed into "LiveKit keeps our data in Canada".
* **No call notification actually sends.** `call.incoming` exists and is enqueued, but
  `TWINNIN_PUSH_PROVIDER=stub` and C17 X5 (FCM) is still open. Calling is deliberately not
  coupled to it: the ring is found by polling.
* **No call history surface.** Calls are recorded and cascade with either account, but
  nothing lists them. A call log is a product decision with its own disclosure questions.
* **No background calling.** A call lives only while the app is in the foreground; there is
  no foreground service and no `FOREGROUND_SERVICE` permission, deliberately.
* **No iOS device validation.** The client is iOS-compatible and nothing in it is
  Android-specific; actual iOS compilation remains at the iOS readiness gate.
* **fr-CA pending human tone review** — 36 new client strings and the three new notification
  templates. Authored, never machine-translated, same single M11 gate as M8-A's.

---

## 8. Raised for decision

1. **A call interrupts a game.** A ring takes the whole screen, above the game stage, because
   it has to: the ring expires in 45 seconds, so a surface that waited its turn would be a
   call the person never had the chance to answer. The game session is untouched server-side
   and is still there afterwards. Whether an active game *should* suppress a ring is a real
   product question and is not settled here.
2. **Polling, and the CR-046 decision.** There is no push, so the ring is polled every three
   seconds and an active call's state every two. A 45-second event is the strongest argument
   in CR-046 — it is where the interval is most visible to the person waiting. Carried to the
   same M11 decision rather than settled separately.
3. **The one-hour review token bit again.** Rule 79 carries this forward already; it cost two
   rebuilds in this milestone. It belongs to the authentication/session-resume gate, and a
   calling session is the case where losing context mid-interaction would be worst.

---

## 9. Approval, and the one item carried open

**M8-D engineering is APPROVED, 2026-11-15, with one device item open.** The approval
preserves, and this checkpoint is the record of, the properties listed in the tracker header:
provider-independent eligibility, room- and participant-scoped short-lived server-minted
tokens, the connection / conversation / eligibility precondition, block terminating the
application call state, eligibility re-checked for grants and status, the collapsed
`unavailable` behaviour, server-derived end reasons, recording and transcription and egress
off, screen share unavailable, no call-content logging, the privacy CI gate, and the real-SFU
expired-token and wrong-room negative controls. **None of these may be relaxed by later
work**, including by work that finds them inconvenient.

### Two-Twinnin-client E2EE video render — **PASSED 2026-11-15**

**Twinnin A -> encrypted video -> SFU -> Twinnin B decrypts -> Twinnin B
renders**, and the reciprocal direction, with **E2EE enabled throughout**.
Nothing was disabled to make it pass; a run without the per-call key would test
the opposite of the claim.

A is a **physical Redmi Note 7 Pro** (MIUI V125, Android 10) over the LAN, B is
the **Android emulator**, both running real Twinnin builds signed in as two
different synthetic DEV accounts, against the self-hosted LiveKit server.

**The SFU could not answer this question and was never asked to.** It cannot
decrypt either — that is what a per-call key means. The instrument is the pixels
on the other device's screen, measured as **sustained change**: the weakest
consecutive pair in a six-frame sample, over the region the remote video
occupies, excluding the self-view and the controls, which are local content.

| Measured | luma | weakest pair | verdict |
|---|---|---|---|
| **B renders A's encrypted video** | 168.8 | 1.14 | live |
| **A renders B's encrypted video** | 156.6 | 0.75 | live |
| A's camera OFF -> B's picture | 15.3 | **0.00** | dead |
| A's camera ON -> B's picture | 168.6 | 0.68 | live |
| B's camera OFF -> A's picture | 17.4 | **0.00** | dead |
| B's camera ON -> A's picture | 172.0 | 3.45 | live |
| Call ended -> A's picture | 241.0 | **0.00** | dead |
| After a network interruption -> A's picture | 155.1 | 0.46 | live |

**The zeros carry the proof.** A surface that is not being repainted does not
drift: every state with no decryptable video measured *exactly* 0.00, never
0.01. Without that paired control "bright and moving" would be satisfied by any
screen at all (rule 74) — and because the thing that changed was the **other**
device's camera, the same control is the causal proof that what each device
rendered came from its counterparty rather than from itself.

Also verified with E2EE on: **audio** (two live audio tracks), **mute** asked of
B's own microphone track by identity and kind, **camera toggle** in both
directions, **a network interruption** with both participants back in the room
and the call still `connected` server-side, and **end call** leaving
`ended | completed | key cleared`, the connection live and the persistent
conversation open.

**Harness:** `Implementation/tests/hosted/calls_two_client.py`.
**Readings, provenance and frames:** `hosted-evidence/m8d-two-client/RESULTS.md`.

**What was human, and why it is recorded.** MIUI refuses `INJECT_EVENTS` into a
third-party app and refuses `uiautomator` a view hierarchy on this handset —
with "USB debugging (Security settings)" enabled and a Mi account signed in. So
**A's taps were a person's** and B's were the harness's, and A is asserted
entirely through what MIUI does not gate: screen captures, the SFU's admin API
and the database. A harness that quietly fell back to screenshots would report a
human-driven run as an automated one.

**Seven instrument defects were found and fixed**, each of which could have
produced a false result — a tap MIUI refused that looked like a success, an
empty capture that read as a perfect black frame, a magnitude threshold that
measured how interesting the room was, a muted-track COUNT that depended on the
other device's camera, a reconnect measured before the stream came back, an
unreachable egress API that would have read as "nothing was recorded", and one
assertion that was literally `check(..., True)`. They are listed with their
reasoning in `RESULTS.md` and in the harness itself.

### Real Android push — PENDING

Unchanged and not coupled to calling. M8-C's six-step external gate stands in full: Firebase /
FCM configuration, C17 / DPA handling, secure credentials, a real Android push, a
privacy-safe payload, quiet-hours behaviour, block suppression and authorized deep-link
opening. **No message body and no intimate content ever enters a payload** — the M8-C payload
is structurally incapable of carrying content, and that property is what the real-push test
must confirm end to end rather than re-derive.

### The DEV LiveKit container

**Stopped and removed, 2026-11-15**, and it is to be started only while a calling test is
actually running. It is a local self-hosted server with development keys; it is not an
account, it is not Scale, and **nothing observed through it may be offered as evidence about
LiveKit Cloud's residency, retention, telemetry or subprocessors.** The ten contractual
questions stay open on that basis.
