# Workstream — Prompt Catalogue Authoring

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **ACTIVE — readiness redefined at the M5 gate, 2026-10-15** | 2026-10-15 | Product owner / Content / Localization |

A **parallel content workstream**, not a milestone. It runs alongside M5 onward and has its own
cadence, its own quality gate and its own completion criteria.

> **Two binding constraints, from the M4 approval:**
>
> 1. **This workstream must not block M5 engineering work.** No M5 task waits on a prompt.
> 2. **Prompts are never mass-generated and approved automatically.** AI may assist drafting;
>    **human review is mandatory before `reviewed` status**, with heightened scrutiny for fr-CA
>    and for higher-intensity content.
>
> It follows the approved versioned catalogue model in `M4/M4-Prompt-Catalogue-Model.md`
> (FDD D1 / TDD B20) without deviation. A change to the model is a change request.

---

## 1. Why this is a workstream and not a milestone task

The catalogue is the project's **largest remaining content risk** and the only M7 dependency that
cannot be compressed by engineering effort. Three properties make it unsuitable as a milestone
task:

| Property | Consequence |
|---|---|
| It is throughput-bound, not sequence-bound | More weeks help; more engineers do not |
| Its French path ends at a single human reviewer | The gate cannot be parallelised past one person (D-M4-18) |
| It is needed *partially* at M7, not completely | A milestone would either finish too late or finish prematurely |

Opening it now buys the only thing that matters: **elapsed time on the fr-CA review queue.**

---

## 2. Relationship to M5 — the non-blocking guarantee

**Nothing in M5 depends on a prompt existing.** M5 delivers identity, profile, age assurance, the
jurisdiction engine and the integration environment. The prompt schema is *defined* in TDD B20
and will be *migrated* in M5; the rows are this workstream's output, delivered later.

| Direction | Dependency | Status |
|---|---|---|
| Workstream → M5 | None | **No M5 task waits on this workstream** |
| M5 → Workstream | Schema tables created by M5 migrations | Soft — authoring proceeds against the interim mechanism in §6 until they exist |
| Workstream → M7 | **Hard.** The engine has nothing to serve without reviewed sources | See §8 |
| Workstream → M10 | Authoring tool is M10 ops scope (D-M4-20) | Interim mechanism until then; **M10 is not pulled forward** |

If this workstream ever appears as a blocker on an M5 task, the dependency is wrong and should be
raised rather than worked around.

---

## 3. Scope and target

| | Value |
|---|---|
| Games | 5 — Would You Rather, Red/Green Flag, Guess Me, Chemistry Cards, Who Is More Likely |
| Intensity levels authored | **4** — `icebreaker`, `romantic`, `flirty`, `chemistry` |
| Intensity level modelled but **not** authored | `spicy` (S4) — per **D-c**, no S4 content is authored or shipped at initial launch |
| Working estimate, **not a target and not a KPI** | ~400–600 source records — a planning figure only (W-02) |
| Required locales per source | en-CA, en-US, fr-CA |
| Per-source artefacts | Source record, option slots, relevance tags, safety class, one rendering per locale, one option rendering per slot per locale |
| **Readiness definition** | **Required coverage and quality (§8), never a count** |

> **W-02 — the catalogue count is not a launch KPI.** Decided at the M5 gate. A number target
> rewards volume over quality, which is the exact pressure risk 4 warns about. **Readiness is
> defined by coverage and quality** (§8.1), and the **minimum catalogue size is not frozen yet**:
> the first Would You Rather tranche determines realistic **rejection, localization and throughput
> rates**, and the minimum is set from those measurements (§8.2). The ≈400–600 figure above is a
> planning estimate used for scheduling and nothing else.

### 3.1 Indicative distribution

Not a quota. Per-game counts follow what each renderer can sustain without repetition.

| Game | Share | Note |
|---|---|---|
| Would You Rather | Largest | Binary preference generalises widest; also the tightest budget |
| Chemistry Cards | Large | `open_card` structure carries the broadest concept range |
| Who Is More Likely | Medium | Constrained by needing to be answerable about *either* person |
| Guess Me | Medium | Needs a knowable answer, which narrows the space considerably |
| Red / Green Flag | Smallest | Each prompt is a scenario, which is the most expensive to write well |

### 3.2 Authoring order — fixed by D-M4-02

**Would You Rather is authored first**, against the **28-character fr-CA option budget**.

This is deliberately the hardest constraint first. Authoring it last would mean discovering that a
third of the concepts do not survive French compression *after* writing them. The budget table in
`M4/M4-Prompt-Catalogue-Model.md` §4.1 is binding, and **a rendering over budget cannot reach
`reviewed`** (D-M4-17).

