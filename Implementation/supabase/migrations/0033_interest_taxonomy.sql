-- 0033_interest_taxonomy.sql
--
-- The approved interest taxonomy, seeded. `M1-Interest-Taxonomy.md`: 84 tags in
-- eight categories, APPROVED AND FROZEN AT M1. The table has existed since 0004 and
-- has been EMPTY ever since, which is why no profile could carry an interest and why
-- the picker could not be built.
--
-- The codes, categories, English labels and category order are taken verbatim from the
-- M1 document. Nothing here is invented: a tag that is not in that document is not in
-- this migration, and the taxonomy is not extended by the act of seeding it.
--
-- THE FRENCH LABELS ARE NOT HERE, AND THAT IS THE POINT.
--
-- M1 §5 requires a reviewed fr-CA label for all 84 before any jurisdiction requiring
-- French reaches `public`, and names three groups that need a QUEBECOIS reviewer rather
-- than a general translator — Quebec usage replaces anglicisms France accepts, winter
-- vocabulary is regional, and several compounds will not fit a chip and must then be
-- renamed IN BOTH LANGUAGES rather than clipped.
--
-- Rule 9 forbids shipping machine translation. So `label_fr` is made NULLABLE and left
-- NULL, which states the truth: the French label does not exist yet. The alternative —
-- copying the English string into `label_fr` — would be a lie the schema could not
-- distinguish from a real translation, and the picker would show English to a French
-- user while the database claimed it was French.
--
-- `app.interest_taxonomy_fr_gap` counts what is missing, so the gap is visible rather
-- than remembered, and the release gate for a French-requiring jurisdiction can read it.

begin;

-- Not destructive DDL: no column or table is removed. A NULL here is new information
-- the schema could not previously hold.
alter table app.interest_tags alter column label_fr drop not null;

comment on column app.interest_tags.label_fr is
  'The reviewed fr-CA label, or NULL where one does not exist yet. NEVER the English
   string copied across: a machine or placeholder translation is forbidden (rule 9), and
   a copied label would be indistinguishable from a reviewed one. A French-requiring
   jurisdiction may not reach `public` while any active tag has NULL here (M1 §5, M0 C9).';

