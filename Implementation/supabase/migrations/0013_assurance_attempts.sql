-- 0013_assurance_attempts.sql
-- In-flight assurance attempts: an exact provider_ref -> user mapping.
--
-- Why this exists: the first draft of the assurance callback resolved the user by taking
-- "the most recent pending user", because the provider reference was minted at start time
-- and then thrown away. Under any concurrency that verifies the WRONG PERSON — two users
-- starting an attempt within the same window could have their outcomes swapped. That is a
-- catastrophic defect in a product where verification gates everything, and it is the kind
-- of thing a placeholder quietly becomes permanent.
--
-- Fixed forward with an explicit mapping. Spec: FDD E5, rule 42.

begin;

create table app.assurance_attempts (
  provider_ref    text primary key,
  user_id         uuid not null references app.users(id) on delete cascade,
  method_class    policy.av_method_class not null,
  jurisdiction_code text not null references policy.jurisdictions(code),

  policy_id       uuid not null,
  policy_version  integer not null,

  started_at      timestamptz not null default now(),
  -- set when a result has been recorded against it; a consumed attempt cannot be reused
  consumed_at     timestamptz,
  expires_at      timestamptz not null default now() + interval '1 hour',

  constraint attempts_ref_fmt check (provider_ref ~ '^[A-Za-z0-9_.:-]{8,200}$')
);

comment on table app.assurance_attempts is
  'The provider reference is SERVER-HELD and never returned to the client, so an attacker
   cannot present a reference they were shown. One row per attempt, consumed exactly once.';

create index assurance_attempts_user_idx on app.assurance_attempts (user_id, started_at desc);
create index assurance_attempts_open_idx on app.assurance_attempts (expires_at)
  where consumed_at is null;

create or replace function app.open_assurance_attempt(
  p_user_id      uuid,
  p_provider_ref text,
  p_method_class policy.av_method_class
)
returns void
language plpgsql
security definer
set search_path = app, policy, pg_temp
as $$
declare
  v_user   app.users;
  v_policy policy.resolved;
begin
  select * into v_user from app.users where id = p_user_id;
  if v_user.id is null then
    raise exception 'unknown user' using errcode = 'no_data_found';
  end if;
  v_policy := policy.resolve(v_user.jurisdiction_code);

  insert into app.assurance_attempts
    (provider_ref, user_id, method_class, jurisdiction_code, policy_id, policy_version)
  values (p_provider_ref, p_user_id, p_method_class, v_user.jurisdiction_code,
          v_policy.policy_id, v_policy.policy_version);
end;
$$;

-- Resolve and consume in one statement, so a duplicate callback delivery cannot be
-- processed twice even if two deliveries arrive concurrently.
create or replace function app.consume_assurance_attempt(p_provider_ref text)
returns table (user_id uuid, method_class policy.av_method_class)
language plpgsql
security definer
set search_path = app, pg_temp
as $$
begin
  return query
  update app.assurance_attempts a
     set consumed_at = now()
   where a.provider_ref = p_provider_ref
     and a.consumed_at is null
     and a.expires_at > now()
  returning a.user_id, a.method_class;
end;
$$;

-- Expired, unconsumed attempts are abandoned. Policy-driven cleanup, like everything else.
create or replace function app.expire_assurance_attempts(p_limit integer default 500)
returns integer
language plpgsql
security definer
set search_path = app, audit, pg_temp
as $$
declare
  v_count integer := 0;
  v_row   record;
begin
  for v_row in
    select a.provider_ref, a.user_id, a.policy_id, a.policy_version
      from app.assurance_attempts a
      join app.users u on u.id = a.user_id
     where a.consumed_at is null
       and a.expires_at <= now()
       and u.verification_state = 'pending'
     limit p_limit
  loop
    -- pending -> unverified is a legal edge for the service (migration 0010)
    perform app.set_verification_state(
      p_user_id => v_row.user_id,
      p_new_state => 'unverified',
      p_actor_type => 'job',
      p_reason => 'assurance attempt expired without an outcome');

    update app.assurance_attempts
       set consumed_at = now()
     where provider_ref = v_row.provider_ref;

    v_count := v_count + 1;
  end loop;
  return v_count;
end;
$$;

revoke all on function app.open_assurance_attempt from public, anon, authenticated;
revoke all on function app.consume_assurance_attempt from public, anon, authenticated;
revoke all on function app.expire_assurance_attempts from public, anon, authenticated;

alter table app.assurance_attempts enable row level security;
-- No policies and no grants: the reference must never reach a client (see the table
-- comment). A user who could read their own provider_ref could replay it.

commit;
