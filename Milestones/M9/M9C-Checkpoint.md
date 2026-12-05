# M9-C — Calendar, trusted-contact share, safety check-in, post-date feedback

**Status: PASS / FROZEN (product owner, 2026-11-18).** M9-B: PASS · M9-B.1: PASS / FROZEN.
Decisions: 1 PASS · 2 evaluate Twilio SMS + SendGrid email · 3 timings accepted · 4 M10 scope
check only. **M9 overall stays open on M0 C10** (per-jurisdiction safety resources — §8).

## 8. Post-approval follow-up (2026-11-18)

- **One copy of policy.** The check-in form compiled in a default grace (30), its choices
  (15/30/60/120) and a suggested time (date + 3 h). Migration **0072** adds the last as a row
  and `app.checkin_settings()`; `dates-checkin` serves `settings`; the form is built only from
  it, and **without it shows no form** rather than falling back. Proven by SQL 330 §G (a
  changed row changes the choices; no client role can call the reader), hosted 37/0, and two
  widget tests (different policy rows drive the form; no policy, no form). The ±30 min control
  is a picker step, not policy — the server's window decides. **0072 was given its
  begin/commit wrapper after the DEV apply** (lint); the apply ran as one implicit
  transaction, so nothing changed — recorded in the file.
- Results after the follow-up: SQL 290 / 72 migrations · date safety 37/0 · Flutter 524 ·
  CI 8/8.
- **Contact provider:** `M9C-Contact-Provider-Evaluation.md` — evaluation only.
- **Found while freezing M9:** **M0 C10 per-jurisdiction safety resources** is an M9 item
  in the tracker's jurisdiction table and was never built. M9 is therefore **not** reported
  complete.

Scope is the canonical M9-C scope: M1 DT-13/14/16/17/18, FDD date notifications and A7, and
**D-M9-03 Option B** (approved). Nothing outside it was added; frozen M9-B/B.1 behaviour was
not redesigned. Rules 80–82 hold unchanged.

## 1. What was built

| Surface | Behaviour |
|---|---|
| **Date notifications** (0070, 0071) | `date.proposed` to the other participant · `date.confirmed` to both · `date.reminder` at date − 120 min **in each person's own zone, quiet hours applied** · `date.cancelled` to the non-canceller, reminders suppressed. Reuses M8-C: permission re-checked at delivery, payload from reviewed templates, no content. **No booking-status class** (rule 81). |
| **Add to calendar** (DT-14) | Native `ACTION_INSERT` sheet. **Titled by the PLACE, never the person** ("Date at …"); location from real venue details only — loading/stale status copy can never become a title. Nothing is saved until the person saves it. |
| **Share with someone you trust** (DT-16) | Native share chooser. Each detail (time, place) is **chosen**; sharing is off until one is; the preview is the exact text; **the other person is never in it — there is no input that could carry them.** Twinnin sends nothing. |
| **Safety check-in** (DT-17, D-M9-03 B) | Opt-in, per plan, **never paywalled**. Due → reminder push → user-set grace (15–180, default 30) → the trusted contact gets the **approved neutral sentence**. One-tap "I'm OK"; turning off before the time; after an alert, a resolution notice. **No police/emergency contact, no location, never the counterparty.** Contact details are purged after a hold (4,320 min, provisional). "Are you OK?" is the blocking-interstitial family at **informational** severity; "Not now" is **not** an answer. |
| **How did it go?** (DT-18) | Opens only after a confirmed date has **happened** (server rule). Yes / No / Not sure, **final once given**, never shown to anyone, analytics event carries **no answer**. Report/Block one tap away. |

All settings are provisional configuration (`app.date_schedule_settings`, review due
2027-03-01), never compiled in.

## 2. Files and migrations

- **Migrations:** `0070_date_notification_classes.sql`, `0071_date_safety_and_calendar.sql`
  (both applied to hosted DEV; 71 total).
- **Functions (new):** `dates-checkin`, `dates-feedback`, `checkins-dispatch`;
  `_shared/contact_notify.ts` (+test). **Changed:** `_shared/log.ts` deny list (contact,
  sender, due time, intent, feedback families) (+test).
- **Flutter (new):** `domain/date_safety.dart`, `app/date_safety_controller.dart`,
  `features/dates/date_safety_screens.dart`. **Changed:** `date_plan_flow.dart`,
  `date_confirmed_screen.dart`, `shared/choice_row.dart` (detail alignment — §6),
  `design/components/text_area.dart`, plumbing (`http_client`, `main`, `router`, `root_shell`,
  `connections_tab`), Android `MainActivity.kt` (`ca.twinnin/date_actions`: calendar, share),
  l10n (63 strings, en + fr).
- **Tests:** `tests/sql/330_date_safety.sql`, `tests/hosted/date_safety_e2e.py`,
  `tests/hosted/date_safety_device_pair.py`, `app/test/date_safety_test.dart`, 14 goldens.
  **Amended (documented, rule 58):** `tests/sql/280_notifications.sql` §H.1 and
  `tests/hosted/notifications_e2e.py` (§6).

## 3. Architecture and data flow

