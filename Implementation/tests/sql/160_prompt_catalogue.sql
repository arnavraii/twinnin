-- 160_prompt_catalogue.sql
-- M7. The prompt catalogue's structural guarantees (FDD D1 / TDD B20, rules 10 and 35).
--
-- Every check here is a NEGATIVE that reaches its boundary, paired with a POSITIVE control
-- proving the path is live (rule 74). The pairing matters more than usual in this suite:
-- "an unservable prompt is not served" passes trivially against an empty catalogue, which
-- is exactly the shape of the M5 hosted-verification defect. So the positive control runs
-- FIRST — a fully reviewed prompt is servable — and every negative is then a single
-- deliberate removal from that working state.

\set ON_ERROR_STOP on

begin;

create temporary table fx (k text primary key, v uuid);
create temporary table fxi (k text primary key, v integer);

-- ---------------------------------------------------------------- users in two locales
do $$
declare
  v_ver uuid;
  en uuid := gen_random_uuid();
  fr uuid := gen_random_uuid();
begin
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-ON', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v_ver;
  insert into policy.age_content (version_id, age_floor, content_ceiling)
  values (v_ver, 18, 'chemistry');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v_ver, 'credit_reference', 'permitted');

  insert into auth.users (id) values (en), (fr);
  insert into app.users (id, jurisdiction_code, locale)
  values (en, 'CA-ON', 'en-CA'), (fr, 'CA-ON', 'fr-CA');

  insert into fx (k, v) values ('en_user', en), ('fr_user', fr);
end;
$$;

-- ---------------------------------------------------------------- a complete prompt
-- One Would You Rather source, binary, approved, with both option slots and REVIEWED
-- renderings in en-CA and fr-CA. This is the working state every negative departs from.
do $$
declare s uuid;
begin
  insert into app.prompt_sources
    (game_type, intensity_level, option_structure, safety_class, status, approved_at, approved_by)
  values
    ('would_you_rather', 'icebreaker', 'binary', 'general', 'approved', now(), 'test-reviewer')
  returning id into s;

  insert into app.prompt_option_slots (source_id, slot_index, option_key)
  values (s, 0, 'early'), (s, 1, 'late');

  insert into app.prompt_renderings
    (source_id, source_version, locale, prompt_text, status, reviewed_by, reviewed_at)
  values
    (s, 1, 'en-CA', 'Early riser or night owl?', 'reviewed', 'test-reviewer', now()),
    (s, 1, 'fr-CA', 'Lève-tôt ou couche-tard?',  'reviewed', 'test-reviewer', now());

  insert into app.prompt_option_renderings
    (source_id, source_version, slot_index, locale, label, status, reviewed_by, reviewed_at)
  values
    (s, 1, 0, 'en-CA', 'Early riser',  'reviewed', 'test-reviewer', now()),
    (s, 1, 1, 'en-CA', 'Night owl',    'reviewed', 'test-reviewer', now()),
    (s, 1, 0, 'fr-CA', 'Lève-tôt',     'reviewed', 'test-reviewer', now()),
    (s, 1, 1, 'fr-CA', 'Couche-tard',  'reviewed', 'test-reviewer', now());

  insert into app.prompt_dimension_relevance (source_id, dimension_code, weight)
  values (s, 'humour', 'high'), (s, 'alignment', 'high'), (s, 'communication', 'some');

  insert into fx (k, v) values ('wyr', s);
end;
$$;

-- ================================================================ POSITIVE CONTROL
do $$
declare
  n integer;
  en uuid := (select v from fx where k = 'en_user');
  fr uuid := (select v from fx where k = 'fr_user');
  locs text[];
