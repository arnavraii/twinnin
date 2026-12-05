# M8-C — Notifications: the checkpoint

**Status** Implemented and verified, hosted and on a device. **At the M8-C checkpoint,
awaiting approval.**
**M8-D (Calling) has NOT begun** — no provider compared, contacted or named, no SDK, no C17
entry for one. **M9 has not begun.**

**One thing is not delivered and is not claimed: a push does not actually arrive on a
device.** `TWINNIN_PUSH_PROVIDER=stub`, because C17 register entry **X5 (FCM) is OPEN** and
closing it needs a Firebase project, its credentials and the subprocessor review — yours to
provide, and **a subprocessor is a register entry before it is a dependency** (rule 3).
Everything up to and including the finished payload is built and proven. See §4.

---

## 1. The three decisions that came with the M8-B approval

**Blocked history — reversed, and made symmetric.** M8-B served a blocked pair's history to
neither side. Your decision reversed that for the blocker. It is implemented for **both**
participants, and the asymmetry is the reason: serving one side and not the other would make
the read path itself a disclosure — the side that suddenly could not read would have learned
which of them acted, on a control whose whole design is that it is never announced. Nothing is
deleted; neither can send; no read is recordable, because there is no read receipt anywhere in
this schema, so "did they look at it" has no answer to leak. The route is a **separate
`conversations-archive` surface** carrying **no end reason**, so a block looks like any other
ending, and both participants see the same rows.

**CR-046 — recorded as decided and carried.** Polling stands; `app.messages` is not exposed;
`app.request_user_id()` is not built for this. The four measurements are recorded as a
required decision before M11.

**Plan a date — absent until M9.** Unchanged.

## 2. What was built

### Three things are structural rather than remembered

**1. A payload cannot carry intimate content, because there is nowhere to put it.**
`app.notifications` has **no `title`, `body`, `preview`, `payload` or `message` column**. The
visible text is built at dispatch from a reviewed template plus a display name. A rule saying
"do not include a message" is a rule somebody has to remember; a schema with no field for one
is not. `notification_templates_no_content_placeholder` then refuses a template that would
interpolate a message, an answer, a prompt, a chemistry value, a reason or a narrative — and
`tests/ci/notification_payload.sh` fails the build if the dispatcher or the push transport can
reach any of them. I proved that gate can fail before trusting it.

**2. No class exists for a private decision or for engagement.** `app.notification_class` has
exactly two values: `chat.message` and `connection.created`. There is no `safety.blocked`, no
`keep_talking.declined`, no streak and no re-engagement class, so none can be enqueued.
"Never notify a user that they were blocked, or who declined Keep Talking, or about private
safety actions" is a property of the type, not of a code review.

**3. Delivery resolves in the RECIPIENT's stored timezone** (TDD B8: *"Timezone is stored per
user, not inferred at send time"*). The sender's zone is never read on this path — there is no
parameter that could carry one. A jurisdiction is not a timezone: `CA-ON` spans one, `CA`
spans six.

### Quiet hours, as local wall-clock time

Stored as a pair of local times, so a 22:00 start is 22:00 in March and in July — it follows
the person through a DST change and through travel without anybody rewriting a row. Overnight
windows wrap midnight; same-day windows do not; the start is inclusive and the end exclusive.
Both DST transitions resolve to a real instant in the future — on the spring-forward day the
local 02:30 does not exist, and on the autumn day 01:30 happens twice.

**No stored zone is not a quiet zone.** Without one there is no honest way to say whether it
is night where somebody is, so the notification is delivered immediately rather than held
against a guess — and the settings surface says exactly that rather than implying the window
applies.

### Devices

One live owner per token, enforced by a partial unique index. A device that signs out and
signs in as somebody else presents the same provider token; without revoking the previous row,
the next notification for the previous user lands on a stranger's lock screen. Re-registration
by the same user is a **heartbeat, not a new device**. Revocation is caller-scoped — revoking
by token alone would let anyone holding one silence somebody else's device. Sign-out revokes
**every** device on the account, because a person handing on a phone cannot be asked which
tokens the account still carries. A provider rejection revokes the token, so the fan-out does
not grow a tail of dead devices.

