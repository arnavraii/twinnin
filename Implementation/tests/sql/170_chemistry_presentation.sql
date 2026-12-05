-- 170_chemistry_presentation.sql
-- M7. The chemistry evidence model and the server-side presentation gate
-- (FDD C1 / TDD B18, rule 31).
--
-- The regression this whole framework exists to prevent, stated once: the first version of
-- the M3 chemistry screen showed lifestyle as 66 and dating intent as 62 after a five-round
-- Would You Rather session that produced **no lifestyle or intent evidence at all**. Those
-- numbers were invented. This suite makes that outcome structurally impossible rather than
-- a matter of remembering.
--
-- Every "must not render" rule below is PAIRED (rule 74): a valid configuration is first
-- proven to render the intended state, then exactly one prerequisite is removed and the
-- state is proven to become unavailable. A permanently empty catalogue or a permanently
-- unavailable engine cannot satisfy this suite — §D would fail first.
--
-- **The fixture rule in §D is a TEST FIXTURE, created inside this transaction and rolled
-- back.** D-M4-12 is open: no scoring rule is authored, and §C asserts that the shipped
-- database contains none. The fixture exists only so that the gate can be proven to OPEN,
-- because a gate that is never observed open is indistinguishable from a broken one.

\set ON_ERROR_STOP on

begin;

create temporary table fx (k text primary key, v uuid);

-- ---------------------------------------------------------------- a pair
do $$
declare
  v_ver uuid; a uuid := gen_random_uuid(); b uuid := gen_random_uuid();
  lo uuid; hi uuid; sess uuid; pc record;
begin
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-ON', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v_ver;
  insert into policy.age_content (version_id, age_floor, content_ceiling)
  values (v_ver, 18, 'chemistry');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v_ver, 'credit_reference', 'permitted');

  insert into auth.users (id) values (a), (b);
  insert into app.users (id, jurisdiction_code, locale) values (a, 'CA-ON', 'en-CA'), (b, 'CA-ON', 'en-CA');

  lo := least(a, b); hi := greatest(a, b);
  select * into pc from policy.pair_ceiling('CA-ON', 'CA-ON');

  insert into app.game_sessions
    (game_type, user_lo, user_hi, intensity_level, reachable_ceiling,
     policy_a_id, policy_a_version, policy_b_id, policy_b_version)
  values ('would_you_rather', lo, hi, 'icebreaker', pc.effective_ceiling,
          pc.policy_a_id, pc.policy_a_version, pc.policy_b_id, pc.policy_b_version)
  returning id into sess;

  insert into fx (k, v) values ('lo', lo), ('hi', hi), ('session', sess);
end;
$$;

-- ---------------------------------------------------------------- five WYR prompts
-- The canonical scenario. Relevance is tagged PER PROMPT, never per game:
--
--   rounds 0-4 : humour `high`          -> 5 x 1.0 = 5.0  (>= 4.0, basis stated)
--   rounds 0-4 : alignment `high`       -> 5 x 1.0 = 5.0  (every game feeds alignment)
--   rounds 0-3 : communication `some`   -> 4 x 0.5 = 2.0  (>= 2.0 qualitative, < 4.0)
--   lifestyle  : tagged on NO prompt    -> 0.0            -> UNAVAILABLE
--   intent     : tagged on NO prompt    -> 0.0            -> UNAVAILABLE
do $$
declare s uuid; i integer;
begin
  for i in 0..4 loop
    insert into app.prompt_sources
      (game_type, intensity_level, option_structure, safety_class, status, approved_at, approved_by)
    values ('would_you_rather', 'icebreaker', 'binary', 'general', 'approved', now(), 'test')
    returning id into s;

    insert into app.prompt_option_slots (source_id, slot_index, option_key)
    values (s, 0, 'first'), (s, 1, 'second');

    insert into app.prompt_renderings
      (source_id, source_version, locale, prompt_text, status, reviewed_by, reviewed_at)
    values (s, 1, 'en-CA', 'Round ' || i || '?', 'reviewed', 'test', now());
    insert into app.prompt_option_renderings
      (source_id, source_version, slot_index, locale, label, status, reviewed_by, reviewed_at)
    values (s, 1, 0, 'en-CA', 'First', 'reviewed', 'test', now()),
           (s, 1, 1, 'en-CA', 'Second', 'reviewed', 'test', now());

    insert into app.prompt_dimension_relevance (source_id, dimension_code, weight)
    values (s, 'humour', 'high'), (s, 'alignment', 'high');

    if i < 4 then
      insert into app.prompt_dimension_relevance (source_id, dimension_code, weight)
      values (s, 'communication', 'some');
    end if;

    insert into app.game_rounds (session_id, round_index, source_id, source_version)
    values ((select v from fx where k = 'session'), i, s, 1);

    insert into app.game_answers (session_id, round_index, user_id, option_key)
    values ((select v from fx where k = 'session'), i, (select v from fx where k = 'lo'),
            case when i % 2 = 0 then 'first' else 'second' end),
           ((select v from fx where k = 'session'), i, (select v from fx where k = 'hi'),
            'first');

    if i = 0 then
      insert into fx (k, v) values ('first_source', s);
    end if;
  end loop;