begin
  locs := app.session_required_locales(en, fr);
  if locs is distinct from array['en-CA', 'fr-CA'] then
    raise exception 'a mixed-locale pair required %, expected en-CA and fr-CA', locs;
  end if;

  select count(*) into n
    from app.servable_prompt_sources('would_you_rather', 'icebreaker', locs);
  if n <> 1 then
    raise exception
      'POSITIVE CONTROL FAILED: a fully reviewed prompt was not servable to a mixed pair '
      '(% rows). Every negative below is worthless if this does not hold.', n;
  end if;

  raise notice 'PASS: POSITIVE CONTROL — a fully reviewed prompt is servable to a mixed en-CA / fr-CA pair';
end;
$$;

-- ================================================================ a source carries no text
-- Rule 35's structural guarantee. Asserted against the catalog rather than by reading the
-- migration, so that adding a text column to the source is a test failure.
do $$
declare v_cols text;
begin
  select string_agg(column_name, ', ') into v_cols
    from information_schema.columns
   where table_schema = 'app' and table_name = 'prompt_sources'
     and (column_name ~* 'text|prompt_en|prompt_fr|label|body|copy|sentence');

  if v_cols is not null then
    raise exception
      'app.prompt_sources carries text column(s): %. A source is a CONCEPT with a '
      'structure; text lives only in renderings. A text column here is how parallel '
      'English and French libraries get built (rule 35).', v_cols;
  end if;

  -- Likewise: an option slot carries a KEY, not a label (D-M4-15).
  select string_agg(column_name, ', ') into v_cols
    from information_schema.columns
   where table_schema = 'app' and table_name = 'prompt_option_slots'
     and column_name ~* 'label|text|caption';
  if v_cols is not null then
    raise exception
      'app.prompt_option_slots carries rendered text (%): scoring compares option KEYS, '
      'never rendered strings (D-M4-15)', v_cols;
  end if;

  raise notice 'PASS: a source carries no text and a slot carries no label — parallel libraries are structurally impossible';
end;
$$;

-- ================================================================ human review gate
do $$
declare s uuid := (select v from fx where k = 'wyr'); v_blocked boolean := false;
begin
  -- D-M4-18: a machine draft cannot become reviewed by itself.
  begin
    insert into app.prompt_renderings
      (source_id, source_version, locale, prompt_text, status, translated_by)
    values (s, 1, 'en-US', 'Early riser or night owl?', 'reviewed', 'machine');
  exception when check_violation then
    v_blocked := true;
  end;

  if not v_blocked then
    raise exception 'a rendering reached `reviewed` with no human reviewer (D-M4-18)';
  end if;

  -- The same rendering is perfectly fine as a machine_draft. The gate is on `reviewed`,
  -- not on machine assistance: AI may draft, a human must review (rule 39).
  insert into app.prompt_renderings
    (source_id, source_version, locale, prompt_text, status, translated_by)
  values (s, 1, 'en-US', 'Early riser or night owl?', 'machine_draft', 'machine');

  raise notice 'PASS: `machine_draft` cannot reach `reviewed` without a human, and machine drafting is still permitted';
end;
$$;

-- ================================================================ character budget
do $$
declare s uuid := (select v from fx where k = 'wyr'); v_blocked boolean := false; v_budget integer;
begin
  select option_budget into v_budget from app.game_char_budgets where game_type = 'would_you_rather';
  if v_budget <> 28 then
    raise exception 'the WYR option budget is %, expected 28 (M4 §4.1)', v_budget;
  end if;

  begin
    update app.prompt_option_renderings
       set label = repeat('x', v_budget + 1), status = 'reviewed',
           reviewed_by = 'test-reviewer', reviewed_at = now()
     where source_id = s and slot_index = 0 and locale = 'fr-CA';
  exception when check_violation then
    v_blocked := true;
  end;

  if not v_blocked then
    raise exception
      'an option label of % characters reached `reviewed` against a budget of % (D-M4-17)',
      v_budget + 1, v_budget;
  end if;

  -- Over budget is allowed while it is still being edited. The budget binds `reviewed`.
  update app.prompt_option_renderings
     set label = repeat('x', v_budget + 1), status = 'in_review'
   where source_id = s and slot_index = 0 and locale = 'fr-CA';

  update app.prompt_option_renderings
     set label = 'Lève-tôt', status = 'reviewed',
         reviewed_by = 'test-reviewer', reviewed_at = now()
   where source_id = s and slot_index = 0 and locale = 'fr-CA';

  raise notice 'PASS: an over-budget rendering cannot reach `reviewed`, and may exceed the budget while in review';