### Suppression, checked twice

`app.notification_permitted` is the single authority — eligible, push enabled, not blocked
either way, connection live, conversation persistent and open, recipient still a participant —
and it runs at schedule time **and again at claim time**. The second is the one that matters:
quiet hours can hold a notification for hours, and in that window a connection can close, a
block can happen and an account can lose eligibility. A row that is no longer permitted is
marked `suppressed`, not deleted: the record that it was scheduled and withheld is worth more
than a tidy table.

### Failure isolation

`app.notify_*` swallows its own errors inside the producing transaction. **A message is sent,
or a connection is made, whether or not anybody can be told about it.** The reverse — losing
what somebody wrote because a queue row would not insert — is the failure that actually hurts.
Proven in 280 §F by making the payload unbuildable and asserting the message still lands.

### Copy

Per class per locale with a review status (TDD), rendered in the **recipient's** locale and
never the sender's (FDD A7). **No fallback to another locale**: serving a French user an
English notification is the machine-translation shortcut in a different coat, so a missing
reviewed rendering yields **no payload** and a visible `no_reviewed_template` failure rather
than a silent drop.

The chat payload is your sentence and nothing more: **"New message from {name}"**. The
connection payload is deliberately **not** the branded sentence — rule 75 binds "You're both
Twinnin!" to an authoritative `mutual` rendered on the outcome screen, and a lock screen is
not that screen.

---

## 3. Evidence

| | |
|---|---|
| SQL suites | **249 assertions, 0 failures**, 51 migrations, clean database |
| `tests/sql/280_notifications.sql` | **8 assertion groups** — the positive control, devices, quiet hours across twelve zones and both DST transitions, the sender's-zone negative, suppression, failure isolation, locale, and what cannot exist |
| Flutter | **366 tests pass** (+19 over M8-B), analyzer clean |
| Edge-function unit tests | **36 pass**, including the two new logging tests |
| `tests/hosted/notifications_e2e.py` | **96 checks, 0 failures**, hosted, three accounts built from nothing |
| M8-B chat regression | **123 checks, 0 failures** |
| M8-A regression | **67 checks, 0 failures** |
| M7 exit regression | **90 checks, 0 failures** |
| CI gates | logging rule · migration lint · safety-never-paywalled · **notification-payload** · schema qualification · firebase allowlist · harness integrity — **all PASS** |
| Goldens | 2 new surfaces × 2 modes |
| Device | three frames, `hosted-evidence/m8c-notifications/` |

**Every item on your evidence list, and where it is proven:**

| Required | Where | Note |
|---|---|---|
| token register / rotate / revoke | hosted §device tokens | plus the cross-user hand-over |
| two-user message notification | hosted + 280 §A | the queue and the payload, not the last hop |
| privacy-safe payload | hosted + 280 §A, §H | asserted on content **and** on the absence of a column for it |
| quiet-hours suppression / delay | hosted + device + 280 §C | with a paired control that proves deferral, not just absence |
| recipient-local timezone | 280 §C, §D + device | twelve zones; the sender's-zone case is its own test |
| block suppression | hosted + 280 §E | at **delivery** time, after the schedule |
| deep-link authorization re-check | hosted | a stranger holding the id gets the same 404 as one holding nothing |
| duplicate / idempotent delivery | hosted + 280 §E | a second dispatch claims nothing |
| logout / account-removal cleanup | hosted | logout end-to-end; **removal as the cascade mechanism** — see §4 |

**The device run** reports its own IANA timezone on launch, opens Notifications from the You
tab, sets a quiet window, and the choice is **confirmed in the database** — then the
counterparty sends and the scheduled delivery time is measured against that window, with a
paired control that moves the window over the current hour to prove deferral actually happens.

### Three defects found, and where each was found

1. **Two data-modifying CTEs cannot update the same row in one statement.** `claim_notifications`
   claimed and then suppressed in one query; the suppression **silently affected nothing**, and
   a notification for a blocked pair was handed to the dispatcher. It failed silently and in
   the safe-looking direction. Found by 280 §E, which asserts the outcome rather than the shape
   of the query. Split into three statements.
