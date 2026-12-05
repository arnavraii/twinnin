-- 490_caller_bound_rls_helpers.sql — CR-056 (approved 2026-11-20): direct SQL as `authenticated` can no longer ask
-- the five SECURITY DEFINER helpers about other people, and RLS still works.
--
--   A. DIRECT SQL: each original refuses `authenticated` (permission denied) — and the SERVER role still calls it
--      (positive control: the function exists and works; the refusal is the grant).
--   B. CROSS-USER DISCLOSURE: as A, nothing answers about C — the wrappers take no user argument and answer only for
--      the caller; the same question about A answers (positive control).
--   C. RLS UNCHANGED IN MEANING: as A, the own conversation / plan / options are visible and the other pair's are not;
--      A may vote, a non-participant may not, an ineligible participant may not.
--   D. GRANTS: no client role holds EXECUTE on the originals; `authenticated` holds it on the two wrappers only.
--
-- Rules 73, 74, 76; CR-056.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
grant all on t to authenticated;
create or replace function pg_temp.chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;
grant execute on function pg_temp.chk(text, boolean, text) to authenticated;

do $$
declare v_ver uuid; v_vv integer; v_a uuid; v_b uuid; v_c uuid; v_d uuid; v_ab uuid; v_cd uuid; v_conn_ab uuid;
        v_conn_cd uuid; v_plan_ab uuid; v_plan_cd uuid; v_opt_ab uuid; v_opt_cd uuid; v_venue uuid; v_when timestamptz;
begin
  begin v_ver := (policy.resolve('CA-ON')).policy_id; exception when others then v_ver := null; end;
  if v_ver is null then v_ver := fixtures.seed_policy('CA-ON', 'flirty', 19::smallint); end if;
  v_vv := (select version from policy.versions where id = v_ver);
  v_a := gen_random_uuid(); v_b := gen_random_uuid(); v_c := gen_random_uuid(); v_d := gen_random_uuid();
  insert into auth.users (id) values (v_a), (v_b), (v_c), (v_d);
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version, declared_birth_date, timezone)
  select x, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, v_vv, '1995-05-05', 'America/Toronto'
    from unnest(array[v_a, v_b, v_c, v_d]) x;
  insert into app.conversations (scope) values ('persistent') returning id into v_ab;
  insert into app.conversation_participants (conversation_id, user_id) values (v_ab, v_a), (v_ab, v_b);
  insert into app.connections (user_a, user_b, conversation_id)
  values (least(v_a, v_b), greatest(v_a, v_b), v_ab) returning id into v_conn_ab;
  insert into app.conversations (scope) values ('persistent') returning id into v_cd;
  insert into app.conversation_participants (conversation_id, user_id) values (v_cd, v_c), (v_cd, v_d);
  insert into app.connections (user_a, user_b, conversation_id)
  values (least(v_c, v_d), greatest(v_c, v_d), v_cd) returning id into v_conn_cd;
  select id into v_venue from app.venues where name = 'Dark Horse Espresso';
  v_when := (current_date + 3)::timestamp at time zone 'UTC' + interval '22 hours';
  select plan_id into v_plan_ab from app.create_date_plan(v_a, v_ab);
  select option_id into v_opt_ab from app.add_date_option(v_a, v_plan_ab, v_venue, 'coffee', v_when);
  select plan_id into v_plan_cd from app.create_date_plan(v_c, v_cd);
  select option_id into v_opt_cd from app.add_date_option(v_c, v_plan_cd, v_venue, 'coffee', v_when);
  create temporary table ids(a uuid, b uuid, c uuid, d uuid, ab uuid, cd uuid, plan_ab uuid, plan_cd uuid,
                             opt_ab uuid, opt_cd uuid) on commit drop;
  insert into ids values (v_a, v_b, v_c, v_d, v_ab, v_cd, v_plan_ab, v_plan_cd, v_opt_ab, v_opt_cd);
  grant select on ids to authenticated;