end;
$$;

-- ================================================================ retire, never delete
do $$
declare s uuid := (select v from fx where k = 'wyr'); v_blocked boolean := false;
begin
  begin
    delete from app.prompt_sources where id = s;
  exception when restrict_violation then
    v_blocked := true;
  end;

  if not v_blocked then
    raise exception 'a prompt source was DELETED; rule 35 requires retirement so answers stay interpretable';
  end if;

  raise notice 'PASS: a prompt source cannot be deleted, only retired';
end;
$$;

-- ================================================================ parity negatives
-- Each is a single deliberate removal from the working state proven above.
do $$
declare
  s uuid := (select v from fx where k = 'wyr');
  en uuid := (select v from fx where k = 'en_user');
  fr uuid := (select v from fx where k = 'fr_user');
  mixed text[] := app.session_required_locales(en, fr);
  en_only text[] := app.session_required_locales(en, en);
  replacement uuid;
  n integer;
begin
  -- N1. The fr-CA PROMPT rendering falls back to in_review.
  update app.prompt_renderings set status = 'in_review'
   where source_id = s and locale = 'fr-CA';

  select count(*) into n from app.servable_prompt_sources('would_you_rather', 'icebreaker', mixed);
  if n <> 0 then
    raise exception 'a prompt with an unreviewed fr-CA rendering was servable to a mixed pair';
  end if;

  -- ...and is STILL servable to an English-only session (D-M4-19). This is the half of
  -- the rule that a blunt "all locales must be reviewed" check would get wrong, blocking
  -- English play on French reviewer throughput.
  select count(*) into n from app.servable_prompt_sources('would_you_rather', 'icebreaker', en_only);
  if n <> 1 then
    raise exception
      'a prompt with a pending fr-CA rendering was not servable to an English-only '
      'session (% rows); D-M4-19 permits exactly that', n;
  end if;

  update app.prompt_renderings set status = 'reviewed'
   where source_id = s and locale = 'fr-CA';

  -- N2. One OPTION label unreviewed. A prompt whose second option is untranslated is
  -- unservable, never servable with one option.
  update app.prompt_option_renderings set status = 'in_review'
   where source_id = s and locale = 'fr-CA' and slot_index = 1;

  select count(*) into n from app.servable_prompt_sources('would_you_rather', 'icebreaker', mixed);
  if n <> 0 then
    raise exception 'a prompt with one untranslated OPTION was servable; parity covers options too';
  end if;

  update app.prompt_option_renderings set status = 'reviewed',
         reviewed_by = 'test-reviewer', reviewed_at = now()
   where source_id = s and locale = 'fr-CA' and slot_index = 1;

  -- N3. A STALE rendering — reviewed, but at the previous source version. The renderings
  -- stay behind when the concept moves on (M4 §5), and a reviewed-but-stale rendering is
  -- the most dangerous kind, because it looks complete.
  update app.prompt_sources set version = 2 where id = s;
  insert into app.prompt_renderings
    (source_id, source_version, locale, prompt_text, status, reviewed_by, reviewed_at)
  values (s, 2, 'en-CA', 'Early riser or night owl?', 'reviewed', 'test-reviewer', now());

  select count(*) into n from app.servable_prompt_sources('would_you_rather', 'icebreaker', en_only);
  if n <> 0 then
    raise exception
      'a source at version 2 was servable from version-1 renderings. A rendering belongs '
      'to a specific version; carrying it forward is how a stale translation ships.';
  end if;

  update app.prompt_sources set version = 1 where id = s;
  delete from app.prompt_renderings where source_id = s and source_version = 2;

  -- N4. Not approved.
  update app.prompt_sources set status = 'in_review' where id = s;
  select count(*) into n from app.servable_prompt_sources('would_you_rather', 'icebreaker', mixed);
  if n <> 0 then
    raise exception 'an unapproved source was servable';
  end if;
  update app.prompt_sources set status = 'approved' where id = s;

  -- N5. Retired.
  update app.prompt_sources set status = 'retired' where id = s;
  select count(*) into n from app.servable_prompt_sources('would_you_rather', 'icebreaker', mixed);
  if n <> 0 then
    raise exception 'a retired source was servable';
  end if;
  update app.prompt_sources set status = 'approved' where id = s;

  -- N6. Superseded, though still approved. Both conditions are needed and the second is
  -- the one that gets forgotten. (A source cannot supersede itself — the schema refuses
  -- that — so this needs a real replacement.)
  insert into app.prompt_sources
    (game_type, intensity_level, option_structure, safety_class, status, approved_at, approved_by)
  values ('would_you_rather', 'icebreaker', 'binary', 'general', 'draft', null, null)
  returning id into replacement;

  update app.prompt_sources set superseded_by = replacement where id = s;
  select count(*) into n from app.servable_prompt_sources('would_you_rather', 'icebreaker', mixed);
  if n <> 0 then
    raise exception 'a superseded source was servable while still marked approved';
  end if;
  update app.prompt_sources set superseded_by = null where id = s;

  -- N7. Wrong game. A Would You Rather prompt must never appear in another game's round
  -- (rule 4): the games differ on all four axes and a shared prompt pool would be the
  -- first step back to a generic question screen.
  select count(*) into n from app.servable_prompt_sources('guess_me', 'icebreaker', mixed);
  if n <> 0 then
    raise exception 'a WYR source was servable to a Guess Me round';
  end if;

  -- Final re-proof: the working state is intact, so the negatives above were real.
  select count(*) into n from app.servable_prompt_sources('would_you_rather', 'icebreaker', mixed);
  if n <> 1 then
    raise exception 'the catalogue did not return to its servable state (% rows)', n;
  end if;

  raise notice 'PASS: seven parity negatives each reach their boundary, and English-only play is unblocked by a pending fr-CA rendering';
