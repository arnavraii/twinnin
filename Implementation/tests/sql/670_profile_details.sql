-- 670_profile_details.sql — CR-079 (owner, 2026-12-09; 0134): ABOUT YOU — structured profile details.
--
--   A. The writer replaces the whole set; values and self-descriptions are validated; refusals change nothing.
--   B. Another person sees ONLY what the owner chose to show: hidden values, the matching category, the date of birth
--      and "Interested in" never leave; trans status only when shown. Each refusal has a positive control (rule 74).
--   C. Gender identity: the first change is allowed and AUDITED without values; a second within 90 days is refused.
--   D. "Looking for" is a requirement switch in POLICY DATA, read by the one definition of complete (v3: prompted, not
--      blocking); and (0136) it is ALWAYS PUBLIC once supplied, whatever the caller sends.
--   E. Classified personal and exported as own rows; not client surface.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function pg_temp.chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

do $$
declare v_ver uuid; v_u uuid; v_v uuid; v_err text; v_pub jsonb; v_audits integer;
begin
  -- The policy version in force where one exists (hosted DEV); otherwise the fixture's (a local database).
  select id into v_ver from policy.versions
   where jurisdiction_code = 'CA-ON' and effective_from <= now() order by version desc limit 1;
  if v_ver is null then
    v_ver := fixtures.seed_policy('CA-ON', 'flirty', 19::smallint);
  end if;
  v_u := gen_random_uuid();
  v_v := gen_random_uuid();
  insert into auth.users (id, email) values (v_u, 'pd670a@twinnin-dev.invalid'), (v_v, 'pd670b@twinnin-dev.invalid');
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version, declared_birth_date, timezone)
  values (v_u, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, (select version from policy.versions where id = v_ver),
          '1995-03-04', 'America/Toronto'),
         (v_v, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, (select version from policy.versions where id = v_ver),
          '1994-05-06', 'America/Toronto');
  insert into app.profiles (user_id, display_name, birth_date, gender_identity, matching_category)
  values (v_u, 'Ana', '1995-03-04', 'woman', 'women'), (v_v, 'Eli', '1994-05-06', 'man', 'men');

  -- ================================================================ A
  perform app.set_profile_details(v_u, '{"intent":"long_term","intent_public":true,
     "smoking":"never","smoking_public":true, "drinking":"socially","drinking_public":false,
     "orientation":"self_describe","orientation_self":"  Demi  ","orientation_public":false,
     "height_cm":170,"height_public":true, "occupation":"  Teacher  ","occupation_public":true,
     "ethnicity":["east_asian","white"],"ethnicity_public":false, "languages":["en","fr","en"],"languages_public":true,
     "gender_public":true}'::jsonb);
  perform pg_temp.chk('A1 POSITIVE CONTROL: the details are saved',
    (select intent = 'long_term' and smoking = 'never' and height_cm = 170 from app.profile_details where user_id = v_u));
  perform pg_temp.chk('A2 free text is trimmed; a repeated language is stored once',
    (select occupation = 'Teacher' and orientation_self = 'Demi' and cardinality(languages) = 2
       from app.profile_details where user_id = v_u));
  perform app.set_profile_details(v_u, '{"intent":"short_term","intent_public":true}'::jsonb);
  perform pg_temp.chk('A3 the set is REPLACED: anything not sent is cleared',
    (select intent = 'short_term' and smoking is null and height_cm is null and not gender_public
       from app.profile_details where user_id = v_u));

  begin perform app.set_profile_details(v_u, '{"intent":"marriage"}'::jsonb); v_err := null;
        exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('A4 an unknown value is refused', v_err is not null, coalesce(v_err, 'allowed'));
  begin perform app.set_profile_details(v_u, '{"star_sign":"leo"}'::jsonb); v_err := null;
        exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('A5 an unknown field is refused', v_err = 'details_invalid', coalesce(v_err, 'allowed'));
  begin perform app.set_profile_details(v_u, '{"religion":"self_describe"}'::jsonb); v_err := null;
        exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('A6 self-describe without a description is refused', v_err is not null, coalesce(v_err, 'allowed'));
  begin perform app.set_profile_details(v_u, '{"religion":"atheist","religion_self":"x"}'::jsonb); v_err := null;
        exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('A7 a description without self-describe is refused', v_err is not null, coalesce(v_err, 'allowed'));
  begin perform app.set_profile_details(v_u, '{"smoking":"prefer_not_to_say","smoking_public":true}'::jsonb);
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('A8 "prefer not to say" can never be shown', v_err is not null, coalesce(v_err, 'allowed'));
  begin perform app.set_profile_details(v_u, '{"ethnicity":["white","prefer_not_to_say"]}'::jsonb); v_err := null;
        exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('A9 "prefer not to say" stands alone in a multi-select', v_err is not null,
    coalesce(v_err, 'allowed'));
  begin perform app.set_profile_details(v_u, '{"height_cm":20}'::jsonb); v_err := null;
        exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('A10 an impossible height is refused', v_err is not null, coalesce(v_err, 'allowed'));
  perform pg_temp.chk('A11 every refusal changed nothing',
    (select intent = 'short_term' and religion is null and ethnicity is null from app.profile_details
      where user_id = v_u));

  -- ================================================================ B
  perform app.set_profile_details(v_u, '{"intent":"long_term","intent_public":true,
     "smoking":"never","smoking_public":true, "drinking":"socially","drinking_public":false,
     "orientation":"bisexual","orientation_public":false, "religion":"buddhist","religion_public":false,
     "ethnicity":["east_asian"],"ethnicity_public":false, "height_cm":170,"height_public":true,
     "trans_visibility":"not_specified","gender_public":false}'::jsonb);
  select details into v_pub from app.public_profile_details(array[v_u]);
  perform pg_temp.chk('B1 POSITIVE CONTROL: a shown value is served', v_pub->>'intent' = 'long_term'
    and v_pub->>'smoking' = 'never' and (v_pub->>'height_cm')::int = 170, coalesce(v_pub::text, 'null'));
  perform pg_temp.chk('B2 a HIDDEN value is never served (drinking, orientation, religion, ethnicity)',
    not (v_pub ? 'drinking') and not (v_pub ? 'orientation') and not (v_pub ? 'religion')
    and not (v_pub ? 'ethnicity'), v_pub::text);
  perform pg_temp.chk('B3 gender is not served while hidden; trans status not served when not specified',
    not (v_pub ? 'gender') and not (v_pub ? 'trans'), v_pub::text);
  perform pg_temp.chk('B4 never the matching category, a birth date, "Interested in" or any flag',
    v_pub::text not like '%matching%' and v_pub::text not like '%birth%' and v_pub::text not like '%seeking%'
    and v_pub::text not like '%_public%', v_pub::text);
  perform app.set_profile_details(v_u, '{"intent":"long_term","intent_public":true,"gender_public":true,
     "trans_visibility":"shown"}'::jsonb);
  select details into v_pub from app.public_profile_details(array[v_u]);
  perform pg_temp.chk('B5 gender and trans status are served ONLY once shown (paired with B3)',
    v_pub->>'gender' = 'woman' and (v_pub->>'trans')::boolean, v_pub::text);
  perform pg_temp.chk('B6 a person with no details row serves nothing',
    not exists (select 1 from app.public_profile_details(array[v_v])));

  -- ================================================================ C
  select count(*) into v_audits from audit.events where subject_id = v_u::text
     and event_type = 'profile.gender_identity_changed';
  update app.profiles set gender_identity = 'non_binary', matching_category = 'unspecified' where user_id = v_u;
  perform pg_temp.chk('C1 POSITIVE CONTROL: the first change is allowed and recorded',
    (select gender_identity = 'non_binary' and gender_identity_changed_at is not null from app.profiles
      where user_id = v_u));
  perform pg_temp.chk('C2 the change is AUDITED, without its values',
    (select count(*) from audit.events where subject_id = v_u::text
       and event_type = 'profile.gender_identity_changed') = v_audits + 1
    and not exists (select 1 from audit.events where subject_id = v_u::text
       and event_type = 'profile.gender_identity_changed' and (before_state::text like '%binary%'
                                                              or after_state::text like '%binary%')));
  begin update app.profiles set gender_identity = 'woman', matching_category = 'women' where user_id = v_u;
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('C3 a second change within 90 days is refused', v_err = 'gender_change_too_soon',
    coalesce(v_err, 'allowed'));
  update app.profiles set display_name = 'Ana B' where user_id = v_u;
  perform pg_temp.chk('C4 editing anything else is never limited', (select display_name = 'Ana B' from app.profiles
    where user_id = v_u));

  -- ================================================================ D (as amended 2026-12-10)
  -- Rule 58 (owner, 2026-12-10): "Looking for" is PROMPTED, NOT BLOCKING (0135, policy v3) — it superseded "required
  -- for Discover" (v2). The requirement stays policy data that can be switched; today it is off.
  perform pg_temp.chk('D1 the current policy does NOT require "Looking for" (prompted, never blocking)',
    not (select intent_required from app.profile_intent_status(v_v)));
  perform pg_temp.chk('D1b so a person without it is never held out of Discover by it',
    (select not s.intent_required or s.intent_set from app.profile_intent_status(v_v) s));
  perform pg_temp.chk('D1c the earlier decision is kept as a record (v2 required it)',
    (select require_intent from policy.profile_requirements where version = 2));
  perform pg_temp.chk('D2 without it, the person has not met it (positive control: with it, they have)',
    not (select intent_set from app.profile_intent_status(v_v))
    and (select intent_set from app.profile_intent_status(v_u)));
  perform pg_temp.chk('D3 the ONE definition of complete reads it',
    pg_get_functiondef('app.profile_completeness(uuid)'::regprocedure) like '%profile_intent_status%');
  perform pg_temp.chk('D4 the requirement is append-only policy data (version 1 is unchanged)',
    (select not require_intent from policy.profile_requirements where version = 1));

  -- 0136 (CR-079 amendment 2): "Looking for" is ALWAYS PUBLIC once supplied — the server's rule, whatever is sent.
  perform app.set_profile_details(v_u, '{"intent":"long_term","intent_public":false}'::jsonb);
  select details into v_pub from app.public_profile_details(array[v_u]);
  perform pg_temp.chk('D5 a supplied "Looking for" is PUBLIC even when the caller asks to hide it, and is served',
    (select intent_public from app.profile_details where user_id = v_u) and v_pub->>'intent' = 'long_term',
    coalesce(v_pub::text, 'null'));
  perform app.set_profile_details(v_u, '{"intent_public":true,"smoking":"never","smoking_public":true}'::jsonb);
  select details into v_pub from app.public_profile_details(array[v_u]);
  perform pg_temp.chk('D6 POSITIVE CONTROL: with no value, the flag is OFF and nothing is served (never a default)',
    (select not intent_public and intent is null from app.profile_details where user_id = v_u)
    and not (v_pub ? 'intent') and v_pub->>'smoking' = 'never', coalesce(v_pub::text, 'null'));

  -- ================================================================ E
  perform pg_temp.chk('E1 classified personal, cascading with the account',
    exists (select 1 from privacy.table_inventory where table_name = 'app.profile_details' and personal
            and on_user_delete = 'cascade'));
  perform pg_temp.chk('E2 exported as the person''s own rows',
    exists (select 1 from privacy.export_rules where table_name = 'app.profile_details' and mode = 'own_rows'));
  perform pg_temp.chk('E3 no client role may execute the writer or the public read',
    not has_function_privilege('authenticated', 'app.set_profile_details(uuid, jsonb)', 'execute')
    and not has_function_privilege('authenticated', 'app.public_profile_details(uuid[])', 'execute')
    and not has_function_privilege('anon', 'app.public_profile_details(uuid[])', 'execute'));
  perform pg_temp.chk('E4 no client role may read or write the table directly',
    not has_table_privilege('authenticated', 'app.profile_details', 'select')
    and not has_table_privilege('authenticated', 'app.profile_details', 'insert')
    and not has_table_privilege('anon', 'app.profile_details', 'select'));
end $$;

select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by ok desc, name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '670_profile_details: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '670_profile_details FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: details validated and replaced whole; only shown values leave; gender limited and audited';
end $$;

rollback;
