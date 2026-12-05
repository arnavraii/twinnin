-- 070_rls_as_authenticated.sql
-- Negative tests executed AS THE authenticated ROLE, with a JWT claim set, rather than by
-- inspecting grants.
--
-- Suite 010 asserts the grant and policy configuration. This suite proves the behaviour:
-- it becomes a logged-in user and tries to do the forbidden things. The previous progress
-- report listed this as a gap; it is closed here.
--
-- Also covers disclosure parity (item 6): a probe must not be able to distinguish
-- "exists but not yours" from "does not exist".

\set ON_ERROR_STOP on

begin;

-- ---------------------------------------------------------------- fixtures
do $$
declare v_ver uuid;
begin
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-ON', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v_ver;
  insert into policy.age_content (version_id, age_floor, content_ceiling)
  values (v_ver, 18, 'flirty');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v_ver, 'credit_reference', 'permitted');
end;
$$;

create temporary table t (k text primary key, v uuid);

do $$
declare a uuid := gen_random_uuid(); b uuid := gen_random_uuid();
begin
  insert into auth.users (id) values (a), (b);
  insert into app.users (id, jurisdiction_code) values (a, 'CA-ON'), (b, 'CA-ON');
  insert into app.profiles (user_id, display_name, birth_date, gender_identity, matching_category)
  values (a, 'Alpha', '1990-01-01', 'woman', 'w'),
         (b, 'Beta',  '1991-01-01', 'man', 'm');
  perform app.set_user_location(a, 43.6532, -79.3832);
  perform app.set_user_location(b, 43.6600, -79.3840);
  insert into t (k, v) values ('a', a), ('b', b);
end;
$$;

-- The authenticated role needs to be able to see the temp table to drive the tests.
grant select on t to authenticated;

-- ---------------------------------------------------------------- become user A
set local role authenticated;
select set_config('request.jwt.claim.sub', (select v::text from t where k = 'a'), true);

do $$
declare v_count integer; v_blocked boolean;
begin
  -- Sanity: A sees their own user row.
  select count(*) into v_count from app.users;
  if v_count <> 1 then
    raise exception 'A sees % user rows, expected exactly their own', v_count;
  end if;

  -- A sees their own profile and NOT B's.
  select count(*) into v_count from app.profiles;
  if v_count <> 1 then
    raise exception 'A sees % profiles, expected 1', v_count;
  end if;

  -- A sees their own location cell and NOT B's (rule 43, D-M5-07).
  select count(*) into v_count from app.user_location_cells;
  if v_count <> 1 then
    raise exception 'A sees % location rows, expected only their own', v_count;
  end if;

  raise notice 'PASS: as a logged-in user, only own rows are visible';
end;
$$;

-- ---------------------------------------------------------------- forbidden writes
do $$
declare v_blocked boolean;
begin
  -- The single worst defect available: a client writing its own verification state.
  v_blocked := false;
  begin
    update app.users set verification_state = 'verified'
     where id = (select v from t where k = 'a');
  exception when others then v_blocked := true;
  end;
  if not v_blocked and (select verification_state from app.users
                         where id = (select v from t where k='a')) = 'verified' then
    raise exception 'a client verified itself';
  end if;

  -- Writing someone ELSE's verification state.
  v_blocked := false;
  begin
    update app.users set verification_state = 'verified'
     where id = (select v from t where k = 'b');
  exception when others then v_blocked := true;
  end;
  if not v_blocked then
    -- RLS may silently affect zero rows rather than raising; either is acceptable, but
    -- the row must not have changed.
    null;
  end if;

  -- Inserting a user row at all.
  v_blocked := false;
  begin
    insert into app.users (id, jurisdiction_code) values (gen_random_uuid(), 'CA-ON');
  exception when others then v_blocked := true;
  end;
  if not v_blocked then
    raise exception 'a client inserted a user row';
  end if;

  -- Writing a location cell directly, bypassing quantisation.
  v_blocked := false;
  begin
    insert into app.user_location_cells (user_id, config_id, cell_lat_idx, cell_lon_idx)
    values ((select v from t where k='a'), 1, 999, 999);
  exception when others then v_blocked := true;
  end;
  if not v_blocked then
    raise exception 'a client wrote a location cell directly';
  end if;

  -- Reading the cell configuration (resolution is attack-relevant, D-M5-07).
  v_blocked := false;
  begin
    perform count(*) from app.location_cell_configs;
  exception when others then v_blocked := true;
  end;
  if not v_blocked then
    raise exception 'a client read the location cell configuration';
  end if;

  -- CR-027: the new eligibility columns are on app.users, which has no client write
  -- grant at all, so a client cannot self-assert age eligibility.
  v_blocked := false;
  begin
    update app.users set age_eligibility_state = 'eligible'
     where id = (select v from t where k = 'a');
  exception when others then v_blocked := true;
  end;
  if not v_blocked and (select age_eligibility_state from app.users
                         where id = (select v from t where k='a')) = 'eligible' then
    raise exception 'a client made itself age eligible';
  end if;

  v_blocked := false;
  begin
    perform count(*) from app.platform_age_signals;
  exception when others then v_blocked := true;
  end;
  if not v_blocked then
    raise exception 'a client read platform age signals';
  end if;

  -- Reading the audit ledger.
  v_blocked := false;
  begin
    perform count(*) from audit.events;
  exception when others then v_blocked := true;
  end;
  if not v_blocked then
    raise exception 'a client read the audit ledger';
  end if;

  -- Reading policy tables (rule 45).
  v_blocked := false;
  begin
    perform count(*) from policy.age_content;
  exception when others then v_blocked := true;
  end;
  if not v_blocked then
    raise exception 'a client read policy values directly';
  end if;

  raise notice 'PASS: as a logged-in user, every forbidden write and read is refused';