Order after that: Chemistry Cards → Who Is More Likely → Guess Me → Red/Green Flag. Within each
game, `icebreaker` first and `chemistry` last, so that review practice is built on the lowest-risk
content before the highest-risk content arrives.

---

## 4. The authoring pipeline

```
concept (EN)
    |
    v
source record + option slots + relevance tags + safety_class     [locale-independent]
    |
    v
en-CA / en-US renderings  ->  in_review  ->  HUMAN REVIEW  ->  reviewed
    |
    v
fr-CA machine_draft  ->  professional translation  ->  Quebecois register review  ->  reviewed
    |
    v
budget check per locale  +  safety clearance per rendering
    |
    v
source status = approved  ->  servable (subject to the §4 servability join)
```

Every arrow into `reviewed` passes through a named human. There is no path around it.

### 4.1 Where AI assistance is permitted, and where it is not

| Step | AI assistance | Human requirement |
|---|---|---|
| Concept ideation | **Permitted** — breadth is genuinely useful here | A human selects what enters the catalogue |
| English rendering drafting | **Permitted** | A human reviews every rendering before `reviewed` |
| Option-key naming | Permitted | Reviewed with the source |
| **Relevance tagging** | **Suggestion only** | **A human decides.** A wrong tag silently corrupts chemistry scoring, and the error is invisible at the surface |
| **Safety classification** | **Suggestion only** | **A human decides.** This is the classification that caps intensity and interacts with jurisdiction ceilings |
| fr-CA translation | Draft only, as `machine_draft` | **Professional translation plus Québécois register review.** `machine_draft` can never reach `reviewed` (D-M4-18) |
| Approving a source | **Never** | Named approver, recorded in `approved_by` |

**Explicitly prohibited:** generating a batch of prompts and promoting them to `reviewed` or
`approved` without per-item human review. There is no volume threshold at which this becomes
acceptable.

### 4.2 Heightened scrutiny

Two categories get a second reviewer, per the M4 approval:

| Category | Why | Requirement |
|---|---|---|
| **All fr-CA renderings** | Register and connotation differ: a prompt that reads as playful in English can read as crude in Québécois French. Safety is classified on the *concept*, so a rendering that lands harder than its class is a real defect | Québécois reviewer, not a generic French reviewer. A rendering that exceeds its class is **rewritten, not reclassified** (model §3 rule 3) |
| **`flirty` and `chemistry` levels, and any `suggestive` or `intimacy` class** | Highest consequence if misjudged; interacts with the jurisdiction content ceiling | Second reviewer before `reviewed`. Reviewer identity recorded |

`reserved` sources may be authored and stored but **can never be served** while S4 has no authored
content (M0 S4, D-c).

---

## 5. Quality gates

A source is not countable toward the target until all of these hold.

| # | Gate | Source |
|---|---|---|
| 1 | Source `status` = `approved`, `superseded_by` null | Model §2.1 |
| 2 | Every option slot has a stable `option_key`; scoring never compares rendered strings | D-M4-15 |
| 3 | Relevance tagged by a human — `high` 1.0, `some` 0.5, absent 0 | D-M4-08 |
| 4 | `safety_class` assigned by a human and consistent with the assigned intensity | Model §3 |
| 5 | A `reviewed` rendering exists for every required locale **at the current `source_version`** | FDD A2.1, model §4 |
| 6 | Every rendering and option rendering within the game's per-locale character budget | D-M4-17 |
| 7 | Each rendering cleared against the safety class **independently per locale** | D-M4-16 |
| 8 | No rendering reached `reviewed` from `machine_draft` without a human | D-M4-18 |

**Gate 5 is prompt parity expressed as a join rather than a promise.** It is evaluated at **round
construction**, not at render time (TDD B20).

### 5.1 The English-first allowance

Per **D-M4-19**, a source with no reviewed fr-CA rendering is **servable to English-only sessions
and not to mixed or French ones.**

This is what keeps the workstream from blocking: the catalogue can grow and be played against in
English while the French queue trails. It also makes **Quebec readiness a measurable count** —
"how many sources have reviewed fr-CA renderings" — rather than a judgement call.

---

## 6. Interim mechanism, before the M10 authoring tool

D-M4-20 places the authoring tool in M10 ops scope, on the correct reasoning that the
relationships exceed a spreadsheet once per-locale review states and relevance exist. But the
catalogue is being authored from today.