end;
$$;

-- ================================================================ A. evidence, counted
-- per dimension and never per round
do $$
declare lo uuid := (select v from fx where k = 'lo'); hi uuid := (select v from fx where k = 'hi');
        r record;
begin
  for r in select * from app.pair_relevant_evidence(lo, hi) order by dimension_code loop
    if r.dimension_code = 'humour' and r.relevant_responses <> 5.0 then
      raise exception 'humour evidence is %, expected 5.0', r.relevant_responses;
    end if;
    if r.dimension_code = 'alignment' and r.relevant_responses <> 5.0 then
      raise exception 'alignment evidence is %, expected 5.0', r.relevant_responses;
    end if;
    if r.dimension_code = 'communication' and r.relevant_responses <> 2.0 then
      raise exception 'communication evidence is %, expected 2.0 (4 x `some` at 0.5)', r.relevant_responses;
    end if;
    if r.dimension_code in ('lifestyle', 'intent') and r.relevant_responses <> 0 then
      raise exception
        '% has % evidence after a five-round WYR session in which no prompt was tagged '
        'for it. Relevance must come from the PROMPTS ANSWERED, never from the game type.',
        r.dimension_code, r.relevant_responses;
    end if;
  end loop;

  -- Five rounds were answered, yet lifestyle has zero evidence. That gap IS the point.
  if (select count(*) from app.game_rounds
       where session_id = (select v from fx where k = 'session')) <> 5 then
    raise exception 'the canonical session does not have five rounds';
  end if;

  raise notice 'PASS: evidence is counted PER DIMENSION from the prompts answered — 5 rounds, 0 lifestyle evidence';
end;
$$;

-- ================================================================ B. the canonical
-- five-round regression
do $$
declare
  lo uuid := (select v from fx where k = 'lo'); hi uuid := (select v from fx where k = 'hi');
  r record; seen integer := 0;
begin
  for r in select * from app.chemistry_presentation(lo, hi) loop
    seen := seen + 1;

    -- Nothing may carry a value while D-M4-12 is open, in any dimension.
    if r.band is not null then
      raise exception '% returned band % with no approved rule', r.dimension_code, r.band;
    end if;

    case r.dimension_code
      when 'lifestyle' then
        if r.presentation <> 'unavailable' or r.unavailable_reason <> 'insufficient_evidence' then
          raise exception
            'LIFESTYLE returned presentation=% reason=% after a five-round WYR session '
            'with no lifestyle-relevant prompt. This is the exact regression the '
            'framework exists to prevent (rule 31).', r.presentation, r.unavailable_reason;
        end if;
        if r.evidence_eligibility <> 'insufficient' or r.relevant_responses <> 0 then
          raise exception 'lifestyle eligibility=% evidence=%', r.evidence_eligibility, r.relevant_responses;
        end if;

      when 'intent' then
        if r.presentation <> 'unavailable' or r.unavailable_reason <> 'insufficient_evidence' then
          raise exception 'DATING INTENT returned presentation=% reason=%',
            r.presentation, r.unavailable_reason;
        end if;

      when 'humour' then
        -- The evidence supports a qualitative state. The RULE does not exist, so the
        -- server still refuses to render one — and says which of the two it is.
        if r.evidence_eligibility <> 'qualitative' then
          raise exception 'humour eligibility is %, expected qualitative at 5.0', r.evidence_eligibility;
        end if;
        if not r.basis_stated then
          raise exception 'humour did not reach the basis-stated threshold at 5.0 evidence';
        end if;
        if r.unavailable_reason <> 'no_approved_rule' then
          raise exception
            'humour has sufficient evidence but reason=% — it must read no_approved_rule, '
            'not insufficient_evidence. No evidence and no rule are different facts.',
            r.unavailable_reason;
        end if;

      when 'communication' then
        if r.evidence_eligibility <> 'qualitative' then
          raise exception 'communication eligibility is %, expected qualitative at 2.0', r.evidence_eligibility;
        end if;
        if r.basis_stated then
          raise exception 'communication claimed a stated basis at 2.0, below the 4.0 threshold';
        end if;

      else null;  -- alignment
    end case;
  end loop;

  if seen <> 5 then
    raise exception 'the resolver returned % dimensions, expected all 5', seen;
  end if;

  raise notice 'PASS: CANONICAL FIVE-ROUND WYR — lifestyle and intent UNAVAILABLE (insufficient_evidence); humour and communication evidence-eligible; no value anywhere';
