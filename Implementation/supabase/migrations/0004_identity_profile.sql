-- 0004_identity_profile.sql
-- Identity, profile, and the verification state that gates everything.
--
-- Spec: FDD B1 / TDD B13, FDD E1 / TDD E1. Rules 14, 15, 42.
--
-- Progressive onboarding (rule 14): jurisdiction resolves before account creation;
-- account and profile are built before age assurance; assurance is required before
-- discoverability or any interaction. An unverified account is INERT AND INVISIBLE.

begin;

create table app.users (
  id                 uuid primary key references auth.users(id) on delete cascade,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),

  -- jurisdiction is an identifier, never a coordinate (rule 43)
  jurisdiction_code  text not null references policy.jurisdictions(code),
  locale             text not null default 'en-CA',

  verification_state app.verification_state not null default 'unverified',
  verified_at        timestamptz,

  -- the policy version under which verification was decided (rule 45)
  verification_policy_id      uuid,
  verification_policy_version integer,

  -- comfort is a CEILING, never a starting level (rule 15)
  comfort_ceiling    app.intensity_level not null default 'icebreaker',

  last_active_at     timestamptz,
  deleted_at         timestamptz,

  constraint users_locale_supported check (locale in ('en-CA', 'en-US', 'fr-CA')),
  constraint users_verified_has_timestamp
    check ((verification_state = 'verified') = (verified_at is not null)),
  constraint users_verified_names_policy
    check (verification_state <> 'verified'
           or (verification_policy_id is not null and verification_policy_version is not null)),
  constraint users_comfort_excludes_spicy check (comfort_ceiling <> 'spicy')
);

comment on constraint users_verified_names_policy on app.users is
  'A verification decision that cannot name its policy version is not auditable and is a
   defect (FDD E4). Enforced in the schema.';

create index users_jurisdiction_idx on app.users (jurisdiction_code)
  where deleted_at is null;
create index users_unverified_idx on app.users (created_at)
  where verification_state = 'unverified' and deleted_at is null;

create trigger users_touch before update on app.users
  for each row execute function app.touch_updated_at();

-- ---------------------------------------------------------------- profile
create table app.profiles (
  user_id        uuid primary key references app.users(id) on delete cascade,
  display_name   text not null,
  birth_date     date not null,
  bio            text,

  -- separate identity and preference fields, broad identity options (M0 D-a)
  gender_identity      text not null,
  gender_self_describe text,
  -- hidden matching category paired with self_describe (M0 10.1); never displayed
  matching_category    text not null,

  updated_at     timestamptz not null default now(),

  constraint profiles_display_name_len check (char_length(display_name) between 1 and 40),
  constraint profiles_bio_len check (bio is null or char_length(bio) <= 500),
  constraint profiles_self_describe_pairing
    check (gender_identity <> 'self_describe' or gender_self_describe is not null)
);

comment on column app.profiles.matching_category is
  'Hidden matching category paired with self_describe identity (M0 10.1). Never exposed
   to any user, including its owner.';
comment on column app.profiles.birth_date is
  'Claimed date of birth. NOT age assurance: the 18+ floor is established by assurance
   (app.assurance_results), never by self-report. Server-authoritative (rule 6).';

create trigger profiles_touch before update on app.profiles
  for each row execute function app.touch_updated_at();

create table app.profile_preferences (
  user_id            uuid primary key references app.users(id) on delete cascade,
  seeking_genders    text[] not null default '{}',
  age_min            smallint not null default 18,
  age_max            smallint not null default 99,
  max_distance_km    smallint not null default 25,
  updated_at         timestamptz not null default now(),

  constraint prefs_age_floor check (age_min >= 18),
  constraint prefs_age_ordered check (age_max >= age_min),
  constraint prefs_distance_range check (max_distance_km between 1 and 500)
);

