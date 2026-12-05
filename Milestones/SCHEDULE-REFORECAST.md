# Schedule Reforecast — CR-006 Closure

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **ACCEPTED as a planning range 2026-10-15 — not a committed delivery date** | 2026-10-15 | Product owner |

Required at M4 exit by **M0 D-g** and **CR-006**. Reforecasts the remaining project schedule
using actual M1–M4 velocity.

> **This document does not change approved scope.** Where the reforecast reveals that scope and
> schedule cannot both hold, the options are recorded here and the decision is a change request.
> Nothing below reduces, defers or widens an approved requirement. CR-006 is closed by this
> document; no new CR is raised by it.

---

## 1. What the M1–M4 evidence actually is

The honest difficulty first: **calendar elapsed time is not usable evidence here.** M0–M4 were
executed in a compressed working mode that does not represent a staffed team, so "M3 took N days"
forecasts nothing. Two measures from M1–M4 *are* transferable, because they are properties of the
work and of the review process rather than of the hours spent.

### 1.1 Measure one — every gate needed a revision cycle

| Gate | Approved first pass? | Revision cycle |
|---|---|---|
| M0 | No | Conditional sign-off → D-b and D-d modified → re-audit → approval |
| M1 | No | Conditional review → nine pre-approval conditions → final approval |
| M2 | No | Approved with a binding principle added before freeze (Nocturne ≠ dark everywhere) |
| M3 | No | Minor revision — four required changes, re-render, then final approval |
| M4 | No | Final validation required — five items, including a near-production renderer |

**Five of five gates required a revision cycle before freeze. The rate is 100%.**

This is not a defect in the process; it is the process working. But it means a milestone's plan
must *contain* its revision cycle rather than treat it as an exception. Observed cycles ranged
from a label-and-token change (M3 item 3) to a near-production art pass plus a data-model rebuild
(M4 items 1 and 4).

**Applied forecast: +0.5 to +1.0 week per remaining gate.** Nine gates remain (M5–M13), so
**+4.5 to +9.0 weeks** across the remainder. For engineering milestones a revision cycle is
cheaper in discovery but more expensive in rework than it was for design milestones, which is why
the range is not narrowed.

### 1.2 Measure two — change-request rate

| | Count |
|---|---|
| CRs raised M0–M4 | **17** |
| Per milestone | **3.4** |
| Of those, CRs that added real engineering scope | **3** — CR-007 (four FDD resolutions), CR-012 (date options + per-user votes), CR-015 (catalogue model) |
| Rate of scope-adding CRs | **0.6 per milestone** |

Most CRs were clarifications that cost documentation time. The scope-adding minority is the one
that matters, and at 0.6 per milestone the remaining nine milestones should be expected to
produce **five to six more scope-adding change requests.** Two of the three so far landed new
tables in the schema.

**Applied forecast: the scope-adding CR rate is already inside the per-milestone ranges in §2.**
It is called out because it is the most likely reason this reforecast is optimistic, and because
the pattern is informative: every scope-adding CR so far came from *review of a working artefact*,
not from planning. Expect the same downstream — M6 and M7 will generate theirs when two-user
flows are first exercised end to end.

### 1.3 Measure three — design output, which is directly transferable

| | Value |
|---|---|
| Screen inventory entries | 157 |
| P0 unique screens | **71** (M3 owns 61, M4 owns 10) |
| Components specified | 31 |
| Hi-fi boards produced at M3 | 17 |
| Playable renderers produced at M4 | 5 |
| Renderers at near-production art | **1 of 5** |

The last row is the hardest input to this reforecast and is treated in §3.1.

---

## 2. Reforecast — critical path

Gross baseline for M5–M12 was **25.5–36 weeks**. The reforecast adds the revision-cycle
allowance and the per-milestone findings from §3.

