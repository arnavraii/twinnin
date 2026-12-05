# M4 — Decision Register

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **ACCEPTED — D-M4-01 to D-M4-20 approved as recorded** | 2026-10-15 | Product owner |

D-M4-01 through D-M4-12, with options, recommendation, rationale, MVP impact, reversibility and
whether each blocks M5. Split across two tables for readability; the row order is identical.

Decisions raised **after** this set — D-M4-13 to D-M4-20, from the polish and prompt-catalogue
work — are in §3.

---

## 1. Decision and options

| # | Decision | Options | Recommendation |
|---|---|---|---|
| **01** | Four-axis test gates shipping, per renderer | 1. Four axes, all must pass · 2. Two axes (composition + gesture) · 3. Reviewer judgement, no formal test | **1 — all four** |
| **02** | Would You Rather's 28-char fr-CA option budget drives catalogue authoring order | 1. Author WYR first against 28 · 2. Author freely, fix overruns later · 3. Raise the budget and shrink the type | **1 — WYR first** |
| **03** | Red/Green Flag signal priority | 1. Shape → glyph → colour · 2. Colour → shape · 3. Colour with a colourblind palette | **1 — shape first** |
| **04** | Chemistry Cards is the only game permitted a card-like form | 1. Cards only, stated explicitly · 2. Allow cards wherever useful · 3. No card form anywhere | **1 — explicit exception** |
| **05** | Mismatch is never expressed as loss, in any renderer | 1. Never — no red, shake, cross, penalty · 2. Neutral visually, but score it down · 3. Mild negative signal for feedback | **1 — never** |
| **06** | Forfeit rule | 1. Only explicit foreground dismissal forfeits · 2. Backgrounding forfeits after a timeout · 3. No forfeit at all | **1** |
| **07** | Five-dimension set and per-prompt relevance model | 1. Five dimensions, relevance per prompt · 2. Five dimensions, relevance per game · 3. Fewer dimensions, simpler model | **1 — per prompt** |
| **08** | Relevance weighting | 1. `high` 1.0, `some` 0.5, absent 0 · 2. Binary relevant / not · 3. Continuous 0–1 per prompt | **1** |
| **09** | Minimum-evidence thresholds as drafted | 1. Adopt as **provisional**, validate at M11 · 2. Adopt as fixed · 3. Defer entirely to M11 | **1 — provisional** |
| **10** | Session-level numeral at MVP | 1. **No numeral** until a documented, validated rule is approved · 2. Ship a numeral from a simple agreement rate · 3. Ship a numeral with a disclaimer | **1 — no numeral** |
| **11** | Low-alignment band treatment | 1. Neutral — "Different takes" · 2. "Little in common here" · 3. Omit the band, show unavailable | **1 — neutral** |
| **12** | Scoring rules authored as M4 content work before M7 | 1. Author in M4; nothing displays until they exist · 2. Author in M7 alongside the engine · 3. Ship with placeholder rules | **1 — M4, fail-safe holds** |

---

## 2. Rationale, impact, reversibility, M5

