# M11-F — remaining security and QA scope review (2026-11-20) — RETURNED FOR APPROVAL

**A scope review, not work.** Nothing here is implemented, purchased, engaged or provisioned. M11-F's checkpoints are
PASS / FROZEN (2026-11-19); this lists what M11-F carried forward and what has accumulated since, so the product owner
can decide what M11-F still does before beta readiness. M11-G is **not** started. M11 remains OPEN; a real-user beta
remains unauthorized.

## 1. Carried forward from M11-F (as frozen)

| Item | State | Needs |
|---|---|---|
| Independent penetration test (Tier B) | Criteria and RFP scope written; **no vendor contacted** (Security Plan §6) | Owner: vendor choice, engagement letter, rules of engagement, window, accounts, source access; C17 X13 first |
| Physical Android device QA | Deferred to beta readiness (decision 4) | A physical device; then the six emulator journeys + SY-12 |
| iOS build and QA | Not started | macOS + an Apple developer account |
| Soak test (hours) | Not executed | Approval of a bounded DEV soak (circuit-broken, rule 82) |
| Production-sized environment load | Not executed | CR-049 environment — not authorized |
| CR-053 (b) — the written platform answer on function placement | Drafted, **not sent** | Sent from the owner's Supabase account |
| Intermittent game failure under the pooler (2 in 12 runs) | Reproduced, not explained (Load §9) | Next occurrence's request log |

## 2. Not executed in the security plan (§5) — never counted as passes

Mobile binary review (APK; IPA when the Mac exists) · operator MFA and the admin console against hosted DEV in a browser
· Supabase Auth configuration review (password/OTP policy, refresh-token reuse detection) · dependency /
software-composition scan (no tool chosen) · TLS / security-header review · LiveKit room isolation beyond M8-D token scope
· device-level push-token abuse.

## 3. New since M11-F froze (2026-11-19 → 2026-11-20)

* **Surfaces never security-probed:** the M11-B deletion and export entry points (all switches OFF), the M11-C gate and
  verification workflows, CR-055's jurisdiction gate. The automated probe (`security_probe_e2e.py`) predates them.
* **Gate hygiene:** `calling_privacy` had failed unnoticed since 0090 because it was not in the reported gate set
  (corrected, M11-E §Close). Proposal: every checkpoint reports **all** `tests/ci` gates, not a named subset.
* **SY-12 French:** six strings at editorial review (not a security item; listed so it is not lost).

## 4. What engineering can do on DEV now, without provisioning or a vendor (proposed — each needs approval)

1. Extend `security_probe_e2e.py` to the M11-B/C/E surfaces: authorization negatives with positive controls for the
   operator deletion/export actions (switch OFF and ON-in-rollback), gate recording by a non-approver, the jurisdiction
   gate (a suspended caller cannot reach a non-protected endpoint by any classified path).
2. Auth configuration review on DEV: read and record the platform settings (no change without a CR, rule 61).
3. A software-composition scan of `app/pubspec.lock` and the Deno imports with a free, local tool — a tool choice to
   approve; nothing leaves the machine.
4. TLS / security-header review of the DEV endpoints and the admin origin (read-only).
5. A bounded DEV soak (e.g. 2 h at 10 users), circuit-broken, reporting p95/p99, errors and protected-path 5xx.
6. APK review of a DEV build (permissions, exported components, no secret in the binary — extends CR-044's guard).

## 5. Only owners can decide

Pen-test vendor and engagement · physical device and Mac/Apple account · whether a soak may run on shared DEV · the SCA
tool · sending CR-053 (b) · which of §4 is in M11-F's remaining scope.

## Decisions needed

1. Approve §4 items 1–6 (or a subset) as M11-F's remaining DEV scope?
2. Adopt "every checkpoint reports all `tests/ci` gates" as a standing rule?
3. Any owner action in §5 to start now (pen-test outreach, device, Apple account)?
