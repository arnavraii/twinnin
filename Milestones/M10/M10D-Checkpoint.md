# M10-D — Support tooling and escalation runbooks

**Status: PASS / FROZEN (2026-11-18)**, runbooks included; targets accepted provisionally as
internal targets, not guaranteed response times. Decision 3 → **CR-048** (content-free
`support.reply`, 0082–0083), implemented — see `M10-Exit-Report.md`.
*Earlier status:* IMPLEMENTED ON DEV — RETURNED FOR APPROVAL (2026-11-18). M10-C PASS / FROZEN.
Scope (product owner, M10-C verdict): support-case lifecycle, operator permissions, auditability,
privacy-safe diagnostics, safety escalation; consumer safety functions non-paywalled; **no
third-party support or analytics vendor** (nothing enters C17). **M11 not started. CR-047 not
implemented.** Runbooks: `Milestones/M10/M10D-Support-Runbooks.md`.

Also in this checkpoint (M10-C approval conditions): **0079** fixed-cell analytics, and the DEV
harness saturation repair.

## 1. What was built

| Part | Behaviour |
|---|---|
| **Roles** (0080/0081) | New `support_agent`: support.read / handle / diagnostics. `safety_lead` adds **support.escalations**. Moderators and product leads have **no** support access. Checked in the database on every call. |
| **Cases** | `app.support_cases` + `app.support_messages`: one person, their own account; categories account access · data rights · technical · safety · other. **A safety case is urgent from the moment it opens.** Abuse limits as policy rows (3 open, 5 new/day, 4,000 chars). |
| **Lifecycle** | A **validated state machine** (`policy.support_transitions`, the rule-55 shape): open → waiting_on_user → open (person replies) · → escalated (reason) → open (safety lead, reason) · → resolved (fixed resolution) → open (person replies). Unlisted edges — including same-status moves — are refused. First-response targets are **provisional policy rows** (safety 4 h … other 120 h; review 2027-05-18), **not legal deadlines**. |
| **Never gated** | Help is the protected capability **`account.support`** (M10-A trigger: no entitlement can map it). Opening, reading and replying need **no eligibility, interactivity or entitlement** — an inert account reaches a human (hosted-proven with a not-interactive US-NY account). Covered by `safety_never_paywalled.sh` and `flags_never_decide.sh` (now 19 protected functions). |
| **What the person sees** | A coarse status (*We're on it · Waiting for your reply · Resolved*), their words, and replies **signed "Twinnin support"** — never an internal note, an operator's name or "escalated". Someone else's case = no case (404). |
| **Operator side** | Queue (urgent → overdue → oldest; **no bodies**), case thread (**reading audited**), take, reply / reply-and-wait, internal note, escalate (reason, sensitive audit), de-escalate (lead, reason), resolve. **No search**: an operator reaches a person only through a request that person opened. |
| **Privacy-safe diagnostics** | `app.support_diagnostics`: a **fixed key set of states and counts** about the requester's own account (eligibility **state**, interactive, profile counts, has-position yes/no, discoverable, push/devices by platform, connection **count**, entitlement keys …). **Never** birth date, age, location, photo, message, answer, counterparty, block, report, moderation history, token or email. **Audited with the case as its purpose.** |
| **Safety escalation** | Case shows the requester's **own jurisdiction's safety resources** (M9-D policy data, `cited_unverified`). Runbook §5: imminent danger → emergency services first, escalate; harassment → in-product report/block, escalate; possible under-18 → report reason / safety lead; support never contacts anyone on the person's behalf and holds no location. |
| **Consumer AC-13** | You → **Help & support**: "not an emergency service" + SF-07 row **before anything else**; your requests (loading / error-retry / empty); new request (category key + own words; send disabled until both; safety category repeats the warning and names report/block); thread with reply. Workshop, ruled rows, one accent fill. en + fr (fr pending human review). |
| **Admin tool** | **Support** view by server permission: queue, thread (person's text via `textContent` — an `<img onerror>` stays text, browser-verified), take, reply/wait, note, escalate, de-escalate, resolve, diagnostics, resources; controls hidden by role, refused by the server regardless. en + fr. |
| **Runbooks** | Lifecycle, triage, safety escalation, account access, data rights, technical, diagnostics use, out-of-scope routing (law enforcement → legal owner; suspected breach → privacy officer), must-nevers, production gates. |

**M10-C conditions met here:** **0079** — the dashboard serves only **closed ISO-week cells**,
each suppressed on its own, **no totals**; two overlapping requests return identical cells
(SQL and hosted checks), day-level ranges and the current week are refused; flag population is
**rounded to a multiple of 5 and suppressed all-or-nothing**. **Harness:** `new_user_match_e2e.py`
now moves the A/B pair until A's feed is **not full** before asserting visibility (the feed orders
by id; 366 synthetic accounts had filled it) — **the 20-candidate limit is unchanged** — 64/0.

## 2. Files

`supabase/migrations/0079_analytics_fixed_cells.sql`, `0080_operator_role_support.sql`,
`0081_support_cases.sql` (all applied to DEV; 81 total) · `supabase/functions/support-cases/`,
`admin-support/` (deployed, ca-central-1) · `admin-analytics` (week cells as dates) ·
`admin/` (Support view; week cells) · `app/lib/domain/support.dart`, `app/support_controller.dart`,
`features/account/help_screen.dart`, You-tab row, router/shell wiring, 34 strings en + fr ·
`tests/sql/390_support_cases.sql` (38), `380` (58, rewritten for 0079 with reasons) ·
`tests/hosted/support_e2e.py` (34), `analytics_e2e.py` (33), `new_user_match_e2e.py` (isolation) ·
`app/test/support_test.dart` (9), `admin_isolation_test.dart` (support names) ·
`tests/ci/flags_never_decide.sh`, `safety_never_paywalled.sh` (support path) ·
`Milestones/M10/M10D-Support-Runbooks.md`.

## 3. Results (2026-11-18)

SQL **81 migrations · 0 failures · 321 assertions** (380: 58 · 390: 38) · hosted **support 34/0**
· analytics **33/0** · admin **21/0** · discovery **64/0** (was 60/4) · authorization **19/0** ·
entitlements **11/0** · Flutter **576** (analyze: the 2 known infos) · Deno **69/0** · CI **9/9** ·
rollback PASS · consumer app admin references **0**.

**Browser evidence** (`Implementation/hosted-evidence/m10d-admin/`), loopback fixture on a review
port (your live console on 8787 untouched): an escalated safety request whose text contains
`<img src=x onerror=…>` rendered as characters (0 image elements); an agent lands on Support only,
loses reply/de-escalate after escalating; a safety lead sees all four views, replies, resolves.

## 4. Defects found and fixed

- Product: `support_move` treated a same-status move as a silent no-op — it would have **audited a de-escalation that never happened**. Now refused like any unlisted edge (SQL D7/D7b/D7c).
- Product: dashboard `week_start` reached JSON as a midnight timestamp — now a plain date (hosted check).
- Product (M10-C condition): overlapping day ranges could recover a suppressed day by subtraction — 0079.
- Test: a hosted negative accepted 403 **or** 422 for an illegal edge — now asks a safety lead and pins `support_transition`.
- Harness: discovery visibility asserted against a full feed — premise now established.

## 5. Not built / observations

- **No notification when support replies** — a new notification class changes the frozen M8-C set; the person sees replies on opening Help. Decision below.
- **Support does not contact emergency services** on anyone's behalf (runbook §5.1) — a policy question for Trust & Safety / Compliance with counsel.
- **Owners are roles** (privacy officer, legal owner, on-call safety lead) — people to be named before non-DEV use.
- Retention of requests/messages: **C16 open**; deleted with the account only.

## 6. Decisions needed

1. Approve M10-D (and the runbooks as the DEV baseline)?
2. First-response targets (safety 4 h, access 24 h, data rights 72 h, technical 72 h, other 120 h; provisional) — accept?
3. Notify the person when support replies (a new, content-free notification class — CR against the M8-C set)?
4. CR-047 (from the last brief): approve the 14-row matrix, incoming behaviour **A**, and the HMAC re-registration control?
5. M10 exit: run the M10 exit gate next?
