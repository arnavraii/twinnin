# M11-E — Beta environment specification, backup/restore runbook, incident-response draft (2026-11-20)

**A SPECIFICATION, not an environment.** Nothing here is created, purchased or activated. It describes what CR-049
would stand up **after** CR-049 is approved and its nine preconditions have named owners and dated evidence. Rule 3
(DEV only) stays in force.

## 1. Environment specification (E-1)

| Item | Specification | Evidence it is held (when built) |
|---|---|---|
| Project | A **separate** Supabase project `twinnin-beta`, never DEV with real people added; nothing copied from DEV (no dump, fixture, synthetic account, test operator or key) | Project id differs from DEV; no `.invalid` account; no `fixtures` schema |
| Region | `ca-central-1`; every Edge Function pinned and region-guarded (rule 47); no read replica outside Canada | `region_test.ts`; CR-053 retry only for safe endpoints |
| Schema | The same forward-only migrations (0001…), applied by reviewed migration only; `privacy`, `policy`, `app` never on the Data API (rule 73) | Migration lint; suite 420 classification; `db_schema` unchanged |
| Switches | All seven `privacy.execution_switches` OFF at creation; each turned on only with a recorded decision | Suite 430/440/450 shipped-state checks |
| Jurisdictions | Every jurisdiction `dev`/closed except those approved for the beta; release gates passed by appointed approvers only | Readiness report and compliance matrix |
| Secrets | Separate service identities and keys; the service key held only by the server runtime, never on a person's machine, never printed; the client holds the publishable key only | Release guard (E-2) refuses secret keys; `deploy_function.py` digest-only handling |
| Client builds | Built with `TWINNIN_BUILD_TARGET=beta` and the beta project's URL and publishable key; a build with missing, DEV, malformed or secret configuration refuses to start (CR-044 / E-2); no review session | `release_guard_test.dart` |
| Operators | A separate IdP with MFA (P9); least-privilege roles; same-day deactivation; quarterly access review | P9 — not built |
| Admin | Its own origin (`TWINNIN_ADMIN_ORIGIN`), CORS to that origin only | `operator.ts` |
| Logs | Opaque ids only (rule 50); platform logs leave Canada (X1) | `logging_rule.sh` |
| Kill switch | Per jurisdiction: release state `suspended` (CR-055, built on DEV) — registration refused, people hidden, interactions refused for both participants, in-flight calls/games/invitations closed, history kept, protected paths open; reopening needs a stated reason | Suite 480; `kill_switch_e2e.py` — re-run in the beta env before the first participant |

## 2. Backup and restore runbook (E-4) — for the beta, before the first participant

1. **Enable** point-in-time recovery with a **7-day** window (CR-049 §3.6; a priced add-on — cost to be quoted by the
   provider, not assumed here). PITR is operational backup and is kept distinct from application retention (rule 52).
2. **Verify, don't assume:** create a synthetic marker row; wait past the first backup; restore to a point **before**
   the marker into a **separate** restore target (never over the live project); confirm the marker is absent and the
   schema, row counts and the latest migration match. Record who ran it, when, and the evidence.
3. **Restore drill cadence:** before the first participant and after any change to backup settings.
4. **Erasure interaction:** a restore can bring back data deleted after the restore point; after any restore, re-run the
   approved deletion and retention jobs before the project serves traffic, and record it (P-3 with counsel).
5. **Never:** restore beta data into DEV, or DEV data into the beta (CR-049 §3.1).

## 3. Incident-response draft (E-5) — for the Privacy Officer and counsel to complete

* **Roles:** incident lead (named on-call — P8, unassigned); **Privacy Officer decides notification** (P3/Q-2,
  unassigned); counsel states what must be reported, to whom and when (PIPEDA breach reporting; Law 25 confidentiality
  incidents for Québec residents) — **not stated here**.
* **Severity:** S1 personal data exposed or integrity lost; S2 a control failed without known exposure (e.g. a function
  ran out of region and was refused — CR-053); S3 availability only.
* **First steps:** contain (per-jurisdiction kill switch: `suspended`, CR-055; revoke keys; disable the affected function);
  preserve evidence **in the system** (audit ledger, request ids), never in chat or email; no personal data in incident
  notes (rule 50).
* **Safety incidents** follow the M10-D runbooks (emergency services first; an independent safety lead).
* **Afterwards:** a written review; any control change goes through a CR.

## 4. Beta security requirements (product owner decision 3, 2026-11-20)

From M11-F §11.4. Each one is a requirement of the beta environment and must be **validated for usability AND security
before activation**. None is activated today, and DEV is not changed by this section.

| # | Requirement | Validation before activation |
|---|---|---|
| S1 | **Sign-up abuse protection:** CAPTCHA (or an equivalent bot challenge) on account creation and OTP requests, plus per-IP/device request limits | A synthetic burst of sign-ups is refused; one real person completes sign-up in both locales, with assistive technology, without a dead end |
| S2 | **Shorter OTP lifetime:** email (DEV today: 1 h) and SMS codes; the exact value to be set and recorded at activation | A code is refused after expiry; a slow typist on a real device still signs in within the window |
| S3 | **Android backup restricted:** `allowBackup="false"` or data-extraction rules excluding app data, in the release manifest | Inspect the release APK manifest; a restore on a fresh device carries no session and no cached data |
| S4 | **No test OTP identities:** no `sms_test_otp` pairs, no fictional test numbers, no test accounts in the beta project | The Auth configuration read back shows none; the release guard (CR-044) refuses a beta build pointing at DEV |
| S5 | **Client roles never reach SQL** (CR-056 kept): the definer helpers stay revoked from client roles, and the security probe's §9d/§9e run against the beta project | The probe passes against the beta project before the first participant |

The DEV values stay as they are for DEV testing (rule 3). This section lists what the beta project must differ in.