**Interim approach:** structured source-controlled files, one per source record, carrying the
locale-independent fields, the option slots, the relevance tags, the safety class and the
renderings with their individual statuses and reviewer attribution — shaped to load directly into
the TDD B20 tables once M5 migrations exist.

| Accepted cost | Mitigation |
|---|---|
| No enforcement of the budget or status rules at authoring time | A validation script run on every change; it is the gate, and a failing source cannot be counted |
| Review state tracked in files rather than a tool | Reviewer and timestamp recorded per rendering; the fields mirror the schema exactly |
| Migration effort when the tool arrives | Fields mirror the schema, so it is a load, not a transformation |

**This does not pull M10 forward**, and it does not change D-M4-20. If the interim mechanism
proves inadequate before M10 — the likely trigger is fr-CA review state across several hundred
sources — that is a change request, not a quiet re-scope.

---

## 7. Cadence and reporting

Reported at each milestone gate from M5 onward, as a count and not a narrative:

| Metric | Why it is the right metric |
|---|---|
| Sources `approved` by game and intensity | The target measure |
| Sources with reviewed en-CA/en-US renderings | English servability |
| Sources with reviewed fr-CA renderings | **Quebec readiness, as a count** |
| Sources rejected at the budget gate | Early signal that concepts are not surviving French compression |
| Sources awaiting fr-CA review | The bottleneck's queue depth — the leading indicator |
| Relevance coverage per chemistry dimension | Whether D-M4-12's scoring rules will have evidence to score |

**The queue-depth metric is the one that predicts trouble.** English authoring outrunning French
review is the expected failure mode, and it is visible weeks before it becomes a release problem.

---

## 7.1 Inter-reviewer agreement — W-01

**Required at the M5 gate.** Counting reviewed prompts measures throughput, not judgement. Three
of the decisions this workstream makes are judgement calls that are invisible when wrong:
**intensity assignment, safety classification and chemistry-dimension relevance.**

**The metric:** a sampled share of sources is reviewed **independently by two reviewers who cannot
see each other's answers**, and agreement is reported per decision type.

| Decision | What disagreement means | Reported as |
|---|---|---|
| **Intensity level** | The level ladder is not being applied consistently, so a user's comfort ceiling does not mean what they think it means | Agreement rate, plus the distribution of disagreement by one level versus more |
| **Safety classification** | The class that caps intensity and interacts with jurisdiction ceilings is unreliable. **The most consequential of the three** | Agreement rate, plus every disagreement listed for adjudication |
| **Chemistry-dimension relevance** | Scoring inputs are noisy, and the error is invisible at the surface because a wrong tag produces a confidently wrong result | Agreement rate per dimension |

**How it is run:**

- A **minimum 10% sample** of each authoring tranche, drawn at random, independently
  double-reviewed. The first Would You Rather tranche is sampled more heavily (**~25%**), because
  that is where the rubric is still being calibrated.
- **Disagreements are adjudicated, and the adjudication updates the rubric** — the point is to fix
  the instrument, not to score the reviewers.
- **fr-CA renderings are sampled separately**, because register judgement is a different skill from
  concept judgement and agreement may differ sharply between them.
- Reported at every milestone gate alongside the counts in §7.

**A low agreement rate is a stop signal, not a statistic.** If two competent reviewers disagree on
safety classification at a material rate, the classification rubric is underspecified, and
authoring at volume on an underspecified rubric produces a catalogue that must be re-reviewed.
**Fixing the rubric is cheaper than re-reviewing the catalogue**, and this metric is the only way
to see the problem before the volume exists.

---

## 8. Completion criteria

This workstream is not "done" at a milestone. **Readiness is coverage and quality, never a
count** (W-02).

| Threshold | Definition | Needed by |
|---|---|---|
| **T1 — engine-testable** | One game with enough approved, English-servable sources to play several complete sessions without repetition | **M7 start** |
| **T2 — chemistry-authorable** | Roughly half the target authored with relevance tags, across all five dimensions | **Before D-M4-12 scoring rules can be written** |
| **T3 — launch-ready** | **Required coverage met per §8.1**; English complete; fr-CA complete for every jurisdiction entering the first wave that requires French | **M11 beta entry** |

**T3 is per-jurisdiction, not global.** A first wave without Quebec needs no fr-CA completion; a
first wave with Quebec does. That sequencing is an M11 decision and should be made with the §7
fr-CA count in hand, not before it.

### 8.1 Catalogue readiness, defined by coverage and quality

Readiness is met when **all** of these hold. None of them is a count of the whole catalogue.

