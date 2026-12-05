# M4 — Prompt Catalogue Model

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | **APPROVED — frozen with M4** | 2026-10-15 | Product owner / Design / Engineering |

Required at M4 review: the prompt catalogue is defined as **locale-independent, versioned source
records with localized renderings** — not as independent English and French prompt libraries.

Implemented as **FDD/TDD Amendment D** (v2.4).

---

## 1. The decision, and why it is not merely tidy

Two parallel libraries would be the obvious shortcut and a structural mistake.

| With parallel libraries | With source records plus renderings |
|---|---|
| A prompt has two identities. Scoring must reconcile them | A prompt has **one** identity; locale affects rendering only |
| Prompt parity (FDD A2.1) becomes a reconciliation problem | Parity is a join: does a reviewed rendering exist for every required locale at this version? |
| Relevance tags are duplicated and drift | Relevance is tagged **once**, on the source |
| Safety classification is duplicated and drifts — the dangerous one | Classified **once**, on the source |
| Adding a locale means cloning the catalogue | Adding a locale means adding renderings |
| Two players in different locales may answer *different prompts* | Structurally impossible |

The last row is the one that matters. FDD A2.1 already requires both players to answer the same
prompt version; **parallel libraries make that a convention rather than a guarantee.** With one
source record it is guaranteed by the schema.

And safety drift is a real risk, not a theoretical one: a prompt cleared as `suggestive` in
English whose French rendering lands harder would, under parallel libraries, carry two different
classifications. Here the classification is a property of the *concept*, and each rendering is
checked against it.

---

## 2. The model

### 2.1 Source record — locale-independent

`prompt_sources`

| Field | Notes |
|---|---|
| `id` | Stable, permanent. Answers reference this |
| `version` | Increments on a **meaning-changing** edit; a typo fix does not |
| `game_type` | One of the five |
| `intensity_level` | `icebreaker` · `romantic` · `flirty` · `chemistry` · `spicy` (modelled, unauthored) |
| `option_structure` | `binary` · `ternary` · `scenario_flag` · `avatar_pick` · `open_card` |
| `safety_class` | §3 |
| `status` | `draft` · `in_review` · `approved` · `retired` |
| `superseded_by` | Set when a new version replaces this one |
| `created_at`, `approved_at`, `approved_by` | Audit |

**No text on this record.** That is the point: a source is a concept with a structure, not a
sentence.

### 2.2 Option slots — locale-independent

`prompt_option_slots`

| Field | Notes |
|---|---|
| `source_id`, `slot_index` | Composite key |
| `option_key` | Stable identifier, e.g. `early` / `late`. **Scoring compares option keys, never rendered strings** |
| `is_correct_for` | Null for preference games; used only by Guess Me |

### 2.3 Renderings — one per locale

`prompt_renderings`

| Field | Notes |
|---|---|
| `source_id`, `source_version`, `locale` | Composite key — a rendering belongs to a **specific version** |
| `prompt_text` | The sentence |
| `char_count` | Computed; checked against the game's budget |
| `status` | `draft` · `machine_draft` · `in_review` · `reviewed` |
| `translated_by`, `reviewed_by`, `reviewed_at` | Audit. `machine_draft` **can never reach `reviewed` without a human** |

`prompt_option_renderings` mirrors it: `source_id`, `slot_index`, `locale`, `label`, `char_count`,
`status`.

### 2.4 Relevance — tagged once

`prompt_dimension_relevance` (from TDD B18, now keyed to the source)

| Field | Notes |
|---|---|
| `source_id`, `dimension_code` | Composite key |
| `weight` | `high` = 1.0 · `some` = 0.5. A dimension absent from this table scores **0** for this prompt |

---

## 3. Safety classification

A property of the source, checked against every rendering.

| Class | Meaning | Max intensity |
|---|---|---|
| `general` | No intimacy content | any |
| `suggestive` | Flirtatious, innuendo-bearing, non-graphic | `flirty` |
| `intimacy` | Attraction and intimacy preferences, non-graphic | `chemistry` |
| `reserved` | Would require the Spicy tier | `spicy` — **unauthored, unservable** |

Rules:

1. A source's `safety_class` caps the intensity level it may be assigned to.
2. The **jurisdiction content ceiling** caps it again at serve time, taking the lower of the two
   users' ceilings (FDD A4).
