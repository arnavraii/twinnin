-- 210_participant_pick_servability.sql
-- M7 · G5. A prompt whose answer is a PERSON, and the parity rule that blocked it.
--
-- THE DEFECT 0030 REPAIRED. Two rules that were each right and could not both be met:
-- `enforce_rendering_budget()` refuses an option label for a game with a null
-- `option_budget` — its own comment names Who Is More Likely and Red/Green Flag — while
-- `servable_prompt_sources()` required a reviewed option label for every slot in every
-- locale, unconditionally. **Neither game could ever serve a round.** Nothing noticed,
-- because the catalogue held only the two games that do have option strings.
--
-- Paired throughout (rule 74): every negative here sits beside a positive control
-- proving the same prompt IS servable once the one missing thing is supplied. A suite in
-- which nothing is ever servable would pass just as well with the function deleted.

\set ON_ERROR_STOP on

begin;

-- ---------------------------------------------------------------- §A a participant pick serves
do $$
declare s uuid; n integer;
begin
  insert into app.prompt_sources
    (game_type, intensity_level, option_structure, safety_class, status,
     approved_at, approved_by)
  values ('who_is_more_likely', 'icebreaker', 'avatar_pick', 'general',
          'approved', now(), 'test')
  returning id into s;

  insert into app.prompt_option_slots (source_id, slot_index, option_key)
  values (s, 0, 'self'), (s, 1, 'counterparty');

  insert into app.prompt_renderings
    (source_id, source_version, locale, prompt_text, status, reviewed_by, reviewed_at)
  values (s, 1, 'en-CA', 'Who is more likely to text first?', 'reviewed', 'test', now()),
         (s, 1, 'fr-CA', 'Qui est le plus susceptible d''écrire en premier?',
          'reviewed', 'test', now());

  -- (1) servable with NO option labels at all. This is the assertion the defect failed.
  select count(*) into n
    from app.servable_prompt_sources('who_is_more_likely', 'icebreaker',
                                     array['en-CA', 'fr-CA']) sp
   where sp.source_id = s;
  if n <> 1 then
    raise exception 'a participant-pick prompt with no option labels is not servable (%)', n;
  end if;

  -- (2) the option budget is NULL for this game, and that is the thing the servability
  -- rule now consults. Asserted so a future edit that gives the game a budget cannot
  -- silently change which branch is taken.
  if (select option_budget from app.game_char_budgets
       where game_type = 'who_is_more_likely') is not null then
    raise exception 'who_is_more_likely has acquired an option budget; M4 §3.5 says its answer is a participant, not a string';
  end if;

  -- (3) and an option LABEL is still refused for it, so the two rules now agree.
  begin
    insert into app.prompt_option_renderings
      (source_id, source_version, slot_index, locale, label, status,
       reviewed_by, reviewed_at)
    values (s, 1, 0, 'en-CA', 'You', 'reviewed', 'test', now());
    raise exception 'an option label was accepted for a game with no option budget';
  exception when check_violation then null;
  end;

  raise notice 'PASS: a participant-pick prompt is servable with no option labels, and an option label is still refused for it';
end;
$$;

-- ---------------------------------------------------------------- §B prompt parity is untouched
do $$
declare s uuid; n integer;
begin
  insert into app.prompt_sources
    (game_type, intensity_level, option_structure, safety_class, status,
     approved_at, approved_by)
  values ('who_is_more_likely', 'icebreaker', 'avatar_pick', 'general',
          'approved', now(), 'test')
  returning id into s;
  insert into app.prompt_option_slots (source_id, slot_index, option_key)
  values (s, 0, 'self'), (s, 1, 'counterparty');

  -- en-CA only.
  insert into app.prompt_renderings
    (source_id, source_version, locale, prompt_text, status, reviewed_by, reviewed_at)
  values (s, 1, 'en-CA', 'Who is more likely to be late?', 'reviewed', 'test', now());

  -- (1) a mixed-locale session cannot serve it. Dropping option parity must not have
  -- dropped PROMPT parity — that one is absolute for every game, and it is the whole
  -- reason a round stops rather than serving one player something the other cannot read.
  select count(*) into n
    from app.servable_prompt_sources('who_is_more_likely', 'icebreaker',
                                     array['en-CA', 'fr-CA']) sp
   where sp.source_id = s;
  if n <> 0 then
    raise exception 'a prompt missing its fr-CA rendering was servable to a mixed pair';
  end if;

  -- (2) PAIRED POSITIVE CONTROL: the same prompt, to a pair who both read en-CA.
  select count(*) into n
    from app.servable_prompt_sources('who_is_more_likely', 'icebreaker',
                                     array['en-CA']) sp
   where sp.source_id = s;
  if n <> 1 then
    raise exception 'the positive control failed: the prompt is unservable even to en-CA (%)', n;
  end if;

  -- (3) and once fr-CA exists it serves the mixed pair. A pending rendering BLOCKS a
  -- session that needs it and only that session (D-M4-19).
  insert into app.prompt_renderings
    (source_id, source_version, locale, prompt_text, status, reviewed_by, reviewed_at)
  values (s, 1, 'fr-CA', 'Qui est le plus susceptible d''être en retard?',
          'reviewed', 'test', now());
  select count(*) into n
    from app.servable_prompt_sources('who_is_more_likely', 'icebreaker',
                                     array['en-CA', 'fr-CA']) sp
   where sp.source_id = s;
  if n <> 1 then
    raise exception 'the prompt is still unservable after its fr-CA rendering exists';
  end if;

  raise notice 'PASS: prompt-text parity still binds absolutely — a missing fr-CA rendering blocks the mixed pair, not the en-CA pair, and clears when it exists';