end;
$$;

-- ================================================================ safety and intensity
do $$
declare
  en uuid := (select v from fx where k = 'en_user');
  en_only text[] := app.session_required_locales(en, en);
  s uuid; n integer;
begin
  -- A `suggestive` source is capped at `flirty` (M4 §3). At `chemistry` the SESSION is
  -- above what the class permits, so it must not be served.
  insert into app.prompt_sources
    (game_type, intensity_level, option_structure, safety_class, status, approved_at, approved_by)
  values ('would_you_rather', 'flirty', 'binary', 'suggestive', 'approved', now(), 'test-reviewer')
  returning id into s;
  insert into app.prompt_option_slots (source_id, slot_index, option_key)
  values (s, 0, 'yes'), (s, 1, 'no');
  insert into app.prompt_renderings
    (source_id, source_version, locale, prompt_text, status, reviewed_by, reviewed_at)
  values (s, 1, 'en-CA', 'Flirt first or wait?', 'reviewed', 'test-reviewer', now());
  insert into app.prompt_option_renderings
    (source_id, source_version, slot_index, locale, label, status, reviewed_by, reviewed_at)
  values (s, 1, 0, 'en-CA', 'Flirt', 'reviewed', 'test-reviewer', now()),
         (s, 1, 1, 'en-CA', 'Wait',  'reviewed', 'test-reviewer', now());

  select count(*) into n from app.servable_prompt_sources('would_you_rather', 'chemistry', en_only)
   where source_id = s;
  if n <> 0 then
    raise exception 'a `suggestive` source was served into a `chemistry` session, above its class ceiling';
  end if;

  select count(*) into n from app.servable_prompt_sources('would_you_rather', 'flirty', en_only)
   where source_id = s;
  if n <> 1 then
    raise exception 'a `suggestive` source was not servable at `flirty`, its own ceiling (% rows)', n;
  end if;

  -- A session BELOW the source's level never reaches it: a flirty prompt in an icebreaker
  -- session is exactly the escalation rule 15 forbids.
  select count(*) into n from app.servable_prompt_sources('would_you_rather', 'icebreaker', en_only)
   where source_id = s;
  if n <> 0 then
    raise exception 'a `flirty` source was served into an `icebreaker` session (rule 15)';
  end if;

  -- `reserved` is unservable at every level while the Spicy tier is unauthored (M0 S4).
  update app.prompt_sources set safety_class = 'reserved', intensity_level = 'spicy' where id = s;
  select count(*) into n from app.servable_prompt_sources('would_you_rather', 'spicy', en_only)
   where source_id = s;
  if n <> 0 then
    raise exception 'a `reserved` source was servable; the Spicy tier is unauthored and unservable';
  end if;

  raise notice 'PASS: safety class caps intensity in both directions, and `reserved` is unservable at every level';
