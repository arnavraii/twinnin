# M6 — Final Exit Delta (3)

| Version | Status | Date |
|---|---|---|
| 3.0 | **12 of 12 MET — M6 COMPLETE, at the approval gate** | 2026-10-31 |

The delta since `M6-Exit-Delta-2.md`. Earlier reports are not rewritten. Eight sections,
as directed.

> **The schema question resolved the blocker by removing it.** Neither `app` nor `policy`
> is exposed, `db_schema` is unchanged, and the hosted two-user E2E passes anyway — because
> the server stopped using the client-facing Data API to talk to its own database.

---

## 1. Final `db_schema` configuration

```
db_schema = "public,graphql_public"      — UNCHANGED
```

**Nothing was exposed.** The project configuration was not modified.

## 2. Reason for exposing or not exposing each schema

The six questions, answered with evidence before anything was changed.

**(1) and (2) — how each M6 function reached PostgreSQL.** All four went through
**PostgREST / the Data API**, using `supabase-js` with the service-role key
(`_shared/domain.ts`). That is why they needed a published schema at all.

**(3) — which schemas each actually required.** `app` for every domain call, and `policy`
as well, because the shared layer resolves policy and the pair ceiling through
`policy.resolve`, `policy.pair_ceiling` and `policy.cache_token`. **The existing mechanism
could not work without exposing `policy`, which is prohibited.** That alone settled it.

**(4) — necessary to the architecture, or to the client library?** **To the library.**
`M5-Final-Architecture.md` §3 requires the domain layer to be the only writer; it says
nothing about how the server reaches its own database. A server connects to its database
directly; it does not need that database published to the internet to do so.

**(5) — what `anon`, `authenticated` and `service_role` would have gained.** Measured on
the hosted project, not assumed:

| Role | If `app` were exposed |
|---|---|
| `authenticated` | Direct REST **read** on 25 `app` tables, and direct **INSERT/UPDATE/DELETE** on `profiles`, `profile_preferences`, `profile_interests`, `date_plan_option_votes` |
| `anon` | Nothing on `app`; `policy.jurisdiction_names` only, had `policy` been exposed |
| `service_role` | **Nothing.** It holds no EXECUTE on the domain functions, no SELECT on `app.users`, and no USAGE on `policy` at all |

That last row is the finding that reframed the whole question: **exposing `app` would not
even have fixed the 500s.** The service role has no privileges in these schemas on the
hosted project. The local stack had papered over this with a blanket grant in `up.sh`,
which made local *more permissive* than hosted — the worst direction to differ in, and the
reason a local pass meant less than it appeared to. That grant is removed.

**(6) — would it create a client bypass? Yes.** `preferences-update` validates an age
floor of 18, a ceiling of 99 and a radius of 1–500 km. With `app` exposed, a client holding
a user JWT could `PATCH /rest/v1/profile_preferences` directly and skip every one of those
checks. RLS would still confirm *whose* row it is; it cannot confirm whether a transition
is legal — which is rule 42 exactly. The same applies to `profiles`.

Note that §3 does permit **direct client reads** of profile and settings under RLS. That
path stays available and will be opened deliberately, with designed grants and its own
tests, by the milestone whose client actually reads those tables — **not as a side effect
of how the server talks to Postgres.**

**The correction.** The domain layer now reaches PostgreSQL through a **direct,
server-only connection** (`_shared/db.ts`), as the owning role, over a connection string
the platform already supplies to Edge Functions and that never reaches a client. Six
functions migrated; `db_schema` untouched; the bypass never created.

Two details worth recording. Arguments are passed **by name**, not position — several of
these functions take nine parameters with adjacent nullable text arguments that positional
calls would silently transpose. And the four M5 assurance/maintenance functions were
deliberately **not** migrated (**CR-032**): they are not on the M6 path, rewriting nineteen
untested call sites in consent and destruction code is risk for no M6 benefit, and they
have never worked hosted anyway.

## 3. Authorized positive-control results

`tests/hosted/authorization.sh` — evidence in `hosted-evidence/authorization.txt`.

| Positive control | Result |
|---|---|
| The Data API is live and serving `public` | **PASS** — PGRST205 on an exposed schema, so the refusals below are a control and not an outage |
| The `authenticated` role reads **its own** `app.users` row | **PASS** — 1 row, with the schema in hand |
| The client refuses to start if handed a service-role key | **PASS** |
| Authorized two-user like/match flow through the domain API | **PASS** — §5 |

## 4. Unauthorized negative-control results

Every negative is paired with a positive, and the authorization negatives run **directly
against the hosted database as the `authenticated` role** — so none of them can pass
because something was unreachable.

| Negative control | Boundary reached | Result |
|---|---|---|
| `Accept-Profile: app` on the Data API | transport | **PASS** — HTTP 406, PGRST106 |
| `Accept-Profile: policy` on the Data API | transport | **PASS** — HTTP 406, PGRST106 |
| EXECUTE on 7 domain RPCs as `authenticated` | authorization | **PASS** — no privilege on any |
| Direct `INSERT` into `app.matches` | authorization | **PASS** — permission denied for table matches |
| Direct `UPDATE` of `app.users.age_eligibility_state` | authorization | **PASS** — refused |
| Read `policy.versions` | authorization | **PASS** — permission denied |
| Read **another user's** `app.users` row | authorization (RLS) | **PASS** — 0 rows, by policy rather than by grant |
| Admin endpoint with the anon key and a user JWT | transport | **PASS** — HTTP 403 |
| Service-role credential anywhere in the client source | static | **PASS** — none read or carried |

**18 pass, 0 fail.**