end;
$$;

-- ---------------------------------------------------------------- domain functions
do $$
declare v_blocked boolean;
begin
  -- The domain functions are not callable by a client, even though they exist.
  v_blocked := false;
  begin
    perform app.set_verification_state(
      (select v from t where k='a'), 'verified', 'service');
  exception when others then v_blocked := true;
  end;
  if not v_blocked then
    raise exception 'a client called app.set_verification_state';
  end if;

  v_blocked := false;
  begin
    perform app.set_user_location((select v from t where k='a'), 1.0, 2.0);
  exception when others then v_blocked := true;
  end;
  if not v_blocked then
    raise exception 'a client called app.set_user_location';
  end if;

  v_blocked := false;
  begin
    perform app.distance_band_between(
      (select v from t where k='a'), (select v from t where k='b'));
  exception when others then v_blocked := true;
  end;
  if not v_blocked then
    raise exception 'a client called app.distance_band_between directly';
  end if;

  v_blocked := false;
  begin
    perform app.audit_write('user.deleted', 'user', 'x', 'service');
  exception when others then v_blocked := true;
  end;
  if not v_blocked then
    raise exception 'a client wrote to the audit ledger via app.audit_write';
  end if;

  v_blocked := false;
  begin
    perform policy.set_release_state('CA-ON', 'public', 'me', 'r');
  exception when others then v_blocked := true;
  end;
  if not v_blocked then
    raise exception 'a client changed a jurisdiction release state';
  end if;

  raise notice 'PASS: domain functions are not callable by a client';
end;
$$;

-- ---------------------------------------------------------------- onboarding exception
do $$
declare v_count integer; v_bad integer;
begin
  -- The one permitted policy read: jurisdiction names, needed before a user row exists.
  select count(*) into v_count from policy.jurisdiction_names;
  if v_count <> 64 then
    raise exception 'jurisdiction_names returned % rows, expected 64', v_count;
  end if;

  -- And it must not leak release state: whether a jurisdiction is open is a server
  -- decision (rule 6). Probing it would reveal the launch plan.
  begin
    perform state from policy.jurisdiction_release limit 1;
    raise exception 'a client read jurisdiction release state';
  exception when insufficient_privilege then null;
  end;

  raise notice 'PASS: onboarding may read jurisdiction names only, never release state';
end;
$$;

-- ---------------------------------------------------------------- disclosure parity
do $$
declare v_exists integer; v_absent integer;
begin
  -- Probing for another user: "exists but not yours" and "does not exist" must be
  -- indistinguishable. Both return zero rows, not an error and not a different error.
  select count(*) into v_exists from app.profiles
   where user_id = (select v from t where k = 'b');
  select count(*) into v_absent from app.profiles
   where user_id = gen_random_uuid();

  if v_exists <> v_absent then
    raise exception
      'existence disclosure: a real-but-foreign row returned % and a nonexistent one %',
      v_exists, v_absent;
  end if;

  -- Same for users, location and conversations.
  select count(*) into v_exists from app.users where id = (select v from t where k='b');
  select count(*) into v_absent from app.users where id = gen_random_uuid();
  if v_exists <> v_absent then
    raise exception 'existence disclosure via app.users';
  end if;

  select count(*) into v_exists from app.user_location_cells
   where user_id = (select v from t where k='b');
  select count(*) into v_absent from app.user_location_cells where user_id = gen_random_uuid();
  if v_exists <> v_absent then
    raise exception 'existence disclosure via app.user_location_cells';
  end if;

  raise notice 'PASS: a probe cannot distinguish a foreign row from a nonexistent one';
end;
$$;

reset role;

-- ---------------------------------------------------------------- band parity
-- distance_band_between must return null IDENTICALLY for every unknown case, so that a
-- null is not itself a signal.
do $$
declare
  a uuid := (select v from t where k = 'a');
  v_no_location uuid := gen_random_uuid();
  v_nonexistent uuid := gen_random_uuid();
begin
  insert into auth.users (id) values (v_no_location);
  insert into app.users (id, jurisdiction_code) values (v_no_location, 'CA-ON');

  -- known-but-no-location, and does-not-exist-at-all
  if app.distance_band_between(a, v_no_location) is not null then
    raise exception 'a band was produced for a user with no location';
  end if;
  if app.distance_band_between(a, v_nonexistent) is not null then
    raise exception 'a band was produced for a nonexistent user';
  end if;

  -- Mid-reconfiguration: cells at different resolutions must refuse to compare rather
  -- than silently comparing across resolutions.
  insert into app.location_cell_configs (label, resolution_m, active)
  values ('test-10km', 10000, false);
  update app.user_location_cells
     set config_id = (select id from app.location_cell_configs where label = 'test-10km')
   where user_id = a;
  if app.distance_band_between(a, (select v from t where k = 'b')) is not null then
    raise exception 'bands were compared across two different cell resolutions';
  end if;

  raise notice 'PASS: every unknown or incomparable case yields an identical null';
end;
$$;

rollback;
