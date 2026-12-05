-- 090_attempt_mapping.sql
-- The provider_ref -> user mapping, and the concurrency defect it was added to prevent.
--
-- The first draft of the assurance callback resolved the user by taking "the most recent
-- pending user". Under concurrency that verifies the WRONG PERSON. This suite pins the
-- correct behaviour so the shortcut cannot come back.
--
-- Also asserts that no test fixtures are present in a production-like database.

\set ON_ERROR_STOP on

begin;

select fixtures.seed_policy('CA-ON');

create temporary table t (k text primary key, v uuid);

do $$
declare a uuid; b uuid;
begin
  a := fixtures.seed_user('CA-ON', 'attempt_a', false);
  b := fixtures.seed_user('CA-ON', 'attempt_b', false);
  insert into t values ('a', a), ('b', b);
end;
$$;

-- ---------------------------------------------------------------- concurrent attempts
do $$
declare
  a uuid := (select v from t where k = 'a');
  b uuid := (select v from t where k = 'b');
  r record;
begin
  -- Two users start an attempt in the same window. Both are 'pending' simultaneously —
  -- precisely the situation in which "most recent pending user" picks the wrong one.
  perform app.open_assurance_attempt(a, 'stub_ref_aaaaaaaa', 'credit_reference');
  perform app.set_verification_state(a, 'pending', 'service');

  perform app.open_assurance_attempt(b, 'stub_ref_bbbbbbbb', 'credit_reference');
  perform app.set_verification_state(b, 'pending', 'service');

  -- A's outcome must resolve to A, regardless of who started most recently.
  select * into r from app.consume_assurance_attempt('stub_ref_aaaaaaaa');
  if r.user_id is distinct from a then
    raise exception 'provider ref for A resolved to the wrong user';
  end if;

  select * into r from app.consume_assurance_attempt('stub_ref_bbbbbbbb');
  if r.user_id is distinct from b then
    raise exception 'provider ref for B resolved to the wrong user';
  end if;

  raise notice 'PASS: each provider reference resolves to exactly its own user';
end;
$$;

-- ---------------------------------------------------------------- consumed once
do $$
declare
  u uuid;
  r record;
  v_rows integer;
begin
  u := fixtures.seed_user('CA-ON', 'attempt_once', false);
  perform app.open_assurance_attempt(u, 'stub_ref_cccccccc', 'credit_reference');

  select count(*) into v_rows from app.consume_assurance_attempt('stub_ref_cccccccc');
  if v_rows <> 1 then
    raise exception 'first consume returned % rows, expected 1', v_rows;
  end if;

  -- A duplicate delivery claims nothing. This is what makes the callback idempotent
  -- without needing a separate dedupe table.
  select count(*) into v_rows from app.consume_assurance_attempt('stub_ref_cccccccc');
  if v_rows <> 0 then
    raise exception 'a consumed attempt was claimed a second time';
  end if;

  raise notice 'PASS: an attempt is consumed exactly once, so duplicate deliveries are inert';
end;
$$;

-- ---------------------------------------------------------------- unknown and expired
do $$
declare u uuid; v_rows integer;
begin
  select count(*) into v_rows from app.consume_assurance_attempt('stub_ref_nonexistent');
  if v_rows <> 0 then
    raise exception 'an unknown provider reference was claimable';
  end if;

  u := fixtures.seed_user('CA-ON', 'attempt_expired', false);
  perform app.open_assurance_attempt(u, 'stub_ref_dddddddd', 'credit_reference');
  update app.assurance_attempts
     set expires_at = now() - interval '1 minute' where provider_ref = 'stub_ref_dddddddd';

  select count(*) into v_rows from app.consume_assurance_attempt('stub_ref_dddddddd');
  if v_rows <> 0 then
    raise exception 'an expired attempt was claimable';
  end if;

  raise notice 'PASS: unknown and expired references are both unclaimable, identically';
end;
$$;

-- ---------------------------------------------------------------- stranded users
do $$
declare u uuid; v_expired integer;
begin
  u := fixtures.seed_user('CA-ON', 'attempt_stranded', false);
  perform app.open_assurance_attempt(u, 'stub_ref_eeeeeeee', 'credit_reference');
  perform app.set_verification_state(u, 'pending', 'service');
  update app.assurance_attempts
     set expires_at = now() - interval '2 hours' where provider_ref = 'stub_ref_eeeeeeee';

  v_expired := app.expire_assurance_attempts();
  if v_expired < 1 then
    raise exception 'the expiry job did not release a stranded pending user';
  end if;

  -- Returned to the start so they can retry, not left in limbo.
  if (select verification_state from app.users where id = u) <> 'unverified' then
    raise exception 'a stranded user was not returned to unverified';
  end if;
  if not exists (
    select 1 from audit.events
     where subject_id = u::text
       and event_type = 'verification_state.changed'
       and reason like '%expired%'
  ) then
    raise exception 'the expiry was not audited';
  end if;

  raise notice 'PASS: a stranded pending user is released and the release is audited';
end;
$$;

-- ---------------------------------------------------------------- ref never exposed
do $$
begin
  -- A user who could read their own provider_ref could replay it.
  if exists (
    select 1 from information_schema.role_table_grants
     where table_schema = 'app' and table_name = 'assurance_attempts'
       and grantee in ('anon', 'authenticated')
  ) then
    raise exception 'app.assurance_attempts is client-readable; a ref could be replayed';
  end if;
  if exists (
    select 1 from pg_policies
     where schemaname = 'app' and tablename = 'assurance_attempts'
  ) then
    raise exception 'app.assurance_attempts has an RLS policy; it should have none';
  end if;

  raise notice 'PASS: the provider reference is server-held and unreachable by a client';
end;
$$;

rollback;

-- ---------------------------------------------------------------- fixtures absent
-- Outside the transaction: this one is about the database as it stands.
do $$
begin
  if current_setting('twinnin.environment', true) = 'production'
     and exists (select 1 from pg_namespace where nspname = 'fixtures') then
    raise exception 'TEST FIXTURES ARE INSTALLED IN A PRODUCTION DATABASE';
  end if;
  raise notice 'PASS: fixtures are absent from, or irrelevant to, this database';
end;
$$;
