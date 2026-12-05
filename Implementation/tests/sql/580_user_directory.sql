-- 580_user_directory.sql — CR-062 (approved 2026-11-27): the user directory in the admin portal.
--
--   A. PERMISSIONS: users.read / .correct / .delete are held by owner only; a trigger refuses them to any other role;
--      a moderator is refused the directory (paired with the owner's positive control).
--   B. SEARCH: needs a reason; finds by email, id and name prefix; AUDITED with the query KIND and result count, never
--      the query itself.
--   C. RECORD: shows the login identifier; NEVER the date of birth (an age band), messages, answers or location;
--      opening it is audited.
--   D. CORRECTIONS: display name; a bio may only be cleared or trimmed, never rewritten; locale validated; a photo is
--      taken down (rejected); age eligibility can only be REMOVED (to additional_required) — every one
--      audited in the same transaction.
--   E. DELETE: a real (non-synthetic) account is refused; a synthetic one is deleted and the deletion audited.
--      0119: a synthetic account's append-only age evidence goes with it (counted in the ledger); a real account's
--      evidence stays append-only even with the marker set, and evidence UPDATE is refused unconditionally.
--   F. NOT CLIENT SURFACE.
--
-- Rules 42, 44, 58, 67, 74; CR-062.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function pg_temp.chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

do $$
declare v_ver uuid; v_test uuid; v_real uuid; v_s1 uuid; v_s2 uuid; v_owner uuid; v_mod uuid; v_err text;
        v jsonb; v_photo uuid; v_n bigint; v_state text;
begin
  v_ver := fixtures.seed_policy('CA-ON', 'flirty', 19::smallint);
  v_test := gen_random_uuid(); v_real := gen_random_uuid(); v_s1 := gen_random_uuid(); v_s2 := gen_random_uuid();
  insert into auth.users (id, email) values (v_test, 'dir580.test@twinnin-dev.invalid'),
                                            (v_real, 'dir580.person@example.com');
  insert into auth.users (id) values (v_s1), (v_s2);
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version, declared_birth_date, timezone)
  values (v_test, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, (select version from policy.versions where id = v_ver),
          '1996-01-01', 'America/Toronto'),
         (v_real, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, (select version from policy.versions where id = v_ver),
          '1990-03-03', 'America/Toronto');
  insert into app.profiles (user_id, display_name, birth_date, bio, gender_identity, matching_category)
  values (v_test, 'Dirtest', '1996-01-01', 'Likes hiking and bad puns', 'woman', 'women'),
         (v_real, 'Realperson', '1990-03-03', null, 'man', 'men');
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, reviewed_at, reviewed_by)
  values (v_test, v_test::text || '/p1.jpg', 'image/jpeg', 1000, 1, 'approved', now(), 'fixture') returning id into v_photo;
  insert into app.operators (auth_subject, issuer, display_name, role) values (v_s1, 'supabase', 'Owner580', 'owner')
    returning id into v_owner;
  insert into app.operators (auth_subject, issuer, display_name, role) values (v_s2, 'supabase', 'Mod580', 'moderator')
    returning id into v_mod;

  -- ================================================================ A. permissions
  perform pg_temp.chk('A1 owner holds users.read, users.correct and users.delete',
    (select count(*) from policy.operator_permissions where role::text = 'owner' and permission like 'users.%') = 3);
  perform pg_temp.chk('A2 no other role holds a users.* permission',
    not exists (select 1 from policy.operator_permissions where permission like 'users.%' and role::text <> 'owner'));
  begin insert into policy.operator_permissions (role, permission) values ('safety_lead', 'users.read');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('A3 the trigger refuses users.* to another role', v_err like '%may only be granted to owner%',
    coalesce(v_err, 'granted'));
  begin perform app.users_search(v_mod, 'Dirtest', 'x'); v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('A4 a moderator is refused the directory', v_err = 'operator_forbidden', coalesce(v_err, 'allowed'));

  -- ================================================================ B. search
  begin perform app.users_search(v_owner, 'Dirtest', ' '); v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B1 a search needs a reason', v_err = 'reason_required', coalesce(v_err, 'allowed'));
  v := app.users_search(v_owner, 'dir580.test@twinnin-dev.invalid', 'TEST-580');
  perform pg_temp.chk('B2 POSITIVE CONTROL: found by email, with the login shown',
    jsonb_array_length(v) = 1 and v -> 0 ->> 'user_id' = v_test::text
    and v -> 0 ->> 'email' = 'dir580.test@twinnin-dev.invalid', v::text);
  v := app.users_search(v_owner, v_real::text, 'TEST-580');
  perform pg_temp.chk('B3 found by user id', jsonb_array_length(v) = 1 and v -> 0 ->> 'display_name' = 'Realperson');
  v := app.users_search(v_owner, 'dirte', 'TEST-580');
  perform pg_temp.chk('B4 found by display-name prefix', exists (select 1 from jsonb_array_elements(v) e
                                                                  where e ->> 'user_id' = v_test::text));
  perform pg_temp.chk('B5 the search is audited with the query KIND and count, never the query',
    exists (select 1 from audit.events where event_type = 'users.searched' and actor_id = v_owner
             and after_state ->> 'query_kind' = 'email' and (after_state ->> 'results')::int = 1
             and position('dir580' in after_state::text) = 0 and reason = 'TEST-580'));

  v := app.users_list(v_owner, 'TEST-580 list', 0);
  perform pg_temp.chk('B6 the full list returns a page with the total, and flags test accounts',
    (v ->> 'total')::bigint = (select count(*) from app.users) and (v ->> 'page_size')::int = 50
    and jsonb_array_length(v -> 'users') <= 50
    and exists (select 1 from jsonb_array_elements(v -> 'users') e
                 where e ->> 'user_id' = v_test::text and (e ->> 'test_account')::boolean)
    and exists (select 1 from jsonb_array_elements(v -> 'users') e
                 where e ->> 'user_id' = v_real::text and not (e ->> 'test_account')::boolean), left(v::text, 300));
  perform pg_temp.chk('B7 each page viewed is audited with its reason, offset and count',
    exists (select 1 from audit.events where event_type = 'users.listed' and actor_id = v_owner
             and reason = 'TEST-580 list' and (after_state ->> 'offset')::int = 0));
  v := app.users_list(v_owner, null, 0, 'created', 'asc');
  perform pg_temp.chk('B9 0121: the list needs NO reason, and is still audited',
    jsonb_array_length(v -> 'users') > 0
    and exists (select 1 from audit.events where event_type = 'users.listed' and actor_id = v_owner
                 and reason = 'no reason given (optional for the list, 0121)'
                 and after_state ->> 'dir' = 'asc'));
  perform pg_temp.chk('B10 created ascending puts the oldest account first',
    (v -> 'users' -> 0 ->> 'created_at')::timestamptz = (select min(created_at) from app.users));
  v := app.users_list(v_owner, null, 0, 'login', 'asc');
  perform pg_temp.chk('B11 login ascending is alphabetical by email (else phone)',
    (select bool_and(coalesce(a1, '') <= coalesce(a2, '')) from (
       select lower(coalesce(e ->> 'email', e ->> 'phone')) a1,
              lead(lower(coalesce(e ->> 'email', e ->> 'phone'))) over (order by n) a2
         from jsonb_array_elements(v -> 'users') with ordinality x(e, n)) z where a2 is not null));
  v := app.users_list(v_owner, null, 0, 'login', 'desc');
  perform pg_temp.chk('B12 login descending is the reverse',
    (select bool_and(coalesce(a1, '') >= coalesce(a2, '')) from (
       select lower(coalesce(e ->> 'email', e ->> 'phone')) a1,
              lead(lower(coalesce(e ->> 'email', e ->> 'phone'))) over (order by n) a2
         from jsonb_array_elements(v -> 'users') with ordinality x(e, n)) z where a2 is not null));
  begin perform app.users_list(v_owner, null, 0, 'password', 'asc'); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B13 an unknown sort is refused, never guessed', v_err = 'sort_invalid', coalesce(v_err, 'sorted'));
  begin perform app.users_list(v_mod, 'x', 0); v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B8 a moderator is refused the full list', v_err = 'operator_forbidden', coalesce(v_err, 'listed'));

  -- ================================================================ C. record
  v := app.user_record(v_owner, v_test, 'TEST-580 view');
  perform pg_temp.chk('C1 the record shows the login identifier and an age BAND',
    v -> 'login' ->> 'email' = 'dir580.test@twinnin-dev.invalid' and v -> 'account' ->> 'age_band' is not null, v::text);
  perform pg_temp.chk('C2 it NEVER carries the date of birth, messages, answers or location',
    position('1996-01-01' in v::text) = 0
    and not (v ? 'messages') and not (v ? 'answers') and not (v ? 'location') and not (v ? 'date_plans'));
  perform pg_temp.chk('C3 it marks a synthetic account as a test account', (v ->> 'test_account')::boolean = true);
  perform pg_temp.chk('C4 ...and a real one as not', (app.user_record(v_owner, v_real, 'TEST-580') ->> 'test_account')::boolean = false);
  perform pg_temp.chk('C5 opening a record is audited', exists (select 1 from audit.events where event_type = 'users.viewed'
                                                                 and subject_id = v_test::text and reason = 'TEST-580 view'));

  -- ================================================================ D. corrections
  perform app.user_correct(v_owner, v_test, 'display_name', 'Dirtest Two', 'TEST-580 rename');
  perform pg_temp.chk('D1 the display name is corrected and audited without the new value',
    (select display_name from app.profiles where user_id = v_test) = 'Dirtest Two'
    and exists (select 1 from audit.events where event_type = 'users.corrected' and subject_id = v_test::text
                 and after_state ->> 'field' = 'display_name' and position('Dirtest Two' in after_state::text) = 0));
  begin perform app.user_correct(v_owner, v_test, 'bio', 'I love Twinnin', 'x'); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('D2 an operator may NOT write new words into a bio', v_err = 'bio_may_only_be_cleared_or_trimmed',
    coalesce(v_err, 'written'));
  perform app.user_correct(v_owner, v_test, 'bio', 'Likes hiking', 'TEST-580 trim');
  perform pg_temp.chk('D3 POSITIVE CONTROL: a bio may be trimmed', (select bio from app.profiles where user_id = v_test) = 'Likes hiking');
  perform app.user_correct(v_owner, v_test, 'bio', '', 'TEST-580 clear');
  perform pg_temp.chk('D4 ...or cleared', (select bio from app.profiles where user_id = v_test) is null);
  begin perform app.user_correct(v_owner, v_test, 'locale', 'de-DE', 'x'); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('D5 an unsupported locale is refused', v_err = 'value_invalid', coalesce(v_err, 'set'));
  begin perform app.user_correct(v_owner, v_test, 'declared_birth_date', '2000-01-01', 'x'); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('D6 the date of birth is NOT correctable', v_err = 'field_not_correctable', coalesce(v_err, 'set'));
  perform app.user_reject_photo(v_owner, v_photo, 'TEST-580 photo');
  perform pg_temp.chk('D7 an approved photo is taken down (rejected, with operator and reason), and audited',
    (select state::text = 'rejected' and reviewed_by like 'operator:%' and review_reason = 'TEST-580 photo'
       from app.profile_media where id = v_photo)
    and exists (select 1 from audit.events where event_type = 'users.photo_rejected' and subject_id = v_test::text));
  v_state := app.user_require_age_check(v_owner, v_test, 'TEST-580 recheck')::text;
  perform pg_temp.chk('D8 age eligibility can be REMOVED, to additional_required',
    v_state = 'additional_required' and (select age_eligibility_state::text from app.users where id = v_test) = 'additional_required');
  perform pg_temp.chk('D9 there is no function that makes an account eligible from the directory',
    not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                 where n.nspname = 'app' and p.proname like 'user%' and p.proname like '%eligib%'));

  -- ================================================================ E. delete
  -- 0119: both accounts hold append-only age evidence, as 1,170 DEV test accounts do.
  insert into app.age_eligibility_evidence (user_id, method_class, satisfied, jurisdiction_code, policy_id, policy_version)
  select x, (enum_range(null::policy.av_method_class))[1], true, 'CA-ON', v_ver,
         (select version from policy.versions where id = v_ver)
    from unnest(array[v_test, v_real]) x;
  -- The marker alone never opens a REAL person's evidence (the synthetic test is the control, not the marker).
  perform set_config('twinnin.test_account_delete', v_real::text, true);
  begin delete from app.age_eligibility_evidence where user_id = v_real; v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform set_config('twinnin.test_account_delete', '', true);
  perform pg_temp.chk('E0 a REAL account''s age evidence stays append-only, even with the marker set',
    v_err like 'append-only: DELETE is not permitted%', coalesce(v_err, 'deleted'));
  begin delete from app.age_eligibility_evidence where user_id = v_test; v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('E0b ...and a TEST account''s evidence is append-only outside the test-account delete',
    v_err like 'append-only: DELETE is not permitted%', coalesce(v_err, 'deleted'));
  begin perform app.delete_test_account(v_owner, v_real, 'TEST-580'); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('E1 a REAL account is refused (only privacy.execute_account_deletion may remove one)',
    v_err = 'not_a_test_account' and exists (select 1 from auth.users where id = v_real), coalesce(v_err, 'deleted'));
  begin perform app.delete_test_account(v_mod, v_test, 'TEST-580'); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('E2 a moderator may not delete', v_err = 'operator_forbidden', coalesce(v_err, 'deleted'));
  perform app.delete_test_account(v_owner, v_test, 'TEST-580 delete');
  perform pg_temp.chk('E3 POSITIVE CONTROL: a synthetic account WITH age evidence is deleted, with its app data',
    not exists (select 1 from auth.users where id = v_test) and not exists (select 1 from app.users where id = v_test)
    and not exists (select 1 from app.age_eligibility_evidence where user_id = v_test));
  perform pg_temp.chk('E4 ...and the deletion is audited with the evidence rows it removed',
    exists (select 1 from audit.events where event_type = 'users.test_account_deleted' and subject_id = v_test::text
             and (after_state ->> 'age_evidence_rows_removed')::int = 1));
  perform pg_temp.chk('E5 the real account''s evidence is untouched',
    (select count(*) from app.age_eligibility_evidence where user_id = v_real) = 1);
  begin update app.age_eligibility_evidence set satisfied = false where user_id = v_real; v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('E6 evidence UPDATE stays refused unconditionally', v_err like 'append-only: UPDATE%',
    coalesce(v_err, 'updated'));

  -- ================================================================ F. grants
  perform pg_temp.chk('F1 no client role can execute a directory function',
    not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                 where n.nspname = 'app'
                   and p.proname in ('users_search', 'users_list', 'user_record', 'user_correct', 'user_reject_photo',
                                     'user_require_age_check', 'delete_test_account', 'is_synthetic_account')
                   and (has_function_privilege('authenticated', p.oid, 'execute')
                        or has_function_privilege('anon', p.oid, 'execute'))));
end $$;

-- ------------------------------------------------------------------ report (failures sort last, for the runner excerpt)
select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by ok desc, name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '580_user_directory: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '580_user_directory FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: the owner finds, views, corrects and deletes test accounts; every step is audited';
end $$;

rollback;