| ID | Milestone | Prior revised | **Reforecast** | Change | Driver |
|---|---|---|---|---|---|
| M5 | Backend Foundation | 5–7 wk | **6–8 wk** | +1 | Twelve-item decision gate ahead of implementation; six blocking M0 compliance items; Canadian-region verification |
| M6 | Discovery + Matching | 3–4 wk | **3.5–5 wk** | +0.5 / +1 | Per-pair ceiling intersection and cross-border eligibility are more intricate than a filter; revision cycle |
| M7 | Game Engine | 4–6 wk | **5–8 wk** | +1 / +2 | Five renderers at production art, not one; chemistry rules (D-M4-12) unauthored; prompt servability join at round construction |
| M8 | Connection + Communication | 2.5–3.5 wk | **3–4 wk** | +0.5 | Three immutable conversation scopes; timezone-correct quiet hours |
| M9 | Date Planning | 3–4 wk | **3.5–5 wk** | +0.5 / +1 | CR-012 options plus per-user votes; drinking-age pre-filter; cross-border notice; per-jurisdiction safety resources |
| M10 | Premium + Operations | 1.5–2.5 wk | **2–3 wk** | +0.5 | D-M4-20 adds the prompt authoring tool to ops scope |
| M11 | Security / QA / Closed Beta | 4–6 wk | **5–7 wk** | +1 | Bilingual QA across five games × four levels; per-jurisdiction compliance matrix; chemistry threshold validation; US latency SLO from a Canadian region |
| M12 | Launch, first wave | 2–3 wk | **2.5–3.5 wk** | +0.5 | Ten gates per jurisdiction, each with a named approver |
| **Total M5–M12** | | **25.5–36 wk** | **30.5–43.5 wk** | **+5 / +7.5** | |

**Reforecast remaining critical path: approximately 31 to 44 weeks from 2026-10-15 to first
public jurisdiction launch.** M13 is ongoing and excluded.

The prior planning range gave 33–50 weeks for the *whole* project. With M0–M4 complete, the
comparable remaining figure is 31–44. **The reforecast is therefore slightly worse than the
original range implied, not better** — the original optimistic end is no longer reachable.

### 2.1 The critical path, named

```
M5 gate -> M5 build -> M6 -> M7 -> M8 -> M9 -> M11 -> M12
                              ^
            needs: 5 production renderers | prompt catalogue
                   (EN servable) | chemistry scoring rules
```

M10 is off the critical path except for the prompt authoring tool, which the content workstream
needs earlier than M10 — see §3.2.

**M7 is the critical-path risk, and it is a content risk wearing an engineering costume.** The
engine cannot be meaningfully tested without prompts, scoring rules and art, and none of those
three is engineering work.

---

## 3. The seven named workstreams

### 3.1 Production treatment of the remaining four renderers

**Explicitly not estimated from Chemistry Cards**, per the M4 approval and
`M4/M4-Final-Exit-Report.md` §11. Card stock was the most tractable of the five materials: flat,
planar, expressible in layered gradients, lit by a single rake.

| Renderer | Material | Effort | Why |
|---|---|---|---|
| Chemistry Cards | Card stock | **Done** — near-production | The baseline, and the easiest of the five |
| Would You Rather | Hard directional light | **Medium–high** | The art *is* the lighting: two opposed sources with a hard seam. Not a drawing task |
| Guess Me | Glass and shadow | **Medium–high** | Reflective plane, prediction trail, backlit reveal. Depth and refraction, not flat stock |
| Who Is More Likely | Mass and inertia | **Medium** | Motion that reads as weight. Tuning rather than drawing — cheap to attempt, expensive to get right |
| Red / Green Flag | Fabric | **High — the hardest of the five** | Weight, fold and settle on a soft body. Needs real animation craft or a rigged asset |

**Forecast: 3–5 weeks calendar with one art/motion specialist**, and the four are **not
interchangeable in effort** — Red/Green Flag alone is plausibly a third of the total. Runs
parallel to M5 and M6; **must complete before M7 exit.**

**Risk closed at the M5 gate.** M7's exit gate previously read "two-user game E2E passes", which
placeholder art satisfies — so an art slip would not have failed anything until M11, the most
expensive place to find it. **CR-018 (approved 2026-10-15) amended the M7 exit gate:** all five
renderers must carry implemented approved production treatment and pass the four-axis distinction
requirement before M7 closes. Milestones v2.3 Amendment C5. The recommendation in this section was
accepted.