end;
$$;

-- ================================================================ C. D-M4-12 is open
do $$
declare n integer;
begin
  select count(*) into n from app.chemistry_rules where status = 'approved';
  if n <> 0 then
    raise exception
      '% approved chemistry rules exist. D-M4-12 is OPEN: no scoring rule has been '
      'authored or approved, and inventing one to complete M7 is the precise failure '
      'rule 31 forbids.', n;
  end if;

  select count(*) into n from app.chemistry_dimension_bands;
  if n <> 0 then
    raise exception '% band boundaries exist; they depend on rules that are not authored', n;
  end if;

  -- And no function here can produce a session-level numeral (D-M4-10).
  if exists (
    select 1 from pg_proc p join pg_namespace ns on ns.oid = p.pronamespace
     where ns.nspname = 'app' and p.proname ~ 'chemistry'
       and pg_get_function_result(p.oid) ~* 'score|percent'
  ) then
    raise exception 'a chemistry function returns a score or percentage; no session-level numeral ships at MVP (D-M4-10)';
  end if;

  raise notice 'PASS: the shipped database contains ZERO approved rules and ZERO bands — D-M4-12 remains open';
end;
$$;

-- ================================================================ D. POSITIVE CONTROL —
-- the gate can open. TEST FIXTURE ONLY, rolled back with this transaction.
do $$
declare
  lo uuid := (select v from fx where k = 'lo'); hi uuid := (select v from fx where k = 'hi');
  r record;
