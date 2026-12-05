# M6 — D-M5-07 Location Resolution Density Study

| Version | Status | Date | Decision owner |
|---|---|---|---|
| 1.0 | **EVIDENCE AND RECOMMENDATION — D-M5-07 NOT CLOSED** | 2026-10-31 | Product owner |

> **D-M5-07 is not closed by this document.** It returns the evidence and the
> recommendation the M6 gate review asked for. The recommendation requires an
> architecture change, which is raised as **CR-030** and is unimplemented pending
> approval (rule 2). The active resolution is **unchanged at 3,000 m**.

---

## 1. What was asked, and what was not done

The gate review was specific: *"Current `min_cell_k = 1` and singleton cells do not by
themselves establish that the initial ~3 km configuration is invalid because DEV
population density is not representative. **Do not simply increase cell size until the
privacy test passes.**"*

That is the correct reading of the earlier result. `min_cell_k = 1` was measured against
a DEV database holding five synthetic fixtures. It was a statement about an empty
database, not about 3 km, and raising `resolution_m` until it went green would have
degraded the distance band for every user in order to silence a measurement that was
never about resolution.

**Nothing was tuned.** `app.location_cell_configs.resolution_m` is still 3,000 m and the
band table is unchanged. What changed is what gets measured.

## 2. Two defects in the previous measurement, found while extending it

Before any scenario was run, the existing measurement turned out to be too weak to
answer the question.

**2.1 — It counted configured bands, not realised ones.** `distinct_bands` read
`app.distance_bands`, so five configured rows were reported as five bands of utility even
for a population in which every pair fell inside the first one. That measured the
configuration rather than the data, and it would have passed a population whose band
carried no information at all. Replaced by `realised_bands` and `band_entropy` — the
latter because a count cannot see a 99/1 split. Suite 140 §3 is the regression test: 20
users in one cell now score 5 configured bands, **1 realised**, entropy 0, verdict FAIL.

**2.2 — My own first trilateration measure was wrong, and the sweep exposed it.** It
scored a target as compromised when the band vector isolated it to a single cell. At
25,000 m an entire metro collapses into one cell, so the measure reported the
*most* anonymous configuration in the sweep as a privacy failure. Cell uniqueness is not
disclosure; what matters is **how few people the adversary is left choosing between**.
Corrected to `trilateration_min_anonymity` — the smallest anonymity set surviving the
intersection — before any conclusion was drawn from it.

## 3. Method

Seven synthetic populations, measured at five candidate resolutions: **35 measurements**.

| Scenario | Stands for | Residents/km² | Radius | Users |
|---|---|---|---|---|
| `ca-metro-dense` | Toronto core | 12,000 | 4 km | 3,016 |
| `ca-suburban` | Peel / York | 2,500 | 10 km | 3,927 |
| `ca-small-city` | Kingston / Guelph | 1,100 | 7 km | 847 |
| `ca-rural` | Rural Ontario / Prairies | 4 | 40 km | 101 |
| `us-metro-dense` | New York City | 11,300 | 4 km | 2,840 |
| `us-suburban` | Plano, TX | 1,500 | 10 km | 2,356 |
| `us-rural` | Rural Texas | 3 | 40 km | 75 |

**Assumptions, stated so they can be disagreed with rather than inferred:**

1. Densities are order-of-magnitude residential figures. That is the right precision: the
   conclusion turns on a factor of ~3,000 between metro and rural, not on whether
   Toronto's core is 11,000 or 13,000.
2. App penetration is a flat **0.5% of residents everywhere**. Flat is the honest choice —
   varying it per scenario lets the modeller pick the answer.
3. Users are uniform within each scenario's disc. Real cities have dense cores and sparse
   fringes, but those are modelled as *separate scenarios*; a single gradient would blend
   a passing core and a failing fringe into one number describing neither.
4. `setseed(0.20261031)` fixes the sample, so the figures reproduce exactly.

**Rule 43 was preserved.** Coordinates exist only in a temporary table inside a
transaction that rolls back, and pass through `app.set_user_location` exactly as a client
does — quantised and discarded. No persistent coordinate and no history table was added;
suite 140 §8 asserts it.

The six criteria the review named map to columns as follows: k-anonymity →
`min_cell_k` / `median_cell_k`; singleton and low-k exposure → `singleton_cells` /
`users_in_low_k`; candidate availability → `median_candidates` / `p10_candidates`;
distance-band usefulness → `realised_bands` / `band_entropy`; repeated-query resistance →
`trilateration_min_anonymity` / `trilateration_exposed_users`; discovery utility →
`reachable_pct`.

## 4. Results

Full table: `density-evidence/sweep.txt`. At the active 3,000 m:

| Scenario | min k | singles | low-k users | realised bands | entropy | med. candidates | worst anon. set | exposed | verdict |
|---|---|---|---|---|---|---|---|---|---|
| `ca-metro-dense` | 8 | 0 | 0 | 3 | 0.46 | 3,015 | 8 | 0 | **PASS** |
| `us-metro-dense` | 11 | 0 | 0 | 3 | 0.43 | 2,839 | 11 | 0 | **PASS** |
| `ca-suburban` | 1 | 2 | 9 | 4 | 0.69 | 3,926 | 1 | 8 | FAIL |
| `us-suburban` | 1 | 1 | 16 | 4 | 0.69 | 2,355 | 1 | 16 | FAIL |
| `ca-small-city` | 2 | 0 | 13 | 3 | 0.67 | 846 | 2 | 9 | FAIL |
| `ca-rural` | 1 | 81 | 101 | 5 | 0.78 | 27 | 1 | 77 | FAIL |
| `us-rural` | 1 | 59 | 75 | 5 | 0.79 | 21 | 1 | 70 | FAIL |