| # | Rationale | MVP impact | Reversibility | Blocks M5? |
|---|---|---|---|---|
| **01** | Two axes is not enough: WYR and Guess Me already pass composition and gesture while remaining the thinnest pair. Reviewer judgement is what produced "five screens with five headings" elsewhere | None to scope. Raises the bar a renderer must clear in M7 | **Low** — a test, not a build. Can be tightened or relaxed between milestones | No |
| **02** | 28 French characters per option is the hardest constraint in the catalogue. Authoring it last means discovering that a third of the concepts do not fit after writing them | None to scope; reorders content work | **Low** early, **high** once hundreds of prompts exist | No — but it shapes M4 content order |
| **03** | Red/green is the worst pair for the commonest colour-vision deficiencies, and it is the game's name. Shape-first makes it playable in greyscale, which the monochrome test verified | None — both flags already differ by silhouette | **Very low** now, **high** after art production | No |
| **04** | Without an explicit exception, "object" becomes "card" and the no-general-purpose-card rule erodes. Stating it as a single named permission is what keeps it contained | None | **Low** | No |
| **05** | Punishing disagreement teaches strategic answering, which destroys the signal the chemistry result is built on. Option 2 is the subtle version of the same mistake — users learn from the score even if the visuals are neutral | None to scope. Constrains scoring: no penalty term for disagreement | **Low** to change, **high** to recover from — once users learn to answer strategically, the data is contaminated | No |
| **06** | A live session has a person waiting, so an accidental background must not forfeit; but an explicit exit with a stated consequence must. No forfeit at all would let a user strand a partner indefinitely | None — turn-based conversion already covers the drop case | **Low** | No |
| **07** | Relevance is genuinely a property of the prompt: one WYR prompt about weekends carries lifestyle evidence while its neighbours carry none. Per-game relevance would have forced the fabrication the M3 screen was caught doing | Adds a tagging step per prompt in M4 | **Medium** — moving from per-game to per-prompt later means re-tagging the whole catalogue | No |
| **08** | Two indirect prompts equalling one direct one is deliberately conservative. Binary over-counts weak evidence; continuous invites false precision in the input as well as the output | None | **Low** — a configuration value | No |
| **09** | The thresholds are judgement, not measurement, until beta data exists. Fixing them now would dress a guess as a decision | None | **Low** — configuration, reviewed at M11 | No |
| **10** | A two-digit integer from a handful of binary choices is the exact fabrication the requirement exists to prevent. The honest cost is real: the big gold numeral was the most satisfying element on the result screen | **Removes** the session numeral from MVP. Qualitative band instead | **Low** — it can be added once a rule is validated, with no migration | No |
| **11** | "Little in common here" contradicts the mismatch philosophy on the one surface that summarises the mismatches. A product cannot punish disagreement in the reveal and then grade it in the result | None | **Very low** — a label and a token | No |
| **12** | The fail-safe makes this safe to do in the right order: until a dimension has a documented rule and a minimum, it displays nothing. No placeholder rule can leak into production because there is nothing to leak | Adds authoring work to M4 | **Low** | **No** — but **blocks M7**, since the engine has nothing to compute without them |

---

## 3. Decisions raised since, from the M4 review work

| # | Decision | Recommendation | Reversibility | Blocks M5? |
|---|---|---|---|---|
| **13** | Contact shadow beneath a physical card on a lit stage | **Permit** — it is light *occlusion* by an object, not UI elevation. Distinct from the no-drop-shadow rule, which governs UI planes | Low | No |
| **14** | Locale-independent source records with per-locale renderings | **Yes** — makes prompt parity a schema guarantee rather than a convention | **High** after authoring begins | No |
| **15** | Scoring compares option keys, never rendered strings | **Yes** | Low | No |
| **16** | Safety classified once on the source; every rendering cleared independently | **Yes** — register differs between languages, and this is where drift would hurt most | Medium | No |
| **17** | A rendering over its character budget cannot reach `reviewed` | **Yes** | Low | No |
| **18** | `machine_draft` can never reach `reviewed` without a human | **Yes** | Low | No |
| **19** | A source servable in English-only sessions while fr-CA is pending | **Yes** — lets the catalogue grow without blocking English play, and makes Quebec readiness a count | Low | No |
| **20** | Prompt authoring tool is M10 ops scope, not a spreadsheet | **Yes** — the relationships exceed a spreadsheet once relevance and per-locale review states exist | Medium | No |

---

## 4. Summary

| | Count |
|---|---|
| Decisions in this register | **20** (D-M4-01 to D-M4-20) |
| Recommended option 1 in every case | 20 |
| Blocking M5 | **0** |
| Blocking M7 | **1** — D-M4-12, scoring rules. **Retained as an open M7 dependency at M4 approval, explicitly not resolved by M4** |
| High reversibility cost if changed late | **2** — D-M4-02 (budget order), D-M4-14 (catalogue model) |

**Nothing in this register blocks M5.** The two decisions worth settling deliberately rather than
by default are **D-M4-02** and **D-M4-14**, because both become expensive once prompt authoring is
under way — and prompt authoring is the next large piece of work.

---

## 5. Status

M4 deliverable 5 of 6. No M5 work, no production Flutter or application scaffolding, no
production backend, no infrastructure.
