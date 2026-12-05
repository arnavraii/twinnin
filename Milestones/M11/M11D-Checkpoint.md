# M11-D — Localization: fr-CA review and bilingual QA — **PASS / FROZEN (2026-11-19)**

**Status:** IN PROGRESS — first checkpoint, returned for decisions. **M11-D cannot close** until a
**named fr-CA reviewer** has reviewed every in-scope item (product owner, 2026-11-19).
M11-F is PASS / FROZEN and was not touched. M11-B, C, E, G not started.

## 1. The honest starting position

**No fr-CA string in Twinnin has been reviewed by a human.** Every French string was drafted by Claude
(rules 9 and 39 permit AI-assisted drafting; neither permits shipping it unreviewed), and the
professional Québécois reviewer approved under M0 D-f has not been engaged. Two kinds of record
**look like review and are not**:

* **Database rows with `status = 'reviewed'`** whose `reviewed_by` is a label, not a person —
  `authored-pending-fr-review` (18 notification-template fields) and `m7-*` fixture labels (496
  prompt and option renderings). They carry that status because servability requires it on DEV. They
  are **not** counted as review anywhere in M11-D, and they are not edited (the DEV game and
  notification paths depend on them); the ledger below is the only record of review.
* **Comments saying "pending human review"** in the admin tool and the arb files — accurate, but not
  trackable.

## 2. What was built

**One inventory of every user-facing French string** — `tests/l10n/fr_review.py inventory` writes
`Implementation/l10n/fr-review/inventory.json` and **`workbook.csv`** (UTF-8, opens in Excel): id,
surface, status, the developer's context note, English, current French draft, character counts and
expansion, flags, and empty columns for the reviewer (`reviewer_id`, `decision` approve | edit | author,
`fr_reviewed`, `reviewer_note`). Items with no English are not translation items (content-free
notification bodies, the deliberately empty `distanceUnknown`).

**The ledger** — `l10n/fr-review/ledger.json`: registered reviewers (name, role, who appointed them,
when) and one entry per reviewed item holding a SHA-256 of the **English and French together**. A review
is of the pair: change either side afterwards and the entry is **STALE**. Claude never adds a reviewer
or an entry on its own; entries come from the reviewer's returned workbook. It is **empty today**.

**Two gates.**
* `tests/ci/fr_review.sh` (new CI job `fr-review`): fails on a stale entry, an entry naming an
  unregistered reviewer, a reviewer with no name or appointment, or an entry for an item that no longer
  exists. It does **not** fail on the backlog — the backlog is the work. `tests/l10n/fr_review_test.py`
  8 checks, each refusal paired with the positive control (a registered reviewer and a matching pair DO
  count). App and admin strings are re-read live; database content comes from the snapshot.
* `fr_review.py exit-gate` — **the M11-D exit criterion**: every in-scope item reviewed, at least one
  named reviewer. **Today: NOT MET — 1,587 items, 0 reviewers.**

## 3. The inventory (DEV, 2026-11-19)

| Surface | Items | No French yet (to AUTHOR) | Drafted, unreviewed | Reviewed |
|---|---:|---:|---:|---:|
| App strings (`app_*.arb`) | 626 | 150 | 476 | 0 |
| Admin operations tool (`admin/i18n.js`) | 215 | 0 | 215 | 0 |
| Notification templates (title/body) | 14 | 0 | 14 | 0 |
| Safety: check-in messages + resource names | 10 | 3 (`911`, two `988` names) | 7 | 0 |
| Interest tags | 84 | **84** | 0 | 0 |
| Jurisdiction names (two policy tables) | 128 | 0 | 128 | 0 |
| Game prompts + options (**all M7 DEV fixtures**) | 510 | 0 | 510 | 0 |
| **Total** | **1,587** | **237** | **1,350** | **0** |

Includes the five new Play-invitation keys (M11-F, as the verdict asked). **Game titles are not
translatable items** — no approved fr-CA game names exist and none are invented (verdict, 2026-11-19).
Safety-resource rows stay `cited_unverified`: the reviewer checks the **language**, never the facts.

## 4. Bilingual layout QA — built, run, one defect fixed