2. **"00:00 to 06:00" was labelled "During the day".** Plainly false. The label describes
   whether a window crosses midnight, not daylight; it now reads "Same day". Found in the
   golden.
3. **A `case` over string literals is `text`, not an enum**, so `complete_notification` would
   not compile. Found by the suite before it could reach hosted.

A fourth was mine, not the product's: my own cascade assertion searched a whole string for a
letter and matched one inside a constraint **name** — a check that was wrong about data it had
read correctly.

---

## 4. What is NOT done, and is not claimed

* **No push arrives on a device.** `TWINNIN_PUSH_PROVIDER=stub`. **C17 entry X5 (FCM) is
  OPEN**: no Firebase project exists, no credentials are held, and the Google DPA and
  subprocessor terms are unreviewed. The transport is behind an interface, the FCM
  implementation refuses with a message naming what is missing, and **the stub throws if it is
  ever reached in production** — the same pattern as `TWINNIN_ASSURANCE_PROVIDER=stub`, so a
  stub cannot silently become a notification system that sends nothing.
* **Account-removal cleanup is proven as the mechanism, not end to end.** A raw delete of a
  user is refused, and refused correctly: the audit ledger and the age-eligibility evidence
  are append-only (rule 44). Deleting an account is a domain operation that erases what policy
  permits and retains what it requires — **that is M10's and does not exist**. The hosted suite
  asserts every user reference on the notification tables is `ON DELETE CASCADE`, and asserts
  that `app.delete_account` is **absent rather than half-built**.
* **No notification permission prompt.** Android 13+ requires `POST_NOTIFICATIONS` at runtime.
  There is no provider to register with, so asking for permission would be asking for
  something nothing uses. It belongs with the FCM wiring.
* **No in-app notification centre, no badge, no unread count.** None was asked for, and an
  unread count is a disclosure with its own product decision.
* **No email or SMS notifications.** Push only.
* **No scheduled trigger runs the dispatcher.** It is deployed and authenticated by job
  secret; scheduling it is operations work alongside `jobs-maintenance`, and a cron against a
  stub would be motion without delivery.
* **The 35 new M8-B and 21 new M8-C fr-CA strings, and the three fr-CA notification
  templates, are authored and pending human tone review.** Never machine-translated. The same
  single M11 gate as M8-A's.

---

## 5. Raised for decision

1. **A display name goes to Google.** Your instruction set chat copy to "New message from
   [Name]", which is right for usefulness — but it is personal data leaving Canada, and the
   C17 register's X5 control originally said payloads would be opaque references resolved
   in-app. I implemented your decision and **amended the register to say what the payload
   actually carries** rather than leave the two disagreeing. The stricter alternative — a
   data-only push the app resolves in the background — keeps the name in Canada but is
   unreliable on iOS. If that trade is to be revisited, X5 is the entry to revisit it from.
2. **FCM provisioning is blocked on you.** A Firebase project, its credentials, and the DPA /
   subprocessor review. Until then the notification path is complete and inert.
3. **Quiet hours offer four fixed windows, not a time picker.** A picker is two more surfaces
   and a locale-formatting problem for a setting few people want to express to the minute. If
   arbitrary windows are wanted, say so and it becomes its own small piece of work.

---

## Closure gate (recorded 2026-11-15)