insert into app.interest_tags (code, category, label_en, label_fr, sort_order, active)
values
  ('live_music', 'Going out', 'Live music', null, 1, true),
  ('bars_pubs', 'Going out', 'Bars and pubs', null, 2, true),
  ('cocktails', 'Going out', 'Cocktails', null, 3, true),
  ('craft_beer', 'Going out', 'Craft beer', null, 4, true),
  ('wine', 'Going out', 'Wine', null, 5, true),
  ('coffee_shops', 'Going out', 'Coffee shops', null, 6, true),
  ('restaurants', 'Going out', 'Eating out', null, 7, true),
  ('brunch', 'Going out', 'Brunch', null, 8, true),
  ('night_markets', 'Going out', 'Night markets', null, 9, true),
  ('comedy', 'Going out', 'Comedy shows', null, 10, true),
  ('dancing', 'Going out', 'Dancing', null, 11, true),
  ('karaoke', 'Going out', 'Karaoke', null, 12, true),
  ('hiking', 'Outdoors', 'Hiking', null, 1, true),
  ('camping', 'Outdoors', 'Camping', null, 2, true),
  ('cycling', 'Outdoors', 'Cycling', null, 3, true),
  ('running', 'Outdoors', 'Running', null, 4, true),
  ('skiing_snowboarding', 'Outdoors', 'Skiing and snowboarding', null, 5, true),
  ('skating', 'Outdoors', 'Skating', null, 6, true),
  ('water_sports', 'Outdoors', 'Water sports', null, 7, true),
  ('fishing', 'Outdoors', 'Fishing', null, 8, true),
  ('climbing', 'Outdoors', 'Climbing', null, 9, true),
  ('gardening', 'Outdoors', 'Gardening', null, 10, true),
  ('beach', 'Outdoors', 'Beaches and lakes', null, 11, true),
  ('cooking', 'Staying in', 'Cooking', null, 1, true),
  ('baking', 'Staying in', 'Baking', null, 2, true),
  ('board_games', 'Staying in', 'Board games', null, 3, true),
  ('video_games', 'Staying in', 'Video games', null, 4, true),
  ('puzzles', 'Staying in', 'Puzzles and crosswords', null, 5, true),
  ('reading', 'Staying in', 'Reading', null, 6, true),
  ('movies', 'Staying in', 'Movies', null, 7, true),
  ('tv_series', 'Staying in', 'TV series', null, 8, true),
  ('podcasts', 'Staying in', 'Podcasts', null, 9, true),
  ('diy', 'Staying in', 'DIY and making', null, 10, true),
  ('photography', 'Creative', 'Photography', null, 1, true),
  ('drawing_painting', 'Creative', 'Drawing and painting', null, 2, true),
  ('writing', 'Creative', 'Writing', null, 3, true),
  ('music_making', 'Creative', 'Playing music', null, 4, true),
  ('singing', 'Creative', 'Singing', null, 5, true),
  ('dance_classes', 'Creative', 'Dance classes', null, 6, true),
  ('theatre', 'Creative', 'Theatre', null, 7, true),
  ('film_making', 'Creative', 'Film making', null, 8, true),
  ('crafts', 'Creative', 'Crafts', null, 9, true),
  ('design', 'Creative', 'Design', null, 10, true),
  ('gym', 'Active', 'Gym', null, 1, true),
  ('yoga', 'Active', 'Yoga', null, 2, true),
  ('pilates', 'Active', 'Pilates', null, 3, true),
  ('martial_arts', 'Active', 'Martial arts', null, 4, true),
  ('team_sports', 'Active', 'Team sports', null, 5, true),
  ('racquet_sports', 'Active', 'Racquet sports', null, 6, true),
  ('golf', 'Active', 'Golf', null, 7, true),
  ('bouldering', 'Active', 'Bouldering', null, 8, true),
  ('swimming', 'Active', 'Swimming', null, 9, true),
  ('walking', 'Active', 'Long walks', null, 10, true),
  ('museums', 'Culture and ideas', 'Museums', null, 1, true),
  ('galleries', 'Culture and ideas', 'Galleries', null, 2, true),
  ('history', 'Culture and ideas', 'History', null, 3, true),
  ('science', 'Culture and ideas', 'Science', null, 4, true),
  ('languages', 'Culture and ideas', 'Languages', null, 5, true),
  ('architecture', 'Culture and ideas', 'Architecture', null, 6, true),
  ('astronomy', 'Culture and ideas', 'Astronomy', null, 7, true),
  ('true_crime', 'Culture and ideas', 'True crime', null, 8, true),
  ('documentaries', 'Culture and ideas', 'Documentaries', null, 9, true),
  ('trivia', 'Culture and ideas', 'Trivia and quizzes', null, 10, true),
  ('road_trips', 'Travel and food', 'Road trips', null, 1, true),
  ('city_breaks', 'Travel and food', 'City breaks', null, 2, true),
  ('backpacking', 'Travel and food', 'Backpacking', null, 3, true),
  ('national_parks', 'Travel and food', 'National parks', null, 4, true),
  ('food_markets', 'Travel and food', 'Food markets', null, 5, true),
  ('street_food', 'Travel and food', 'Street food', null, 6, true),
  ('baking_shows', 'Travel and food', 'Baking and food shows', null, 7, true),
  ('vegetarian_cooking', 'Travel and food', 'Vegetarian cooking', null, 8, true),
  ('bbq', 'Travel and food', 'Barbecue', null, 9, true),
  ('wine_regions', 'Travel and food', 'Wine regions', null, 10, true),
  ('dogs', 'People and pets', 'Dogs', null, 1, true),
  ('cats', 'People and pets', 'Cats', null, 2, true),
  ('horses', 'People and pets', 'Horses', null, 3, true),
  ('volunteering', 'People and pets', 'Volunteering', null, 4, true),
  ('community_events', 'People and pets', 'Community events', null, 5, true),
  ('festivals', 'People and pets', 'Festivals', null, 6, true),
  ('house_parties', 'People and pets', 'House parties', null, 7, true),
  ('game_nights', 'People and pets', 'Game nights', null, 8, true),
  ('big_groups', 'People and pets', 'Big groups', null, 9, true),
  ('one_on_one', 'People and pets', 'One-on-one time', null, 10, true),
  ('family_time', 'People and pets', 'Family time', null, 11, true)
on conflict (code) do update
  set category   = excluded.category,
      label_en   = excluded.label_en,
      sort_order = excluded.sort_order,
      active     = true;

-- The gap, countable. A number nobody has to remember.
create or replace view app.interest_taxonomy_fr_gap as
  select count(*) filter (where label_fr is null) as unreviewed,
         count(*)                                  as total
    from app.interest_tags
   where active;

comment on view app.interest_taxonomy_fr_gap is
  'How many active interest tags still have no reviewed fr-CA label. Read by the
   release gate for any jurisdiction whose required locales include fr-CA: M1 §5 and
   M0 C9 both require all of them before public release. Non-zero is not a defect today — it
   is unfinished authoring, and it is reported rather than hidden.';

commit;
