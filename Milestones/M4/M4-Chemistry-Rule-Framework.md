# M4 — Chemistry Dimension Rule Framework

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.2 | **APPROVED — frozen with M4** | 2026-10-15 | Product owner / Design / Engineering |

The initial rule framework required by M4: **prompt-to-dimension relevance, minimum evidence
requirements, and presentation bands.** Implements the binding requirement from FDD C1 / TDD B18.

Visual: the `Chemistry` board at **https://claude.ai/artifact/JcFznmS9qmXBhPeSisKzHm**

> **No numerical precision has been invented to make this framework look finished.** Where a rule
> or a threshold is provisional, it says so.

---

## 1. The five dimensions

From FDD 5.10: humour, lifestyle, communication, dating intent, game alignment. Named for users
in plain language.

| Code | User-facing label | What it reads |
|---|---|---|
| `humour` | Humour | Alignment on playful, absurd and self-deprecating choices |
| `communication` | How you talk | Directness, warmth and conflict posture in scenario responses |
| `lifestyle` | Lifestyle | Habits, pace, social energy, how weekends get spent |
| `intent` | What you're looking for | Relationship posture, pace, exclusivity expectations |
| `alignment` | Game alignment | Raw agreement rate across all answered prompts |

`alignment` is the only dimension every game feeds, because it is agreement itself rather than a
subject.

---

## 2. Prompt-to-dimension relevance

**Relevance is a property of the prompt, not the game.** A prompt row carries a relevance weight
per dimension; the table below is the aggregate tendency of each game's catalogue, which is what
makes authoring plannable.

| Dimension | Would You Rather | Red / Green Flag | Guess Me | Chemistry Cards | Who Is More Likely |
|---|---|---|---|---|---|
| Humour | **high** | some | some | none | **high** |
| How you talk | some | **high** | **high** | some | none |
| Lifestyle | none | some | none | **high** | some |
| What you're looking for | none | **high** | none | **high** | none |
| Game alignment | **high** | **high** | **high** | **high** | **high** |

### 2.1 The reading that matters

**Run down the Would You Rather column.** Five rounds of it produce evidence for humour and game
alignment, a little for how you talk, and **nothing at all** for lifestyle or dating intent.

That is precisely why those two dimensions must render unavailable after a five-round WYR
session — and why the first version of the M3 chemistry screen, which showed them as 66 and 62,
was inventing data. The framework makes that outcome structural rather than a matter of
discipline.

### 2.2 Weights

| Weight | Meaning | Counts toward the minimum as |
|---|---|---|
| `high` | The prompt is directly about this dimension | 1.0 |
| `some` | The prompt touches it indirectly | 0.5 |
| `none` | No evidence. The prompt does not appear in this dimension's count at all | 0 |

A `some` prompt contributing 0.5 means two indirect prompts equal one direct one — a deliberately
conservative conversion, because indirect evidence is weaker evidence.

---

## 3. Minimum evidence, and what renders

| Relevant responses | Presentation | Shown as |
|---|---|---|
| 0 | **Unavailable** | "Not enough yet" · "Nothing on this yet" |
| 1 | **Unavailable** | "Not enough yet" — below minimum |
| 2–3 | **Qualitative** | Band only |
| 4–7 | **Qualitative** | Band, with the basis stated ("4 of 5 rounds") |
| 8+ accumulated across sessions | **Numeric permitted** | Only if a documented rule exists for that dimension |

> **All thresholds in this table — evidence minimums and numeric eligibility alike — are
> EXPLICITLY PROVISIONAL pending M11 validation.** They are configuration values with a
> review-due marker tied to closed beta, never compiled into application code, and they are not
> product commitments.

They are deliberately conservative: it is better to say "not enough yet" for a week than to show
a number that turns out to mean nothing.

### 3.1 Session-level result

The same gate applies. A session result renders:

- **Qualitative** where at least two dimensions reached a band — the normal case for one game.
- **Unavailable** where fewer than two did — shown as "Too early to tell", not as a low score.
- **Numeric** only once the pair has accumulated 8+ relevant responses across dimensions *and* a
  **separately documented and validated session rule has been approved**. No such rule exists.

