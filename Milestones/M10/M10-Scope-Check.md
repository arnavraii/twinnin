# M10 — Premium + Operations: scope check

**Status: SCOPE APPROVED (product owner, 2026-11-18). Implementation starts only after M9's
final PASS, in a fresh session.** Nothing is implemented.

**Approved decisions:** all four parts (M10-A to M10-D) · safety, block, report and
account-access essentials never paywalled · **admin is an internal restricted WEB tool; no
in-app admin role; no privileged moderation/support capability in the consumer binary** ·
**begin with provider-independent entitlement foundations; invent no SKU, package or price**;
packaging/pricing is a separate decision gate before any storefront purchase integration.
§3 items 1–3 are thereby answered; §5 (C10) was built in M9-D.

## 1. What the controlling documents put in M10

| Source | M10 content |
|---|---|
| Milestones v2.4 §M10 | Entitlement layer **without paywalling safety** · moderation/admin workflows · product analytics dashboards and **experiment flags** · customer-support tooling and escalation runbooks. Exit: **ops readiness**. Estimate 1.5–2.5 wk. |
| M0 C12 / FDD A6 | **Dual CAD/USD SKUs**, store-native billing, tax and banking for **both storefronts** (blocks paid launch). |
| Milestones jurisdiction table | **Bilingual moderation tooling.** |
| FDD 5.15 | Foundation for subscriptions, game packs, premium filters/insights, future boosts; **core safety and reporting never paywalled**; basic connection communication usable without coercive monetization. |
| FDD 5.13 / TDD 13 | Moderate media and UGC; risk signals may restrict discovery/messaging/calling or require review; reports create moderation cases with bounded evidence. Cross-border reports use the **stricter** standard. |
| TDD B1 / billing | **Entitlement derived from verified store receipts server-side, never from the client** (rule 6); Google Play Billing + StoreKit only. |
| TDD subprocessor note | Support tooling, analytics and email are candidates for processing outside Canada → **C17 before dependency**. |

## 2. Proposed sub-phases (same shape as M8/M9)

- **M10-A Entitlements foundation** — server-side entitlement state from verified receipts;
  a `safety_never_paywalled` invariant extended to every entitlement check (the CI gate
  exists); no consumer premium surface until packaging is decided.
- **M10-B Moderation and admin** — moderation case queue over existing reports/blocks (M8-A),
  bilingual enforcement notices, audited actions (rule 44), stricter-of-two for cross-border.
- **M10-C Analytics dashboards + experiment flags** — over the existing jurisdiction- and
  locale-segmented events (M6); flags as **server policy data** (rule 7), never a vendor SDK
  deciding eligibility.
- **M10-D Support tooling + escalation runbooks** — documents and a minimal internal lookup;
  no personal data in tooling logs (rule 50).

## 3. Blocking or gating inputs (need decisions before the matching sub-phase)

1. **Premium packaging and CAD/USD price points** (FDD open item, owned by M10) — blocks any
   priced product; M10-A can build the entitlement mechanism without them.
2. **Store accounts, tax and banking for both storefronts** (C12) — an external setup on the
   product owner's side; blocks receipt verification against real stores.
3. **Admin surface form** — internal web tool vs. restricted in-app role. **Production
   provisioning is still prohibited (rule 3)**, so admin tooling is DEV-only.
4. **Analytics and support vendors**, if any — each a C17 entry before it is a dependency.
5. **Moderation rubric** (FDD open item) — needed for M10-B decisions, bilingual.

## 4. Carried into M10 unchanged (not reopened)

M9 production items (Google project/gateway/terms/photo IP; trusted-contact delivery
provider, `M9/M9C-Contact-Provider-Evaluation.md`); fr-CA human review backlog (incl. the 63
M9-C strings); Supabase DPA; LiveKit questions; production FCM sender runtime (rule 80).

## 5. Open M9 item that precedes M10

**M0 C10 — per-jurisdiction safety resources** (crisis lines, support resources,
law-enforcement escalation routing as per-jurisdiction configuration) is assigned to **M9**
in the tracker's jurisdiction table and is **not built**. It overlaps M10-B and M10-D but is
an M9 obligation; it is put to the product owner rather than silently moved (rule 62).