- **Trusted-contact data is the only new personal data**, held in `app.date_checkins` for
  one check-in, owner-only reads with a **masked** hint, shape-checked (E.164 / email),
  **purged** after the hold. It is never logged (rule 50, enforced by name).
- **Escalation is server-side:** `checkins-dispatch` (job secret) claims due/alert/resolution
  work with `claimed_at`, renders the message from **locale templates** whose placeholders
  are constrained to `{sender}`/`{when}`/`{venue}`, fetches the venue name **fresh from
  Google at send time** when the person chose to share it (no Google display content stored —
  rule 82), records delivery, and **not delivered never reads as notified**.
- **Calendar and share never touch the server.** They are device hand-offs of text the person
  approved.
- **No change** to the area-only venue search, the Google proxy boundary, transient types,
  the confirmation floor, attribution, links or accessibility fixes.

## 4. Spec conflicts — the safer frozen rule kept

1. **FDD A7 applies quiet hours to the check-in reminder.** Kept (it is M8-C's frozen
   rule), but the **escalation is not deferred**: the contact is still told at T+grace. The
   status says so in words ("Your quiet hours will delay the reminder until …"), and says
   when push is off that there will be no reminder.
2. **No approved channel reaches a non-user trusted contact.** SMS/email delivery needs a
   new subprocessor, which is a C17 entry **before** it is a dependency. DEV uses an
   **outbox** that returns the rendered message to the test harness; the outbox **throws in
   production**, so production escalation **fails closed** until a provider is decided and
   registered. This is the one property of D-M9-03 not proven end-to-end.

## 5. Results (2026-11-18)

| Suite | Result |
|---|---|
| SQL, clean container, 71 migrations | **0 suite failures · 289 assertions** (330: 53 checks / 0) |
| Hosted `date_safety_e2e` | **36 / 0** |
| Hosted Google E2E · dates · notifications | **52 / 0 · 65 / 0 · 96 / 0** |
| Hosted fixture venues (fixture mode, then **Google mode restored**) | **32 / 0** |
| Hosted authorization · key restriction | **19 / 0 · 2 / 0** |
| Flutter | **522 pass** (491 + 17 M9-C + 14 goldens); analyze: the 2 known infos |
| Deno | **67 / 0** |
| CI gates | **8 / 8** (+ harness integrity 18/0, rollback gate in container) |

Note: session-mode pooler port 5432 did not answer from this workstation's network on the
day; `authorization.sh` ran via the transaction pooler (6543) by environment override, with
the script and `.env` unchanged. Project health: all services ACTIVE_HEALTHY, `db_schema`
still `public,graphql_public`.

**Device (emulator-5554, real DEV, Google mode)** — `Implementation/hosted-evidence/m9c-date-safety/`:
01 confirmed with after-care rows (feedback correctly absent before the date) · 02 calendar
insert, titled by the place, **nothing saved** (verified in the calendar provider; the
emulator's signed-in account row is **redacted**, rule 59) · 03 share preview, counterparty
absent · 04 system chooser carrying exactly that text · 05 check-in form (synthetic
`.invalid` contact) · 06 status, masked address, server row matches · 07 "Are you OK?" ·
"Not now" left the server `due` · 08 "I'm OK" → server `acknowledged` · 09–11 feedback opens
after the date, "Not sure" recorded, a later tap **does not change it** · 12 180% text.
Font scale restored to 1.0.

## 6. Defects found and fixed in this pass

1. **Widget test harness:** `scrollUntilVisible` was ambiguous because each text field owns a
   `Scrollable`; it now scrolls the screen's. Assertion unchanged.
2. **Copy:** "…until 10:00 p.m.." — en times end in "p.m."; the final period was removed
   (en only; fr times do not end in a period).
3. **`ChoiceRow` detail misaligned** beside a mark slot — first exposed by M9-C (marked rows
   with details). Fixed; **all frozen M9-B/B.1 goldens unchanged** (picker marked rows carry
   no detail).
4. **Frozen 280 / hosted notifications class-set assertion failed** on the five new classes —
   the assertion working. Re-pinned exhaustively with the reason, as at M8-D.
5. **Hosted notifications harness** assumed it owned every due notification; after the date
   suites, their rows filled its 50-row claim. It now claims until its own row is reached.
   Product unchanged; assertions unchanged.

## 7. Remaining risks (not closed by engineering)

- **Contact delivery provider + C17 entry** (§4.2) — production escalation fails closed.
- **fr-CA:** the 63 M9-C strings and the fr notification/contact templates are **authored
  drafts pending human review** (`reviewed_by = authored-pending-fr-review`); the en
  templates are labelled `m9c-authored-pending-review`. Status `reviewed` exists only so DEV
  can render, as in M8-C. **Not shippable copy** (rule 9).
- **Provisional timings** (reminder lead, grace bounds, contact hold, daily limit) need a
  product decision by the review date.
- Latent `chk` NULL-pass defect in frozen suites 300/310/320 — verified to hide no failure;
  left unedited under the freeze (fixed in 330).
- Carried unchanged: the four production items of M9-B.1 (PROD project; keyless Cloud Run
  gateway; Google contractual/data-processing review incl. the persisted per-option alcohol
  decision; device → Google photo fetch / IP, C17 X12b).
