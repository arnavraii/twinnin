# M1 — Localization Requirements Affecting Layout

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.1 | For M1 final approval | 2026-10-15 | Product / Design / Engineering |

M1 scope item **10**. Governed by M0 v1.0 §8 and FDD v2.1 A2.

Scope note: this document covers **what localization does to layout**, which is M1's concern.
Translation process, vendor and quality bar are M0 §8.5. Type scale and component sizing are M2.

---

## 1. The constraint

Three locales ship: **en-CA, en-US, fr-CA** (M0 §8.1). fr-CA is Canadian/Québécois French, not
fr-FR.

French runs roughly **15–25% longer than English** for equivalent copy, and the expansion is not
uniform — short strings expand worst. A 6-character English button label can become 14
characters in French, a >100% expansion on exactly the component with the least room.

**The governing rule for M1 and M2: every layout is designed against the longest supported
variant, never the English one.** A layout that works in English and is "checked" in French is
built backwards.

---

## 2. Expansion risk by component

Ordered by risk. The top four are where truncation will actually happen.

| Rank | Component | Risk | Requirement |
|---|---|---|---|
| 1 | **Tab bar labels** | Severe — fixed width, four items, no wrap | Labels must fit the longest locale at the smallest supported width, or the tab bar uses icons with labels that are allowed to shrink one step. Never truncate a tab label with an ellipsis |
| 2 | **Buttons and CTAs** | Severe — short strings expand worst | No fixed-width buttons. Minimum height accommodates two lines. Paired buttons (accept/decline, like/pass) must not become asymmetric |
| 3 | **Text inside game art** | Severe — composed into illustration | §4 |
| 4 | **Chips and pills** | High — interests, intent, intensity, filters | Wrap to multiple rows; never horizontally scroll a chip set as the only affordance; never truncate a taxonomy label |
| 5 | Headers and nav titles | High | Allow two lines or a smaller step; no ellipsis on a screen title |
| 6 | Intensity level names | High | Five names (Icebreaker → Spicy) appear in sheets, lobby and result surfaces. Must fit the narrowest container in both locales |
| 7 | Empty-state copy | Medium | Already long; verify no container is height-constrained |
| 8 | Form labels and helper text | Medium | Especially PB-07's matching-category explanation and ON-14's consent text |
| 9 | Toasts and snackbars | Medium | Two-line minimum; never truncate a safety or error message |
| 10 | Notification copy | Medium | OS-truncated; front-load meaning in both locales |
| 11 | Timers and counters | Low | Numerals are stable; surrounding words are not |

---

## 3. Layout rules

1. **No fixed-width text containers.** Width is content-derived with a max, never a fixed value.
2. **No ellipsis on an action, a title, a taxonomy label, a safety message or an error.** Ellipsis
   is permitted only for user-generated content previews, where meaning loss is acceptable.
3. **Two-line minimum** for buttons, list rows and toasts.
4. **Touch targets are fixed, labels are fluid.** A longer label never shrinks a target below the
   platform minimum.
5. **Vertical rhythm absorbs expansion.** Layouts scroll rather than compress; nothing is
   vertically centred in a way that breaks when its neighbour grows a line.
6. **Paired actions stay symmetric.** Accept/decline and like/pass must remain visually equal in
   both locales — asymmetry here would bias a consent decision.
7. **Test at the hard case:** smallest supported width × largest dynamic type × fr-CA. If it
   works there, it works.

---

## 4. Game surfaces — the hardest case

FDD 5.7 requires a distinct renderer per game, with prompt text sitting inside composed scene art
rather than in neutral containers. This makes game surfaces the worst expansion case in the
product, and it lands in M4 where the cost is already doubled by bilingual authoring (M0 §12.3).

| Requirement | Why |
|---|---|
| **Text is never baked into image assets.** All prompt and option text is a live text layer | A baked asset needs re-rendering per locale, multiplying M4's art cost by the locale count |
| Each game defines a **text safe area** that holds the longest supported string | The composition must be designed around the text region, not the other way round |
| Prompts have a **character budget per game**, enforced at authoring time in both languages | A French translation exceeding the budget is caught at authoring, not at render |
| Budgets are set from the **French** length, not the English | §1 |
| Reveal and score choreography must tolerate a two-line prompt where English is one line | Motion timed to a one-line layout breaks visibly |

**Flows to M4 as a hard constraint:** a prompt whose French translation exceeds the game's
character budget is not shippable — the prompt is rewritten, not the layout. This pairs with the
prompt-parity rule (FDD A2.1): both players answer the same prompt version, so a prompt is only
servable when every required locale has a reviewed translation at that version.

---

## 5. Locale-sensitive formats

| Element | Rule |
|---|---|
| Dates | Locale-formatted. en-CA and fr-CA differ from en-US in ordering; never hand-format |
| Times | 12-hour en-US; 24-hour common in fr-CA. Locale default, user-overridable |
| **Date and time in plans** | Rendered in **each user's own locale and timezone** (FDD A5, A7). The two users may see different strings for the same instant — correct, and the design must not assume a shared rendering |
| Currency | **Venue's** local currency for venue prices, no conversion (FDD A5). Subscription in store currency, CAD or USD |
| Distance | Kilometres both countries; miles as a user preference for en-US |
| Names | No assumption of given/family ordering; display name is a single field |
| Numerals | Locale-formatted separators — fr-CA differs from en |

---

## 6. Locale selection and switching

- Defaults from device settings; user-overridable at **AC-07** (M0 §8.1).
- **Switching must not require reinstall or logout** (FDD A2) — a full in-session re-render.
- Where a jurisdiction legally requires a locale, that locale must be **available and complete**
  regardless of what the individual user selects. User choice does not relieve the obligation.
- Mixed-locale pairs are normal: two users in one session may read different languages. No
  surface may assume a shared language — including in-game chat, where users write to each other
  in whatever language they choose and the product never translates it (M0 §3.3).

---

## 7. What this means for M2 and M3

| Milestone | Obligation |
|---|---|
| M2 | Type scale, button and chip specs sized for fr-CA at the smallest supported width. Tab-label strategy resolved. Two-line minimums baked into components, not applied per screen |
| M3 | Every core screen delivered with a **French variant reviewed as a design**, not spot-checked as a string swap (M0 §8.4) |
| M4 | Text safe areas and per-game character budgets defined before prompt authoring begins |

---

## 8. Status

M1 deliverable 6. No M2 work, no scaffolding, no application code, no infrastructure. No
translation vendor has been approached.
