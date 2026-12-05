# M10 — Premium + Operations: exit report

**Status: M10 DEV EXIT — PASS / FROZEN (2026-11-18)** — with **CR-047 enforcement** (now a mandatory
pre-beta gate, scheduled in M11) and **monetization** explicitly outstanding. *Earlier status:*
**EXIT GATE RUN ON DEV (2026-11-18) — RETURNED FOR FINAL APPROVAL.** M10-A, M10-B,
M10-C, M10-D **PASS / FROZEN**. CR-048 implemented. **M11 not started.**
Nothing below is production: rule 3 still prohibits production provisioning.

## 1. Exit criteria (Milestones v2.4 §M10, M10 scope check, product-owner verdicts)

| # | Criterion | Status | Evidence |
|---|---|---|---|
| 1 | Entitlement layer, **server-side**, provider-independent | **MET (DEV)** | M10-A: 0075; resolver server-only; audited grants; catalogue **empty** by decision |
| 2 | Safety, block, report, account access, data rights, support **never paywalled** | **MET** | `never_gated` capabilities (+ `account.support`), trigger, `safety_never_paywalled.sh`, `flags_never_decide.sh` |
| 3 | Moderation / admin workflows, **internal web tool**, server-authoritative operators | **MET (DEV)** | M10-B: 0076; hosted admin 21/0; consumer app admin refs 0 (test) |
| 4 | **Enforcement** after review (CR-047) | **NOT IMPLEMENTED — approved** | Matrix (14 rows) + incoming behaviour A **approved 2026-11-18**; nothing built. HMAC re-registration **conditionally approved, gated** on C16 + privacy assessment — must not be built before those |
| 5 | Analytics dashboards, jurisdiction × locale, privacy-safe | **MET (DEV)** | M10-C + 0079: closed ISO-week cells, min 5, no totals, overlap-proof; hosted 33/0 |
| 6 | Experiment flags as **server policy data**, never deciding a protected outcome | **MET (DEV)** | 0078; protected namespaces; CI gate; catalogue empty |
| 7 | Support tooling + escalation runbooks, privacy-safe diagnostics, audit | **MET (DEV)** | M10-D: 0080–0081, runbooks; hosted support 36/0 |
| 8 | Support reply notification (CR-048), content-free | **MET (DEV)** | 0082–0083; class only, no ids; note/escalation notify nothing; class sets re-pinned with reasons |
| 9 | Bilingual operator tooling | **MET — fr pending human review** | admin en + fr; AC-13 + templates fr authored, review queue |
| 10 | **Dual CAD/USD SKUs, storefront billing, tax/banking** (M0 C12) | **NOT STARTED — separate gate** | Pricing/packaging gate not opened; `store` grants locked by constraint; no SKU, price or billing SDK exists |
| 11 | Ops readiness for production | **NOT MET — production gates open** | §4 |

## 2. The gate as run (2026-11-18, hosted DEV `ca-central-1`)

| Suite | Result |
|---|---|
| SQL — 83 migrations, every suite, clean container | **0 failures · 321 assertions** (380: 58 · 390: 43 incl. CR-048) |
| Hosted M10 | entitlements **11/0** · admin **21/0** · analytics **33/0** · support **36/0** · authorization **19/0** |
| Hosted regressions | notifications **96/0** (re-pinned) · discovery/match **64/0** · connection + safety **67/0** · chat **123/0** · dates **65/0** · date safety **45/0** · safety resources **14/0** |
| Flutter | **576 pass** · analyze: the 2 known infos |
| Deno | **69/0** |
| CI gates | **9/9** (calling privacy · Firebase · flags never decide · harness integrity · logging · migration lint · notification payload · safety never paywalled · schema qualification) · rollback/recovery **PASS** |

