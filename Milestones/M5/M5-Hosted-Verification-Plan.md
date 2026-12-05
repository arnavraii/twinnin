# M5 — Hosted DEV Verification Plan

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.0 | **READY TO EXECUTE — blocked on DEV provisioning** | 2026-10-15 | Product owner / Engineering |

The eight post-provisioning verification items, as an executable procedure rather than a
checklist. Written now so that provisioning is followed by **running** something, not by
designing something.

> **Blocked on one thing only: the DEV project does not exist.** Creating it needs your
> credentials and billing identity (`M5-Dev-Provisioning-Runbook.md`). Everything below is
> written, type-checked, lint-clean and smoke-tested against local PostgreSQL.

**The governing principle, which is item 7 restated:** *record what the platform actually
does; never infer it from local parity.* Every check below reports `pass`, `fail` **or
`unknown`** — and **an `unknown` is not a pass.** A check that cannot be performed says so.

---

## 1. Why hosted verification is a separate exercise

The local suites prove the schema, the policies and the domain logic are correct. They
**cannot** prove the hosted platform applies them identically, because three layers exist
in production that do not exist locally:

| Layer | What could differ | Local suites see it? |
|---|---|---|
| **PostgREST** decides which schemas and roles are exposed over HTTP | A schema reachable that should not be | **No** |
| **Storage, Auth and Realtime** have their own authorization paths | A public bucket; anonymous sign-in; a published table | **No** |
| **Function placement** defaults to global | A function running outside Canada | **No** |

Suite 070 assumes the `authenticated` role inside the database and proves the database
enforces RLS. The hosted harness attempts the same things **over the wire with the anon
key**, which is a different question. Both are needed; neither substitutes for the other.

---

## 2. The eight items, mapped

| # | Item | Executed by | Evidence produced |
|---|---|---|---|
| 1 | Apply all migrations to hosted Canadian DEV | `tests/hosted/apply_and_rerun.sh` | `schema_inventory.txt`, `server_version.txt` |
| 2 | Rerun applicable security/RLS/domain suites against hosted | same script | `suite_output.txt`, per-suite pass counts |
| 3 | Verify actual regional configuration | `tests/hosted/verify.ts` + **dashboard confirmation** | `evidence.json` → `configuration.*` |
| 4 | Verify sensitive functions are pinned as designed | `verify.ts` | `pin.*` checks per function |
| 5 | Verify Storage / Auth / Realtime behaviour | `verify.ts` + `realtime_publication.sql` | `storage.*`, `auth.*`, publication listing |
| 6 | Verify no unauthorized client write path exists | `verify.ts` | `schema.*`, `write.*`, `rpc.*` checks |
| 7 | Record actual hosted configuration | `verify.ts` + the script's SQL dumps | `evidence.json`, `rls_policy_inventory.txt`, `client_grants.txt` |
| 8 | Record any deviation as a CR | This document §5 | A CR entry |

### Item 1 and 2 — `apply_and_rerun.sh`

**It refuses to run against anything holding non-synthetic users.** The script installs
test fixtures, so it first counts users whose address is not `@example.invalid` and aborts
if any exist. That guard is deliberately phrased as a finding in both directions: if this
*is* DEV and real users are present, **that itself is a violation** of the authorized
terms (synthetic only, no real users).

Which suites run hosted is a recorded decision, not an accident — all nine run, with 080
and 090 after fixtures are installed. The reasoning for each is in the script header.

### Item 3 — regional configuration

`verify.ts` probes for a region header and records whatever it finds. **If no header is
exposed it reports `unknown`, not `pass`**, with this note:

> Region cannot be changed after project creation, so an unverified region is a rebuild,
> not a setting.

**This item requires a human dashboard confirmation**, recorded manually in the evidence
file. That is the honest position: the platform does not reliably expose its database
region over HTTP, and inferring it from an edge or CDN header would be exactly the
assumption this exercise exists to prevent.

### Item 4 — function pinning

Probes each of the four sensitive functions for its execution region. **The platform
default is global**, so an unpinned function is a residency defect (D-M5-06) — and the
in-code `assertRegionPinned()` guard already **refuses to serve** rather than running in
the wrong country. The harness additionally asks for the deploy configuration to be
confirmed and recorded, because a runtime guard that never fires proves nothing by itself.

A function that is not yet deployed reports `unknown`, not `fail` — it is not a pinning
failure.

### Item 5 — Storage, Auth, Realtime

| Check | Why |
|---|---|
| Anonymous bucket listing rejected | A list of buckets is a map of the estate |
| **No public bucket** | D-M5-05: personal media is signed and non-cached. A public bucket places copies outside the region and outside deletion control |
| **Anonymous sign-in disabled** | An anonymous identity cannot be age-assured, and this product is 18+ |
| Auth settings captured | Configuration evidence |
| **Realtime publication membership** | Needs the service role: `realtime_publication.sql` |

The realtime check asserts two things, and both fail loudly: **no publication covering all
tables** (which would expose the audit ledger and the assurance-attempt mapping to any
subscriber), and **no `app`/`audit`/`policy` table published at M5** — nothing should be,
because the game-session tables that will legitimately need realtime are M7.

It also records any table with **FULL replica identity**, because FULL sends whole old rows
over the wire: on a table holding answers, that publishes the answers.

### Item 6 — unauthorized client write paths