begin
  insert into app.chemistry_rules
    (dimension_code, rule_version, status, documented_ref, supports_numeric, approved_at, approved_by)
  values ('humour', 1, 'approved', 'TEST FIXTURE — not a product rule', false, now(), 'test');
  insert into app.chemistry_dimension_bands (dimension_code, rule_version, band, lower_bound)
  values ('humour', 1, 1, 0), ('humour', 1, 2, 0.4), ('humour', 1, 3, 0.75);

  select * into r from app.chemistry_presentation(lo, hi) where dimension_code = 'humour';
  if r.presentation <> 'qualitative' then
    raise exception
      'POSITIVE CONTROL FAILED: with sufficient evidence, an approved rule and approved '
      'bands, humour returned % (reason %). Every negative in this suite is worthless if '
      'the gate cannot be observed open.', r.presentation, r.unavailable_reason;
  end if;
  if r.rule_version <> 1 then
    raise exception 'the result does not name the rule version that produced it (rule 45)';
  end if;

  -- Sufficient evidence alone never buys a NUMERAL: this rule does not support one.
  if r.presentation = 'numeric' then
    raise exception 'a numeric presentation was returned by a rule that does not support one';
  end if;

  -- NEGATIVE 1: remove exactly the bands. Everything else is unchanged.
  delete from app.chemistry_dimension_bands where dimension_code = 'humour';
  select * into r from app.chemistry_presentation(lo, hi) where dimension_code = 'humour';
  if r.presentation <> 'unavailable' or r.unavailable_reason <> 'no_approved_bands' then
    raise exception 'without bands humour returned %/%', r.presentation, r.unavailable_reason;
  end if;

  -- NEGATIVE 2: restore the bands, remove exactly the rule approval.
  insert into app.chemistry_dimension_bands (dimension_code, rule_version, band, lower_bound)
  values ('humour', 1, 1, 0), ('humour', 1, 2, 0.4), ('humour', 1, 3, 0.75);
  update app.chemistry_rules set status = 'draft', approved_at = null, approved_by = null
   where dimension_code = 'humour';
  select * into r from app.chemistry_presentation(lo, hi) where dimension_code = 'humour';
  if r.presentation <> 'unavailable' or r.unavailable_reason <> 'no_approved_rule' then
    raise exception 'with an unapproved rule humour returned %/%', r.presentation, r.unavailable_reason;
  end if;

  -- NEGATIVE 3 — the one that matters most. Give LIFESTYLE a fully approved rule and
  -- bands. It must STILL be unavailable, because it has no evidence. A rule is not
  -- evidence, and this is where a fabricated 66 would come from.
  update app.chemistry_rules set status = 'approved', approved_at = now(), approved_by = 'test'
   where dimension_code = 'humour';
  insert into app.chemistry_rules
    (dimension_code, rule_version, status, documented_ref, supports_numeric, approved_at, approved_by)
  values ('lifestyle', 1, 'approved', 'TEST FIXTURE', false, now(), 'test');
  insert into app.chemistry_dimension_bands (dimension_code, rule_version, band, lower_bound)
  values ('lifestyle', 1, 1, 0), ('lifestyle', 1, 2, 0.4), ('lifestyle', 1, 3, 0.75);

  select * into r from app.chemistry_presentation(lo, hi) where dimension_code = 'lifestyle';
  if r.presentation <> 'unavailable' or r.unavailable_reason <> 'insufficient_evidence' then
    raise exception
      'LIFESTYLE rendered %/% with a complete approved rule and ZERO relevant responses. '
      'A rule is not evidence.', r.presentation, r.unavailable_reason;
  end if;
  if r.band is not null then
    raise exception 'lifestyle returned a band with no evidence';
  end if;

  -- And humour, which does have evidence, is simultaneously renderable. The two states
  -- coexist in one result set, which is the normal case.
  select * into r from app.chemistry_presentation(lo, hi) where dimension_code = 'humour';
  if r.presentation <> 'qualitative' then
    raise exception 'humour is not renderable alongside an unavailable lifestyle (%)', r.presentation;
  end if;

  raise notice 'PASS: the gate OPENS on evidence + approved rule + approved bands, and closes on removal of exactly one — including a fully ruled dimension with no evidence';
end;
$$;

-- ================================================================ E. the inverse case —
-- a genuinely lifestyle-relevant WYR prompt moves ONLY lifestyle
do $$
declare
  lo uuid := (select v from fx where k = 'lo'); hi uuid := (select v from fx where k = 'hi');
  sess uuid := (select v from fx where k = 'session');
  s uuid; before_json jsonb; after_json jsonb; r record;
begin
  select jsonb_object_agg(dimension_code, relevant_responses) into before_json
    from app.pair_relevant_evidence(lo, hi);

  -- A sixth WYR prompt, tagged ONLY lifestyle. The game has not changed; the prompt has.
  insert into app.prompt_sources
    (game_type, intensity_level, option_structure, safety_class, status, approved_at, approved_by)
  values ('would_you_rather', 'icebreaker', 'binary', 'general', 'approved', now(), 'test')
  returning id into s;
  insert into app.prompt_option_slots (source_id, slot_index, option_key)
  values (s, 0, 'first'), (s, 1, 'second');
  insert into app.prompt_dimension_relevance (source_id, dimension_code, weight)
  values (s, 'lifestyle', 'high');
  insert into app.game_rounds (session_id, round_index, source_id, source_version)
  values (sess, 5, s, 1);
  insert into app.game_answers (session_id, round_index, user_id, option_key)
  values (sess, 5, lo, 'first'), (sess, 5, hi, 'first');

  select jsonb_object_agg(dimension_code, relevant_responses) into after_json
    from app.pair_relevant_evidence(lo, hi);

  if (after_json ->> 'lifestyle')::numeric <> 1.0 then
    raise exception 'lifestyle evidence is % after one lifestyle-tagged prompt, expected 1.0',
      after_json ->> 'lifestyle';
  end if;

  if (after_json - 'lifestyle') is distinct from (before_json - 'lifestyle') then
    raise exception
      'adding a lifestyle-tagged prompt changed other dimensions. before=% after=%. '
      'Relevance is prompt-specific; a prompt must only move the dimensions it is tagged '
      'for.', before_json, after_json;
  end if;

  -- One high-weight response is still below the qualitative minimum of 2.0, so lifestyle
  -- remains unavailable — now for a reason that is TRUE rather than convenient.
  select * into r from app.chemistry_presentation(lo, hi) where dimension_code = 'lifestyle';
  if r.presentation <> 'unavailable' or r.relevant_responses <> 1.0 then
    raise exception 'lifestyle at 1.0 evidence returned %/%', r.presentation, r.relevant_responses;
  end if;

  raise notice 'PASS: INVERSE CASE — a lifestyle-tagged WYR prompt moves ONLY lifestyle evidence, and one response is still below the minimum';
