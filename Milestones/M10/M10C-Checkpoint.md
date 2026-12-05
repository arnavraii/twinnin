# M10-C — Product analytics and experiment flags

**Status: PASS / FROZEN (2026-11-18).** Small-cell minimum 5 accepted provisionally (review
2027-05-18) **on condition that suppressed cells cannot be recovered through totals or overlapping
filters** — met by **0079** (closed ISO-week cells only, no totals; population rounded and
suppressed all-or-nothing), recorded in `M10D-Checkpoint.md` §1. §5's "suppression is
display-level" observation is **superseded** by 0079.
*Earlier status:* IMPLEMENTED ON DEV — RETURNED FOR APPROVAL (2026-11-18). M10-B PASS / FROZEN.
Scope (M10 scope check §2): dashboards over the existing jurisdiction- and locale-segmented
analytics (M0 6.1, 0021); flags as **server policy data** (rule 7), **never a vendor SDK deciding
eligibility**. **No new subprocessor, SDK or paid service** — nothing enters C17. **M10-D not
started.** CR-047 (account restriction) raised, not implemented.

## 1. What was built

| Part | Behaviour |
|---|---|
| **Metric catalogue** (0078) | `policy.metric_definitions`: 3 live counters (0021's discovery counters) + 11 derived metrics. `app.record_metric` — same signature, still no user parameter — now **refuses an uncatalogued metric and any derived one**, so a metric name cannot become a side channel. |
| **Derived metrics** | Core flow + operations, counted **from authoritative tables**, never client-reported (rule 6): accounts created, became age eligible, people in a new match / completed game / new connection / connected call / confirmed date plan, messages sent (a count), blocks, reports, report reviews. Each person-event counts in **that person's own** jurisdiction and locale. `app.rollup_metrics(day)` computes a **closed UTC day** only, idempotently; nothing per person survives the GROUP BY. |
| **Small-cell suppression** | `app.analytics_dashboard` sums a closed range (≤ 92 days) per metric × jurisdiction × locale; a total from 1 to the minimum (**5, provisional, review due 2027-05-18**, floor 3 by constraint) returns **suppressed with no value** — never the number, never zero. Days without a rollup are rolled up on first read. |
| **Experiment flags** | `policy.flags` — **versioned, append-only policy data**: 2–5 variants (first = control), integer % weights totalling 100, optional jurisdiction scope, one-way state draft → running → stopped, one live version per key; a change or re-run is a **new version with a new salt**. |
| **What a flag can never touch** | Trigger refuses any key in 16 **protected namespaces** (safety, account, age, eligibility, assurance, consent, privacy, location, jurisdiction, policy, moderation, enforcement, entitlement, pricing, intensity, chemistry) or equal to a `never_gated` capability (M10-A). **CI gate `flags_never_decide.sh`**: 15 protected server functions and 8 safety/consent/admin endpoints may not consult any flag (negative control: a planted call in `is_interactive` fails it). |
| **Assignment** | `app.flag_variant` — deterministic hash of the version's salt and user id (0–99), **stored nowhere**: no assignment table exists to retain or leak. Returns the version (rule 45). **Not interactive (rule 63), out of scope or not running → the CONTROL.** Unknown key → error, never a silent default. |
| **Consumer read** | `flags-view` → `{key, variant, version}` for running flags only — never weights, scope, reason or anyone else's. Flutter `domain/flags.dart`: `FlagSet.variant(key, control:)`; a missing flag or failed read is the control. **No widget reads a flag; the catalogue ships empty** — no experiment is invented. |
| **Operators** | New role `product_lead` (0077): analytics.read, flags.read, flags.manage. `safety_lead` adds analytics.read + flags.read. **Moderators see neither** (least privilege). Create/start/stop need a reason and are **audited** (`flag.changed`, sensitive). `flag_population` = people per variant (sample-ratio check), suppressed like the dashboard. |
| **Admin tool** | Navigation by **server-reported** permission; Analytics view (7/28/90 closed days, "Too few to show" for suppressed cells) and Flags view (list, people per variant, create draft, start, stop, shared reason field). Same rules as M10-B: `textContent` only, in-memory session, en + fr. `admin-analytics` behind the same operator wrapper; CORS only the admin origin. |

## 2. Files

`supabase/migrations/0077_operator_role_product.sql`, `0078_analytics_flags.sql` (both applied to
DEV; 78 total) · `supabase/functions/flags-view/`, `admin-analytics/` (deployed, ca-central-1) ·
`admin/index.html`, `admin.js`, `i18n.js`, `admin.css` · `app/lib/domain/flags.dart` ·
`tests/sql/380_analytics_flags.sql` (53) · `tests/hosted/analytics_e2e.py` (30) ·
`tests/ci/flags_never_decide.sh` (+ `verify.yml` job) · `app/test/flags_test.dart` (6) ·
`app/test/admin_isolation_test.dart` (extended to the analytics/flag names) ·
`tests/hosted/admin_dev.py` (provisions a product lead) · `admin_fixture_server.py` (analytics/flags stand-in).

## 3. Results (2026-11-18)

SQL **78 migrations · 0 failures · 315 assertions** (380: 53 checks) · hosted **analytics 30/0** ·
admin **21/0** · authorization **19/0** · entitlements **11/0** · Flutter **567** (analyze: the 2
known infos) · Deno **69/0** · CI **9/9** (new: `flags_never_decide`) · rollback gate PASS ·
consumer app admin references **0**. Live discovery counters still record on hosted DEV under the
stricter `record_metric` (checked in `app.metric_daily` for today).

**Browser evidence** (`Implementation/hosted-evidence/m10c-admin/`), loopback fixture as in M10-B:
01 analytics with suppressed cells shown as "Too few to show" · 02 flags view in French after a
create and a start. Also verified: a `safety.*` key is refused with its own message; a product
lead lands on Analytics with no Reports tab; a moderator sees neither Analytics nor Flags.
Signing the page into hosted DEV stays a manual step (a password to an off-machine IdP); every
server behaviour behind it is proven by `analytics_e2e.py`.

## 4. Defects found and fixed

- Product: `bigint` counts reached the JSON as **strings** — now numbers (`admin-analytics`); a hosted check pins it.
- Test: E9 created a flag and counted salts in one SQL expression; evaluation order is not defined — split, reason in the file.
- Test: the hosted 28-day range was 27 days; the server's 27 rollups were right.
- Gates: `flags_test.dart` named Firebase packages (tripping `firebase_allowlist.sh`); `flags_never_decide.sh` lacked the `exit 1` the harness-integrity gate requires — both fixed.

## 5. Observations (recorded, not changed)

- **Rollup timing:** a day is computed at first read; an account deleted before then is not in it. A scheduled day-close rollup is a **production item** (no scheduler may use `serviceClient`, rule 73).
- **Suppression is display-level:** an internal analyst could difference overlapping ranges. Access is operator-only, permissioned and logged by operator id; stronger noise (e.g. differential privacy) is a decision if analytics ever leaves internal staff.
- **No experiment analysis yet:** outcome metrics per variant need an approved primary metric and method per experiment — not invented here.
- **Client telemetry stays local** (`ConsoleAnalytics`, sends nothing). A client event ingest would be a separate decision (trust, inflation, consent).
- **DEV harness saturation:** `new_user_match_e2e.py` now fails 4 "new account is in the feed" checks — 366 interactive synthetic CA-ON accounts against a 20-candidate feed. Pre-existing DEV data growth, untouched by M10-C (the feed does not call anything 0078 changed).

## 6. Decisions needed

1. Approve M10-C?
2. Small-cell minimum **5** (provisional, review 2027-05-18) — accept?
3. CR-047 matrix (and its four questions) — needed before enforcement is built.
4. Next: M10-D (support tooling + escalation runbooks)?
