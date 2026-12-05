# M6 — Verification Harness Integrity Pass

| Version | Status | Date |
|---|---|---|
| 1.0 | **PASSED — 16 checks, 0 failures. HARNESS FROZEN.** | 2026-10-31 |

Gate: `Implementation/tests/ci/harness_integrity.sh`, now a CI job.

> **Why this exists.** Nine defects were found in verification code during M6, against six
> in the product. That ratio is the finding. A harness that reports PASS is evidence, and
> evidence from a broken harness is worse than none, because it is believed.
>
> **This was a bounded pass over the properties that actually failed**, not an open
> invitation to keep auditing. The harness is frozen at this point and is revisited on a
> concrete failure signal, not on suspicion.

---

## 1. Verification defects, recorded as verification defects

These are **not product defects**. The product behaved correctly in every case below; the
harness misreported it. They are listed separately so the product's defect record is not
inflated by the tooling's.

| # | Defect | What it would have caused |
|---|---|---|
| V1 | Android script tapped 117 px above the primary action | Every check ran against the welcome screen; **two reported PASS** |
| V2 | System back measured **process liveness** | Android keeps a backgrounded process alive — it would have passed whether back worked or not |
| V3 | A leftover Accessibility Suite dialog stole the foreground | A **false FAIL** on system back, which a hand-run disproved |
| V4 | Gboard reverted to **floating** mode, twice | The keyboard check exercised no insets and was inconclusive rather than failing |
| V5 | Semantics counted with `grep -c`, which counts **lines** | A screen with two controls reported one; a genuinely unlabelled control would not have been detected |
| V6 | `settings put secure <key> ''` does not clear a setting | Printed `Bad arguments` every run and left the accessibility service enabled |
| V7 | `GROUPS=` is a **bash builtin array** | An assertion-group total that looked plausible and was wrong |
| V8 | `schema_qualification.sh` and `rollback_recovery.sh` invoked by nothing | Two gates that passed and enforced nothing |
| V9 | **No Flutter client job in CI at all** | 100 client tests, the goldens and the hit-target audit enforced nowhere |

Two further findings came from this pass itself and are included for completeness: the
first version of check 3 flagged prose for repeating a verdict word, and the first version
of check 3b **matched the very line performing the search** — the oldest mistake in
grep-based checking.

## 2. The ten required checks

| # | Check | Result |
|---|---|---|
| 1 | Required CI scripts are actually invoked | **PASS** — after adding `schema-qualification`, `rollback-recovery`, `client` and `harness-integrity` jobs |
| 2 | Command failures propagate | **PASS** — every script exits on error, or counts failures and exits non-zero |
| 3 | PASS / FAIL / UNKNOWN cannot collapse | **PASS** — three anchored classes; no verdict line asserts a different verdict; UNKNOWN is never a pass |
| 4 | Assertion totals sanity-checked independently | **PASS** — 124 `raise notice 'PASS` statements counted statically against the runtime figure |
| 5 | Deterministic Android starting state | **PASS** — accessibility, text scale, animation scales, IME and dialogs all reset before measuring |
| 6 | Screen identity verified before measurement | **PASS** — a foreign window aborts the run as UNKNOWN; the keyboard check waits on `mInputShown` |
| 7 | Screen-hash / navigation-change guard retained | **PASS** — `tap_expect_change` guards 3 navigation taps |
| 8 | Accessibility state cleanup | **PASS** — `settings delete`, under an EXIT trap that runs on failure too |
| 9 | Fixture setup and teardown | **PASS** — every container is torn down and teardown **verifies its end state**; the Deno cache volume is excluded deliberately as a cache, not a fixture |
| 10 | No shell reserved/builtin variable collisions | **PASS** — 31 builtin names scanned across every harness script |

## 3. On the count going up, not down

The static assertion count is **124**, while the runtime count is **126**. They are
measured differently and are expected to differ slightly: the runtime figure counts lines
containing `PASS` in psql output, which includes two groups that emit their notice through
a loop rather than a literal. The point of check 4 is not that the two numbers match; it
is that **a second, independent method exists**, so a figure can be disagreed with. A
single number no one can reproduce is how V7 survived.

## 4. Changes made during the pass

- `.github/workflows/verify.yml` — added `schema-qualification`, `rollback-recovery`,
  `client` and `harness-integrity` jobs. Corrected a header that advertised a
  `region-pinning` job which does not exist and omitted three that do; a list of jobs is a
  claim about what is enforced.
- `tests/e2e/down.sh` — teardown now **verifies its end state** and fails if any stack
  container survives. It deliberately tolerates an already-absent container, because
  removing something twice is not an error; what it must not tolerate is a survivor the
  next run would inherit.
- `tests/android/validate.sh` — the deterministic-start, screen-identity and verdict-class
  properties above.

## 5. Frozen

**The harness is frozen as of 2026-10-31.** `harness_integrity.sh` runs in CI on every
change, so a regression in these properties surfaces by itself. It is to be revisited when
a check fails or a run produces a result that cannot be reproduced — **not** on suspicion.
Repeatedly auditing a passing harness spends the attention the product needs.