The most important of the eight, and the one with the most assertions:

- **Schema reachability:** `app`, `audit` and `policy` must not be reachable over HTTP at
  all. `config.toml` exposes only `public` and `graphql_public`, so a non-200 is correct.
  A reachable schema is a **blocking** deviation even with RLS correct, because it widens
  the attack surface far beyond the design.
- **Seven forbidden writes** attempted as an anonymous client: `app.users`,
  `user_location_cells`, `assurance_results`, `assurance_attempts`, `audit.events`,
  `policy.age_content`, `verification_transitions`.
- **Six domain RPCs** attempted: `set_verification_state`, `set_user_location`,
  `record_assurance_result`, `audit_write`, `consume_assurance_attempt`,
  `distance_band_between`.
- **The one permitted read** — jurisdiction names — must work *and* must not carry release
  state. A client that can read release state can read the launch plan.

**One known open question this will settle.** If the `policy` schema is correctly
unexposed, then `policy.jurisdiction_names` is also unreachable — and onboarding needs it
before a user row exists. The harness reports that as a **gap to resolve, not a failure**,
and the resolution is either a `public` wrapper view or a domain endpoint. It is better to
discover this against the hosted API than to assume local parity and ship a broken
onboarding screen.

### Item 7 — record actual configuration

`evidence.json` carries every observed value: URL, expected vs observed region, response
headers, auth settings, per-function regions, and the full check list with verdicts. The
script additionally dumps the **hosted** schema inventory, RLS policy inventory and client
grants — so the claim "hosted matches local" becomes a diff against a file rather than an
assumption.

---

## 3. Procedure

```
1.  Provision DEV                      -> M5-Dev-Provisioning-Runbook.md  (needs your credentials)
2.  export SUPABASE_DB_URL=...            (tier-1 secret; never committed)
    export SUPABASE_URL=... SUPABASE_ANON_KEY=...
3.  bash tests/hosted/apply_and_rerun.sh                      # items 1, 2, part of 7
4.  psql "$SUPABASE_DB_URL" -f tests/hosted/realtime_publication.sql   # item 5
5.  deno run --allow-net --allow-env tests/hosted/verify.ts > hosted-evidence/evidence.json
                                                               # items 3, 4, 5, 6, 7
6.  Confirm the region in the dashboard and append it to the evidence   # item 3, human
7.  Resolve every `unknown` by observation and record the observed value
8.  Raise a CR for every `fail`                                # item 8
```

Exit codes are meaningful: both the script and `verify.ts` exit non-zero on any `fail`, so
this slots into CI once DEV exists.

---

## 4. What counts as evidence

| Artefact | Holds |
|---|---|
| `hosted-evidence/evidence.json` | Every check, verdict and observed configuration value |
| `hosted-evidence/schema_inventory.txt` | Tables per schema, **as hosted** |
| `hosted-evidence/rls_policy_inventory.txt` | Every policy, **as hosted** |
| `hosted-evidence/client_grants.txt` | Every `anon`/`authenticated` grant, **as hosted** |
| `hosted-evidence/suite_output.txt` | Full output of all nine suites against hosted |
| `hosted-evidence/server_version.txt` | The actual PostgreSQL version |
| Dashboard screenshot or written note | Region, plan tier, PITR state — the human-confirmed items |

These attach to the M5 exit report as the closure evidence for criterion 1 and the hosted
half of criterion 2.

---

## 5. Deviation handling — item 8

**A hosted failure is not a code defect.** The suites pass locally; a failure here means
the platform behaves differently from the approved architecture. The response is:

1. **Stop.** Do not adapt the architecture to match what the platform happens to do.
2. **Record the observed behaviour** in the evidence file, precisely.
3. **Raise a CR** in `Milestones/CHANGE-REQUESTS.md`: what the architecture requires, what
   the platform does, the options, and the recommendation.
4. **Wait for approval** before implementing any accommodation.

Two deviations are plausible enough to name in advance, with the direction already set:

| Possible finding | Response |
|---|---|
| `policy.jurisdiction_names` unreachable because the schema is unexposed | **Not a deviation — a gap.** Resolve with a `public` wrapper view exposing codes and names only, or a domain endpoint. No architecture change |
| Canadian region not confirmable, or confirmed as something else | **Blocking.** The standing D-b condition applies: no workaround, no silent region change — **raise a CR.** A wrong region is a rebuild |

---

## 6. What this does not do

Three things remain outside this plan, and none is closable by it:

| Item | Why |
|---|---|
| **PITR verification** | DEV is authorized with **no PITR**. PITR is production-only (D-M5-03), so it is verified when production exists — not here |
| **Counsel's biometric opinion (criterion 9)** | External. Not affected by provisioning, and **not closable by engineering** |
| **The vendor's written DPA answer (criterion 10)** | External. O-1 to O-3 in `M5-Gate-Resolution.md` |

**Criteria 9 and 10 stay open and are not marked N/A.** Engineering being complete has no
bearing on either: one is a legal opinion that gates vendor selection, the other is a
contractual statement about where data rests. Completing this plan closes the
**environment** criteria and nothing else.

---

## 7. Status

Written, type-checked, lint-clean, and smoke-tested against local PostgreSQL 15 — the
realtime assertion runs and passes locally, which confirms the harness itself works before
it ever touches a hosted project.

**Execution is blocked on DEV provisioning, which needs your credentials.**
