# Design Milestones v2.4 — Amendment D (M5/M11/M12 exit criteria)

## Amendment D - M5 and M11 exit criteria (v2.4)

> Approved 2026-10-31 as CR-025 and CR-027. Amends the M5 and M11 exit criteria and the M12 production-readiness controls. No other milestone definition changes.

### D1. M5 exit criterion 9, revised (CR-027)

PREVIOUS: counsel's biometric opinion and populated retention periods were required for M5 exit. REVISED: because standard MVP onboarding no longer requires any biometric method, MVP collects no biometric identifier, and the biometric opinion no longer gates the engineering milestone.

The revised criterion reads: age assurance is architecturally sound and its MVP position is documented.

- (a) The architecture supports jurisdiction-configurable method combinations, including biometric methods, which cannot be enabled without a policy row and a consent record. Verified by test.
- (b) The MVP method combination is documented with a reasoned position, stating what it relies on and what it does not.
- (c) The layered controls against underage use are implemented or explicitly scheduled.
- (d) The outstanding legal questions are registered with named gates. NONE is marked not-applicable.
The previous legal concern is NOT marked irrelevant. Biometric-specific legal review moves to a MANDATORY GATE BEFORE ANY BIOMETRIC VERIFICATION METHOD IS ENABLED IN ANY JURISDICTION.

### D2. M11 jurisdiction readiness gains three conditions

- Per-jurisdiction legal sufficiency determination for the MVP age-eligibility combination.
- Platform policy compliance: Google Play Restrict Minor Access configured for a dating application; Child Safety Standards self-certification completed; the Apple age rating and any market-specific age verification satisfied.
- Retention periods populated per jurisdiction and data category, which the deletion jobs require before real users exist.
### D3. M12 production-readiness controls (CR-025)

The point-in-time recovery drill moves from M5 to M12, because recovery of that kind can only be exercised where production exists. Seven-day point-in-time recovery remains a MANDATORY production-readiness control.

- Enable seven-day point-in-time recovery.
- Verify the configuration.
- Verify backup residency.
- Perform the required recovery validation, asserting that a restore to a chosen timestamp succeeds, that the restored database passes its security and domain suites, that the audit ledger remains append-only, and that the assurance artefact store is absent from the restored set.
Logical recovery is MET at M5: a dump and restore preserves application rows and the audit ledger, the restored database passes its suites, and the ledger remains append-only after recovery.