-- 84 controlled tags in 8 categories (M1 interest taxonomy)
create table app.interest_tags (
  code        text primary key,
  category    text not null,
  label_en    text not null,
  label_fr    text not null,
  sort_order  smallint not null default 0,
  active      boolean not null default true,

  constraint interest_tags_code_fmt check (code ~ '^[a-z][a-z0-9_]{1,47}$')
);

create table app.profile_interests (
  user_id  uuid not null references app.users(id) on delete cascade,
  tag_code text not null references app.interest_tags(code),
  primary key (user_id, tag_code)
);

-- ---------------------------------------------------------------- domain functions
-- Composite: state change + audit row in one function body, so they share a transaction
-- by construction (rule 44). This is why the audit guarantee holds without a caller
-- having to remember it.
create or replace function app.set_verification_state(
  p_user_id         uuid,
  p_new_state       app.verification_state,
  p_actor_type      audit.actor_type,
  p_actor_id        uuid default null,
  p_policy_id       uuid default null,
  p_policy_version  integer default null,
  p_reason          text default null,
  p_correlation_id  uuid default null
)
returns app.verification_state
language plpgsql
security definer
set search_path = app, audit, policy, pg_temp
as $$
declare
  v_old app.verification_state;
begin
  select verification_state into v_old
    from app.users where id = p_user_id for update;

  if v_old is null then
    raise exception 'unknown user' using errcode = 'no_data_found';
  end if;

  if v_old = p_new_state then
    return v_old;  -- idempotent, and no audit noise
  end if;

  -- A verified state must name the policy it was decided under (FDD E4).
  if p_new_state = 'verified' and (p_policy_id is null or p_policy_version is null) then
    raise exception 'verification to verified requires a policy id and version'
      using errcode = 'restrict_violation';
  end if;

  update app.users
     set verification_state = p_new_state,
         verified_at = case when p_new_state = 'verified' then now() else null end,
         verification_policy_id = case when p_new_state = 'verified'
                                       then p_policy_id else verification_policy_id end,
         verification_policy_version = case when p_new_state = 'verified'
                                       then p_policy_version else verification_policy_version end
   where id = p_user_id;

  perform app.audit_write(
    p_event_type     => 'verification_state.changed',
    p_subject_type   => 'user',
    p_subject_id     => p_user_id::text,
    p_actor_type     => p_actor_type,
    p_actor_id       => p_actor_id,
    p_before         => jsonb_build_object('verification_state', v_old),
    p_after          => jsonb_build_object('verification_state', p_new_state),
    p_reason         => p_reason,
    p_policy_id      => p_policy_id,
    p_policy_version => p_policy_version,
    p_correlation_id => p_correlation_id
  );

  return p_new_state;
end;
$$;

revoke all on function app.set_verification_state from public, anon, authenticated;