end $$;

-- ====================================================================== A. direct SQL, and the positive control
do $$
declare v record; v_err text; v_ok text;
begin
  select * into v from ids;
  -- POSITIVE CONTROL, as the server role: every original exists and answers.
  perform pg_temp.chk('A0 positive: the server role still calls all five originals',
    app.is_interactive(v.c) is not null and app.is_participant(v.cd, v.c) is not null
    and app.has_live_biometric_consent(v.c, 'biometric_estimation') is not null
    and (policy.resolve('CA-ON')).release_state is not null
    and (select count(*) from policy.pair_ceiling('CA-ON', 'CA-ON', 'spicy', now())) = 1);

  set local role authenticated;
  perform set_config('request.jwt.claim.sub', v.a::text, true);
  begin v_ok := app.is_interactive(v.c)::text; v_err := 'answered ' || v_ok;
  exception when insufficient_privilege then v_err := 'refused'; end;
  perform pg_temp.chk('A1 direct SQL: is_interactive(another user) is refused', v_err = 'refused', v_err);
  begin v_ok := app.is_participant(v.cd, v.c)::text; v_err := 'answered ' || v_ok;
  exception when insufficient_privilege then v_err := 'refused'; end;
  perform pg_temp.chk('A2 direct SQL: is_participant(another pair''s conversation, another user) is refused', v_err = 'refused', v_err);
  begin v_ok := app.has_live_biometric_consent(v.c, 'biometric_estimation')::text; v_err := 'answered ' || v_ok;
  exception when insufficient_privilege then v_err := 'refused'; end;
  perform pg_temp.chk('A3 direct SQL: has_live_biometric_consent(another user) is refused', v_err = 'refused', v_err);
  begin v_ok := (policy.resolve('CA-ON')).release_state::text; v_err := 'answered ' || v_ok;
  exception when insufficient_privilege then v_err := 'refused'; end;
  perform pg_temp.chk('A4 direct SQL: policy.resolve is refused', v_err = 'refused', v_err);
  begin perform policy.pair_ceiling('CA-ON', 'CA-ON', 'spicy', now()); v_err := 'answered';
  exception when insufficient_privilege then v_err := 'refused'; end;
  perform pg_temp.chk('A5 direct SQL: policy.pair_ceiling is refused', v_err = 'refused', v_err);
  reset role;
end $$;

-- ====================================================================== B. cross-user disclosure
do $$
declare v record;
begin
  select * into v from ids;
  set local role authenticated;
  perform set_config('request.jwt.claim.sub', v.a::text, true);
  perform pg_temp.chk('B1 positive: the wrapper answers about the CALLER (A is in A–B)',
                      app.rls_caller_is_participant(v.ab) is true);
  perform pg_temp.chk('B2 the wrapper cannot answer about C–D for A (A is not in it — the answer is about A, not C)',
                      app.rls_caller_is_participant(v.cd) is false);
  perform pg_temp.chk('B3 positive: the caller''s own interactive state answers', app.rls_caller_is_interactive() is true);
  perform set_config('request.jwt.claim.sub', '', true);
  perform pg_temp.chk('B4 no identity: both wrappers answer false, never a default user',
                      app.rls_caller_is_participant(v.ab) is false and app.rls_caller_is_interactive() is false);
  reset role;
  perform pg_temp.chk('B5 the wrappers take NO user argument (signatures)',
    (select string_agg(pg_get_function_identity_arguments(p.oid), '|' order by p.proname)
       from pg_proc p join pg_namespace n on n.oid = p.pronamespace
      where n.nspname = 'app' and p.proname in ('rls_caller_is_interactive', 'rls_caller_is_participant'))
    = '|p_conversation_id uuid');
end $$;

