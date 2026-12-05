-- 0007_conversations_dates.sql
-- Three immutable conversation scopes, and date plans with options and per-user votes.
--
-- Spec: FDD B3 / TDD B15, FDD B4 / TDD B16, FDD C2. Rules 16, 17, 33.

begin;

-- ---------------------------------------------------------------- conversations
create table app.conversations (
  id          uuid primary key default gen_random_uuid(),
  scope       app.conversation_scope not null,
  created_at  timestamptz not null default now(),
  closed_at   timestamptz,

  -- the originating game session and the level carried into it (FDD C3, rule 32)
  origin_session_id uuid,
  carried_level      app.intensity_level,

  constraint conversations_carried_level_excludes_spicy
    check (carried_level is null or carried_level <> 'spicy')
);

comment on table app.conversations is
  'Scope is IMMUTABLE (rule 16). A connection creates a NEW persistent conversation; it
   never mutates a temporary one. Enforced by conversations_scope_immutable.';
comment on column app.conversations.carried_level is
  'Chat preserves its originating game and carried intensity level, and offers restrained
   contextual actions. It is not a game surface (rule 32).';

create or replace function app.reject_scope_change()
returns trigger
language plpgsql
as $$
begin
  if new.scope <> old.scope then
    raise exception 'conversation scope is immutable (rule 16): % -> %', old.scope, new.scope
      using errcode = 'restrict_violation';
  end if;
  return new;
end;
$$;

create trigger conversations_scope_immutable
  before update on app.conversations
  for each row execute function app.reject_scope_change();

create table app.conversation_participants (
  conversation_id uuid not null references app.conversations(id) on delete cascade,
  user_id         uuid not null references app.users(id) on delete cascade,
  joined_at       timestamptz not null default now(),
  primary key (conversation_id, user_id)
);

create index conversation_participants_user_idx
  on app.conversation_participants (user_id);

