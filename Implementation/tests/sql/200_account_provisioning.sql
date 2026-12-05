-- 200_account_provisioning.sql
-- CR-035. Account provisioning: the domain identity an authenticated user did not have.
--
-- THE DEFECT THIS SUITE EXISTS FOR. `authenticate()` requires a row in `app.users` and
-- nothing created one. An account made through the app held a valid session and could
-- reach no domain endpoint at all. It stayed invisible because every suite before this
-- one seeds `app.users` directly in SQL — so this suite does the opposite, deliberately,
-- and never pre-seeds the row it is testing the creation of. That is rule 74's shape: a
-- test whose subject is already present proves nothing about how it got there.
--
-- Paired throughout: §A provisions successfully FIRST, and every negative afterwards
-- removes exactly one prerequisite from that working configuration. A suite in which
-- provisioning never succeeds would pass just as happily with the function deleted.

\set ON_ERROR_STOP on

begin;

-- ---------------------------------------------------------------- §A the happy path
do $$
declare
  v_ver uuid; a uuid := gen_random_uuid();
  r record; n_before bigint; n_after bigint;
begin
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-ON', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v_ver;
  insert into policy.age_content (version_id, age_floor, content_ceiling)
  values (v_ver, 18, 'chemistry');

  -- An Auth identity with NO app.users row. This is the state the defect stranded.
  insert into auth.users (id) values (a);
  if exists (select 1 from app.users where id = a) then
    raise exception 'the fixture pre-seeded the row this suite exists to create';
  end if;

  select count(*) into n_before from audit.events where event_type = 'user.provisioned';

  select * into r from app.provision_user(a, 'CA-ON', 'en-CA');

  if r.user_id <> a then raise exception 'provisioned the wrong identity'; end if;
  if not r.created then raise exception 'a first provision reported created=false'; end if;
  if r.jurisdiction_code <> 'CA-ON' then raise exception 'jurisdiction not recorded'; end if;

  -- (1) the row exists.
  if not exists (select 1 from app.users where id = a) then
    raise exception 'provisioning did not create the domain user';
  end if;

  -- (2) PROVISIONING DOES NOT GRANT INTERACTION (rule 63). The whole lifecycle depends
  -- on this: authentication -> provisioning -> age eligibility -> interaction, and
  -- collapsing the last two is how an unverified account becomes discoverable.
  if r.age_eligibility_state <> 'unknown' then
    raise exception 'a freshly provisioned account is not age-eligibility unknown: %',
      r.age_eligibility_state;
  end if;
  if app.is_interactive(a) then
    raise exception 'a freshly provisioned account is INTERACTIVE — rule 14/63 breached';
  end if;

  -- (3) the audit row was written, in the same transaction, naming the service as actor.
  select count(*) into n_after from audit.events where event_type = 'user.provisioned';
  if n_after <> n_before + 1 then
    raise exception 'no audit event for account provisioning (rule 44)';
  end if;
  if not exists (
    select 1 from audit.events
     where event_type = 'user.provisioned' and subject_id = a::text
       and actor_type = 'service' and on_behalf_of = a
  ) then
    raise exception 'the audit row does not record service-as-actor on behalf of the user';
  end if;

  -- (4) the retention classification is recorded on the event, and it is the EXISTING
  -- category for this state. No new period is introduced and none is named here (rule 52).
  if not exists (
    select 1 from audit.events
     where event_type = 'user.provisioned' and subject_id = a::text
       and after_state ->> 'retention_class' = 'abandoned_unverified_account'
  ) then
    raise exception 'the provisioning event does not carry its retention classification';
  end if;
  if not exists (
    select 1 from policy.retention
     where data_category = 'abandoned_unverified_account'
  ) then
    raise notice 'NOTE: no retention row is configured for abandoned_unverified_account in this database; the taxonomy carries the category, the period remains policy data';
  end if;

  raise notice 'PASS: an authenticated identity with no domain user is provisioned, audited transactionally, and is NOT interactive';
end;
$$;

-- ---------------------------------------------------------------- §B idempotence
do $$
declare
  a uuid := gen_random_uuid(); r1 record; r2 record; n bigint;