-- ====================================================================== C. RLS, same meaning
do $$
declare v record; v_n integer; v_err text;
begin
  select * into v from ids;
  set local role authenticated;
  perform set_config('request.jwt.claim.sub', v.a::text, true);
  select count(*) into v_n from app.conversations where id in (v.ab, v.cd);
  perform pg_temp.chk('C1 A sees the A–B conversation and not C–D', v_n = 1
    and exists (select 1 from app.conversations where id = v.ab), v_n::text);
  select count(*) into v_n from app.conversation_participants where conversation_id in (v.ab, v.cd);
  perform pg_temp.chk('C2 A sees the two participant rows of A–B only', v_n = 2, v_n::text);
  select count(*) into v_n from app.date_plans where id in (v.plan_ab, v.plan_cd);
  perform pg_temp.chk('C3 A sees the own plan, not the other pair''s', v_n = 1
    and exists (select 1 from app.date_plans where id = v.plan_ab), v_n::text);
  select count(*) into v_n from app.date_plan_options where id in (v.opt_ab, v.opt_cd);
  perform pg_temp.chk('C4 A sees the own option, not the other pair''s', v_n = 1, v_n::text);
  begin insert into app.date_plan_option_votes (option_id, user_id) values (v.opt_ab, v.a); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('C5 positive: A may vote on the own plan (policy still admits it)', v_err is null, coalesce(v_err, ''));
  begin insert into app.date_plan_option_votes (option_id, user_id) values (v.opt_cd, v.a); v_err := 'inserted';
  exception when insufficient_privilege then v_err := 'refused'; end;
  perform pg_temp.chk('C6 A may NOT vote on another pair''s plan', v_err = 'refused', v_err);
  select count(*) into v_n from app.date_plan_option_votes where option_id in (v.opt_ab, v.opt_cd);
  perform pg_temp.chk('C7 A reads votes of the own plan only', v_n = 1, v_n::text);
  reset role;
  -- An INELIGIBLE participant may not vote (the is_interactive clause still bites).
  update app.users set age_eligibility_state = 'unknown', age_eligible_at = null where id = v.b;
  set local role authenticated;
  perform set_config('request.jwt.claim.sub', v.b::text, true);
  begin insert into app.date_plan_option_votes (option_id, user_id) values (v.opt_ab, v.b); v_err := 'inserted';
  exception when insufficient_privilege then v_err := 'refused'; end;
  perform pg_temp.chk('C8 a participant who is not interactive may not vote', v_err = 'refused', v_err);
  reset role;
end $$;

-- ====================================================================== D. grants
do $$
begin
  perform pg_temp.chk('D1 no client role holds EXECUTE on any of the five originals',
    not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                 where (n.nspname, p.proname) in (('app','is_interactive'), ('app','is_participant'),
                         ('app','has_live_biometric_consent'), ('policy','resolve'), ('policy','pair_ceiling'))
                   and (has_function_privilege('authenticated', p.oid, 'execute')
                        or has_function_privilege('anon', p.oid, 'execute'))));
  perform pg_temp.chk('D2 authenticated holds EXECUTE on the two caller-bound wrappers; anon on neither',
    (select bool_and(has_function_privilege('authenticated', p.oid, 'execute')
                     and not has_function_privilege('anon', p.oid, 'execute'))
       from pg_proc p join pg_namespace n on n.oid = p.pronamespace
      where n.nspname = 'app' and p.proname in ('rls_caller_is_interactive', 'rls_caller_is_participant')));
  perform pg_temp.chk('D3 no RLS policy calls an original helper any more',
    not exists (select 1 from pg_policies
                 where coalesce(qual,'') || coalesce(with_check,'')
                       ~ '(app\.is_participant|app\.is_interactive|has_live_biometric_consent|policy\.resolve|pair_ceiling)\('));
end $$;

-- ------------------------------------------------------------------ report
select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '490_caller_bound_rls_helpers: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '490_caller_bound_rls_helpers FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: direct SQL cannot ask the five helpers about anyone; RLS keeps its meaning';
end $$;

rollback;