`test/screens_golden_test.dart` gained a **QA mode** (off by default; the approved goldens are untouched):
`--dart-define=TWINNIN_QA_LOCALE=fr_CA --dart-define=TWINNIN_QA_TEXT_SCALE=2.0` renders **every screen in
the suite** (103 cases, day/dark) in that locale and at least that text size. A layout overflow fails
the run; every paragraph that hits its line limit is printed as `TRUNCATED`; frames land in
`test/goldens/qa/<locale>-<scale>/` — the in-context screens the reviewer reads strings in.

| Run | Overflow failures | Truncated texts |
|---|---|---|
| fr-CA 100% | 0 | 1 string (`connectionsPlayToUnlock` — "Jouez pour commencer à discuter", CN-01) |
| fr-CA 200% | **3 → 0 after the fix** | that string + a fixture bio |
| en-CA 200% (control) | **3 → 0 after the fix** | the English of that string + the same bio |

**Defect fixed:** CN-01 Connections' matched row had a **fixed** 72 pt height; at 200% text it overflowed by
28 px **in English and French alike** — an accessibility defect the French run exposed. 72 pt is now a
minimum and the row grows. **Three approved goldens changed** (CN-01 day, dark, fr-CA) — each had captured
a **72 pt-tall stretched "Play" pill**, the exact thing the code's own comment forbids; they now show the
intended pill. **For the reviewer:** `connectionsPlayToUnlock` is flagged `truncates_at_100pct` — a shorter
wording or a two-line row is a review decision, not changed here.

**Not covered yet:** screens outside the golden suite, and a French device pass on the emulator (the
device journeys assert English labels; that pass runs on REVIEWED strings, after the review).

## 5. Verification

Flutter **604** passing, analyze = the 2 known infos · golden suite 103/103 (three goldens re-approved as
above) · QA matrix fr-CA and en-CA at 100% and 200%: 0 overflows · `fr_review_test` 8/8 ·
`harness_integrity` 18/18 (it caught the new CI script before it was wired into `verify.yml`).

## 6. What M11-D needs that engineering cannot supply

1. **A named fr-CA reviewer** (the professional Québécois reviewer of M0 D-f) — registered in the ledger
   with who appointed them and when. Blocks the review itself and D's exit.
2. **French-capable moderation and support coverage** (M11 scope check, D) — staffing; unassigned.
3. **The beta prompt catalogue** — the prompt-catalogue workstream's output. The 510 game items today are
   M7 test fixtures, not that catalogue.

## 7. Decisions needed

1. **Reviewer:** who is the named fr-CA reviewer, and who appoints them?
2. **The 237 strings with no French at all** (150 app, 84 interest tags, 3 resource names): (a) the
   reviewer **authors** them from scratch, or (b) Claude **pre-drafts** them, marked unreviewed, for the
   reviewer to approve or edit (rule 39 permits AI-assisted drafting; nothing ships unreviewed either way).
   Recommendation **(b)** — the reviewer's time is the bottleneck, and every draft still passes the ledger.
3. **Game prompts:** exclude the 510 M7 fixture items from D's exit gate and review the **beta catalogue**
   once it exists? Recommendation: yes — reviewing test fixtures spends the reviewer on text no beta user
   will see.

## 8. Second round — the CHANGES applied (2026-11-19)

**Verdict on §7: CHANGES** — 1 the product owner appoints a named human fr-CA reviewer (**Claude never
invents or registers one**) · 2 pre-draft the 237 · 3 exclude the 510 M7 fixture prompts from the exit gate.

**Label-based "reviewed" is never review.** Unchanged and now explicit in `CLAUDE.md`: the DB `reviewed`
statuses (`authored-pending-fr-review`, `m7-*`) count for nothing; only the ledger counts.

**The 237 pre-drafts — UNREVIEWED, and structurally unable to ship.** `l10n/fr-review/drafts.json` holds
150 app strings, 84 interest tags and 3 safety-resource names. They are read **only into the workbook**
(new columns `fr_draft_UNREVIEWED` and `draft_note`) — **never** into `app_fr.arb`, the admin tool or the
database (verified: 0 drafts in `app_fr.arb`). The CI gate now also fails if (a) a draft's placeholders
differ from the English, or (b) **a draft's exact text appears in the product without a current ledger
review**. Drafting notes flag what only a human should decide: the two branded lines (rule 75 — tone, not
translation; "Twinnin" untranslated), "Two-Spirit" (Indigenous term), the inclusive-writing convention
(`sûr·e`, `nommé·e`), Québec usage vs OQLF form for three interest tags, and that the `9-8-8` French name
was drafted from memory and NOT checked (the row stays `cited_unverified`; the reviewer checks language,
Trust & Safety checks facts). Game names stay English. `fr_review_test` **15/15** (each refusal with its
positive control, incl. the plural-branch case a first version got wrong).