**M8-C is engineering PASS / real FCM pending**, and that pending item is **one of the two
evidence items gating M8 closure** (the other is M8-D's two-client E2EE video render). The
six-step external gate below stands in full and is not bypassed, reordered or partially
credited: **Firebase / FCM configuration · C17 / DPA handling · secure credentials · a real
Android push · a privacy-safe payload · quiet-hours behaviour · block suppression ·
authorized deep-link opening.** **No message body and no intimate content ever enters a
payload** — the payload is structurally incapable of carrying content, and the real-push test
confirms that end to end rather than re-deriving it. Until then
`TWINNIN_PUSH_PROVIDER=stub`, C17 entry X5 is OPEN, and **no push actually sends**.

---

## Real FCM push — PROVEN ON DEVICES, 2026-11-15

### The status line, in the terms it must always be reported in

> **FCM application / provider behaviour — REAL DEV PROOF (2026-11-15).**
> **Production hosted sender runtime — PENDING.**

Both halves travel together. The first is proven on real devices against the real provider;
the second does not exist. **Local impersonation is never to be represented as proof of
hosted production execution**, and a report that gives the first line without the second is
wrong even though every word in it is true.

**`TWINNIN_PUSH_PROVIDER=fcm`. Firebase project `twinnin-513703`. Notifications were sent
through the real FCM HTTP v1 API and arrived on a physical Redmi Note 7 Pro and on an
Android 16 emulator.** Delivery is evidenced by **FCM's own message ids** and by
`dumpsys notification` reading the posted notification back out of Android — never by a
database row marked `delivered`, which is only this system's opinion of itself.

### No key exists, and none may be created

The organization enforces `iam.managed.disableServiceAccountKeyCreation`. No
service-account private key was created, downloaded or stored anywhere. The sender obtains a
**short-lived token by impersonating `twinnin-fcm-sender`** (`roles/cloudmessaging.admin`
only); it expires in about an hour, which is itself a finding — a run longer than an hour
needs a refresh, and a stale-token failure reads like an FCM outage if you do not know that.
`_shared/push.ts` has **two credential sources and no third**: the injected short-lived token
for DEV, and Google's metadata server for a future Google-hosted runtime. Neither reads a
file. A branch that loads a key would be reversing a decision, not adding an option.

### What is proven, on which device

| | Physical phone | Emulator |
|---|---|---|
| Token registration (142-char FCM token) | PASS | PASS |
| FCM acceptance with a returned message id | PASS | PASS |
| Arrival while backgrounded | PASS | PASS |
| Title `New message from {name}`, no body, planted marker absent | PASS | PASS |
| Idempotent re-dispatch posts nothing new | PASS | PASS |
| Deep link opens and routes | PASS (human tap) | PASS |
| Foreground message arrives and posts NO banner | PASS | PASS |
| Arrival after process death | PASS | PASS |
| `POST_NOTIFICATIONS` runtime grant (Android 13+) | n/a — Android 10 | PASS |
| Quiet hours defer, in the recipient's stored zone | PASS | PASS |
| Release once the window ends | PASS | PASS |
| Revoked device receives nothing | PASS | PASS |
| Re-registration restores delivery | PASS | PASS |
| Block suppresses, stale deep link refused | PASS | PASS |

**Every negative is paired with a positive** (rule 74): each suppression is followed by
lifting the condition and proving the same path still delivers. Without that, "nothing
arrived" is satisfied by a switched-off pipeline, a revoked token or a typo.

### Corrections made during this work, kept because they are instructive

1. **Quiet hours DEFER, they do not drop.** A notification created inside the window carries
   `deliver_after` set to the end of it. An earlier statement in this project's record said
   the implementation suppresses and that deferral would need a change request. It defers.
2. **FCM accepting a message is not delivery.** The modern `register()` / `onRegistered`
   path returns a Firebase Installation ID; FCM **accepted** sends addressed to it and
   returned real message ids, and **nothing ever arrived**. The deprecated registration-token
   path delivers. Any gate that treats a provider 200 as arrival can be satisfied by a path
   that delivers nothing.
3. **A force-stopped app receives no broadcasts on any Android.** A run that force-stopped
   the app and then read `GCM: result=CANCELLED` was blamed on the handset vendor. It was the
   test's own doing; `am kill` is the condition that check claims to reproduce, and the
   precondition is now asserted rather than assumed.
4. **The installation-id manifest flag is a MODE SWITCH, not an opt-in**, and the two modes
   are mutually exclusive. The C17 note that said declining it meant no Google-held
   identifier was wrong and is corrected in X5a: an FCM token is itself a device identifier.

### What is NOT proven, and is not claimed

**The hosted dispatcher cannot send.** Supabase Edge Functions have no Google-attested
identity, so no keyless path exists from them; the proof ran the deployed sender code
**locally** against the hosted database and real devices. **Local execution is not hosted
execution** (rule 60). The production target — a keyless Cloud Run sender in Montréal running
as the same service account — is approved in direction only and awaits billing and
infrastructure approval. It is a **production-readiness dependency**, not a closed item.
