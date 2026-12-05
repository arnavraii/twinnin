# Twinnin — privacy and retention fact pack for counsel (M11-B E9, 2026-11-19)

**Purpose.** The facts counsel needs to give the C16 retention periods, the Québec Law 25 privacy-impact
assessment and the data-rights rules. **It states facts and questions; it proposes no period and claims no
legal conclusion.** Prepared from the system as measured on the DEV environment (synthetic data only); no
real person's data exists anywhere yet.

## 1. The service

An 18+ dating app for Canada and the United States (en-CA, en-US, fr-CA): people play short games together,
and a mutual "keep talking" opens chat, voice/video calls and date planning. One codebase, one backend,
primary data region **Canada (`ca-central-1`)**. Not launched; no real users; a closed beta is planned only
after privacy, jurisdiction and environment approvals.

## 2. What personal data exists, and whose

Measured inventory: **45 personal tables, 9 tables carrying staff ids, 1 photo store**, in **26 proposed
categories** (CR-054). Whose data it is matters for every question below:

* **The person's own** — account, profile, photos, interests, coarse location cell (~3 km, no history, no
  exact coordinate), eligibility evidence, consents, notifications, support requests, entitlements.
* **Shared between two people** — likes/passes, matches, games and **answers** (intimate), connections,
  **messages**, call metadata (no media or content stored), date plans and votes.
* **About another person** — **safety reports and blocks**; account restrictions and appeals.
* **A third party who never signed up** — a **trusted contact's** name and phone/email, held only until
  the purpose ends.
* **Staff** — operator accounts and who approved what.
* **Audit ledger** — append-only by design; records events with user and operator ids, never content.

## 3. What deleting an account does TODAY (measured, rolled back)

The database cascades one account deletion into **42 tables**, including **shared** records (the other
person's game answers, a shared date plan, messages) and **safety evidence** (reports about the person,
blocks against them). It is currently **refused** by the append-only eligibility evidence, so nothing can be
deleted this way; no deletion workflow exists. Photos in storage and push tokens held by Google are reached
by no cascade. The audit ledger is not touched and keeps ids.

## 4. Cross-border processing (register C17, X1–X17)

Supabase logs and telemetry (EU/US) · function execution pinned to Canada but occasionally placed elsewhere
by the platform (refused by our guard; placement not guaranteed — CR-053) · Google FCM (push) · Google Maps
Places (area search; photo fetch exposes the device IP) · LiveKit (calls; media E2EE, metadata location
unconfirmed) · candidates not integrated: Twilio SMS and SendGrid email for trusted contacts · Google Play /
Apple age signals (not wired). Written DPAs/terms are outstanding for Supabase, Google, LiveKit and Maps.

## 5. Questions for counsel

**Retention (C16)** — for each category in CR-054, per jurisdiction (each Canadian province and US state
in the first wave): the period, its legal basis, and what triggers it (account deletion, end of purpose,
inactivity).

**Erasure versus records we may need to keep**
1. The audit ledger is append-only and carries ids. Must ids be erased, pseudonymised, or may they be kept
   — on what basis and for how long? (We do not assume append-only records are exempt.)
2. Safety reports and blocks about a person who deletes their account: kept to protect others? how long?
   Must a block survive the blocked person's deletion and re-registration?
3. Shared conversations and games: when one person deletes, what happens to the other person's copy —
   messages they received, answers in a shared game, a shared date plan?
4. Eligibility evidence (append-only): erasable on request, or retained as proof of the age decision?
5. Platform age signals: Google Play prohibits long-term storage of age data — what may we keep, if anything?
6. Trusted-contact details (a third party): any obligation to them beyond deletion when the purpose ends?

**Data rights** — per regime (PIPEDA, Law 25, applicable US state laws): access, portability format,
correction, deletion; deadlines; identity verification before acting; whether the other participant's
messages belong in a person's export.

**Québec Law 25** — the PIA scope (every C17 transfer, including CR-053's placement), consent wording for
the sensitive categories (dating preferences, intimate answers, location), privacy officer duties,
breach-notification process.

## 6. What we will do with the answers

Load periods into `policy.retention` as versioned policy data (never code); every deletion and retention job
refuses to run while a period is missing; a deletion lifecycle and an export service are built to the rules
counsel gives, tested on synthetic data, and enabled only after approval.