end;
$$;

-- ================================================================ F. one-sided answers
-- are not evidence
do $$
declare
  lo uuid := (select v from fx where k = 'lo'); hi uuid := (select v from fx where k = 'hi');
  sess uuid := (select v from fx where k = 'session');
  s uuid; before_lifestyle numeric; after_lifestyle numeric;
begin
  select relevant_responses into before_lifestyle
    from app.pair_relevant_evidence(lo, hi) where dimension_code = 'lifestyle';

  insert into app.prompt_sources
    (game_type, intensity_level, option_structure, safety_class, status, approved_at, approved_by)
  values ('would_you_rather', 'icebreaker', 'binary', 'general', 'approved', now(), 'test')
  returning id into s;
  insert into app.prompt_option_slots (source_id, slot_index, option_key) values (s, 0, 'first');
  insert into app.prompt_dimension_relevance (source_id, dimension_code, weight)
  values (s, 'lifestyle', 'high');
  insert into app.game_rounds (session_id, round_index, source_id, source_version)
  values (sess, 6, s, 1);
  -- Only ONE participant answers.
  insert into app.game_answers (session_id, round_index, user_id, option_key)
  values (sess, 6, lo, 'first');

  select relevant_responses into after_lifestyle
    from app.pair_relevant_evidence(lo, hi) where dimension_code = 'lifestyle';

  if after_lifestyle <> before_lifestyle then
    raise exception
      'a round answered by one participant added evidence (% -> %). Chemistry is a '
      'property of the PAIR; one answer compares with nothing.',
      before_lifestyle, after_lifestyle;
  end if;

  raise notice 'PASS: a round only one participant answered contributes no evidence';
end;
$$;

-- ================================================================ G. an answer must be a
-- real option on the prompt that was served
do $$
declare sess uuid := (select v from fx where k = 'session');
        lo uuid := (select v from fx where k = 'lo'); v_blocked boolean := false;
begin
  begin
    insert into app.game_answers (session_id, round_index, user_id, option_key)
    values (sess, 0, lo, 'not_an_option')
    on conflict (session_id, round_index, user_id) do update set option_key = 'not_an_option';
  exception when check_violation then
    v_blocked := true;
  end;

  if not v_blocked then
    raise exception 'an answer naming a nonexistent option key was accepted';
  end if;

  raise notice 'PASS: an answer must name an option that exists on the prompt that was served';
end;
$$;

-- ================================================================ H. no client path
do $$
declare v_role text;
begin
  foreach v_role in array array['anon', 'authenticated'] loop
    if has_function_privilege(v_role, 'app.chemistry_presentation(uuid,uuid)', 'execute') then
      raise exception '% can call app.chemistry_presentation; the SERVER decides presentation (rule 31)', v_role;
    end if;
    if has_function_privilege(v_role, 'app.pair_relevant_evidence(uuid,uuid)', 'execute') then
      raise exception '% can call app.pair_relevant_evidence', v_role;
    end if;
    if has_table_privilege(v_role, 'app.chemistry_rules', 'select')
       or has_table_privilege(v_role, 'app.chemistry_evidence_thresholds', 'select') then
      raise exception '% can read the chemistry rules or thresholds', v_role;
    end if;
    -- Nor may a client write game state of any kind (rule 42).
    if has_table_privilege(v_role, 'app.game_sessions', 'insert')
       or has_table_privilege(v_role, 'app.game_rounds', 'insert')
       or has_table_privilege(v_role, 'app.game_answers', 'insert') then
      raise exception '% holds an insert privilege on game state; the domain layer is the only writer', v_role;
    end if;
  end loop;

  raise notice 'PASS: no client role can call the resolver, read the rules, or write any game state';
end;
$$;

rollback;