### 3.2 Prompt authoring

Governed by `WORKSTREAM-Prompt-Catalogue.md`, opening now.

| | Value |
|---|---|
| Working estimate (**not a target — W-02**) | ~400–600 source records; **readiness is defined by coverage and quality, and the minimum is set from the first WYR tranche**, not asserted now |
| Per source | Concept, option slots, relevance tags, safety class, English rendering |
| Rate assumption | 12–20 reviewed sources per writer-week, including the relevance and safety decisions |
| **Forecast, English complete** | **6–10 weeks with two writers** |

Authoring order is fixed by **D-M4-02**: Would You Rather first, against the 28-character fr-CA
option budget. **No mass generation.** AI may assist drafting; human review is mandatory before
`reviewed`.

**One dependency moved by starting now:** the authoring tool is D-M4-20 / M10 scope, but the
catalogue is being authored from today. The first few hundred sources will be authored against an
interim mechanism. That cost is accepted and recorded in the workstream document; **M10 is not
pulled forward.**

### 3.3 en-CA / en-US / fr-CA localization and review

| Phase | Forecast |
|---|---|
| en-CA / en-US renderings | Inside §3.2 — the two English locales differ in few strings |
| fr-CA machine draft | Days, and worth nothing alone: `machine_draft` cannot reach `reviewed` |
| **fr-CA professional translation + Québécois review** | **5–8 weeks, trailing English authoring** |
| UI string localization | 2–3 weeks, once strings stabilise around M9 |

**The reviewer is the bottleneck, and it is a single-threaded human gate by design** (D-M4-18).
Quebec readiness is bounded by reviewer throughput and cannot be bought down by adding drafters.

**This does not block the English critical path** (D-M4-19: a source with no reviewed fr-CA
rendering is servable to English-only sessions). It **does** gate Quebec's release state, which
makes Quebec a later first-wave jurisdiction unless fr-CA review starts early. Starting it early
is the whole reason the content workstream opens now rather than at M7.

### 3.4 Chemistry scoring-rule work

**D-M4-12 remains an open M7 dependency.** Per-dimension rules, band boundaries and the
session-level rule are deliberately unauthored.

**Forecast: 2–3 weeks — and it cannot start until a meaningful share of the catalogue exists.** A
scoring rule for a dimension is only writable once the prompts carrying that dimension's evidence
are written. Sequenced after §3.2 reaches roughly half its target. Thresholds stay **provisional**
until M11 validation regardless, per D-M4-09.

### 3.5 Canadian-region infrastructure verification

**Blocking — M0 C8 / CR-004.** It is item 1 of the M5 decision gate. **Forecast: 1–2 weeks.**

If parity cannot be achieved: **no workaround and no silent region change** — a CR, per the
standing D-b condition. Such a CR would be a 2–4 week schedule event, because it reopens the
primary-region decision and every privacy document resting on it.

### 3.6 Legal and age-assurance work

| Item | Forecast |
|---|---|
| Counsel engagement to findings | **4–8 weeks elapsed**, mostly waiting |
| US state AV matrix (C1) | Inside the above |
| Biometric opinion — BIPA / CUBI (C3) | Inside the above; **must precede vendor selection** |
| Quebec Law 25 PIA + PIPEDA + US state rights (C5–C7) | 2–3 weeks after findings |
| Multi-regime retention/deletion policy (C16) | 1–2 weeks, and it constrains backup design |

**Parallel, and it must land before M5 *exit*, not before the M5 gate.** The gate can be decided
without counsel's findings because the architecture holds jurisdictional difference as data — a
late answer changes data, not code. **The exception is the biometric opinion**, which must precede
any age-assurance vendor selection and is therefore on the critical path to M5 exit.

Neither counsel nor the translation provider has been approached. Lead time is the risk: at 4–8
weeks elapsed, **this is the one workstream that should be initiated within two weeks or it
becomes the thing M5 waits on.**

### 3.7 Native haptic and sound verification

Deferred to device implementation per the M4 approval; does not reopen M4.

