-- guessme_prompts.sql — Guess Me DEV fixtures for the production-renderer checkpoint.
--
-- THESE ARE FIXTURES, NOT CATALOGUE. They exist so that the Guess Me renderer can be
-- driven by the real hosted two-user lifecycle, in both roles, at more than one
-- intensity level and in more than one locale. They are labelled `m7-guessme-fixture`
-- in `approved_by` and `reviewed_by`, which is what marks them as synthetic:
--
--   * Rule 39 is not bent. Nothing here has been through the authoring pipeline in
--     `Milestones/WORKSTREAM-Prompt-Catalogue.md`; the `approved` and `reviewed`
--     statuses below are what the servability join requires in order to exercise the
--     engine at all, and they say nothing about editorial or fr-CA review.
--   * A fixture must never become production-servable through its fixture status
--     alone (product owner, WIML approval, 2026-11-01). Production has no catalogue
--     seeded from this file, and the marker is how a later import refuses these rows.
--   * The fr-CA text is fixture text for the mixed-locale and fr-CA evidence items. It
--     has had no human translation review and is not a rendering anybody approved.
--
-- WHAT IS DIFFERENT FROM `wiml_prompts.sql`, and why it matters:
--
--   Guess Me's options are ACTUAL TEXT. Migration 0030's exception — a game whose
--   options are participants carries no option labels — does NOT apply here
--   (`app.game_char_budgets.option_budget` is 32 for guess_me, not null). So every
--   slot carries a reviewed option rendering in every locale below, and
--   `app.servable_prompt_sources()` refuses the source for any session whose
--   participants need a locale that is missing one. No fallback (M7 G3, parity).
--
--   The prompt is written ROLE-NEUTRALLY. Both participants are served the same source
--   at the same version; which of them is the subject is `game_rounds.subject_user_id`,
--   assigned by the server (0031), and the renderer states the role around the prompt.
--   A prompt that said "you" would be true for one reader and false for the other.
--
--   The option keys are ordinary stable keys. There is no "correct" slot: the truth of
--   a Guess Me round is the SUBJECT'S OWN ANSWER, which is why
--   `prompt_option_slots.is_correct_for` was removed (0032) rather than populated.
--
-- One source deliberately carries labels near the 32-character option budget, so that
-- the 180% text capture has something long to hold.
--
-- No dimension relevance is tagged: relevance is an authoring decision per prompt
-- (rule 77) and a fixture is not the place to invent one. Every dimension therefore
-- has no evidence from these rows, which is the absent-row state, not a zero.
--
-- Idempotent: re-running replaces the fixture set and nothing else. Sources already
-- served in a round are retired rather than deleted (rule 35).

begin;

update app.prompt_sources
   set status = 'retired'
 where approved_by = 'm7-guessme-fixture'
   and status = 'approved';

do $$
declare
  v_id uuid;
  r record;
  l text;
begin
  for r in
    select * from (values
      ('icebreaker', 'Mornings or late nights?',
                     'Les matins ou les fins de soirée?',
                     'Mornings', 'Les matins', 'Late nights', 'Les fins de soirée'),
      ('icebreaker', 'Sweet or savoury?',
                     'Sucré ou salé?',
                     'Sweet', 'Sucré', 'Savoury', 'Salé'),
      ('icebreaker', 'Window seat or aisle?',
                     'Côté hublot ou côté allée?',
                     'Window seat', 'Côté hublot', 'Aisle', 'Côté allée'),
      ('icebreaker', 'Plan the trip or wing it?',
                     'Planifier le voyage ou improviser?',
                     'Plan it', 'Tout planifier', 'Wing it', 'Improviser'),
      ('icebreaker', 'Dogs or cats?',
                     'Chiens ou chats?',
                     'Dogs', 'Les chiens', 'Cats', 'Les chats'),
      ('icebreaker', 'A call or a text?',
                     'Un appel ou un texto?',
                     'A call', 'Un appel', 'A text', 'Un texto'),
      ('icebreaker', 'After a long week, what recharges?',
                     'Après une longue semaine, qu''est-ce qui recharge?',
                     'A quiet night in, just the two', 'Une soirée tranquille à deux',
                     'A big night out with everyone', 'Une grosse sortie entre amis'),
      ('romantic',   'A first date: dinner or a long walk?',
                     'Un premier rendez-vous : souper ou longue marche?',
                     'Dinner', 'Un souper', 'A long walk', 'Une longue marche'),
      ('romantic',   'Say it out loud or show it?',
                     'Le dire ou le montrer?',
                     'Say it', 'Le dire', 'Show it', 'Le montrer'),
      ('flirty',     'Make the first move or wait for it?',
                     'Faire le premier pas ou l''attendre?',
                     'Make it', 'Le faire', 'Wait for it', 'L''attendre'),
      ('flirty',     'A slow dance or a stolen glance?',
                     'Un slow ou un regard volé?',
                     'A slow dance', 'Un slow', 'A stolen glance', 'Un regard volé')
    ) as t(level, en, fr, a_en, a_fr, b_en, b_fr)
  loop
    insert into app.prompt_sources
      (game_type, intensity_level, option_structure, safety_class, status,
       approved_at, approved_by)
    values
      ('guess_me', r.level::app.intensity_level, 'binary',
       case when r.level in ('flirty', 'chemistry') then 'suggestive' else 'general'
       end::app.prompt_safety_class,
       'approved', now(), 'm7-guessme-fixture')
    returning id into v_id;

    insert into app.prompt_option_slots (source_id, slot_index, option_key) values
      (v_id, 0, 'a'),
      (v_id, 1, 'b');

    foreach l in array array['en-CA', 'en-US', 'fr-CA'] loop
      insert into app.prompt_renderings
        (source_id, source_version, locale, prompt_text, status, reviewed_by, reviewed_at)
      values
        (v_id, 1, l, case when l = 'fr-CA' then r.fr else r.en end,
         'reviewed', 'm7-guessme-fixture', now());

      insert into app.prompt_option_renderings
        (source_id, source_version, slot_index, locale, label, status,
         reviewed_by, reviewed_at)
      values
        (v_id, 1, 0, l, case when l = 'fr-CA' then r.a_fr else r.a_en end,
         'reviewed', 'm7-guessme-fixture', now()),
        (v_id, 1, 1, l, case when l = 'fr-CA' then r.b_fr else r.b_en end,
         'reviewed', 'm7-guessme-fixture', now());
    end loop;
  end loop;
end;
$$;

commit;
