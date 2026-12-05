# M11-A — Account restrictions (CR-047)

**Status: PASS / FROZEN (2026-11-18).** Follow-ups approved and done in the M11-F checkpoint:
disclosure parity (§4.1 option **b** → **CR-050**, migration 0086), SF-09 shown on refusal (never over
Help, appeals, safety resources or data rights), admin browser verification.
*Earlier status:* IMPLEMENTED ON DEV — RETURNED FOR APPROVAL (2026-11-18). M11 scope approved (A–G,
A first); **M11-B to G not started.** Real-user beta stays blocked behind the privacy, legal and
operational gates. **No HMAC re-registration control** (prohibited until C16 + privacy
assessment). Beta environment: **CR-049 drafted only** (`M11/CR-049-Beta-Environment-DRAFT.md`).

## 1. What was built (migrations 0084–0085)

| Part | Behaviour |
|---|---|
| **A separate gate — rule 63 untouched** | `app.is_interactive()` is not modified. `app.restricted_for(user, capability)` is checked **beside** it: in the shared SQL gates (both participants) and in the request wrapper for the person's own calls. A restricted person stays age-eligible (SQL B1). |
| **The approved matrix as policy data** | `policy.restriction_capabilities`: 7 capabilities refused under each of the 3 kinds (rows 1–5, 7–9). **A separate enforcement catalogue** (`policy.enforcement_capabilities`), with the 8 protected rows (10–14) marked `never_restricted` and guarded by trigger — kept apart from the M10-A entitlement catalogue so nothing a restriction can refuse becomes sellable (360 B3 caught the first draft). |
| **Applying** | Only to the **subject of a report whose review found a violation** (no search, no arbitrary account). Moderator: temporary only (≤ 30 days); safety lead: suspension (≤ 365) and permanent; durations are provisional policy rows. Rationale required, **operator-only**. One at a time. **In the same transaction:** live calls end `unavailable` (no attribution), active games close `abandoned`. Audited with the **category** as reason — never the rationale. |
| **Behaviour A, both sides** | Sending, date writes, calls, games and discovery refused for both participants. The restricted person is told `account_restricted`; the other person gets exactly what a block gives them (`cannot_send`, `unavailable`, `call_unavailable`). **History preserved:** messages, connections, date reads, cancel and the safety check-in use an unrestricted access gate. Nothing the restricted person caused is notified (re-checked at delivery); their own reminders and support replies still arrive. |
| **Wrapper (fail closed)** | `_shared/restriction.ts` classifies **every** consumer endpoint; an unlisted one is refused, and a Deno test fails the build first. Protected endpoints (block, report, resources, check-in, notice/appeal, Help, consent withdrawal, data rights) are `null` — never refused. All 62 functions redeployed. |
| **SF-09 (the person)** | The blocking interstitial (severity 3, no implicit dismiss, no system back) with two **stated** routes: **Appeal** and **Continue (read only)**. States scope, end date, category in plain words, and what still works. **Never** the rationale, operator, report or reporter (not in the API at all). Shown once per launch, then a You-tab row. Chat composer has its own sentence for the sender's restriction; the counterparty's stays the neutral one. en + fr (fr pending review). |
| **Appeal** | In-app → a support case of category `appeal`, straight to safety leads. One open at a time. **The operator who applied it can neither decide the appeal nor lift around it** (`appeal_not_independent`). Decided only as *uphold* or *lift*, with a reason; generic resolve refused; audited. |
| **Reporter acknowledgement** | After a report: a neutral informational notice — *"Thanks. We'll take a look. We received your report. To protect everyone involved, we don't share what happens next."* (the existing `reportDone` string was catalogued but never rendered — now it is). |
| **Admin tool** | Report detail: restriction history (with rationale, operators only), apply (kinds offered by the operator's server-reported permissions), lift with reason. Appeal cases: the restriction, and Uphold / Lift. en + fr. |

**Free beta (decision 3):** entitlement infrastructure kept; purchasing and paywalls stay
disabled — the catalogue is empty and `store` grants are locked by constraint (M10-A); no
purchase or paywall code exists.

## 2. Results (2026-11-18)

SQL **85 migrations · 0 failures · 330 assertions** (400: **51 checks**; 360 B3 passes **unchanged**;
370 A2 re-pinned with a dated note) · hosted **restriction 31/0** · requested regressions:
**authorization 19/0 · moderation/admin 21/0 · messaging/chat 123/0 · calling 128/0** (self-hosted
DEV LiveKit, brought up for the run and taken down after) **· safety: connection+safety 67/0, safety
resources 14/0, date safety 45/0, support 36/0** · also notifications 96/0, discovery 64/0, dates
65/0, analytics 33/0, entitlements 11/0 · Flutter **584** · Deno **72/0** · CI **9/9**
(`flags_never_decide` now covers 28 functions incl. enforcement) · rollback PASS.

## 3. Defects found and fixed

- Design: the first draft put restriction capabilities in the **entitlement** catalogue, making them sellable — caught by M10-A's 360 B3 and moved to a separate catalogue (the M10-A assertion passes unchanged).
- Product: PL/pgSQL ended an `IF` at the `THEN` inside a `CASE` — computed first.
- Product: an `appeal_not_independent` refusal shares the privilege SQLSTATE and was swallowed by the generic mapping — named first, in both admin functions.
- Gap found: `reportDone` was catalogued but **never rendered**; reporters had no acknowledgement — now shown.
- Tests: two vacuous checks (`count >= 0`; "either code") tightened; a hosted 200 vs 201; the coverage test's pattern missed a comment inside `serve(` (assurance-start); the CI Deno step lacked `--allow-read`; a gate file-list line continuation.

## 4. Observations and decisions needed

1. **Disclosure parity (decision).** Approved behaviour A keeps a restricted counterparty **listed**,
   read-only. Today an ineligible or deleted counterparty **disappears**, and a block ends the
   connection — so "listed but unavailable" is a state only a restriction produces, and a reporter
   could infer an outcome. Options: (a) accept (history preserved, as approved); (b) also show
   ineligible counterparts as listed-but-unavailable, so the states are indistinguishable (changes
   frozen M8-A behaviour — CR). **Recommendation: (b)** in a small CR.
2. Refused actions elsewhere (e.g. opening Discover) show the screen's own error state, not SF-09;
   SF-09 appears at launch and from the You tab. A global "show SF-09 on `account_restricted`" hook
   is a small follow-up if wanted.
3. Ending a call ends it in the database; the provider room closes as the clients see `ended` and
   tokens expire (short-lived, M8-D) — no provider-side teardown call exists (unchanged from M8-D).
4. **Not browser-verified:** the admin enforcement/appeal controls (server behaviour hosted-proven).
5. The hosted game-session suite's isolation defect is untouched (M11-F).

## 5. Files

`supabase/migrations/0084_restriction_enums.sql`, `0085_account_restrictions.sql` (generated by
`tests/ci/gen_0085.py` from `0085_head.sql` + re-created gates + `0085_tail.sql`, so each
re-created gate diffs against its source) · `_shared/restriction.ts` (+ test), `_shared/domain.ts`
(`requireNotRestricted`), `restriction-status/`, `admin-moderation` / `admin-support` actions ·
`app/lib/domain/restriction.dart`, `features/safety/restriction_screen.dart`, shell / You tab /
chat / report wiring, 24 strings en + fr · `tests/sql/400_account_restrictions.sql` ·
`tests/hosted/restriction_e2e.py` · `admin/` enforcement + appeal UI · `M11/CR-049-…-DRAFT.md`.
