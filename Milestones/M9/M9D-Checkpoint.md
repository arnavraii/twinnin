# M9-D — Per-jurisdiction safety resources (M0 C10) and trusted-contact confirmation

**Status: PASS / FROZEN — M9 COMPLETE (product owner, 2026-11-18).**

**Decisions (product owner, 2026-11-18):** safety-resource rows stay `cited_unverified` until
reviewed by the designated **Trust & Safety / Compliance owner** — an official URL is never
enough to promote one. Verification order: **Canada first — ON → QC → BC → AB → remaining
provinces/territories; then US jurisdictions by actual launch/user priority.** Contact request
expiry **7 days** and **3 new contacts/day** ACCEPTED, kept as policy rows
(`contact_request_ttl`, `contact_request_daily_limit`). Trusted-contact production delivery and
the contact's confirmation web page stay gated on provider / C17 / Law 25 / consent work — **the
endpoint alone is not production-ready.** Carried production dependencies do not reopen M9.

Authorized by the product owner's CHANGES verdict on 2026-11-18: build C10 now rather than
moving it to M10; require one-time confirmation before a trusted contact can be alerted.
Twilio stays evaluation-only (`M9C-Contact-Provider-Evaluation.md`).

## 1. What was built

| Part | Behaviour |
|---|---|
| **Safety resources as policy data** (0073) | `policy.safety_resources`: type (emergency, crisis, sexual-violence support, support, police non-emergency), jurisdiction (country or province/state), official EN/FR names, digits-only phone/SMS, https URL, languages served, **source URL + date read**, status (`cited_unverified` / `verified`, the latter requiring a named person and date), effective and review dates, active/inactive, **version**. **Append-only** (trigger); a correction is a new version. |
| **Resolution, by the server** | Country rows plus the province's or state's own, the specific first, emergency first. For a **confirmed date in another jurisdiction**, that jurisdiction's list is added, listed first (M0 9.4). Never from the request: the caller sends at most a plan id. `policy.safety_resources_verified()` answers production designation mechanically — **false today**. |
| **Data seeded** | Four national rows only, each cited to an official page read 2026-11-18: 9-1-1 (CRTC), 911 (911.gov), 9-8-8 Canada (988.ca), 988 US (988lifeline.org). **All `cited_unverified`.** Canada 988's French name could not be confirmed and is **left empty, not translated**. **No provincial/state or police non-emergency rows**: supported, empty until an authoritative source is read. |
| **Surface** (SF-07) | Workshop list; **the one accent fill is calling the emergency number**; other actions are ruled rows. Opens the dialler / messages / browser — **never places a call**. Reachable from the connection's Safety section (**even while busy**) and from a confirmed date. **Not gated on age eligibility** (proven hosted). **Offline**: the last list is kept on the device (`shared_preferences`, one importing file) and labelled as saved; with nothing saved, the screen still says to call the local emergency number. Analytics records only that an action was started — not the service, number or type. |
| **Trusted-contact confirmation** (0074) | Naming someone creates a **pending** contact. The **only** message a pending contact can receive is a **request** that says what Twinnin may send and what it never will, with a one-time link (token held only as a hash). **Alerts are claimed only for a confirmed contact**; otherwise the check-in stays `due`, marked `contact_unconfirmed`, and the person sees "hasn't agreed yet" — never "is told". Decline, later withdrawal, or expiry (7 days, policy) **deletes the contact's details everywhere at once**; decisions are **audited**. A confirmed contact is reused, not asked again; new contacts are limited per day (policy). The request goes through the same gated channel as the alert, so **in production nothing is sent and nothing escalates**. The contact's page itself is externally gated with the provider; `contact-confirm` is what it calls. |

## 2. Files