**Not rerun on hosted, and why (never counted as passes):**
- `game_session_e2e.py` — its guard refuses DEV because **4 pre-existing auth accounts** (created 2026-11-04/11-11; two on `.test`, two without email; none an operator, none created in M10) are not on `.invalid`. Not deleted (not mine to delete; your call). Game rules covered locally by SQL 160–220.
- `venues_booking_e2e.py` — needs the DEV provider switched to `dev_fixture`; left on `google_places`. Venue code unchanged since M9-B.
- Calls / Places / device suites — need LiveKit, Google quota or devices; unchanged since M8-D / M9-B.

## 3. CR status — exact

| CR | Status |
|---|---|
| **CR-047** account restriction | **APPROVED (matrix, incoming behaviour A) — NOT IMPLEMENTED.** HMAC re-registration: **conditionally approved; implementation PROHIBITED** until C16 retention and a privacy assessment are approved; never to infer identity across unrelated accounts without that basis. Appeal (in-app, independent safety lead) and reporter acknowledgement (neutral) approved, **not built**. |
| **CR-048** support.reply notification | **APPROVED (narrow) — IMPLEMENTED on DEV.** |
| Pricing / packaging / storefront | **Gate not opened.** No SKU, package, price, CAD/USD, StoreKit or Play Billing. |

## 4. Carried production dependencies (not met, not waived)

Operator SSO / separate IdP + production admin hosting · C16 retention for reviews, narratives and
support requests · **named owners still OPEN: privacy officer, legal contact, on-call safety lead**
· scheduled day-close analytics rollup · fr-CA human review (admin, AC-13, templates, the earlier
backlog) · M9 items (resource verification, contact delivery/page, Google production) · Supabase
DPA · LiveKit questions/tier/region · production FCM sender runtime · pricing/packaging gate · the 4
non-`.invalid` DEV accounts.

## 5. DEV synthetic-account cleanup (authorized 2026-11-18, decision 3)

**Preconditions verified before deleting:**
- **Synthetic, no real person:** two email accounts on the reserved `.test` TLD
  (`signin.probe@twinnin-dev.test`, `signin.probe2@twinnin-dev.test` — sign-in probes, 2026-11-04);
  two phone-auth accounts whose numbers are in the **fictional NANP 555-01xx range AND configured
  as the project's Supabase test-OTP numbers** (numbers not recorded). None was an operator.
- **Dependencies (all cascade, all owned by these accounts):** 4 `auth.identities`, 3 `auth.sessions`,
  2 `auth.one_time_tokens`, 1 `app.users` row (`e455…0013`, CA-ON, age eligibility `unknown`) and its
  1 `app.profile_preferences` row. **0 storage objects.**
- **Audit evidence preserved:** 2 `audit.events` rows name these accounts; `audit.events` has **no
  foreign key** to users, so deletion cannot touch them.

**Deleted** through the Auth admin API (the platform's own path), HTTP 200 each:
`063e1f67-aff5-45ff-8870-23559f318f4f` · `438319e9-c4b6-4091-aeb7-f0df03b0f278` ·
`67ad67a8-42cb-4066-b96d-077b8da6d4f5` · `e455a5cd-413f-462c-a9d4-f336c4fd0013`.

**Results:** remaining auth users 0 · app users 0 · audit rows naming them **2 → 2** · audit total
**2,607 → 2,607** · the game suite's guard now counts **0** — **the guard is unchanged**.

## 6. Hosted game-session suite — actual result after cleanup

**16 PASS · 1 FAIL — NOT PASSING.** Past the guard, setup failed first on a **harness pagination
defect** (its fallback read only the first page of the Auth admin listing; fixed with an exact
lookup, reason in the file). The run then stopped at its first answer, `invalid_option`: round
construction served an M7 renderer fixture prompt (`m7-wyr-long`, options `a`/`b`) while the suite
answers `early`, assuming only its own six prompts are servable — and its parity scenario assumes
the same. **A test-isolation defect, not a product defect**: the server correctly refused an option
not on the served prompt. Not patched here (it needs a test-design change on a shared catalogue);
carried into M11-F. **Not counted as a pass.**
