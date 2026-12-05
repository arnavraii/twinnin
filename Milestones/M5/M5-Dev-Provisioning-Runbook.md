# M5 — Dev Environment Provisioning Runbook

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.0 | **AUTHORIZED, NOT YET EXECUTED** | 2026-10-15 | Product owner / Engineering |

Dev provisioning was authorized at the M5 gate approval. **It has not been executed, and I
cannot execute it**: creating a cloud project requires your account credentials, billing
identity and acceptance of the provider's terms. Those are yours to hold, not mine.

This runbook is written so that provisioning is a transcription exercise, and so that the
authorized constraints are checkable afterwards rather than trusted.

> **Authorized scope, verbatim from the approval:** Canada `ca-central-1` · synthetic
> fixtures only · no real users · no production personal data · no biometric or document
> data · no production credentials · lowest appropriate/free tier · no PITR requirement.
>
> **Staging is created only when M5 integration testing requires it. Production
> provisioning remains prohibited. Age-assurance vendor selection remains prohibited.**

---

## 1. Create the project

| Setting | Value | Why it is not a preference |
|---|---|---|
| Organization | Your existing org | — |
| Project name | `twinnin-dev` | Environment in the name prevents the commonest production accident |
| **Region** | **Canada (Central) — `ca-central-1`** | D-b / CR-004. Dev holds no personal data, but dev is where region-specific behaviour is discovered |
| Plan | **Free tier** | Authorized. Free tier has no PITR and pauses when idle — correct for dev, never for staging |
| Database password | Generated, stored in your password manager | Never in the repository, never in a shell history |

**Region cannot be changed after creation.** If it is wrong, delete the project and start
again rather than carrying on.

## 2. Record the project reference and keys

Three values, with very different handling:

| Value | Tier | Handling |
|---|---|---|
| Project URL | 2 — deploy config | May be committed in a non-secret template |
| `anon` key | 2 — deploy config | Reaches the client. Safe only because RLS and the domain layer are correct |
| **`service_role` key** | **1 — secret** | **Never in the repo, never in a client bundle, never logged.** CI secret store and function secrets only |

Set these as local environment variables, not in a committed file:

```
SUPABASE_URL=...
SUPABASE_ANON_KEY=...
SUPABASE_SERVICE_ROLE_KEY=...      # tier 1
TWINNIN_ENV=dev
TWINNIN_EXPECTED_REGION=ca-central-1
TWINNIN_ASSURANCE_PROVIDER=stub    # the ONLY permitted value; no vendor is approved
```

`TWINNIN_ENV=dev` is load-bearing: the logging scrubber **throws** on a rule-50 violation
in dev, so authoring mistakes fail immediately instead of being dropped silently.

## 3. Apply the migrations

From `Implementation/`:

```
supabase link --project-ref <your-project-ref>
supabase db push
```

Nine migrations apply in order. They have been verified end to end against PostgreSQL 15
(see `M5-Implementation-Progress.md` §12) — if any fails here, stop: it means the dev
project differs from the verified baseline, which is itself the finding.

## 4. Verify the authorized constraints

Do not take these on trust. Each one is checkable:

| # | Constraint | Check |
|---|---|---|
| 1 | Region is `ca-central-1` | Project settings → Infrastructure. Also assert the value you set in `TWINNIN_EXPECTED_REGION`; the domain layer refuses to serve from an unexpected region (D-M5-06) |
| 2 | No PITR enabled | Settings → Database → Backups. Should show daily only, nothing paid |
| 3 | Free tier, no add-ons | Billing. **A paid add-on in dev is outside the authorization** |
| 4 | No real users | `select count(*) from auth.users;` — fixtures only, and every fixture email on a `@example.invalid` domain |
| 5 | **No biometric or document data** | `tests/sql/030` scans the whole database for artefact-shaped columns and fails if any exists. Run it against dev after `db push` |
| 6 | No production credentials | No production key exists yet, because production does not exist |
| 7 | Functions pinned | Deploy with the region pin; `assertRegionPinned` fails closed if the platform reports another region |

## 5. Seed synthetic policy and fixtures

**Jurisdiction identifiers are seeded by migration 0008** — all 13 Canadian and 51 US
jurisdictions, every one in release state `dev` with zero of ten gates passed. Nothing is
open by default.

**Policy values are not seeded**, deliberately:

- The **US state AV matrix** awaits counsel (M0 C1).
- **Retention periods** await counsel (M0 C16); `policy.retention.retention_period` is
  nullable and the retention job **refuses to run** against a null rather than assuming a
  default (verified by test).

For dev, seed a small synthetic set — two or three jurisdictions with invented values —
and label it as synthetic. **Do not let synthetic policy values escape dev**: a plausible
invented age floor is more dangerous than a missing one, because it will not fail.

## 6. What must NOT happen during provisioning

| Prohibited | Why |
|---|---|
| Creating a staging or production project | Only dev is authorized. Staging follows when integration testing needs it |
| Enabling any paid add-on | Outside the authorization |
| Signing up for any age-assurance provider | M0 C3 blocking, and explicitly re-stated at the gate |
| Copying any real personal data in | Synthetic fixtures only |
| Setting `TWINNIN_ASSURANCE_PROVIDER` to anything but `stub` | No vendor is approved; the code refuses any other value |
| Running the stub provider with `TWINNIN_ENV=production` | The stub throws in production by design — it would otherwise verify everyone |

## 7. Afterwards

1. Run `tests/sql/*` against dev and keep the output with the M5 exit evidence.
2. Record the project reference in the deploy config template.
3. Add the platform's current subprocessor list to the **C17 register** — the DPA request
   (O-1 to O-3) should go out at the same time, since it is the same conversation.
4. Note the date of creation in the tracker. Dev is now a thing that exists and can drift.

---

## 8. One thing worth deciding now rather than later

The free tier **pauses an idle project**. That is fine for dev, and it will be mistaken
for a bug at least once — a developer returning after a week will see connection failures
and spend an hour on it. Writing that down here is cheaper than the hour.
