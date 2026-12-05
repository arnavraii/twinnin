# M10-B — Moderation review and the internal admin tool

**Status: PASS / FROZEN (2026-11-18).** Decision 2 = (a): enforcement is a separate
account-restriction gate — **CR-047**, raised and not implemented. Production admin hosting +
operator SSO and C16 moderation retention are production-readiness gates.
*Earlier status:* IMPLEMENTED ON DEV — RETURNED FOR APPROVAL (2026-11-18). M10-A PASS / FROZEN.
Scope (product owner): start with the existing block/report workflows; a separate internal web
tool; server-authoritative operator identity, permissions and audit; nothing privileged in the
consumer app; non-paywalled; DEV hosting isolated and replaceable. **M10-C not started.**

## 1. What was built

| Part | Behaviour |
|---|---|
| **Operators** (0076) | `app.operators`: auth **subject + issuer** (production can move to a separate IdP), display name, role, active. **A consumer account can never be an operator** (trigger, and refused at resolution). Deactivated, never deleted, so audit attribution survives. Provisioned by operations, not by any endpoint. |
| **Roles** | Policy data: `moderator` = `reports.read`, `reports.review`; `safety_lead` adds `reports.reopen`. Checked **in the database function on every call**. |
| **Queue** | Open first; `underage` and `safety_concern` first within that; then oldest. **Cross-border flagged** (apply the stricter standard, M0 9.4). Prior reports on the subject counted; "reporter also blocked" shown. **No narrative in the queue.** |
| **Report** | Full detail incl. the narrative, context ids and review history. **Reading it is audited** (`moderation.report_viewed`, by the operator) — the row records that, never what. |
| **Decision** | One fixed outcome (`no_violation`, `violation_noted`, `escalated`, `duplicate`) + optional internal note (operators only, never logged, never in the ledger). Writes 0044's reserved `reviewed_at`. Not repeated unless a **safety lead** reopens it **with a reason**. Both audited. |
| **Gateway** | `admin-moderation` behind a separate `serveOperator` wrapper (not an option on the consumer `serve`): verified token → active operator → action. CORS **only** for the admin origin. |
| **Admin web tool** (`Implementation/admin/`) | Plain HTML/JS, **no third-party code**, strict CSP, loopback-only DEV hosting. Session **in memory only**. Narratives placed with `textContent` — **markup renders as text** (browser-verified with a `<script>` narrative). English + French; user text never translated. Controls hidden by role, but the server refuses regardless. |
| **No enforcement** | A review changes nothing about the subject's account: restricting one would change `app.is_interactive()`, which **rule 63 freezes** to age eligibility. Raised as a decision (§5). |

## 2. Files

`supabase/migrations/0076_moderation_review.sql` (applied to DEV; 76 total) ·
`supabase/functions/_shared/operator.ts`, `supabase/functions/admin-moderation/` ·
`admin/index.html`, `admin.js`, `i18n.js`, `admin.css` (+ generated, untracked `config.local.js`) ·
`tests/sql/370_moderation_review.sql` (26) · `tests/hosted/admin_e2e.py` (21),
`admin_dev.py` (config + synthetic operators; credentials to a file outside the repo, never
printed), `admin_fixture_server.py` (loopback stand-in for page verification) ·
`app/test/admin_isolation_test.dart`.

## 3. Results (2026-11-18)

SQL **76 migrations · 0 failures · 308 assertions** (370: 26/0) · hosted admin **21/0** · hosted
authorization **19/0** · Flutter **561** · Deno **69/0** · CI **8/8** · consumer app references
to admin code: **0** (now a test).

**Browser evidence** (`Implementation/hosted-evidence/m10b-admin/`), against the **loopback
fixture**: 01 queue (priority, cross-border, also-blocked) · 02 a report whose narrative contains
`<script>` and `<b>`, shown as characters · 03 French, after a decision, with history. The
moderator sees no Reopen; the safety lead does. **Not done by me:** signing the page in to hosted
DEV — that sends a password to Supabase Auth, an off-machine identity provider, so it is a
manual step for you (credentials in the scratchpad file from `admin_dev.py`). Every hosted
server behaviour behind the page is proven by `admin_e2e.py`.

## 4. Defects found and fixed

- Test: three reports created in one transaction shared `created_at`, so "oldest first" was a tie.
- Test: `narrative$` matched the queue's own `has_narrative` flag.
- Hosted: the subject's eligibility was assumed, not measured — DEV has no US-NY policy in force (correctly fail-closed); the check now compares before and after.

## 5. Decisions needed

1. **Enforcement** (restrict / suspend an account after review) needs a **CR**: rule 63 makes
   `app.is_interactive()` read age eligibility only. Options: (a) a second, separate gate
   (`app.account_restricted`) checked beside eligibility at every service boundary; (b) leave
   enforcement out of MVP and escalate off-platform.
2. Production admin hosting and identity (separate IdP / SSO, hosted origin) — before any
   non-DEV use.
3. Retention periods for reviews and report narratives remain `policy.retention` / C16 questions.
