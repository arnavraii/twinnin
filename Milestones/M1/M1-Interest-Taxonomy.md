# M1 — Controlled Interest Taxonomy

| Version | Status | Date | Audience |
|---|---|---|---|
| 1.0 | For M1 final approval | 2026-10-15 | Product / Design / Engineering |

M1 content deliverable. Satisfies M0 v1.0 §10.6: a controlled, non-user-extensible taxonomy of
roughly 60–100 tags in about eight categories. Populates `interests` and `user_interests`
(TDD §5) and screen PB-12.

**84 tags across 8 categories.** Slugs are the stable identifiers; display labels are
translatable content and never used as keys.

---

## 1. Rules

| # | Rule | Source |
|---|---|---|
| 1 | **Controlled.** No user-created tags in MVP | M0 §10.6 |
| 2 | Slug is immutable; the display label is a translation row | TDD B3 |
| 3 | Every tag ships with a reviewed **fr-CA** label before any jurisdiction requiring French reaches `public` | M0 C9 |
| 4 | A tag may be **retired** but never deleted — retiring hides it from the picker and leaves existing `user_interests` intact | TDD §5 `interests.status` |
| 5 | Tags are a **discovery signal, not an eligibility filter.** A zero-overlap pair is still eligible | M0 §7.6 density |
| 6 | No tag encodes a protected characteristic, health condition, political position, religion or sexual practice | §4 |
| 7 | Selection bounds: **minimum 3, maximum 10** | §3 |

---

## 2. The taxonomy

### 2.1 Going out (12)

`live_music` Live music · `bars_pubs` Bars and pubs · `cocktails` Cocktails ·
`craft_beer` Craft beer · `wine` Wine · `coffee_shops` Coffee shops ·
`restaurants` Eating out · `brunch` Brunch · `night_markets` Night markets ·
`comedy` Comedy shows · `dancing` Dancing · `karaoke` Karaoke

### 2.2 Outdoors (11)

`hiking` Hiking · `camping` Camping · `cycling` Cycling · `running` Running ·
`skiing_snowboarding` Skiing and snowboarding · `skating` Skating ·
`water_sports` Water sports · `fishing` Fishing · `climbing` Climbing ·
`gardening` Gardening · `beach` Beaches and lakes

### 2.3 Staying in (10)

`cooking` Cooking · `baking` Baking · `board_games` Board games ·
`video_games` Video games · `puzzles` Puzzles and crosswords · `reading` Reading ·
`movies` Movies · `tv_series` TV series · `podcasts` Podcasts · `diy` DIY and making

### 2.4 Creative (10)

`photography` Photography · `drawing_painting` Drawing and painting ·
`writing` Writing · `music_making` Playing music · `singing` Singing ·
`dance_classes` Dance classes · `theatre` Theatre · `film_making` Film making ·
`crafts` Crafts · `design` Design

### 2.5 Active (10)

`gym` Gym · `yoga` Yoga · `pilates` Pilates · `martial_arts` Martial arts ·
`team_sports` Team sports · `racquet_sports` Racquet sports · `golf` Golf ·
`bouldering` Bouldering · `swimming` Swimming · `walking` Long walks

### 2.6 Culture and ideas (10)

`museums` Museums · `galleries` Galleries · `history` History · `science` Science ·
`languages` Languages · `architecture` Architecture · `astronomy` Astronomy ·
`true_crime` True crime · `documentaries` Documentaries · `trivia` Trivia and quizzes

### 2.7 Travel and food (10)

`road_trips` Road trips · `city_breaks` City breaks · `backpacking` Backpacking ·
`national_parks` National parks · `food_markets` Food markets ·
`street_food` Street food · `baking_shows` Baking and food shows ·
`vegetarian_cooking` Vegetarian cooking · `bbq` Barbecue · `wine_regions` Wine regions

### 2.8 People and pets (11)