**Exit gate scope.** The 510 `dev_fixture_catalogue` items stay in the inventory and the workbook and are
printed as excluded on every exit-gate run — never silently dropped. The real beta catalogue is a later
review item when it exists. **Exit gate today: NOT MET — 1,077 in-scope items unreviewed, 0 named
reviewers.**

**"Jouez pour commencer à discuter"** stays flagged `truncates_at_100pct` for the reviewer; not shortened.

**Final-QA coverage list.** 21 of 42 screen classes have no golden case: `ChemistryCardsStage`,
`ConnectionScreen`, `ConnectionsTab`, `DateProposeScreen`, `GameStage`, `GuessMeStage`, `HelpComposeScreen`,
`HelpScreen`, `HelpThreadScreen`, `InterestsScreen`, `JurisdictionScreen`, `LocationScreen`, `PhotosScreen`,
`PlayTab`, `ProfileScreen`, `RedGreenFlagStage`, `ReportScreen`, `RestrictionAppealScreen`,
`RestrictionScreen`, `WhoIsMoreLikelyStage`, `WouldYouRatherStage`. Most hold the 150 strings that had no
French, so a layout pass on them means something only once reviewed text is applied. They join the QA mode
in the final M11-D pass, followed by the French emulator pass on reviewed wording only.

**Remaining order to close M11-D:** reviewer appointed and registered (product owner) → review in
`workbook.csv` → apply approved/edited text and record the ledger → `exit-gate` → resolve every rejected,
stale or missing item → bilingual QA including the 21 screens → French emulator pass → checkpoint.

## 9. Implementation checkpoint — product-owner editorial approval imported (2026-11-19)

**Decision (product owner, final):** proceed with the approved French and editorial corrections; no further
linguistic reviewer; `vous` as the consumer voice; keep the meaning, game-metaphor and terminology fixes;
record it as **product-owner editorial approval, not independent linguistic certification**; keep the
specialist checks separate and open.

**Storage verified, not assumed:**

| Category | Destination | How |
|---|---|---|
| App strings | `app/lib/l10n/app_fr.arb` (gen-l10n) | file |
| Admin | `admin/i18n.js` `fr` | file (no value changed; headers updated) |
| Notifications | `app.notification_templates` fr-CA | migration **0088** |
| Check-in / trusted contact | `app.checkin_message_templates` | 0088 |
| Interest tags | `app.interest_tags.label_fr` | 0088 |
| Jurisdiction names | `policy.jurisdictions` / `policy.jurisdiction_names` | no change (approved as is) |
| Safety-resource names | `policy.safety_resources` — **append-only** | 0088: new **version 2** rows |
| Game prompts | `app.prompt_renderings` | **not imported** — all are M7 DEV fixtures |

**Imported** (`tests/l10n/fr_import.py`, by stable `key_or_id`): 1,076 of 1,077 items approved; **263
values changed** (app 167 = 150 new + 17 edited; interest tags 84; notification fields 7; check-in 3;
safety names 2). **Ten corrections** applied under the decision, each in the import tool with its reason:
five `tu`→`vous`; `gameStillThinking` meaning (it is about the OTHER player); `wimlA11yPlaced` (weight, not
a token); "lien" not "connexion/en contact" (two); "rendez-vous" across the trusted-contact family (two).
Apostrophes normalised to the house style. **Ledger:** 1,076 entries under the role
`product-owner-editorial` (kind `product_owner_editorial`; no individual named or qualification claimed);
the 9 fr-CA notification templates now say `reviewed_by = product-owner-editorial` instead of the old label.

**BLOCKED (not imported):** `safety-resource:ca-988:1` — 0073 left its French null because the official
name was not confirmed from the source; the operator's site served a bot-verification page to the check on
2026-11-19 (never bypassed). It stays null (the English name renders) until confirmed from the source.

**Specialist checks OPEN** (recorded in the ledger, printed on every exit-gate run, never marked done):
Indigenous terminology (`identityTwoSpirit`) · privacy/legal consent (6 trusted-contact / check-in texts) ·
official source verification (4 safety resources; all stay `cited_unverified`).

