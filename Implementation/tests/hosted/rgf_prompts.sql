-- rgf_prompts.sql — DEV FIXTURE scenarios for Red / Green Flag.
--
-- **These are fixtures, not catalogue content.** `approved_by` and `reviewed_by`
-- are `m7-rgf-fixture`, exactly as the Would You Rather, Chemistry Cards, Who Is
-- More Likely and Guess Me fixtures are labelled. Nothing here is a contribution
-- to the real catalogue, and fixture status must never make a prompt
-- production-servable.
--
-- **Rule 39 is not bent by this file.** Prompt authoring is never automated
-- end-to-end and human review is mandatory before `reviewed` status. The real
-- catalogue for this game is the parallel workstream's.
--
-- **THE SCENARIOS DESCRIBE NOBODY IN THE ROOM** (M7 G2 decision 2). Each one is
-- a general relationship situation, written in the third person about an
-- unnamed someone. The game asks "is this a red flag or a green flag to you?"
-- — never "is the person you are playing with a red flag?" A scenario that
-- could be read as describing the current counterparty is a defect in the
-- prompt, not a matter of taste: the second reading turns the game into
-- interpersonal rating of a live participant.
--
-- **There are no option labels here, and that is the design.** The stored
-- answer is the key, `red_flag` or `green_flag`, and keys are what scoring
-- compares (rule 10). `red_green_flag` carries a null `option_budget` — the
-- schema's existing statement that this game's options are stable objects
-- rather than per-prompt strings — so the two slots carry keys and nothing
-- else. The words a player reads come from the renderer's localization bundle.

begin;

do $$
declare
  v_id uuid;
  r record;
begin
  for r in
    select * from (values
      ('They text to say they are running ten minutes late, every time, without being asked.',
       'Ils écrivent pour dire qu''ils auront dix minutes de retard, chaque fois, sans qu''on le demande.',
       'icebreaker'),
      ('They take three days to reply but expect an answer from you within the hour.',
       'Ils mettent trois jours à répondre mais attendent une réponse de vous dans l''heure.',
       'icebreaker'),
      ('They remember something you mentioned once, weeks later, and bring it up gently.',
       'Ils se souviennent d''un détail mentionné une fois, des semaines plus tard, et en reparlent doucement.',
       'icebreaker'),
      ('They talk about every past partner as though each one was the problem.',
       'Ils parlent de chaque ancien partenaire comme si c''était toujours l''autre le problème.',
       'icebreaker'),
      ('They say they need a quiet weekend to themselves and do not apologise for it.',
       'Ils disent avoir besoin d''un week-end tranquille seuls, sans s''en excuser.',
       'icebreaker'),
      ('They order for you at dinner without asking what you want.',
       'Ils commandent à votre place au restaurant sans demander ce que vous voulez.',
       'icebreaker'),
      ('They check in with their friends about a plan before confirming it with you.',
       'Ils consultent leurs amis sur un plan avant de vous le confirmer.',
       'icebreaker'),
      ('They name the thing that upset them instead of going quiet for a day.',
       'Ils nomment ce qui les a contrariés au lieu de se taire pendant une journée.',
       'romantic'),
      ('They want to see you every evening and seem hurt when you have other plans.',
       'Ils veulent vous voir tous les soirs et semblent blessés quand vous avez d''autres plans.',
       'romantic'),
      ('They ask what you are comfortable with before the evening rather than during it.',
       'Ils demandent ce avec quoi vous êtes à l''aise avant la soirée plutôt que pendant.',
       'flirty'),
      ('They tease about something you already said you were sensitive about.',
       'Ils plaisantent sur un sujet dont vous avez déjà dit qu''il était sensible.',
       'flirty')
    ) as t(en, fr, level)
  loop
    insert into app.prompt_sources
      (game_type, intensity_level, option_structure, safety_class,
       status, approved_at, approved_by)
    values ('red_green_flag', r.level::app.intensity_level, 'scenario_flag',
            case when r.level in ('flirty','chemistry') then 'suggestive'
                 else 'general' end::app.prompt_safety_class,
            'approved', now(), 'm7-rgf-fixture')
    returning id into v_id;

    -- TWO SLOTS, always the same two. The flags are stable game objects: slot
    -- order is the only difference between them and the renderer does not use
    -- it — it matches on the key.
    insert into app.prompt_option_slots (source_id, slot_index, option_key)
    values (v_id, 0, 'red_flag'), (v_id, 1, 'green_flag');

    insert into app.prompt_renderings
      (source_id, source_version, locale, prompt_text, status,
       reviewed_by, reviewed_at)
    values
      (v_id, 1, 'en-CA', r.en, 'reviewed', 'm7-rgf-fixture', now()),
      (v_id, 1, 'en-US', r.en, 'reviewed', 'm7-rgf-fixture', now()),
      (v_id, 1, 'fr-CA', r.fr, 'reviewed', 'm7-rgf-fixture', now());

    -- NO OPTION RENDERINGS, deliberately. See the header: a null
    -- `option_budget` is the schema's statement that this game has no option
    -- strings, and `enforce_rendering_budget()` refuses one for that reason.
  end loop;
end;
$$;

commit;