-- Is this user permitted to be discovered or to interact at all? (rule 14)
create or replace function app.is_interactive(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = app, pg_temp
as $$
  select exists (
    select 1 from app.users u
     where u.id = p_user_id
       and u.verification_state = 'verified'
       and u.deleted_at is null
  )
$$;

comment on function app.is_interactive is
  'Single source of the inert-and-invisible rule. Enforced at the service boundary, never
   in the client (rule 14).';

-- ---------------------------------------------------------------- retention job
-- Policy-driven deletion of abandoned unverified accounts. NEVER a hardcoded period
-- (rule 14): a null retention_period means the period is not legally established, and
-- the job refuses to act rather than assume one.
create or replace function app.delete_abandoned_unverified(
  p_jurisdiction text,
  p_limit         integer default 500
)
returns integer
language plpgsql
security definer
set search_path = app, policy, audit, pg_temp
as $$
declare
  v_period  interval;
  v_policy  policy.resolved;
  v_count   integer := 0;
  v_user    uuid;
begin
  v_policy := policy.resolve(p_jurisdiction);

  select r.retention_period into v_period
    from policy.retention r
   where r.version_id = v_policy.policy_id
     and r.data_category = 'abandoned_unverified_account';

  if v_period is null then
    raise exception
      'no established retention period for abandoned unverified accounts in % (M0 C16)',
      p_jurisdiction
      using errcode = 'restrict_violation';
  end if;

  for v_user in
    select u.id from app.users u
     where u.jurisdiction_code = p_jurisdiction
       and u.verification_state = 'unverified'
       and u.deleted_at is null
       and u.created_at < now() - v_period
     order by u.created_at
     limit p_limit
  loop
    perform app.audit_write(
      p_event_type     => 'user.deleted',
      p_subject_type   => 'user',
      p_subject_id     => v_user::text,
      p_actor_type     => 'job',
      p_reason         => 'abandoned unverified account, policy-driven retention',
      p_policy_id      => v_policy.policy_id,
      p_policy_version => v_policy.policy_version
    );
    delete from auth.users where id = v_user;  -- cascades to app.users
    v_count := v_count + 1;
  end loop;

  perform app.audit_write(
    p_event_type     => 'retention.job_executed',
    p_subject_type   => 'jurisdiction',
    p_subject_id     => p_jurisdiction,
    p_actor_type     => 'job',
    p_after          => jsonb_build_object('deleted_count', v_count,
                                           'retention_period', v_period::text),
    p_policy_id      => v_policy.policy_id,
    p_policy_version => v_policy.policy_version
  );

  return v_count;
end;
$$;

revoke all on function app.delete_abandoned_unverified from public, anon, authenticated;

-- ---------------------------------------------------------------- RLS
-- Defence in depth. RLS is never the sole control over an authoritative mutation
-- (rule 42): verification_state, policy columns and comfort are written only by the
-- domain layer, and there is no client UPDATE policy on app.users at all.
alter table app.users              enable row level security;
alter table app.profiles           enable row level security;
alter table app.profile_preferences enable row level security;
alter table app.profile_interests  enable row level security;
alter table app.interest_tags      enable row level security;

-- users: read own row only. NO insert, update or delete policy — domain layer only.
create policy users_select_own on app.users
  for select to authenticated
  using (id = app.current_user_id());

-- profiles: a user may read and edit their own descriptive profile directly (rule 42
-- permits direct reads/writes where ownership predicates are the whole rule).
create policy profiles_select_own on app.profiles
  for select to authenticated using (user_id = app.current_user_id());
create policy profiles_insert_own on app.profiles
  for insert to authenticated with check (user_id = app.current_user_id());
create policy profiles_update_own on app.profiles
  for update to authenticated
  using (user_id = app.current_user_id())
  with check (user_id = app.current_user_id());

create policy prefs_select_own on app.profile_preferences
  for select to authenticated using (user_id = app.current_user_id());
create policy prefs_insert_own on app.profile_preferences
  for insert to authenticated with check (user_id = app.current_user_id());
create policy prefs_update_own on app.profile_preferences
  for update to authenticated
  using (user_id = app.current_user_id())
  with check (user_id = app.current_user_id());

create policy interests_select_own on app.profile_interests
  for select to authenticated using (user_id = app.current_user_id());
create policy interests_insert_own on app.profile_interests
  for insert to authenticated with check (user_id = app.current_user_id());
create policy interests_delete_own on app.profile_interests
  for delete to authenticated using (user_id = app.current_user_id());

-- the taxonomy itself is reference data, readable by any authenticated user
create policy interest_tags_read on app.interest_tags
  for select to authenticated using (active);

grant select on app.users to authenticated;
grant select, insert, update on app.profiles to authenticated;
grant select, insert, update on app.profile_preferences to authenticated;
grant select, insert, delete on app.profile_interests to authenticated;
grant select on app.interest_tags to authenticated;
grant usage on schema app to authenticated;

-- NOTE: no grant of UPDATE on app.users to any client role. Verification state is not
-- client-writable, which is the single worst defect available here (TDD E1).

commit;