begin
  insert into auth.users (id) values (a);

  select * into r1 from app.provision_user(a, 'CA-ON', 'en-CA');
  -- The retry a client makes after an uncertain network result. It must reconcile, not
  -- duplicate and not raise: the caller has no way to know whether the first call landed.
  select * into r2 from app.provision_user(a, 'CA-ON', 'en-CA');

  if not r1.created then raise exception 'first call did not create'; end if;
  if r2.created then raise exception 'a retry reported created=true'; end if;
  if r1.user_id <> r2.user_id then
    raise exception 'a retry returned a different domain identity';
  end if;

  select count(*) into n from app.users where id = a;
  if n <> 1 then raise exception 'a retry duplicated the account: % rows', n; end if;

  -- And exactly one audit event, not one per attempt. An append-only ledger that gains a
  -- creation row on every retry stops being a record of what happened.
  select count(*) into n from audit.events
   where event_type = 'user.provisioned' and subject_id = a::text;
  if n <> 1 then raise exception 'a retry wrote a second creation event: % rows', n; end if;

  -- A retry must also survive its jurisdiction closing to NEW registrations: closing
  -- suspends registration, it does not retract accounts that exist.
  update policy.jurisdiction_release set registration_open = false
   where jurisdiction_code = 'CA-ON';
  begin
    select * into r2 from app.provision_user(a, 'CA-ON', 'en-CA');
  exception when others then
    raise exception 'an existing account became unretrievable when registration closed: %', sqlerrm;
  end;
  if r2.created then raise exception 'a closed jurisdiction re-created an account'; end if;
  update policy.jurisdiction_release set registration_open = true
   where jurisdiction_code = 'CA-ON';

  raise notice 'PASS: provisioning is idempotent — one row, one audit event, and an existing account survives its jurisdiction closing';
end;
$$;

-- ---------------------------------------------------------------- §C refusals
do $$
declare
  a uuid := gen_random_uuid(); b uuid := gen_random_uuid(); r record;
begin
  insert into auth.users (id) values (a), (b);

  -- (1) an unknown jurisdiction never becomes a default (rule 67).
  begin
    select * into r from app.provision_user(a, 'CA-ZZ', 'en-CA');
    raise exception 'an unknown jurisdiction provisioned an account';
  exception when foreign_key_violation then null;
  end;

  -- (2) a closed jurisdiction refuses a NEW account. This is the registration gate the
  -- four release states could not express.
  update policy.jurisdiction_release set registration_open = false
   where jurisdiction_code = 'CA-BC';
  begin
    select * into r from app.provision_user(a, 'CA-BC', 'en-CA');
    raise exception 'a closed jurisdiction provisioned a new account';
  exception when check_violation then null;
  end;

  -- Paired positive control (rule 74): the SAME call succeeds once the gate is open, so
  -- the refusal above is the gate and not a broken fixture.
  update policy.jurisdiction_release set registration_open = true
   where jurisdiction_code = 'CA-BC';
  select * into r from app.provision_user(a, 'CA-BC', 'en-CA');
  if not r.created then raise exception 'the positive control did not provision'; end if;

  -- (3) an unsupported locale is refused rather than silently defaulted. A surface is not
  -- complete until it is complete in every required locale (rule 9); a user quietly
  -- assigned en-CA because they asked for something else is a surface that never will be.
  begin
    select * into r from app.provision_user(b, 'CA-ON', 'de-DE');
    raise exception 'an unsupported locale was accepted';
  exception when check_violation then null;
  end;

  -- (4) a deleted account is not resurrected. Deletion is a right that was exercised.
  update app.users set deleted_at = now() where id = a;
  begin
    select * into r from app.provision_user(a, 'CA-BC', 'en-CA');
    raise exception 'a deleted account was re-provisioned into existence';
  exception when unique_violation then null;
  end;

  raise notice 'PASS: unknown jurisdiction, closed registration, unsupported locale and a deleted account are each refused, with a positive control proving the path works';
end;
$$;