**Found by the French emulator pass — and NOT fixed by import:** the Play tab renders **21 hard-coded
English sentences** (`play_tab.dart`, `play_controller.dart`) that were never in the catalogue, so never in
the sheet and invisible to catalogue-based checks. They are not moved into the catalogue without approved
French (that would ship unapproved text or break the ratchet). Drafts for approval:
`l10n/fr-review/Twinnin-frCA-play-tab-approval.xlsx`. An app-wide hard-coded-copy CI guard was attempted
and **not shipped** — the scanner missed these very strings, and a guard that misses its target is false
comfort; it is a follow-up.

**Also fixed (accessibility, both languages):**
* **SF-09 / every blocking interstitial** overflowed by 975 px at 200% text — routes unreachable. The
  shared `BlockingInterstitial` now scrolls when it must and is laid out exactly as before when it fits
  (all goldens unchanged).
* **Interest chips** overflowed at 200%: the label now wraps in its chip (radius 26 per D-M3-13).
* **CN-01** "Jouez pour commencer à discuter" was cut off at 100%: the line is no longer clamped (the
  approved wording was not shortened).
* **Jurisdiction picker** showed English place names in French: `Place` now carries the approved
  `display_name_fr`, pinned to the policy table by `test/jurisdiction_names_test.dart`; the "not open in
  {place}" sentence localises too.

**Gates tightened, none weakened:** `locale_completeness_test` ceiling **150 → 0**;
`renderer_copy_test` corrected (rule 58, documented in the file) to accept a key only if pending **or**
translated **with a ledger approval** — stricter than "present".

**Validation**

| # | Check | Result |
|---|---|---|
| 1–2 | 1,077 ids accounted for; no duplicate / missing / extra | **PASS** |
| 3 | Placeholders (ICU-aware; select branches handled) | **PASS** — 0 mismatches |
| 4 | Correct destination per category | **PASS** (table above) |
| 5 | No untranslated shipping strings in the approved scope | **PASS** for the catalogue (fr gap 0); **FAIL outside it** — 21 Play-tab literals (blocker) |
| 6 | gen-l10n + build | **PASS** — Flutter 648 tests, analyze = 2 known infos; debug APK built and run on the emulator |
| 7 | DB integrity | **PASS** — 0088 applied to DEV; 84/84 tags; 9/9 templates; append-only respected; `cited_unverified` unchanged |
| 8 | Notification + admin rendering | **PASS** — all 9 classes rendered for a fr-CA recipient (rolled back); admin 215/215 keys, none empty |
| 9 | French layout / a11y / truncation | **PASS** after the fixes — 103 golden cases + 20 further screens/stages at 100% and 200%, fr-CA and en-CA control: 0 overflow, no approved copy truncated; emulator pass 5 screens, 0 leaks by catalogue |

**Exit gate:** NOT MET — one item, the blocked `ca-988` name. Plus the Play-tab blocker above.
**Observations (approved text, unchanged):** "Nouveau message de Alice" (elision before a vowel is not
possible in a `{name}` template); `date.confirmed` mixes "rendez-vous" and "sortie"; DEV has no age policy
in force for `CA-QC`, so the French device pass used `CA-ON` accounts.

## 10. Final checkpoint — the Play tab (2026-11-19) — CHANGES (closed by §11)

**Decision (product owner):** the 21 Play-tab strings approved as PRODUCT-OWNER EDITORIAL decisions —
17 as proposed, 4 with the owner's wording (`playIntro` "…avec qui vous avez fait un match…",
`playSessionWith` "{game} avec {name}", `playWaitingReady` "En attente que {name} soit disponible pour
jouer", `playNotAvailable` kept generic). The Canadian 9-8-8 official French name stays a SEPARATE
verification item; no name is substituted to make M11-D pass.