create or replace function app.is_participant(p_conversation_id uuid, p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = app, pg_temp
as $$
  select exists (
    select 1 from app.conversation_participants p
     where p.conversation_id = p_conversation_id and p.user_id = p_user_id
  )
$$;

-- ---------------------------------------------------------------- connections
create table app.connections (
  id            uuid primary key default gen_random_uuid(),
  user_a        uuid not null references app.users(id) on delete cascade,
  user_b        uuid not null references app.users(id) on delete cascade,
  created_at    timestamptz not null default now(),
  ended_at      timestamptz,
  -- the persistent conversation this connection created
  conversation_id uuid references app.conversations(id),

  -- canonical ordering so a pair cannot be stored twice
  constraint connections_ordered check (user_a < user_b),
  unique (user_a, user_b)
);

comment on constraint connections_ordered on app.connections is
  'Canonical pair ordering. Without it the same pair can exist twice and every
   eligibility check becomes conditional on which way round it was written.';

-- ---------------------------------------------------------------- date plans
create table app.date_plans (
  id              uuid primary key default gen_random_uuid(),
  connection_id   uuid not null references app.connections(id) on delete cascade,
  conversation_id uuid not null references app.conversations(id),
  created_by      uuid not null references app.users(id),
  created_at      timestamptz not null default now(),

  -- confirms only when both users have voted for the SAME option (rule 17)
  selected_option_id uuid,
  confirmed_at       timestamptz,
  cancelled_at       timestamptz,

  constraint date_plans_confirmed_has_option
    check ((confirmed_at is null) = (selected_option_id is null))
);

comment on table app.date_plans is
  'A plan holds MULTIPLE options with per-user votes (rule 17). Never overload a single
   venue_ref. Unselected options stay visible and votable (rule 33).';

create table app.date_plan_options (
  id            uuid primary key default gen_random_uuid(),
  plan_id       uuid not null references app.date_plans(id) on delete cascade,
  proposed_by   uuid not null references app.users(id),
  sort_order    smallint not null default 0,

  -- venue reference, never a user coordinate (rule 43)
  venue_ref     text,
  venue_name    text not null,
  -- the venue's jurisdiction governs drinking-age gating for BOTH users (M0 4.1, C11)
  venue_jurisdiction_code text not null references policy.jurisdictions(code),
  date_type     text not null,
  proposed_at   timestamptz,
  note          text,

  created_at    timestamptz not null default now(),

  constraint option_note_len check (note is null or char_length(note) <= 280)
);

comment on column app.date_plan_options.venue_jurisdiction_code is
  'Drinking-age gating is by VENUE jurisdiction, for both users (M0 4.1, C11) — not by
   either user''s own jurisdiction.';

alter table app.date_plans
  add constraint date_plans_selected_option_fk
  foreign key (selected_option_id) references app.date_plan_options(id);

create table app.date_plan_option_votes (
  option_id uuid not null references app.date_plan_options(id) on delete cascade,
  user_id   uuid not null references app.users(id) on delete cascade,
  voted_at  timestamptz not null default now(),
  primary key (option_id, user_id)
);

create index date_plan_options_plan_idx on app.date_plan_options (plan_id, sort_order);

-- Confirmation is a server decision, computed from votes. A client never confirms a plan.
create or replace function app.try_confirm_date_plan(p_plan_id uuid)
returns uuid
language plpgsql
security definer
set search_path = app, pg_temp
as $$
declare
  v_plan   app.date_plans;
  v_option uuid;
  v_needed integer;
begin
  select * into v_plan from app.date_plans where id = p_plan_id for update;
  if v_plan.id is null then
    raise exception 'unknown date plan' using errcode = 'no_data_found';
  end if;
  if v_plan.confirmed_at is not null then
    return v_plan.selected_option_id;  -- idempotent
  end if;

  select count(*) into v_needed
    from app.conversation_participants
   where conversation_id = v_plan.conversation_id;

  -- the first option every participant has voted for, by display order
  select o.id into v_option
    from app.date_plan_options o
    join app.date_plan_option_votes v on v.option_id = o.id
   where o.plan_id = p_plan_id
   group by o.id, o.sort_order
  having count(distinct v.user_id) >= v_needed
   order by o.sort_order
   limit 1;

  if v_option is null then
    return null;  -- not yet mutual; no partial state is exposed
  end if;

  update app.date_plans
     set selected_option_id = v_option, confirmed_at = now()
   where id = p_plan_id;

  return v_option;
end;
$$;

revoke all on function app.try_confirm_date_plan from public, anon, authenticated;

-- ---------------------------------------------------------------- RLS
alter table app.conversations             enable row level security;
alter table app.conversation_participants enable row level security;
alter table app.connections               enable row level security;
alter table app.date_plans                enable row level security;
alter table app.date_plan_options         enable row level security;
alter table app.date_plan_option_votes    enable row level security;

create policy conversations_select_participant on app.conversations
  for select to authenticated
  using (app.is_participant(id, app.current_user_id()));

create policy participants_select_own_conversations on app.conversation_participants
  for select to authenticated
  using (app.is_participant(conversation_id, app.current_user_id()));

create policy connections_select_own on app.connections
  for select to authenticated
  using (user_a = app.current_user_id() or user_b = app.current_user_id());

create policy date_plans_select_participant on app.date_plans
  for select to authenticated
  using (app.is_participant(conversation_id, app.current_user_id()));

create policy date_plan_options_select_participant on app.date_plan_options
  for select to authenticated
  using (exists (
    select 1 from app.date_plans p
     where p.id = plan_id
       and app.is_participant(p.conversation_id, app.current_user_id())
  ));

-- Votes are the one date-planning write a client may make directly: the predicate is
-- pure ownership and participation, and confirmation remains a server decision.
create policy votes_select_participant on app.date_plan_option_votes
  for select to authenticated
  using (exists (
    select 1 from app.date_plan_options o
      join app.date_plans p on p.id = o.plan_id
     where o.id = option_id
       and app.is_participant(p.conversation_id, app.current_user_id())
  ));

create policy votes_insert_own on app.date_plan_option_votes
  for insert to authenticated
  with check (
    user_id = app.current_user_id()
    and app.is_interactive(app.current_user_id())
    and exists (
      select 1 from app.date_plan_options o
        join app.date_plans p on p.id = o.plan_id
       where o.id = option_id
         and p.confirmed_at is null
         and p.cancelled_at is null
         and app.is_participant(p.conversation_id, app.current_user_id())
    )
  );

create policy votes_delete_own on app.date_plan_option_votes
  for delete to authenticated using (user_id = app.current_user_id());

grant select on app.conversations, app.conversation_participants, app.connections,
                app.date_plans, app.date_plan_options to authenticated;
grant select, insert, delete on app.date_plan_option_votes to authenticated;

-- No client write path to app.date_plans.confirmed_at or selected_option_id: confirmation
-- is computed by app.try_confirm_date_plan (rule 42).

commit;