Five findings, each asserted as a regression test in suite 140 §6:

**F1 — 3 km is sound where density is urban, and is near the knee.** Both dense metros
pass every criterion. Halving to 1,500 m produces a singleton cell *even in a dense metro
core at 12,000 residents/km²*. So 3 km is not merely adequate; the next step finer
already leaks.

**F2 — Coarsening does not fix rural. It exchanges a privacy failure for a utility
failure.** No rural measurement passes at **any** swept resolution. At 25,000 m — cells
of 625 km² — `ca-rural` still has `min_cell_k = 1`. Rural density is 0.02 users/km²; to
reach k=5 the cell would have to cover ~250 km², and the sweep shows what that does
elsewhere.

**F3 — No single resolution passes all seven, and the passing sets are disjoint.**
`ca-metro-dense` passes at {3,000 · 6,000 · 12,000} m. `ca-suburban` passes only at
25,000 m. There is no overlap. At 25,000 m a metro collapses to **one cell, one realised
band, entropy 0** — perfectly private and completely useless. **A single global
resolution chosen to satisfy the sparsest market destroys the densest one.**

**F4 — Per-jurisdiction resolution does not help, and the data says why.**
`ca-metro-dense`, `ca-suburban` and `ca-rural` are **all CA-ON**. Density varies by a
factor of 3,000 *within* one jurisdiction and by far less *between* jurisdictions. A
per-jurisdiction knob would be tuned against an average Ontarian who does not exist, and
every province and state has both a metro and a hinterland. **Option 2 is rejected on
evidence, not on preference.**

**F5 — The repeated-query attack is real, and it reaches nobody the k-measure had not
already flagged.** Intersecting the bands served from nine vantage points narrows the
worst-case suburban or rural target to an anonymity set of **1**. But at every one of the
35 measurements, `trilateration_exposed_users ≤ users_in_low_k`: the people an adversary
can locate are a **subset** of the people sitting in a sparse cell. A dense metro has 12
cells isolated by the band vector and **zero** exposed users, because those cells hold
hundreds of people each. **One control closes both.**

A note on what F5 means for rule 43. The rule says a raw cell identifier is never exposed
to another user, and the code honours that — no cell index leaves the domain layer. F5 is
that an adversary who can place accounts can *reconstruct* the cell from bands alone. The
letter holds; the intent does not, for users in sparse cells.

## 5. Recommendation

**One configurable resolution, kept at 3,000 m, plus density-adaptive suppression of the
disclosure — never of the geometry.**

1. **Keep `resolution_m = 3000` globally.** F1 and F3. It is near the knee for dense
   markets and no other single value is better across the seven.
2. **Reject per-jurisdiction resolution.** F4.
3. **Suppress the band when the anonymity set is below the threshold.** Where the
   counterparty's cell holds fewer than *k* discoverable users, serve **no band** rather
   than a coarser one. This is density-adaptive behaviour applied to what is *disclosed*,
   not to how space is divided — which is what lets a metro keep a useful band while a
   rural user discloses nothing.
4. **Suppression must not cost reach.** The candidate still appears; only the band is
   withheld. This is D-M5-10's established principle — *a privacy control that costs
   reach is a control people switch off* — and the client already renders a suppressed
   band identically to a hidden one and to an unknown one. That parity is already covered
   by a test (`discovery_test.dart`, "D-M5-10 — hiding distance is indistinguishable from
   unknown"), so the UI work is nil and the indistinguishability is not a new claim.
5. **Re-validate against the real population before each market opens**, not once. Rule 51
   wants the *active* configuration validated; suppression makes the resolution safe at
   any density, but `reachable_pct` and `median_candidates` still have to be looked at per
   market — rural users hold ~27 candidates within 25 km in this model, and that is the
   number that decides whether a market is worth opening, not a privacy number.

**Not recommended: adding precise coordinates, a location history, or PostGIS.** None of
the five findings would improve with finer data, and F2 shows the problem is population
density rather than measurement precision.

**Thresholds are provisional configuration with a review-due marker** (rule 36): k = 5,
band entropy ≥ 0.25, and ≥ 60% of users with ≥ 3 candidates. They are parameters of
`app.measure_location_resolution`, not constants in business logic, and are stated here so
a reviewer can disagree with a number rather than guess at one.

## 6. What closing D-M5-07 now requires

| # | Step | Owner | State |
|---|---|---|---|
| 1 | Evidence across seven representative densities | Engineering | **DONE** — this document |
| 2 | Recommendation on resolution strategy | Engineering | **DONE** — §5 |
| 3 | Approve or reject **CR-030** (low-k band suppression) | Product owner | **OPEN** |
| 4 | Implement the approved rule and extend suite 130 | Engineering | Blocked on 3 |
| 5 | Re-run the validation against the hosted DEV population | Engineering | Blocked on 3, and on DEV credentials |

Until 3–5 are done, **D-M5-07 stays open and M6 exit criterion 6 is not met.** The
synthetic sweep establishes what the right rule is; it does not stand in for validating
the rule actually deployed.
