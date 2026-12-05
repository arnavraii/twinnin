# M10-A — Provider-independent entitlement foundations

**Status: IMPLEMENTED ON DEV — RETURNED FOR APPROVAL (2026-11-18).** M9 is PASS / FROZEN.
Scope: `M10-Scope-Check.md` (approved). **No SKU, package, price, currency, storefront
integration or paywall decision** — and none is possible yet without a migration.

## 1. What was built

| Part | Behaviour |
|---|---|
| **Capability catalogue** (`policy.capabilities`) | Seeds ONLY the protected set, `never_gated`: block, report, safety resources, check-in, trusted share, account access, data rights, basic connection messaging. A protected capability **cannot be attached to an entitlement, made gatable, or removed** (triggers). No gatable capability is invented. |
| **Entitlement catalogue** (`policy.entitlements`, `policy.entitlement_capabilities`) | **Ships EMPTY.** An entitlement is an opaque key; what it is sold as is the pricing/packaging gate's decision. |
| **Grants** (`app.entitlement_grants`) | Source `promotion` / `support` / `dev_fixture` / `store`; time-bounded; revocable with a reason. **`store` is locked by a constraint** until the storefront gate; its provider reference would be server-held. Service or operator only — **a user can never grant or revoke**; an operator needs a reason; **every change audited** (`entitlement.changed`, same transaction, rule 44). |
| **Resolver** (`app.capability_allowed`) | Answers with a reason: `never_gated` (checked first) · `not_gated` · `entitled` · `not_entitled`. **An unknown capability is an error, never a silent allow.** Not callable by any client role. |
| **Read path** | `entitlements-view` returns the person's own keys and end dates — never source or provider. `[]` for everyone today. Flutter `domain/entitlements.dart` reads it; **the client has no "may I?" method** and no price/store vocabulary (tested). Not wired to any screen. |
| **CI** | `safety_never_paywalled.sh` now also forbids `capability_allowed` in the safety path. |

## 2. Files

`supabase/migrations/0075_entitlement_foundations.sql` (applied to DEV; 75 total) ·
`supabase/functions/entitlements-view/` · `app/lib/domain/entitlements.dart` ·
`tests/sql/360_entitlement_foundations.sql` (28) · `tests/hosted/entitlements_e2e.py` (11) ·
`app/test/entitlements_test.dart` (4) · `tests/ci/safety_never_paywalled.sh`.

## 3. Results (2026-11-18)

SQL **75 migrations · 0 failures · 303 assertions** (360: 28/0) · hosted entitlements **11/0**
(test-only entitlement created and deleted in-run; catalogue empty after) · authorization
**19/0** · Flutter **560** · Deno **69/0** · CI **8/8**. Unchanged surfaces: M9 baseline held.

**Device evidence: none required** — M10-A delivers no screen (rule 5 applies to surfaces
delivered). The first entitlement-visible surface will carry its own states, a11y and device
evidence.

## 4. Defects found and fixed

- `max(ends_at)` would have shown an end date to someone holding an open-ended grant — fixed
  before test (open-ended wins), asserted by 360 C8.
- 360 D5 first caught any error; pinned to the audit ledger's own refusal.

## 5. Decisions for the next gate (not taken here)

Which capabilities may ever be gated; packages, SKUs and CAD/USD prices; store receipt
verification (unlocks `store`, needs C17 entries for Apple/Google billing data and C16
purchase-record retention); the internal admin web tool that will call grant/revoke (M10-B).