**Settled at M4 review: no session-level numeric chemistry score ships at MVP.** It becomes
available only when a documented, validated rule is approved — and the API returns no numeric
session value before then, so no client can render one.

---

## 4. Presentation bands

Four states, ordered, non-overlapping.

| Band | Label | Indicator |
|---|---|---|
| 3 | **Strong** | 3 filled dots, `accent.gold` |
| 2 | **Some signal** | 2 filled, 1 hairline, `ink.mid` |
| 1 | **Different takes** | 1 filled, 2 hairline, `ink.lo` |
| — | **Not enough yet** | No indicator at all |

**"Different takes" is a neutral band, not a failure**, and it is never coloured as one — no
`state.danger`, no red, no downward glyph.

The label was changed at M4 review, and the reasoning is worth keeping: the earlier wording,
"Little in common here", **contradicted the mismatch philosophy on the one surface that summarises
the mismatches.** A product cannot refuse to punish disagreement in the reveal and then grade it
in the result. Two people can be low on lifestyle and high on humour, and that is information
rather than a bad outcome.

The band → raw-value mapping is **not fixed in this document**, because the scoring rules that
produce raw values are not authored yet. Band boundaries are defined per dimension in
`chemistry_dimension_bands` alongside its rule, and both are versioned.

---

## 5. What exists and what does not

Stated plainly, because the gap is the point.

| Piece | Status |
|---|---|
| Dimension set and user-facing labels | **Defined** (§1) |
| Relevance model and per-game tendencies | **Defined** (§2) |
| Weight conversion (`high` 1.0 / `some` 0.5) | **Defined**, provisional |
| Minimum-evidence thresholds | **Defined**, provisional — validate at M11 |
| Band set, ordering, labels, indicators | **Defined** (§4) |
| Per-dimension scoring rules (answer → raw value) | **NOT authored.** M4 content work |
| Per-dimension band boundaries | **NOT authored.** Depend on the rules |
| Session-level rule | **NOT authored, and not in MVP.** Requires a separately documented and validated rule, approved on its own merits |
| Per-prompt relevance tags for the actual catalogue | **NOT authored.** Tagged as prompts are written |

**Until a dimension has both a documented rule and a minimum, it displays nothing at all.**
Absent rules mean an absent dimension, not a guessed one. That is the intended fail-safe, and it
means the product can ship with two working dimensions and three unavailable ones without
embarrassment.

---

## 6. Implementation gate

From TDD B18, restated as the acceptance condition for M7:

1. `relevant_response_count` is computed from `prompt_dimension_relevance` — **never** from the
   round count.
2. The **server** decides `presentation` as numeric, qualitative or unavailable. The client never
   does.
3. The API returns the presentation mode and the response count alongside any value, so a client
   **cannot** render a number without its basis. In the unavailable state there is no value to
   return.
4. No interpolation, no default, no zero-fill, no carry-forward between dimensions or sessions.
5. Rules and band sets are versioned; a stored result records the rule version that produced it.
6. Changing a rule or minimum does not retroactively alter stored results.

**Test that must pass:** a five-round single-game session returns `unavailable` for every
dimension that game produces no evidence for. That is the regression this whole framework exists
to prevent.

---

## 7. Decisions needed

| # | Decision | Recommendation |
|---|---|---|
| D-M4-07 | The five-dimension set and relevance model | **Yes** |
| D-M4-08 | `high` = 1.0, `some` = 0.5, `none` excluded from the count | Yes, provisional |
| D-M4-09 | Minimum thresholds as in §3, **explicitly provisional** pending M11 | **Applied at review** |
| D-M4-10 | **No session-level numeral at MVP** unless a separately documented and validated rule is approved | **Applied at review** |
| D-M4-11 | **"Different takes"** — a neutral band, never styled as an error | **Applied at review** |
| D-M4-12 | Per-dimension scoring rules authored as M4 content work before M7 implementation | Yes — until then, nothing displays |

---

## 8. Status

M4 deliverable 2 of 6. No M5 work, no production Flutter or application scaffolding, no
production backend, no infrastructure.