end;
$$;

-- ---------------------------------------------------------------- §C option parity still binds where options are text
do $$
declare s uuid; n integer;
begin
  -- Would You Rather HAS an option budget, so its labels must still be in parity. This
  -- is the assertion that 0030 did not relax the rule, only scope it.
  insert into app.prompt_sources
    (game_type, intensity_level, option_structure, safety_class, status,
     approved_at, approved_by)
  values ('would_you_rather', 'icebreaker', 'binary', 'general',
          'approved', now(), 'test')
  returning id into s;
  insert into app.prompt_option_slots (source_id, slot_index, option_key)
  values (s, 0, 'a'), (s, 1, 'b');
  insert into app.prompt_renderings
    (source_id, source_version, locale, prompt_text, status, reviewed_by, reviewed_at)
  values (s, 1, 'en-CA', 'Mountains or sea?', 'reviewed', 'test', now()),
         (s, 1, 'fr-CA', 'Montagne ou mer?', 'reviewed', 'test', now());

  -- Both locales for slot 0; only en-CA for slot 1. The classic half-translated prompt.
  insert into app.prompt_option_renderings
    (source_id, source_version, slot_index, locale, label, status, reviewed_by, reviewed_at)
  values (s, 1, 0, 'en-CA', 'Mountains', 'reviewed', 'test', now()),
         (s, 1, 0, 'fr-CA', 'Montagne',  'reviewed', 'test', now()),
         (s, 1, 1, 'en-CA', 'Sea',       'reviewed', 'test', now());

  select count(*) into n
    from app.servable_prompt_sources('would_you_rather', 'icebreaker',
                                     array['en-CA', 'fr-CA']) sp
   where sp.source_id = s;
  if n <> 0 then
    raise exception 'a prompt whose second option is untranslated was servable — option parity has been weakened, not scoped';
  end if;

  -- PAIRED POSITIVE CONTROL: supply the missing label and it serves.
  insert into app.prompt_option_renderings
    (source_id, source_version, slot_index, locale, label, status, reviewed_by, reviewed_at)
  values (s, 1, 1, 'fr-CA', 'Mer', 'reviewed', 'test', now());
  select count(*) into n
    from app.servable_prompt_sources('would_you_rather', 'icebreaker',
                                     array['en-CA', 'fr-CA']) sp
   where sp.source_id = s;
  if n <> 1 then
    raise exception 'the positive control failed: the prompt is unservable with every label present (%)', n;
  end if;

  raise notice 'PASS: option-label parity still blocks a half-translated Would You Rather prompt and clears when the label exists';
end;
$$;

-- ---------------------------------------------------------------- §D keys, not names
do $$
declare s uuid; k text[];
begin
  insert into app.prompt_sources
    (game_type, intensity_level, option_structure, safety_class, status,
     approved_at, approved_by)
  values ('who_is_more_likely', 'icebreaker', 'avatar_pick', 'general',
          'approved', now(), 'test')
  returning id into s;
  insert into app.prompt_option_slots (source_id, slot_index, option_key)
  values (s, 0, 'self'), (s, 1, 'counterparty');

  select array_agg(option_key order by slot_index) into k
    from app.prompt_option_slots where source_id = s;
  if k <> array['self', 'counterparty'] then
    raise exception 'the participant-pick keys are not the two agreed semantics: %', k;
  end if;

  -- The catalogue holds no participant reference of any kind. A display name changing
  -- later must not alter what a historical answer meant, and a user id in a catalogue
  -- row would also make editorial content personal data.
  if exists (
    select 1 from information_schema.columns
     where table_schema = 'app'
       and table_name in ('prompt_sources', 'prompt_option_slots',
                          'prompt_renderings', 'prompt_option_renderings')
       and (column_name like '%user%' or column_name like '%participant%'
            or column_name like '%display_name%')
  ) then
    raise exception 'a catalogue table references a participant';
  end if;

  raise notice 'PASS: the two participant keys are stable semantics and the catalogue references no participant';
end;
$$;

rollback;