**Policy internals remain inaccessible** at both boundaries: the schema is not on the Data
API, and the `authenticated` role cannot read `policy.versions` even with a direct
connection. **No jurisdiction projection is exposed**, because no client flow needs one
yet; when onboarding needs jurisdiction metadata it gets the narrowest approved projection
then, as directed.

## 5. Hosted two-user E2E evidence

**All ten steps pass against hosted Canadian DEV.** Evidence: `hosted-evidence/e2e-*.txt`.

```
Flutter (HttpDomainClient / HttpDiscoveryClient)
  → hosted auth (real one-time code) → hosted Edge Functions
  → direct server connection → app.record_discovery_decision()
  → one PostgreSQL transaction → audit.events → response → Flutter
```

| Step | Result |
|---|---|
| 1 two synthetic users sign in | **PASS** — five concepts read back separately |
| 2–3 A likes B, no match | **PASS** |
| 4–5 B likes A, exactly one match | **PASS** — one row, canonical order |
| 6 both clients reference the **same match id** | **PASS** — two independent sessions |
| 7 both clients display it | **PASS** |
| 8 `connected = false` | **PASS** — both sides |
| 9 audit row **transactionally present** | **PASS** — shares `xmin` with the match row; ledger refuses UPDATE |
| 10 retries idempotent | **PASS** — four repeats, still one match, same id |

Preparation, with 0 non-synthetic users confirmed first: migrations 0019–0022 applied, six
functions deployed (v2).

## 6. Final test totals

```
BACKEND   22 migrations applied to a fresh database
          14 SQL suites · 126 assertion groups · 0 failures
          22 Deno unit tests · lint, check and fmt clean on 17 files
          logging · migration lint · schema qualification · firebase
          rollback/recovery · harness integrity            all PASS

CLIENT    flutter analyze: No issues found
          100 tests, 0 failures

E2E       local   7 tests / the 10 required steps · 0 failures
          hosted  7 tests / the 10 required steps · 0 failures
          hosted authorization: 18 controls · 0 failures

ANDROID   7 PASS · 0 FAIL · 0 UNKNOWN · 1 RECORDED
```

## 7. New defects and change requests

**Product defects (2).**

1. **The domain layer required the Data API to publish its own schemas.** Corrected by
   moving to a direct server-only connection. This is the defect behind the blocker.
2. **`service_role` holds no privileges in `app` or `policy` on the hosted project.** The
   migrations never grant the server its own access; the local stack hid it with a blanket
   grant. The direct connection removes the dependency entirely — the server's access now
   comes from the connection role, which is where a server's access belongs.

**Verification defects (3).**

3. **The local stack was more permissive than hosted** (blanket `service_role` grant).
   Removed; local now matches the hosted posture.
4. **Local PostgREST ran with `db-use-legacy-gucs=false`** while hosted defaults to true,
   so local RLS identity would have behaved differently from hosted. Aligned.
5. **Three of my own authorization probes were wrong**, and each is recorded because each
   would have produced a confident, false result: the positive transport probe used a
   restricted root path and read as an outage; the own-row probe set `request.jwt.claims`
   while the product reads the legacy `request.jwt.claim.sub`, so a working control looked
   like a blanket denial; and the service-role scan matched the client's own *guard against*
   such a key. A fourth, in `harness_integrity.sh`, had a `\b` become a literal backspace
   byte, so the pattern `^Hexit 1^H` matched nothing and four passing scripts were reported
   as failing.

**Change requests.**

| CR | Subject | Status |
|---|---|---|
| **CR-032** | Four M5 functions remain on the Data API path | **RECORDED** — deliberate scoped deferral; M7 must not assume they work hosted |
| **CR-033** | `app.current_user_id()` depends on a legacy PostgREST GUC | **PROPOSED** — latent today, must be resolved before the first direct client read |
| CR-030 | Low-k band suppression | **PROPOSED** — gates sparse-market readiness, not M6 |
| CR-031 | Touch targets | **RESOLVED** — preserved unchanged |

CR-033 is the one to read: every RLS own-row policy routes through that function, and if
the platform ever stops emitting the legacy GUC, **every own-row policy silently denies**
with no error anywhere. Nothing depends on it today, which is exactly why it is worth
fixing before something does.

## 8. Final M6 exit status

**12 of 12 MET.**

| # | Criterion | Status |
|---|---|---|
| 1 | Two-user match E2E passes | **MET** — local and hosted |
| 2 | Discovery implemented, eligibility-gated both ways | **MET** |
| 3 | M0 9.2 + stricter-of-two pair ceiling | **MET** |
| 4 | M0 6.1 segmented analytics | **MET** |
| 5 | D-M5-10 decided and implemented | **MET** |
| 6 | D-M5-07 validated | **MET** — CR-030 gates market readiness, not M6 |
| 7 | Error, empty and offline states | **MET** |
| 8 | Accessibility on every surface | **MET** — CR-031 implemented and device-verified |
| 9 | fr-CA complete | **MET** |
| 10 | Android runs and is validated | **MET** — 7 PASS, 0 FAIL, 0 UNKNOWN |
| 11 | Visual fidelity to M1–M3 | **MET** |
| 12 | **Backend integration from the client** | **MET** — hosted, with paired authorization controls |

**Preserved unchanged, as directed:** CR-031 remediation, `touchTarget = 44`,
`hitTarget = 48`, the 27 corrected targets, the Android result, the frozen harness, the CI
coverage corrections, D-M5-07 closure, and the passing backend and client suites.

**M7 has not begun.** Production infrastructure, biometric vendor selection and production
users or data remain untouched. **The Supabase DPA response remains M5's separate
administrative dependency under CR-028 — not complete, not waived, not N/A.**

**M6 is at the approval gate.**