| Item | Forecast |
|---|---|
| Sound asset recording — 18 named beats | 2–3 weeks, off the critical path |
| Haptic verification across the iOS and Android device matrix | 1–2 weeks, inside M7 |
| Cross-platform haptic parity reconciliation | Inside M7's revision cycle |

Neither blocks a gate. Sound assets should be commissioned during M6 so they exist when M7 needs
them; commissioning them in M7 makes M7 wait on them.

---

## 4. Parallel workstream shape

```
              now      +4wk      +8wk     +12wk     +16wk     +20wk
               |         |         |         |         |         |
M5 gate        ##
M5 build         ############
M6                           ##########
M7                                     #################
renderer art     ###########
prompt, English  ####################
fr-CA review               ########################
chemistry rules                   ########
CA-region verif  ##
legal / counsel  ########################
sound assets                    ######
```

Three things must be true when M7 starts: production art is under way, the English catalogue is
servable for at least one game, and the chemistry rules are authored or authoring. **All three
begin now or during M5**, which is why none of them appears as an M7 task.

---

## 5. Assumptions, stated so they can be falsified

| # | Assumption | If wrong |
|---|---|---|
| 1 | The revision-cycle rate stays near one per gate at 0.5–1 wk | A single M7 revision requiring a renderer rebuild costs 3+ wk, not 1 |
| 2 | Scope-adding CRs continue at ~0.6 per milestone | Each further one adds 0.5–2 wk; five to six more are expected and sit inside the §2 ranges |
| 3 | **Two prompt writers are available from now** | One writer makes §3.2 12–20 wk; prompt authoring becomes the critical path and displaces M7 |
| 4 | **One art/motion specialist is available from now** | Shared with product design makes §3.1 6–9 wk, and it gates M7 exit |
| 5 | A fr-CA reviewer with Québécois register capability is secured within 4 wk | Quebec drops out of the first wave; a CR is required if Quebec was assumed in it |
| 6 | The Canadian primary region achieves TDD parity | 2–4 wk plus a CR against the standing D-b condition |
| 7 | **Counsel is engaged within 2 wk** | Findings arrive after M5 exit; the biometric opinion then blocks age-assurance vendor selection and M5 exit slips directly |
| 8 | No new jurisdiction or locale enters MVP scope | A second French market or a third country reopens M0 |
| 9 | Chemistry thresholds survive M11 validation without redesign | Band redesign at M11 is 2–3 wk at the worst possible moment |

**Assumptions 3, 4 and 7 are resourcing decisions, not estimates.** This reforecast is a planning
range conditional on them. **If the project is single-threaded through one person, the content and
art workstreams serialise and the remaining path is closer to 50–65 weeks.** That is the most
important number in this document, and it is a staffing question rather than a scheduling one.

---

## 6. What this document deliberately does not do

- It does not change approved scope. Nothing is cut, deferred or added.
- It does not set a tracking baseline. This remains a **planning range** per D-g.
- It does not reopen M0–M4. The frozen baselines are untouched.
- It does not commit to a vendor, a region or a provider.
- It does not resolve D-M4-12, which stays an open M7 dependency.

Where an assumption in §5 fails, the correct response is a change request against scope, or a
resourcing decision — **not a quiet re-plan.**

One recommendation in §3.1 (production art as an explicit M7 exit condition) would change a gate
definition. It was recorded as a recommendation only and **not** applied by this document — and was
subsequently **raised and approved as CR-018** at the M5 architecture gate on 2026-10-15.

---

## 7. CR-006 status

**Closed by this document.** The reforecast required at M4 exit is delivered. The remaining
critical path is **31–44 weeks** under the stated assumptions, and the single largest sensitivity
is whether the content and art workstreams run alongside engineering or behind it.

**ACCEPTED 2026-10-15 at the M5 architecture gate**, explicitly as a **planning range dependent on
engineering, content, art, localization and legal work proceeding in parallel. It is not a
committed delivery date.** Two inputs are still unmeasured and will revise it: the prompt
authoring, rejection and localization-attrition rates from the first WYR tranche (W-02), and the
latency measurements that determine whether the M11 SLO validation passes.