-- ---------------------------------------------------------------- §D no client may call it
do $$
begin
  -- Rule 42: the domain layer is the only writer. Provisioning creates the identity every
  -- later authorization decision is made against, so a client reaching it directly would
  -- be a bootstrap bypass around the whole boundary.
  if has_function_privilege('authenticated', 'app.provision_user(uuid,text,text,uuid)', 'execute')
     or has_function_privilege('anon', 'app.provision_user(uuid,text,text,uuid)', 'execute') then
    raise exception 'a client role can provision an account directly';
  end if;

  if has_function_privilege('authenticated', 'app.public_jurisdiction(text)', 'execute')
     or has_function_privilege('anon', 'app.public_jurisdiction(text)', 'execute') then
    raise exception 'a client role can read the jurisdiction projection directly';
  end if;

  -- `anon` reaches neither schema. CR-035 adds a PUBLIC endpoint, and a public endpoint
  -- is exactly the moment someone reaches for a grant to make it easier; the endpoint
  -- goes through the server-side connection instead.
  if has_schema_privilege('anon', 'app', 'usage')
     or has_schema_privilege('anon', 'policy', 'usage') then
    raise exception 'anon holds schema usage it must not have';
  end if;

  -- CORRECTION, recorded rather than quietly fixed (rule 58). This section first also
  -- asserted that `authenticated` holds no USAGE on `app` and `policy`. That assertion
  -- was WRONG, and the implementation was right: 0001 and 0004 grant exactly that, on
  -- purpose, so that explicitly granted read-only views and tables are reachable. Rule
  -- 73's protection is that neither schema is published on the client-facing Data API
  -- (`db_schema = public,graphql_public`), which is configuration this suite cannot see
  -- — `tests/hosted/authorization.sh` is where that is proved, with the schema in hand.
  --
  -- What matters here, and what the original assertion was groping for, is that the new
  -- objects add no client-reachable surface. So: assert the two new functions are
  -- unreachable (above), and that the table behind them gained no write grant.
  if exists (
    select 1 from information_schema.table_privileges
     where grantee in ('authenticated', 'anon')
       and table_schema = 'app' and table_name = 'users'
       and privilege_type in ('INSERT', 'UPDATE', 'DELETE')
  ) then
    raise exception 'a client role can write app.users directly — RLS is not the control (rule 42)';
  end if;

  if exists (
    select 1 from information_schema.table_privileges
     where grantee in ('authenticated', 'anon')
       and table_schema = 'policy' and table_name = 'jurisdiction_release'
  ) then
    raise exception 'a client role can read the release table CR-035 added a column to';
  end if;

  raise notice 'PASS: neither provisioning nor the public projection is reachable by a client role; app.users gained no write grant and the release table stays unreadable';
end;
$$;

-- ---------------------------------------------------------------- §E the public projection
do $$
declare r record; n integer;
begin
  select * into r from app.public_jurisdiction('CA-ON');
  if r.code <> 'CA-ON' then raise exception 'the projection did not resolve'; end if;
  if r.display_name_fr is null then raise exception 'the French display name is missing'; end if;

  -- It returns FOUR columns and no more. `policy` is internal at any grant level
  -- (rule 73): a release state, a gate count or an approver leaking through a PRE-AUTH
  -- endpoint would publish our launch schedule to anyone who asked. Read from the
  -- function's own result type, because information_schema does not describe a
  -- set-returning function as a table.
  select count(*) into n
    from pg_proc p
    join pg_namespace ns on ns.oid = p.pronamespace
    cross join lateral unnest(
      string_to_array(pg_get_function_result(p.oid), ',')) as col
   where ns.nspname = 'app' and p.proname = 'public_jurisdiction';
  if n <> 4 then
    raise exception 'the public projection returns % columns, not 4 — something new is exposed', n;
  end if;

  -- An unknown code returns no row rather than raising, so the endpoint above it answers
  -- "not available" identically for unknown and closed, and cannot be used to enumerate.
  if exists (select 1 from app.public_jurisdiction('CA-ZZ')) then
    raise exception 'an unknown jurisdiction resolved';
  end if;

  raise notice 'PASS: the public projection exposes a display name and two booleans, never the release state, and an unknown code is indistinguishable from a closed one';
end;
$$;

rollback;
