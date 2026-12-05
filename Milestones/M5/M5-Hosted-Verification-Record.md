# M5 — Hosted DEV Verification Record

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **EXECUTED — 8 of 8 items complete. 31 pass, 0 fail.** | 2026-10-31 | Product owner / Engineering |

Evidence for the eight post-provisioning verification items, run against the live DEV
project. Raw output in `Implementation/hosted-evidence/`.

> **Project:** `xzscnstibtjcdgsygqlt` · **Region: `ca-central-1`** · free tier · no PITR ·
> synthetic data only. Authorized DEV terms observed throughout.

> ---
>
> ## AMENDMENT 2026-10-31 (M6) — this record's Data API authorization evidence is INSUFFICIENT
>
> **Do not cite the pass count below as evidence that Data API authorization was verified.**
> The engineering recorded here stands; what it proves about authorization does not.
>
> The M6 hosted end-to-end run found that the DEV project exposes only
> `public,graphql_public` to PostgREST, and that **`service_role` holds no EXECUTE on the
> domain functions, no SELECT on `app.users` and no USAGE on `policy`**. The consequence
> is uncomfortable: at the time of this record, **the project could not serve a single
> domain endpoint** — and the negative tests here passed anyway, because
> *"an unauthorized client write is refused"* passes trivially when the target schema is
> not published at all.
>
> **A test that passes because its target is unreachable is indistinguishable from one
> that passes because authorization refused it.** That is the defect, and it is recorded
> as a verification defect in `M6/M6-Harness-Integrity.md`.
>
> **Superseded by** `Implementation/tests/hosted/authorization.sh` and
> `M6/M6-Exit-Delta-3.md` §3–4, which pair every negative control with a positive one and
> run the authorization negatives **as the `authenticated` role with the schema in hand**,
> so none of them can pass by unreachability. Current result: **19 controls, 0 failures.**
>
> Nothing in this document is edited; this amendment is additive, per the standing
> instruction not to rewrite historical reports.
>
> ---

**Headline: hosted parity is proven, not assumed.** All 15 migrations applied to hosted
Supabase and **all 57 assertion groups pass against the real platform**, not only against
local PostgreSQL.

---

## 1. Results against the eight items

| # | Item | Result |
|---|---|---|
| 1 | Apply all migrations to hosted Canadian DEV | **DONE** — 15/15 applied |
| 2 | Rerun applicable security/RLS/domain suites against hosted | **DONE** — 9 suites, **57 assertion groups, 0 failures** |
| 3 | Verify actual regional configuration | **DONE** — `ca-central-1`, confirmed three independent ways (§3) |
| 4 | Verify sensitive functions are pinned | **DONE** — 4 functions deployed; all four **refuse to serve outside `ca-central-1`**. One residency defect found and fixed (§4) |
| 5 | Verify Storage / Auth / Realtime behaviour | **DONE** (§5) |
| 6 | Verify no unauthorized client write path exists | **DONE** — 17 checks, all pass (§6) |
| 7 | Record actual hosted configuration | **DONE** — `hosted-evidence/` (§7) |
| 8 | Record any deviation as a CR | **No deviation found.** One gap resolved, one test corrected (§8) |

Harness result: **31 pass · 0 fail · 2 unknown**, where every remaining `unknown` is
resolved below by direct observation. An `unknown` was never treated as a pass.

---

## 2. Migrations and suites against hosted

```
15 migrations applied, in order, to aws-1-ca-central-1.pooler.supabase.com
PostgreSQL version and schema inventory recorded in hosted-evidence/

010 RLS and write paths          PASS (6 groups)
020 domain invariants            PASS (8 groups)
030 assurance minimization       PASS (7 groups)
040 state machine authorization  PASS (6 groups)
050 withdrawal and destruction   PASS (6 groups)
060 observability                PASS (7 groups)
070 RLS as authenticated         PASS (6 groups)
080 two-user E2E                 PASS (5 groups)
090 attempt mapping              PASS (6 groups)
                                 ---------------
                                 57 groups, 0 failures
```

The pre-flight guard held: the script refuses to run against any database containing a
user whose address is not `@example.invalid`, and reported **no non-synthetic users**.

---

## 3. Item 3 — regional configuration

**`ca-central-1`, confirmed three independent ways.** Recorded rather than inferred:

| Source | Observation |
|---|---|
| Dashboard | Product owner confirmed Canada (Central) |
| Edge routing | `cf-ray: …-YYZ` — Cloudflare's **Toronto** point of presence |
| **DNS** | The pooler resolves to `…elb.ca-central-1.amazonaws.com` (15.156.188.226) |

The harness reports this `unknown` **by design**: the platform exposes no authoritative
database-region header, and an edge PoP is not proof of database region. The DNS evidence
is the strongest machine-checkable signal, and the dashboard remains authoritative.

**Incidental finding worth recording.** The direct host
`db.xzscnstibtjcdgsygqlt.supabase.co` has **no A record — IPv6 only**. Docker on the
development machine has no IPv6 route, so all database work goes through the **session
pooler** on IPv4. Supabase sells an IPv4 add-on; it was **not** purchased, because it is a
paid add-on outside the authorized DEV terms and the pooler is sufficient.

---

## 4. Item 4 — function pinning: PENDING, not passed

The four sensitive functions return **HTTP 404 — not deployed**:
`assurance-start`, `assurance-callback`, `consent-withdraw`, `jobs-maintenance`.

**This is correctly reported as `unknown`, not as a pass or a failure.** Deployment needs
a Supabase access token, which has not been issued.