| # | Criterion | Why this and not a total |
|---|---|---|
| 1 | **Per-game, per-intensity coverage:** every servable game/level combination has enough approved sources to sustain a full session without repetition, and enough surplus that two sessions do not repeat each other | Repetition is what a user actually experiences. A large catalogue with a thin `flirty` tier fails the user who reaches `flirty` |
| 2 | **Dimension coverage:** every chemistry dimension has enough high-relevance sources, in enough games, that a realistic session can produce a displayable result | Without this the fail-safe renders `unavailable` correctly and the feature still does not work |
| 3 | **Quality:** inter-reviewer agreement (§7.1) at an acceptable level on intensity, safety and relevance, with the rubric stable | A catalogue built on an unstable rubric needs re-reviewing |
| 4 | **Locale completeness for the launch wave:** every jurisdiction entering the first wave has every required locale reviewed at the current source version | This is the servability join (§5), per jurisdiction |
| 5 | **Safety:** every rendering independently cleared against its source's class; zero `machine_draft` promotions | Non-negotiable |
| 6 | **No budget failures:** zero `reviewed` renderings over budget | D-M4-17 |

### 8.2 The minimum catalogue size is set from the first tranche, not now

**Deliberately not frozen.** The first Would You Rather tranche is the calibration instrument, and
it measures three rates that no estimate can supply:

| Rate | What it tells us |
|---|---|
| **Rejection rate** — concepts that do not survive authoring, review or safety classification | How many concepts must be drafted per approved source |
| **Localization attrition** — concepts that survive English and fail the **28-character fr-CA** budget or the register review | The real cost of parity, and the figure most likely to surprise |
| **Throughput** — reviewed sources per writer-week, and reviewed renderings per reviewer-week | Whether the schedule assumption of 12–20 per writer-week holds |

**The minimum is proposed once those three are measured**, together with the coverage arithmetic
from §8.1 — which is the honest order: coverage requirements times observed attrition gives a
number, rather than a number being asserted and coverage hoped for.

**Consequence for the schedule:** the reforecast's 6–10 week figure for English authoring rests on
the unmeasured 12–20 per writer-week assumption. **The first tranche either confirms it or
replaces it**, and that is the single most valuable output of the opening weeks of this
workstream.

---

## 9. Risks

| # | Risk | Severity | Handling |
|---|---|---|---|
| 1 | **fr-CA review throughput** — a single-threaded human gate by design | **High** | Secure the reviewer early; track queue depth from week one; Quebec's wave position is the lever |
| 2 | Concepts failing the 28-character fr-CA budget after being written in English | Medium | WYR authored first, per D-M4-02. This risk is precisely what that ordering exists to surface early |
| 3 | Relevance tags applied carelessly, corrupting chemistry scoring invisibly | **High** | Human-decided, never AI-assigned. A wrong tag produces a confidently wrong result, which is the failure mode CR-011 exists to prevent |
| 4 | Pressure to mass-generate as M7 approaches | **High** | Prohibited outright. If coverage cannot be met, the response is a scope CR or a later wave — **not automated approval**. A count target would feed this pressure, which is why there is none (W-02) |
| 8 | Reviewers drifting apart on intensity, safety or relevance without anyone noticing | **High** | §7.1 inter-reviewer agreement on independently reviewed samples. Invisible without measurement |
| 5 | Safety drift between locales | Medium | Classified once on the source; every rendering cleared independently (D-M4-16) |
| 6 | Interim mechanism outgrown before M10 | Medium | §6. A CR, not a silent change |
| 7 | Repetition within a game making sessions feel thin | Medium | Per-game counts set by what the renderer sustains, not by an even split (§3.1) |

**Risk 4 is the one that needs stating as a standing rule rather than a mitigation.** The schedule
pressure will be real, and the shortcut will look reasonable at the time.

---

## 10. Governance

- Follows `M4/M4-Prompt-Catalogue-Model.md` (FDD D1 / TDD B20). **Deviation requires a CR.**
- Bound by **CLAUDE.md rule 39**: prompt authoring is never automated end to end.
- Bound by **D-M4-02, -14, -15, -16, -17, -18, -19, -20**.
- **W-01** (inter-reviewer agreement on independently reviewed samples) and **W-02** (readiness by
  coverage and quality; no count KPI; minimum set from the first tranche) were decided at the **M5
  architecture gate, 2026-10-15**.
- **Does not block M5.** If it ever does, the dependency is wrong — raise it.
- **No prompt reaches `reviewed` without a named human reviewer**, and no source reaches
  `approved` without a named approver.