3. **Every rendering is cleared against the class independently.** Register and connotation
   differ: a prompt that is playful in English can read as crude in Québécois French. A rendering
   that lands harder than its class is rewritten, not reclassified.
4. `reserved` sources may exist in the catalogue but can never be served while the Spicy tier has
   no authored content (M0 S4).

---

## 4. Servability — the parity rule, as a query

A source version is servable to a session only when **all** hold:

1. `status` = `approved` and `superseded_by` is null.
2. `safety_class` permits the session's intensity level.
3. Both users' jurisdiction ceilings permit that level.
4. **For every required locale of both participants**, a `reviewed` rendering exists at that
   `source_version`, and a `reviewed` option rendering exists for every option slot.
5. Every rendering's `char_count` is within the game's budget for that locale.

Condition 4 is FDD A2.1 expressed as a join rather than a promise. A stale or missing French
rendering makes the prompt unservable to any session containing a French-locale player — and the
engine checks it at **round construction**, not at render time.

### 4.1 Character budgets

From `M4-Game-Specifications.md`, enforced per locale at authoring time:

| Game | Prompt | Per option |
|---|---|---|
| Would You Rather | 90 | **28** |
| Red / Green Flag | 140 | — |
| Guess Me | 100 | 32 |
| Chemistry Cards | 110 | 36 |
| Who Is More Likely | 100 | — |

**A rendering over budget cannot reach `reviewed`.** Budgets are set from the French length, so
the binding constraint is Would You Rather's 28 French characters per option — author that game
first.

---

## 5. Versioning and lifecycle

| Event | Effect |
|---|---|
| Typographical fix to a rendering | No version change. Rendering stays `reviewed` |
| Meaning-changing edit to a rendering | That rendering returns to `in_review`; the prompt becomes unservable in that locale until re-reviewed |
| Meaning-changing edit to the source concept | **New `source_version`.** All renderings must be re-reviewed at the new version |
| Change to `safety_class` or relevance | New `source_version` — both affect how answers are used |
| Retiring a source | `status` = `retired`. Hidden from serving; **answered history is preserved** |

**Answers reference `source_id` + `source_version`**, so a stored answer remains interpretable
after the catalogue moves on — the same discipline the chemistry rules use.

---

## 6. Authoring workflow

```
concept (EN)  →  source record + option slots + relevance + safety_class   [locale-independent]
                        ↓
              en-CA / en-US renderings  →  in_review  →  reviewed
                        ↓
              fr-CA machine_draft  →  professional translation  →  Québécois review  →  reviewed
                        ↓
              budget check per locale  →  safety clearance per rendering
                        ↓
                        approved + servable
```

**A source with no reviewed fr-CA rendering is servable to English-only sessions and not to
mixed or French ones.** That is deliberate: it lets the catalogue grow without blocking English
play, while making Quebec readiness a measurable count rather than a judgement.

---

## 7. What this costs, honestly

The model is more work than two spreadsheets. Specifically:

- An authoring tool is now required, not optional — the relationships are beyond a spreadsheet
  once relevance and per-locale review states exist. That is M10 ops scope.
- Every prompt needs a relevance decision and a safety decision at authoring time, not later.
- The French path has a hard human gate: `machine_draft` cannot reach `reviewed` without a
  reviewer, so Quebec readiness is bounded by reviewer throughput.

The alternative costs more. Two libraries would be faster for the first fifty prompts and then
produce a reconciliation problem that touches scoring, safety and parity simultaneously.

---

## 8. Decisions needed

| # | Decision | Recommendation |
|---|---|---|
| D-M4-14 | Locale-independent source records with per-locale renderings | **Yes.** Makes prompt parity a schema guarantee rather than a convention |
| D-M4-15 | Scoring compares **option keys**, never rendered strings | **Yes** |
| D-M4-16 | Safety classified once on the source; **every rendering cleared independently** | **Yes.** Register differs between languages; this is where drift would hurt most |
| D-M4-17 | A rendering over the character budget cannot reach `reviewed` | Yes |
| D-M4-18 | `machine_draft` can never reach `reviewed` without a human reviewer | **Yes** |
| D-M4-19 | A source servable in English-only sessions while fr-CA is pending | Yes — lets the catalogue grow without blocking English play |
| D-M4-20 | Authoring tool is M10 ops scope, not a spreadsheet | Yes |

---

## 9. Status

M4 deliverable 4 of 6. No M5 work, no production Flutter or application scaffolding, no
production backend, no infrastructure.