`dogs` Dogs · `cats` Cats · `horses` Horses · `volunteering` Volunteering ·
`community_events` Community events · `festivals` Festivals ·
`house_parties` House parties · `game_nights` Game nights ·
`big_groups` Big groups · `one_on_one` One-on-one time ·
`family_time` Family time

**Total: 84 tags.**

| Category | Tags |
|---|---|
| Going out | 12 |
| Outdoors | 11 |
| Staying in | 10 |
| Creative | 10 |
| Active | 10 |
| Culture and ideas | 10 |
| Travel and food | 10 |
| People and pets | 11 |
| **Total** | **84** |

---

## 3. Selection rules

| Rule | Value | Why |
|---|---|---|
| Minimum | **3** | Fewer than three gives Discover and the chemistry signal nothing to read |
| Maximum | **10** | Beyond ten, selection stops discriminating and the profile card cannot show them |
| Display order on a profile | User-chosen order, first 5 on the card | The user decides what represents them |
| Picker order | Category order above; alphabetical within category **in the active locale** | Alphabetical order differs between English and French — sort at render, never store a fixed order |

---

## 4. Exclusions, and why

Deliberately absent. Each would be a liability or a false signal in a dating product.

| Excluded | Reason |
|---|---|
| Religion, faith practice | Protected characteristic. Belongs in prompts if a user volunteers it, not in a filterable tag |
| Politics, activism causes | Same, plus it invites targeted harassment |
| Smoking, vaping, cannabis, drinking frequency | Lifestyle disclosures with legal variation across 60+ jurisdictions; several are age-gated differently again |
| Diet as identity (keto, carnivore) | Shades into health data |
| Mental health, neurodivergence, disability, body type | Health or protected data. Would be sensitive data under several US state regimes (M0 C7) |
| Income, job title, education level | Invites filtering on socio-economic status |
| Children, wanting children | A real dating signal, but it belongs with relationship intent, not interests, and needs its own designed treatment. **Flagged for M2/M3** |
| Astrology signs | Tempting and popular, but a birth-date derivative — deriving it from the DOB we collect for age assurance is a purpose-creep problem. **Open: see §6** |
| Kink, fetish, sexual practice | Outside the M0 §4.2 content boundary |

---

## 5. Localization

Per M0 §8 and rule 3, all 84 labels need reviewed fr-CA translations before Quebec reaches
`public`. Three groups need a Québécois reviewer rather than a general translator, because the
standard French term is not the term used in Quebec:

| Group | Issue |
|---|---|
| `brunch`, `cocktails`, `road_trips`, `bbq`, `podcasts` | Anglicisms accepted in France are often replaced in Quebec. Quebec usage governs |
| `skiing_snowboarding`, `skating`, `national_parks`, `beach` | Winter and outdoor vocabulary is regionally specific, and these matter in this market |
| `team_sports`, `racquet_sports`, `street_food`, `food_markets` | Compound terms expand badly; several will exceed the chip width at the smallest supported size |

The last group is a **layout** risk, not only a translation one: a chip label cannot be
truncated (M1-Localization-Layout §3 rule 2), so a tag whose French label will not fit must be
**renamed in both languages** rather than clipped. That is a reason to settle the taxonomy now
rather than at M3, and these 84 tags are well within the paid-sample scope approved under M0 sign-off decision D-f.

---

## 6. Open item

**Astrology.** It is one of the highest-engagement tags in this category of product, and leaving
it out is a real product cost. The objection is specific rather than squeamish: we collect date
of birth solely for age assurance, so deriving a star sign from it uses that data for a second,
unrelated purpose — which is exactly the kind of purpose creep the privacy regimes in M0 C5–C7
are built to catch. It would need either its own separate opt-in collection, or a documented
lawful basis for the secondary use.

Recommendation: **leave it out of MVP** and revisit at M13 with a dedicated opt-in, rather than
quietly reusing the assurance DOB. Decision needed only if you want it in MVP.

---

## 7. Status

M1 deliverable 10. Satisfies M0 §10.6. No M2 work, no application code, no infrastructure.
