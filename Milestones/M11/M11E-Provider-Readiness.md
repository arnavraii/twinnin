# M11-E — Provider-readiness matrix (2026-11-20)

**Decision input only.** No provider is activated, no subscription purchased, no tier chosen and no vendor engaged. Costs
are **to be quoted by the provider** — none is assumed here. Residency statements are what is established in writing or
by test today; anything else is marked open.

| Provider (C17) | Purpose | DEV status | Contract / terms | Residency | Keyless production design | Rollback | Open decisions |
|---|---|---|---|---|---|---|---|
| **Supabase** (X1–X4) | Database, auth, storage, functions | Live DEV project `ca-central-1` | **DPA outstanding** (open M5 criterion) | Data in `ca-central-1`; logs EU (X1); function placement not guaranteed — refused out of region (CR-053) | Server runtime holds the service key; client publishable key only | Separate beta project; PITR (runbook) | DPA; PITR cost; CR-053 (b) answer |
| **Google FCM** (X5) | Push (content-free payloads) | Real delivery proven on DEV via local keyless impersonation | Google/FCM terms for production **outstanding** | Google infrastructure; payload carries no content | Keyless Cloud Run sender in Montréal — **not deployed** | Push off → in-app only | Terms; sender hosting approval |
| **LiveKit** (X11a–e) | Encrypted voice/video | Self-hosted DEV server only; **no account, no tier** | **Ten contractual questions open**, no written answers | Media pinning to Canada **unconfirmed**; metadata US/EU only — never claimed Canadian | Server-minted short-lived room tokens (built) | Calls off; chat unaffected | Tier; the ten answers; pinning |
| **Google Places** (X12a/b) | Venue search for date planning | DEV key, area-scoped, minimal fields | Data-processing terms **outstanding** | Google; photo fetch exposes the device IP (X12b) | Separate production project + keyless three-operation gateway — **not built** (M9-B §3a) | Fixture venues only | Terms; X12b; gateway build approval |
| **Trusted-contact delivery** (X15 Twilio, X16 SendGrid) | SMS/email to a person who agreed to be a contact | **Fails closed**; candidates only | Not requested | Candidates US-based; to confirm in writing | Through the gated `contact_notify` channel | Stay fail-closed for the beta | Provider, or fail-closed for the beta |
| **Operator SSO / IdP** (P9) | Staff sign-in to the admin tool | Supabase issuer; loopback admin | — | — | Separate issuer via `TWINNIN_OPERATOR_ISSUER`; MFA; same-day deactivation; audit | Disable operator access | IdP choice (requirements below); admin hosting |
| **Google Play / Apple age signals** (X17) | Eligibility input | Boundary only, not wired; 0 values stored | Store/platform terms; Play limits storing age data | On-device; one-request use | Native integration (M11/M12) | Unavailable is never negative | Provider storage limits |
| **Crashlytics / Analytics** (X6, X7) | Diagnostics | Not wired | — | — | — | — | Whether to wire at all |

## Operator SSO requirements (E-7) — no vendor selected

A separate identity provider from consumers · MFA enforced · the IdP's subject maps to `app.operators.auth_subject`
with roles still server-side (never from the token) · same-day deactivation removes access on the next call · sign-ins
auditable · Canadian or documented residency for staff identities (a C17 entry before it is a dependency) · no
consumer account can ever be an operator (0076).