- **Migrations:** `0073_safety_resources.sql`, `0074_trusted_contact_confirmation.sql` (applied to DEV; 74 total).
- **Functions:** new `safety-resources`, `contact-confirm`; changed `checkins-dispatch` (requests first), `dates-checkin` (`contact_request_limit`), `_shared/contact_notify.ts` (+test).
- **Flutter:** new `domain/safety_resources.dart`, `domain/resource_store.dart`, `app/safety_resources_controller.dart`, `features/safety/safety_resources_screen.dart`; changed `date_safety.dart` (`ContactState`), `date_safety_screens.dart`, `connection_screen.dart`, `date_confirmed_screen.dart`, `date_plan_flow.dart`, `connections_tab.dart`, `url_launcher_links.dart` (`UrlLauncherResources`), plumbing, AndroidManifest (`tel`/`sms` queries), `pubspec.yaml` (`shared_preferences`), 22 strings en + fr.
- **Tests:** SQL `340_safety_resources.sql` (29), `350_trusted_contact_confirmation.sql` (31); hosted `safety_resources_e2e.py` (14), `date_safety_e2e.py` (now 45); `test/safety_resources_test.dart` (22); goldens SF-07 ×4 modes + DT-17 contact-pending.
- **Amended with reasons (rule 58):** `330_date_safety.sql` C3/C4/C7 (contact agrees first) and D6 (six kinds); `date_safety_e2e.py` (a check that compared against a mask that never occurs; a check counting the whole shared project).

## 3. M9 exit gate rerun (2026-11-18)

| Suite | Result |
|---|---|
| SQL, clean container | **74 migrations · 0 failures · 299 assertions** (330: 56 · 340: 29 · 350: 31) |
| Hosted date safety · safety resources | **45/0 · 14/0** |
| Hosted Google · dates · notifications | **52/0 · 65/0 · 96/0** |
| Hosted fixture venues (fixture mode, Google restored) | **32/0** |
| Hosted authorization · key restriction | **19/0 · 2/0** |
| Flutter · Deno | **556 pass** (analyze: 2 known infos) · **69/0** |
| CI gates · rollback | **8/8 · PASS** |

Notes: authorization ran via the transaction pooler (6543), as on the M9-C run. The key
restriction's positive control first returned 400 because the invocation picked an arbitrary
stored place ID Google no longer resolves; with the device venue's ID it is 200 — the key is
unchanged.

**Device (emulator, real DEV)** — `Implementation/hosted-evidence/m9d-safety/`: 01 resources from
the connection · 02 "Call 911" opens the dialler pre-filled, **call state idle** (nothing
dialled) · 03 airplane mode: the saved copy, labelled · 04 from the confirmed date (same
province: no duplicate list) · 05 form with the consent note · 06 contact pending · 07 after the
contact agreed through `contact-confirm`: "Kim is told" · 08 180% text. Font scale restored.

## 4. Defects found and fixed

1. **Stale contact state on the device:** the check-in surface kept "hasn't agreed" after the
   contact agreed (state loaded once per plan). It now re-reads on every open; regression test
   proven to fail without the fix.
2. **Copy that could be false:** "Twinnin has asked them" — in production nothing is sent.
   Removed.
3. **A stack of identical pills** (rule 71) — actions are now ruled rows; one fill.
4. A 350 check passed on the **wrong refusal code**; isolated and pinned.
5. `bytea` token hash tripped the FDD E5 artefact guard — stored as hex text (guard unchanged).

## 5. Open (carried, not closed by engineering)

- **Resource verification:** every row is `cited_unverified`; production needs a named reviewer,
  provincial/state crisis and sexual-violence lines, police non-emergency routing, and the
  official French name of Canada's 9-8-8 — from authoritative sources only.
- **Contact delivery** (Twilio evaluation; C17, Law 25, consent design for the page, terms,
  pricing) — production requests and alerts stay fail-closed.
- **The contact's confirmation page** (a web origin) — gated with delivery.
- fr-CA: 22 M9-D strings + the request/page templates are drafts pending human review.
- Provisional settings: `contact_request_ttl` 7 days, `contact_request_daily_limit` 3.