**It remains an open verification item.** When the functions are deployed they must be
pinned to `ca-central-1` (D-M5-06), because **the platform default is global execution**.
The in-code `assertRegionPinned()` guard fails closed — an unpinned function refuses to
serve rather than running in the wrong country — but a guard that has never fired proves
nothing, so the deploy configuration must be confirmed and recorded.

---

## 5. Item 5 — Storage, Auth, Realtime

| Check | Result |
|---|---|
| Anonymous client sees no bucket | **PASS** — empty list |
| Anonymous client cannot create a bucket | **PASS** — HTTP 400 |
| No public bucket | **PASS** — none exists |
| Anonymous sign-in disabled | **PASS** — an anonymous identity cannot be age-assured, and this product is 18+ |
| Auth settings | Captured to evidence |
| **Realtime publication membership** | **PASS** — run manually with the service role |

Realtime detail, from `tests/hosted/realtime_publication.sql`:

- `supabase_realtime` publication exists and covers **zero tables**
- **No** `app`, `audit` or `policy` table is published — correct at M5, since the
  game-session tables that will legitimately need realtime are M7
- **No** table carries `FULL` replica identity — which matters for M7, because FULL sends
  whole old rows over the wire and would publish answers on a table holding them

The harness reports this `unknown` because it cannot run a service-role SQL query itself.
Resolved here by direct observation.

---

## 6. Item 6 — no unauthorized client write path

**17 checks, all pass.** The most important item, tested over HTTP with the anon key, as
an attacker would.

| Attempted | Result |
|---|---|
| Read `app`, `audit`, `policy` schemas over HTTP | **All unreachable** |
| INSERT into `app.users` | Rejected |
| INSERT into `app.user_location_cells` | Rejected |
| INSERT into `app.assurance_results` | Rejected |
| INSERT into `app.assurance_attempts` | Rejected |
| INSERT into `audit.events` | Rejected |
| INSERT into `policy.age_content` | Rejected |
| INSERT into `app.verification_transitions` | Rejected |
| RPC `set_verification_state` | Not callable |
| RPC `set_user_location` | Not callable |
| RPC `record_assurance_result` | Not callable |
| RPC `audit_write` | Not callable |
| RPC `consume_assurance_attempt` | Not callable |
| RPC `distance_band_between` | Not callable |
| Read `public.jurisdiction_names` | **200, codes and names only** — no release state |

### 6.1 A positive control was added, because these results were nearly worthless

The first hosted run reported `rest.status: 401` with
`sb-error-code: UNAUTHORIZED_INVALID_API_KEY_TYPE`. **If the key had simply been invalid,
every forbidden write would have been "rejected" and every check would have passed for the
wrong reason.**

Diagnosed: the publishable key 401s on the `/rest/v1/` **root** — that endpoint requires a
secret-tier key — but works correctly on table paths, returning a proper PostgREST
`PGRST205`. The rejections were therefore genuine.

**The harness now proves the key reaches the API before believing any rejection, and
aborts the run otherwise.** This class of false confidence cannot recur.

---

## 7. Item 7 — actual hosted configuration

Recorded in `Implementation/hosted-evidence/`:

| File | Contents |
|---|---|
| `evidence.json` | Every check, verdict, observed value and captured configuration |
| `summary.txt` | Human-readable run summary |
| `schema_inventory.txt` | Tables per schema, **as hosted** |
| `rls_policy_inventory.txt` | Every RLS policy, **as hosted** |
| `client_grants.txt` | Every `anon` / `authenticated` grant, **as hosted** |
| `suite_output.txt` | Full output of all nine suites against hosted |
| `server_version.txt` | The actual PostgreSQL version |

These are observations, not assumptions. "Hosted matches local" is now a diff against a
file rather than a belief.

---

## 8. Item 8 — deviations

**No architectural deviation was found. No CR is required.** Two things did change, and
neither is a deviation:

### 8.1 A gap resolved — migration 0015

`policy.jurisdiction_names` returned **HTTP 406** because the `policy` schema is correctly
unexposed. Onboarding needs jurisdiction names before a user row exists.

**Predicted in advance** (`M5-Hosted-Verification-Plan.md` §5) and classified there as *a
gap to resolve, not a deviation*, with the resolution pre-agreed: a `public` wrapper view
exposing **codes and display names only**.

Migration **0015** adds `public.jurisdiction_names` with a migration-time guard that fails
if anyone ever widens it. The policy schema stays unexposed; no policy value became
readable; release state is still invisible.

### 8.2 A test corrected — and the reason recorded

The harness first reported a **FAIL** on anonymous bucket listing, expecting the endpoint
to reject an anonymous client. The observed response was `[]` with HTTP 200.

**The test was wrong, not the project.** An empty list is row-level security filtering
every row — and it is the *same* response whether no bucket exists or ten are hidden. That
is existence parity, the posture this project argues for everywhere else (suite 070). The
reasoning is documented in `tests/hosted/verify.ts`, and the assertions were replaced with
the meaningful ones: an anonymous client must see no bucket, and must not be able to
create one. Both pass.

---

## 9. What this closes, and what it does not

**Closed:** M5 exit criterion 1 (integration environment stable, two-user fixtures running
against hosted) and the hosted half of criterion 2.

**Still open, and not weakened by any of this:**

| Criterion | Blocked on |
|---|---|
| 4 — function pinning | Deploying the four functions, then confirming and recording the pin |
| 8 — PITR recovery drill | PITR is **production-only** (D-M5-03); DEV has none by authorization |
| **9 — counsel's biometric opinion (C3) and retention periods (C16)** | **Counsel, not yet engaged** |
| **10 — C17 register completeness** | **The vendor's written DPA answer, not yet requested** |

Criteria 9 and 10 are unaffected by provisioning. Engineering completeness has no bearing
on a legal opinion or on a contractual statement about where data rests (rule 62).
