# M11-B — Privacy & Retention: scope and dependency check (2026-11-19)

**Status:** SCOPE CHECK — returned for approval. **Nothing in M11-B is implemented**, no retention period
is set, no legal approval is claimed, CR-049 is not activated and no real-user environment exists.
Ordered by the product owner: **M11-B, then M11-C, before M11-E** (CR-049 requires privacy and jurisdiction
readiness before real-user data can enter a beta). M11-D's carried specialist checks stay with M11-C and
public-jurisdiction readiness, unchanged.

**What M11-B must deliver** (`M11-Scope-Check.md` §3; M0 C5, C6, C7, C8a, C16, C17): C16 retention periods
per jurisdiction × data category in `policy.retention` — **values from counsel, never assumed** (rule 52) —
with the deletion jobs running against them; the Québec Law 25 privacy-impact assessment and the privacy
assessment; data-rights flows end to end (access, portability, correction, deletion, consent withdrawal);
a **named privacy officer**; subprocessors and DPAs; the HMAC re-registration control **only after** C16
and the assessment approve it.

## 1. What exists today — measured on DEV, not assumed

**1.1 Personal-data inventory.** `app` has **75 tables; ~42 hold personal data** (36 by user-reference
columns, plus `connections`, `conversations`, `date_plans`, `user_blocks`, `report_reviews`,
`user_report_additions`). About 20 state a retention rule in their table comment (mostly "deleted with the
account"). **No retention statement at all:** `users`, `profiles`, `profile_preferences`,
`profile_interests`, `user_location_cells`, `matches`, `game_sessions`, `game_rounds`,
`conversation_participants`, `date_plan_option_votes`, `date_option_acknowledgements`,
`age_eligibility_evidence`, `age_eligibility_transitions`, `assurance_attempts`, `assurance_consents`,
`assurance_results`, `verification_transitions`, `platform_age_signals`. Third-party personal data:
`trusted_contacts` (a person who never signed up). `audit` holds 2 append-only tables with user ids.

**1.2 Retention policy.** `policy.retention` is **empty** — 0 rows. Its category vocabulary (a CHECK
constraint from M5, migration 0003) has **10 categories** (`abandoned_unverified_account`,
`assurance_result`, `assurance_artefact`, `audit_event`, `profile`, `messages`, `game_answers`,
`location_cell`, `safety_case`, `operational_logs`) — written before chat, calls, date plans, trusted
contacts, support, restrictions, notifications, entitlements and analytics existed. Several table
comments already cite categories that are NOT in that list (`profile_media`, "safety").

**1.3 Deletion and retention jobs that exist.** `app.delete_abandoned_unverified` (**refuses to run** —
no period, by design); telemetry prune (fails closed where undefined); `app.purge_checkin_contacts`
(trusted-contact details when the purpose ends); assurance artefact destruction and consent withdrawal
(rule 57). **Nothing else runs against `policy.retention`.**

**1.4 Data rights.** **Not built.** A person can open a `data_rights` Help & support case (72 h provisional
target, M10-D) and an operator can route it — that is all. There is no access/export (portability, Law 25),
no self-serve or operator-executed deletion, and **no function deletes an account on request**
(`deleted_at` is set only by the abandoned-account path). Correction exists only as profile editing.

**1.5 Would a deletion even complete? No.** Foreign keys onto `app.users`: **44 CASCADE, 1 SET NULL,
3 NO ACTION** — `app.date_plans` (×2) and `app.date_plan_options` reference the user with NO ACTION, so
deleting any account that ever proposed or joined a date plan is **refused by the database**. Further
gaps no cascade reaches: profile photos in Storage; FCM tokens at the provider; LiveKit-side records;
operational logs (rule 50 keeps content out, ids remain); backups (DEV has no PITR; production backup
retention is a separate policy, rule 52).

**1.6 Conflicts that need a decision, not code.** (a) The audit ledger is **append-only** (rule 44) and
carries user ids — erasure vs. audit integrity (pseudonymise? retain under a legal basis?). (b) Deleting a
sender **cascades their messages out of the other person's history** — whose data is a shared
conversation? (c) Safety reports and blocks about a deleted person — retained for safety, and for how
long? (d) `platform_age_signals` keeps `returned_value`; rule 66 and Google Play's terms limit storing age
data — how long, and should the value be kept at all?

**1.7 Subprocessors and DPAs** (C17 register X1–X14). Outstanding written terms: **Supabase DPA** (still the
open M5 exit criterion, rule 69) · Google/FCM (X5) · LiveKit's ten questions (X11a–e) · Google Maps
Platform (X12a/b). **Not in the register yet:** the trusted-contact delivery candidates (Twilio SMS,
SendGrid — under evaluation, M9-C) and **Google Play age signals** (a live eligibility input). The
Québec assessment must also cover CR-053: platform functions occasionally placed outside `ca-central-1`
(refused by our guard; placement not guaranteed).

**1.8 Owners.** Privacy officer, legal contact and counsel are **unassigned** (C17 X9 "not yet engaged");
the Law 25 PIA has **not started**. The migration lint's retention rule passes if ANY migration mentions
"retention" — it cannot catch an unmapped personal table.

## 2. Engineering that can proceed now (no legal values, no approvals claimed)

| # | Work | Why it is safe now |
|---|---|---|
| E1 | **Data inventory as code**: every personal table/column → data category, purpose, deletion trigger, subject (user / counterparty / third party); a CI test that fails on an unmapped personal table (replaces the weak lint rule) | Records facts; sets no period |
| E2 | **Category vocabulary proposal** covering everything in §1.1 (a CR — it changes a policy constraint) | Names categories; values stay null |
| E3 | **Fix the deletion blockers**: the 3 NO ACTION foreign keys, Storage objects, provider tokens — so a deletion CAN complete when a decision says it should (forward-only migration; behaviour per §3 decisions) | Removes a defect; deletes nothing by itself |
| E4 | **Account deletion workflow** (request → server-side, audited, idempotent, cascade map, external cleanup), built to fail closed where a retention exception is undefined | Needs §3 decisions on exceptions before it runs |
| E5 | **Access / export** (portability): a machine-readable export of a person's own data, from the inventory | Format and scope need a decision (§3) |
| E6 | **Generic retention job** per category that **refuses on a null period** (generalises the abandoned-account pattern) | Runs nothing until counsel's values exist |
| E7 | **End-to-end deletion/export tests on DEV** with synthetic accounts, including the date-plan case | Proves the workflow, not a period |
| E8 | **C17 additions**: Twilio/SendGrid (candidates) and Google Play age signals | Documentation, before any dependency (C17 rule) |
| E9 | **Evidence pack for counsel**: the inventory, data flows, cross-border list (incl. CR-053) — inputs to the PIA and C16 | Prepares; decides nothing |

## 3. Decisions that need named legal / privacy owners — NOT engineering

1. **Name the privacy officer** (Law 25) and the legal contact. Blocks the PIA, breach handling and
   sign-off of everything below.
2. **C16 retention periods** per jurisdiction × category (counsel). `policy.retention` stays empty until then.
3. **Québec Law 25 PIA** (counsel / privacy consultancy), covering cross-border processing and every C17 entry.
4. **Retention exceptions after deletion**: audit ledger, safety reports and blocks, shared conversations,
   trusted-contact data, age signals (§1.6).
5. **Data-rights scope and timelines** per regime (PIPEDA, Law 25, US state laws), incl. export format and
   identity verification for a request.
6. **DPAs / written terms**: Supabase, Google/FCM, LiveKit, Google Maps; Twilio/SendGrid if selected.
7. **Breach-notification process** (Law 25) and its owner.
8. **HMAC re-registration control** — only after 2 and 3 approve it (CR-047).

## 4. Proposed order

E1 + E8 + E9 first (facts and the counsel pack) → E2 as a CR → E3 (blocker fixes) → E4/E5/E6 built to fail
closed → E7 proves them on DEV → loading periods and switching jobs on happens **only** after decisions 2
and 4 arrive. M11-B cannot close until decisions 1–4 are made by named owners; engineering completeness
never substitutes for them (rule 62).

## 5. Decisions needed now (to start)

1. Approve this scope and the order in §4?
2. Approve E1, E3 and E8 to start immediately (inventory, deletion blockers, register entries)?
3. Who will be named privacy officer and legal contact — or should the counsel pack (E9) be prepared first
   for engagement?
4. Export (E5): start with an operator-executed export for a verified request, or self-serve in the app?

## 6. Carried in, unchanged

M11-D's carried checks (Canadian 9-8-8 French name and crisis-resource verification → M11-C pre-beta;
Indigenous terminology and trusted-contact privacy/legal review → before public jurisdictions) ·
CR-049 P1–P9 (draft, not activated) · CR-053 (b) · beta-readiness gates (physical Android, iOS, soak,
production-sized environment, independent pen test).