end;
$$;

-- ================================================================ relevance is absence
do $$
declare s uuid := (select v from fx where k = 'wyr'); n integer;
begin
  -- The reading that matters (M4 §2.1): a Would You Rather prompt gives evidence for
  -- humour and alignment, a little for communication, and NOTHING for lifestyle or
  -- intent. Asserted as absent ROWS, because a zero-weight row would quietly satisfy a
  -- "has a relevance record" check and let the dimension render.
  select count(*) into n
    from app.prompt_dimension_relevance
   where source_id = s and dimension_code in ('lifestyle', 'intent');
  if n <> 0 then
    raise exception 'a WYR prompt carries % lifestyle/intent relevance rows; it should carry none', n;
  end if;

  if exists (select 1 from pg_enum e join pg_type t on t.oid = e.enumtypid
              where t.typname = 'relevance_weight' and e.enumlabel = 'none') then
    raise exception
      'app.relevance_weight has a `none` label. No evidence must be an ABSENT ROW, not a '
      'zero weight: a zero row makes "the dimension has a relevance record" true and lets '
      'an unavailable dimension render (rule 31).';
  end if;

  raise notice 'PASS: no evidence is an absent row, not a zero — five rounds of WYR can produce nothing for lifestyle';
end;
$$;

-- ================================================================ no client path
do $$
declare v_tbl text; v_role text;
begin
  foreach v_tbl in array array['prompt_sources', 'prompt_option_slots', 'prompt_renderings',
                               'prompt_option_renderings', 'prompt_dimension_relevance',
                               'game_char_budgets', 'safety_class_ceilings',
                               'chemistry_dimensions']
  loop
    foreach v_role in array array['anon', 'authenticated']
    loop
      if has_table_privilege(v_role, 'app.' || v_tbl, 'select')
         or has_table_privilege(v_role, 'app.' || v_tbl, 'insert')
         or has_table_privilege(v_role, 'app.' || v_tbl, 'update')
         or has_table_privilege(v_role, 'app.' || v_tbl, 'delete') then
        raise exception '% holds a privilege on app.%; the catalogue is domain-layer only (rule 73)', v_role, v_tbl;
      end if;
    end loop;
  end loop;

  if has_function_privilege('authenticated', 'app.servable_prompt_sources(app.game_type,app.intensity_level,text[])', 'execute') then
    raise exception 'authenticated can execute app.servable_prompt_sources; round construction is server-side only';
  end if;

  raise notice 'PASS: no client role can read, write or call any part of the prompt catalogue';
end;
$$;

rollback;