**Built.** The 21 strings moved out of literals into the catalogue (`app_en.arb` verbatim with context;
`app_fr.arb` approved), placeholders preserved. `PlayController` no longer builds English sentences: it
emits a typed `PlayNotice` (kind + the other player's name) and the Play tab renders it in the reader's
language (`playNoticeText`). Game titles stay English through the shared `gameName()` — no approved fr-CA
game names exist and none were invented. Ledger: 21 entries, `product_owner_editorial` (1,097 in all).

**Found while moving them — NOT translated:** three more refusal notices were literals in
`play_controller.dart` and were not among the 21 (the earlier scan's filter excluded `=> 'Text'` lines):
"You already have a game going with them." · "This game cannot continue." · "Your card is already down."
No approved French exists, so they remain English, named in `playNoticeText` and pinned by
`test/play_copy_test.dart`, which fails if any OTHER user-facing literal appears in the Play files (game
titles allow-listed as a decision) and whose list may only shrink.

**Validation**

| Check | Result |
|---|---|
| Localization generation | **PASS** — gen-l10n clean; fr untranslated **0**; ratchet 0 holds |
| Play-tab rendering | **PASS** — `play_copy_test` 5/5: French lobby, English positive control, in-progress row ("Would You Rather avec Gabrielle"), notices typed and rendered in French |
| 100% / 200% text | **PASS** — Play tab + 19 other screens/stages (fr-CA, en-CA control) and the 103 golden cases: 0 overflow, 0 truncated approved copy |
| Accessibility | **PASS** — the a11y labels are the catalogue strings; device pass reads them on the tree |
| Zero hard-coded Play-tab English | **PASS for the 21**; **3 remaining** (above), pending approval |
| Emulator, French, final build | **PASS** — 5 screens, 0 catalogue leaks; Play tab fully French (capture `hosted-evidence/m11d-device-fr/02-jouer.png`); one earlier attempt failed to build/launch (collision with a concurrent test run), rerun passed |
| Suites | Flutter **653** · analyze 2 known infos · Deno 81 · CI gates harness_integrity, logging_rule, migration_lint, flags_never_decide, fr_review PASS |

**M11-D exit gate: NOT MET** — exactly one item: `safety-resource:ca-988:1` (official French name; the
recorded source is `https://988.ca/`, checked 2026-11-18; row `cited_unverified`). Plus the three
pending notices. Specialist checks stay open (Indigenous terminology 1 · privacy/legal consent 6 · official
source verification 4). Nothing else in M11-D is outstanding.

## 11. Close — M11-D engineering PASS / FROZEN (2026-11-19)

**Verdict on §10: CHANGES, then close.** The three remaining Play notices approved verbatim as
product-owner editorial decisions; M11-D approved to close conditionally, with the Canadian 9-8-8
source verification carried as a **mandatory M11-C pre-beta gate**.

**Built.** `playAlreadyInProgress` "Vous avez déjà une partie en cours avec cette personne." ·
`playSessionNotPermitted` "Cette partie ne peut pas continuer." · `playAnswerLocked` "Vous avez déjà déposé
votre carte." — English verbatim, in the catalogue, rendered through `playNoticeText`; the Play files now
hold **no** user-facing literal (the game titles excepted by decision). `test/play_copy_test.dart`'s pending
list is **empty**, and its positive control now checks that the scanner does see the title literals.
Ledger: **1,100** entries, all `product_owner_editorial`.

**Carried forward, never marked done.** The exit gate gained an explicit CARRIED FORWARD record: an item
may be carried only if it is also BLOCKED, names its destination gate and the decision; it is printed on
every run and never counted as reviewed. One item: `safety-resource:ca-988:1` → **M11-C mandatory
pre-beta gate**. The DEV row is unchanged — `name_fr` NULL, `cited_unverified`; the English fallback is
never represented as verified French.

**Validation (final):** gen-l10n clean, fr gap **0** (ratchet 0) · Flutter **653** passing · analyze 2 known
infos · `play_copy_test` 5/5 (all ten notice kinds render in French) · layout QA fr-CA and en-CA at 100% and
200% (Play tab + 19 screens/stages) and the 103 golden cases at 200%: 0 overflow, 0 truncated copy ·
CI harness_integrity, logging_rule, migration_lint, flags_never_decide, fr_review PASS ·
**exit gate: MET — with 1 item CARRIED FORWARD, not reviewed.**

**M11-D: PASS / FROZEN.** What it rests on, stated once: **product-owner editorial approval, not
independent linguistic certification.** Carried forward as mandatory gates (never weakened, never marked
done by implication):
* **M11-C pre-beta:** the Canadian 9-8-8 official French name, and source verification of every crisis
  resource (all `cited_unverified`).
* **Before the relevant public jurisdictions are enabled:** Indigenous terminology (`identityTwoSpirit`),
  privacy/legal review of the six trusted-contact / check-in texts.
* Also carried: French-capable moderation and support staffing; the beta prompt catalogue's fr-CA review
  when it exists; an app-wide hard-coded-copy CI guard (the Play files have theirs).
