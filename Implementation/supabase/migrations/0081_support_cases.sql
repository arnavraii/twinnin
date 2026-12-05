-- 0081_support_cases.sql — M10-D. Support cases, privacy-safe diagnostics, safety escalation.
--
-- WHAT THIS IS: the person's own request for help (M1 AC-13, Help & support), answered by an
-- operator inside the product. A case belongs to ONE person and concerns THEIR OWN account;
-- an agent never searches for anyone, never contacts anyone off-platform, and never sees
-- another person's data through a case.
--
-- THE LIFECYCLE IS A VALIDATED STATE MACHINE (the rule-55 shape): open -> waiting_on_user ->
-- open (the person replies) ... -> escalated -> resolved; a reply to a resolved case reopens
-- it. Every edge is a row in `policy.support_transitions` naming who may cause it.
--
-- NEVER PAYWALLED, NEVER GATED (product owner; CR-047 row 14): opening, reading and replying to
-- your own case needs no age eligibility, no entitlement and no interactivity — an account
-- that is inert, restricted or awaiting an age decision still reaches a human. Registered as a
-- protected `never_gated` capability (M10-A).
--
-- SAFETY ESCALATION: a case in the `safety` category is urgent from the moment it opens and is
-- visible to safety leads; any handler may escalate with a reason (audited); only a safety
-- lead acts on an escalated case. Support is NOT an emergency channel — the consumer screen and
-- the runbook route danger to emergency services and SF-07 first.
--
-- PRIVACY-SAFE DIAGNOSTICS: `app.support_diagnostics` answers "why can't this person do X?"
-- with STATES AND COUNTS of the requester's own account — never a birth date, age, location,
-- photo, message, answer, counterparty, block, report, moderation history, device token or
-- email. Reading it is audited with the case as its purpose.
--
-- NOTHING FROM A CASE IS LOGGED OR AUDITED AS TEXT (rule 50): message bodies and internal
-- notes stay in the case tables; audit rows record that something happened, by whom.

begin;

-- ---------------------------------------------------------------- permissions
insert into policy.operator_permissions (role, permission) values
  ('support_agent', 'support.read'),
  ('support_agent', 'support.handle'),
  ('support_agent', 'support.diagnostics'),
  ('safety_lead',   'support.read'),
  ('safety_lead',   'support.handle'),
  ('safety_lead',   'support.diagnostics'),
  ('safety_lead',   'support.escalations');

-- Help is a protected capability: no entitlement or restriction may ever gate it.
insert into policy.capabilities (key, description, never_gated) values
  ('account.support', 'Help & support: open, read and reply to your own case (M10-D, AC-13)', true);

-- ---------------------------------------------------------------- policy
create type app.support_category as enum ('account_access', 'data_rights', 'technical', 'safety', 'other');
create type app.support_status as enum ('open', 'waiting_on_user', 'escalated', 'resolved');
create type app.support_resolution as enum (
  'answered', 'fixed', 'routed_to_data_rights', 'routed_to_safety_resources', 'no_response', 'duplicate');

-- First-response targets: PROVISIONAL, with a review date (the rule-36 shape). Targets are an
-- operational commitment, not a statement of any statutory deadline — those are counsel's.
create table policy.support_targets (
  category              app.support_category primary key,
  first_response_hours  integer not null check (first_response_hours between 1 and 720),
  provisional           boolean not null default true,
  review_due            date not null
);

insert into policy.support_targets (category, first_response_hours, review_due) values
  ('safety',         4, date '2027-05-18'),
  ('account_access', 24, date '2027-05-18'),
  ('data_rights',    72, date '2027-05-18'),
  ('technical',      72, date '2027-05-18'),
  ('other',          120, date '2027-05-18');

comment on table policy.support_targets is
  'M10-D. First-response targets per category. PROVISIONAL, review-due dated. Not a legal
   deadline. No personal data. Retention: permanent policy configuration.';

create table policy.support_settings (
  id               boolean primary key default true check (id),
  max_open_cases   integer not null check (max_open_cases between 1 and 20),
  max_new_per_day  integer not null check (max_new_per_day between 1 and 50),
  max_body_chars   integer not null check (max_body_chars between 200 and 8000)
);

insert into policy.support_settings (max_open_cases, max_new_per_day, max_body_chars) values (3, 5, 4000);

comment on table policy.support_settings is
  'M10-D. Abuse limits on opening cases (per person). Provisional. No personal data.';

-- The state machine: who may move a case along which edge.
create table policy.support_transitions (
  from_status app.support_status not null,
  to_status   app.support_status not null,
  actor       text not null check (actor in ('user', 'handler', 'safety_lead')),
  primary key (from_status, to_status, actor)
);

insert into policy.support_transitions (from_status, to_status, actor) values
  ('open',            'waiting_on_user', 'handler'),
  ('waiting_on_user', 'open',            'user'),     -- the person replies
  ('resolved',        'open',            'user'),     -- a reply reopens
  ('open',            'escalated',       'handler'),
  ('waiting_on_user', 'escalated',       'handler'),
  ('open',            'resolved',        'handler'),
  ('waiting_on_user', 'resolved',        'handler'),
  ('escalated',       'open',            'safety_lead'),   -- de-escalate, with a reason
  ('escalated',       'resolved',        'safety_lead');

comment on table policy.support_transitions is
  'M10-D. The support case state machine. An edge not listed here is refused.';

alter table policy.support_targets enable row level security;
alter table policy.support_settings enable row level security;
alter table policy.support_transitions enable row level security;
revoke all on policy.support_targets, policy.support_settings, policy.support_transitions
  from public, anon, authenticated;

-- ---------------------------------------------------------------- cases
create table app.support_cases (
  id                 uuid primary key default gen_random_uuid(),
  user_id            uuid not null references app.users(id) on delete cascade,
  category           app.support_category not null,
  status             app.support_status not null default 'open',
  urgent             boolean not null default false,
  assigned_operator  uuid references app.operators(id),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  first_response_at  timestamptz,
  resolved_at        timestamptz,
  resolution         app.support_resolution,
  constraint support_resolved_has_resolution
    check ((status = 'resolved') = (resolution is not null and resolved_at is not null)),
  constraint support_safety_is_urgent check (category <> 'safety' or urgent)
);

create index support_cases_user on app.support_cases (user_id, created_at desc);
create index support_cases_queue on app.support_cases (status, urgent desc, created_at);

comment on table app.support_cases is
  'PERSONAL DATA: that a person asked for help, about what, and how it went. Purpose: answering
   the person''s own request. Retention: deleted with the account (cascade); a period after
   resolution is a C16 question and NO period is assumed (rule 52). Never client-writable;
   owner-readable only through app.support_my_cases.';

create table app.support_messages (
  id           uuid primary key default gen_random_uuid(),
  case_id      uuid not null references app.support_cases(id) on delete cascade,
  author_type  text not null check (author_type in ('user', 'operator')),
  operator_id  uuid references app.operators(id),
  -- INTERNAL notes are operator-to-operator: never returned to the person, never logged.
  internal     boolean not null default false,
  body         text not null,
  created_at   timestamptz not null default now(),
  constraint support_message_author
    check ((author_type = 'operator') = (operator_id is not null)),
  constraint support_internal_is_operator check (not internal or author_type = 'operator'),
  constraint support_body_not_empty check (char_length(btrim(body)) > 0),
  constraint support_body_len check (char_length(body) <= 8000)
);

create index support_messages_case on app.support_messages (case_id, created_at);

comment on table app.support_messages is
  'PERSONAL DATA: what the person wrote to support, operator replies, internal notes. Purpose:
   answering the case. Retention: follows the case (cascade); C16 open. Never logged and never
   in an audit row (rule 50).';

alter table app.support_cases enable row level security;
alter table app.support_messages enable row level security;
revoke all on app.support_cases, app.support_messages from public, anon, authenticated;

insert into audit.sensitive_event_types (event_type, rationale) values
  ('support.case_escalated',    'A support case was escalated to safety leads'),
  ('support.case_deescalated',  'A safety lead returned an escalated case to the queue'),
  ('support.diagnostics_viewed','An operator read a privacy-safe account summary for a case')
on conflict (event_type) do nothing;

-- ---------------------------------------------------------------- the state machine
create or replace function app.support_move(
  p_case uuid, p_to app.support_status, p_actor text, p_resolution app.support_resolution default null
)
returns void
language plpgsql
volatile
security definer
set search_path = app, policy, pg_temp
as $fn$
declare c app.support_cases;
begin
  select * into c from app.support_cases where id = p_case for update;
  if c.id is null then
    raise exception 'unknown case' using errcode = 'no_data_found';
  end if;
  -- No same-status shortcut: "escalate an escalated case" or "de-escalate an open one" is an
  -- edge the table does not list, and silently accepting it would audit a change that never
  -- happened.
  if not exists (select 1 from policy.support_transitions t
                  where t.from_status = c.status and t.to_status = p_to and t.actor = p_actor) then
    raise exception 'support_transition: % -> % by %', c.status, p_to, p_actor
      using errcode = 'invalid_parameter_value';
  end if;
  if p_to = 'resolved' and p_resolution is null then
    raise exception 'resolution_required' using errcode = 'invalid_parameter_value';
  end if;
  update app.support_cases
     set status = p_to, updated_at = now(),
         resolution  = case when p_to = 'resolved' then p_resolution else null end,
         resolved_at = case when p_to = 'resolved' then now() else null end,
         urgent      = urgent or p_to = 'escalated'
   where id = p_case;
end;
$fn$;

revoke all on function app.support_move(uuid, app.support_status, text, app.support_resolution)
  from public, anon, authenticated;

-- ---------------------------------------------------------------- the person's side
-- NO eligibility, interactivity or entitlement check, by design (see header).
create or replace function app.support_open_case(p_actor uuid, p_category app.support_category, p_body text)
returns uuid
language plpgsql
volatile
security definer
set search_path = app, policy, pg_temp
as $fn$
declare s policy.support_settings; v_id uuid;
begin
  select * into s from policy.support_settings;
  if not exists (select 1 from app.users where id = p_actor and deleted_at is null) then
    raise exception 'unknown user' using errcode = 'no_data_found';
  end if;
  if p_category is null then
    raise exception 'category_required' using errcode = 'invalid_parameter_value';
  end if;
  if coalesce(char_length(btrim(p_body)), 0) = 0 or char_length(p_body) > s.max_body_chars then
    raise exception 'body_invalid' using errcode = 'invalid_parameter_value';
  end if;
  if (select count(*) from app.support_cases where user_id = p_actor and status <> 'resolved') >= s.max_open_cases then
    raise exception 'too_many_open_cases' using errcode = 'invalid_parameter_value';
  end if;
  if (select count(*) from app.support_cases
       where user_id = p_actor and created_at > now() - interval '1 day') >= s.max_new_per_day then
    raise exception 'too_many_new_cases' using errcode = 'invalid_parameter_value';
  end if;

  insert into app.support_cases (user_id, category, urgent)
  values (p_actor, p_category, p_category = 'safety')
  returning id into v_id;
  insert into app.support_messages (case_id, author_type, body) values (v_id, 'user', p_body);

  perform app.audit_write(
    p_event_type   => 'support.case_opened',
    p_subject_type => 'support_case',
    p_subject_id   => v_id::text,
    p_actor_type   => 'user',
    p_actor_id     => p_actor,
    p_after        => jsonb_build_object('category', p_category));
  return v_id;
end;
$fn$;

revoke all on function app.support_open_case(uuid, app.support_category, text) from public, anon, authenticated;

-- What the person sees of a status: three words, never the internal routing. "Escalated" is
-- shown as in progress — the person needs to know someone is on it, not which queue.
create or replace function app.support_public_status(p app.support_status)
returns text
language sql
immutable
as $fn$
  select case p when 'waiting_on_user' then 'needs_reply'
                when 'resolved' then 'resolved'
                else 'in_progress' end
$fn$;

create or replace function app.support_my_cases(p_actor uuid)
returns table (case_id uuid, category text, status text, created_at timestamptz, updated_at timestamptz)
language sql
stable
security definer
set search_path = app, pg_temp
as $fn$
  select c.id, c.category::text, app.support_public_status(c.status), c.created_at, c.updated_at
    from app.support_cases c
   where c.user_id = p_actor
   order by (c.status = 'resolved'), c.updated_at desc
   limit 50
$fn$;

revoke all on function app.support_my_cases(uuid) from public, anon, authenticated;

-- One of the person's own cases: never an internal note, never an operator's name.
create or replace function app.support_my_case(p_actor uuid, p_case uuid)
returns table (from_support boolean, body text, created_at timestamptz, status text, category text)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare c app.support_cases;
begin
  select * into c from app.support_cases where id = p_case and user_id = p_actor;
  if c.id is null then
    -- Someone else's case and a case that does not exist are the same answer.
    raise exception 'unknown case' using errcode = 'no_data_found';
  end if;
  return query
  select m.author_type = 'operator', m.body, m.created_at,
         app.support_public_status(c.status), c.category::text
    from app.support_messages m
   where m.case_id = c.id and not m.internal
   order by m.created_at;
end;
$fn$;

revoke all on function app.support_my_case(uuid, uuid) from public, anon, authenticated;

create or replace function app.support_user_reply(p_actor uuid, p_case uuid, p_body text)
returns void
language plpgsql
volatile
security definer
set search_path = app, policy, pg_temp
as $fn$
declare c app.support_cases; s policy.support_settings;
begin
  select * into s from policy.support_settings;
  select * into c from app.support_cases where id = p_case and user_id = p_actor for update;
  if c.id is null then
    raise exception 'unknown case' using errcode = 'no_data_found';
  end if;
  if coalesce(char_length(btrim(p_body)), 0) = 0 or char_length(p_body) > s.max_body_chars then
    raise exception 'body_invalid' using errcode = 'invalid_parameter_value';
  end if;
  insert into app.support_messages (case_id, author_type, body) values (c.id, 'user', p_body);
  if c.status in ('waiting_on_user', 'resolved') then
    perform app.support_move(c.id, 'open', 'user');
  else
    update app.support_cases set updated_at = now() where id = c.id;
  end if;
end;
$fn$;

revoke all on function app.support_user_reply(uuid, uuid, text) from public, anon, authenticated;

-- ---------------------------------------------------------------- the operator's side
-- Escalated cases are acted on only by a safety lead (support.escalations).
create or replace function app.support_require_case(p_operator uuid, p_case uuid, p_permission text)
returns app.support_cases
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare c app.support_cases;
begin
  perform app.require_operator_permission(p_operator, p_permission);
  select * into c from app.support_cases where id = p_case;
  if c.id is null then
    raise exception 'unknown case' using errcode = 'no_data_found';
  end if;
  if c.status = 'escalated' and p_permission <> 'support.read' then
    perform app.require_operator_permission(p_operator, 'support.escalations');
  end if;
  return c;
end;
$fn$;

revoke all on function app.support_require_case(uuid, uuid, text) from public, anon, authenticated;

-- The queue: triage facts only — never a message body. Urgent first, then overdue, then oldest.
create or replace function app.support_queue(p_operator uuid, p_include_resolved boolean default false)
returns table (
  case_id uuid, category text, status text, urgent boolean, created_at timestamptz,
  updated_at timestamptz, first_response_due timestamptz, overdue boolean,
  jurisdiction_code text, locale text, assigned_to text, message_count integer
)
language plpgsql
stable
security definer
set search_path = app, policy, pg_temp
as $fn$
begin
  perform app.require_operator_permission(p_operator, 'support.read');
  return query
  select c.id, c.category::text, c.status::text, c.urgent, c.created_at, c.updated_at,
         c.created_at + make_interval(hours => t.first_response_hours),
         c.first_response_at is null and c.status <> 'resolved'
           and now() > c.created_at + make_interval(hours => t.first_response_hours),
         u.jurisdiction_code, u.locale, o.display_name,
         (select count(*)::int from app.support_messages m where m.case_id = c.id and not m.internal)
    from app.support_cases c
    join app.users u on u.id = c.user_id
    join policy.support_targets t on t.category = c.category
    left join app.operators o on o.id = c.assigned_operator
   where p_include_resolved or c.status <> 'resolved'
   order by (c.status = 'resolved'), c.urgent desc,
            (c.first_response_at is null and now() > c.created_at + make_interval(hours => t.first_response_hours)) desc,
            c.created_at
   limit 200;
end;
$fn$;

revoke all on function app.support_queue(uuid, boolean) from public, anon, authenticated;

-- One case in full: the thread including internal notes, the requester's jurisdiction and
-- locale (to reply in the right language and point to the right resources). READING IS
-- AUDITED — the row records that, never what.
create or replace function app.support_case(p_operator uuid, p_case uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = app, policy, pg_temp
as $fn$
declare c app.support_cases; u app.users; v jsonb;
begin
  c := app.support_require_case(p_operator, p_case, 'support.read');
  select * into u from app.users where id = c.user_id;
  select jsonb_build_object(
    'case_id', c.id, 'category', c.category, 'status', c.status, 'urgent', c.urgent,
    'created_at', c.created_at, 'updated_at', c.updated_at,
    'first_response_at', c.first_response_at, 'resolution', c.resolution,
    'jurisdiction_code', u.jurisdiction_code, 'locale', u.locale,
    'assigned_to', (select display_name from app.operators where id = c.assigned_operator),
    'messages', coalesce((
      select jsonb_agg(jsonb_build_object(
               'from', m.author_type, 'internal', m.internal, 'body', m.body, 'at', m.created_at,
               'operator', (select display_name from app.operators where id = m.operator_id))
             order by m.created_at)
        from app.support_messages m where m.case_id = c.id), '[]'::jsonb)
  ) into v;

  perform app.audit_write(
    p_event_type   => 'support.case_viewed',
    p_subject_type => 'support_case',
    p_subject_id   => c.id::text,
    p_actor_type   => 'operator',
    p_actor_id     => p_operator);
  return v;
end;
$fn$;

revoke all on function app.support_case(uuid, uuid) from public, anon, authenticated;

create or replace function app.support_take(p_operator uuid, p_case uuid)
returns void
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare c app.support_cases;
begin
  c := app.support_require_case(p_operator, p_case, 'support.handle');
  update app.support_cases set assigned_operator = p_operator, updated_at = now() where id = c.id;
  perform app.audit_write(
    p_event_type => 'support.case_assigned', p_subject_type => 'support_case',
    p_subject_id => c.id::text, p_actor_type => 'operator', p_actor_id => p_operator);
end;
$fn$;

revoke all on function app.support_take(uuid, uuid) from public, anon, authenticated;

-- A reply to the person (or an internal note). A reply may ask for something back, which
-- moves the case to waiting_on_user.
create or replace function app.support_operator_message(
  p_operator uuid, p_case uuid, p_body text, p_internal boolean default false, p_wait boolean default false
)
returns void
language plpgsql
volatile
security definer
set search_path = app, policy, pg_temp
as $fn$
declare c app.support_cases; s policy.support_settings;
begin
  c := app.support_require_case(p_operator, p_case, 'support.handle');
  select * into s from policy.support_settings;
  if coalesce(char_length(btrim(p_body)), 0) = 0 or char_length(p_body) > s.max_body_chars then
    raise exception 'body_invalid' using errcode = 'invalid_parameter_value';
  end if;
  if c.status = 'resolved' and not p_internal then
    raise exception 'case_resolved' using errcode = 'invalid_parameter_value';
  end if;
  insert into app.support_messages (case_id, author_type, operator_id, internal, body)
  values (c.id, 'operator', p_operator, coalesce(p_internal, false), p_body);
  update app.support_cases
     set updated_at = now(),
         first_response_at = case when not coalesce(p_internal, false)
                                  then coalesce(first_response_at, now()) else first_response_at end,
         assigned_operator = coalesce(assigned_operator, p_operator)
   where id = c.id;
  if p_wait and not p_internal and c.status = 'open' then
    perform app.support_move(c.id, 'waiting_on_user', 'handler');
  end if;
  perform app.audit_write(
    p_event_type   => case when p_internal then 'support.note_added' else 'support.replied' end,
    p_subject_type => 'support_case', p_subject_id => c.id::text,
    p_actor_type   => 'operator', p_actor_id => p_operator);
end;
$fn$;

revoke all on function app.support_operator_message(uuid, uuid, text, boolean, boolean)
  from public, anon, authenticated;

create or replace function app.support_escalate(p_operator uuid, p_case uuid, p_reason text)
returns void
language plpgsql
volatile
security definer
set search_path = app, policy, pg_temp
as $fn$
declare c app.support_cases;
begin
  c := app.support_require_case(p_operator, p_case, 'support.handle');
  if coalesce(btrim(p_reason), '') = '' then
    raise exception 'reason_required' using errcode = 'invalid_parameter_value';
  end if;
  perform app.support_move(c.id, 'escalated', 'handler');
  perform app.audit_write(
    p_event_type => 'support.case_escalated', p_subject_type => 'support_case',
    p_subject_id => c.id::text, p_actor_type => 'operator', p_actor_id => p_operator,
    p_before => jsonb_build_object('status', c.status),
    p_after  => jsonb_build_object('status', 'escalated'),
    p_reason => btrim(p_reason));
end;
$fn$;

revoke all on function app.support_escalate(uuid, uuid, text) from public, anon, authenticated;

create or replace function app.support_deescalate(p_operator uuid, p_case uuid, p_reason text)
returns void
language plpgsql
volatile
security definer
set search_path = app, policy, pg_temp
as $fn$
declare c app.support_cases;
begin
  c := app.support_require_case(p_operator, p_case, 'support.escalations');
  if coalesce(btrim(p_reason), '') = '' then
    raise exception 'reason_required' using errcode = 'invalid_parameter_value';
  end if;
  perform app.support_move(c.id, 'open', 'safety_lead');
  perform app.audit_write(
    p_event_type => 'support.case_deescalated', p_subject_type => 'support_case',
    p_subject_id => c.id::text, p_actor_type => 'operator', p_actor_id => p_operator,
    p_before => jsonb_build_object('status', c.status),
    p_after  => jsonb_build_object('status', 'open'),
    p_reason => btrim(p_reason));
end;
$fn$;

revoke all on function app.support_deescalate(uuid, uuid, text) from public, anon, authenticated;

create or replace function app.support_resolve(p_operator uuid, p_case uuid, p_resolution app.support_resolution)
returns void
language plpgsql
volatile
security definer
set search_path = app, policy, pg_temp
as $fn$
declare c app.support_cases;
begin
  c := app.support_require_case(p_operator, p_case, 'support.handle');
  perform app.support_move(c.id, 'resolved',
                           case when c.status = 'escalated' then 'safety_lead' else 'handler' end,
                           p_resolution);
  perform app.audit_write(
    p_event_type => 'support.case_resolved', p_subject_type => 'support_case',
    p_subject_id => c.id::text, p_actor_type => 'operator', p_actor_id => p_operator,
    p_after => jsonb_build_object('resolution', p_resolution));
end;
$fn$;

revoke all on function app.support_resolve(uuid, uuid, app.support_resolution) from public, anon, authenticated;

-- The requester's OWN jurisdiction's safety resources (M9-D policy data), for the safety
-- runbook: a handler relays the right crisis line without looking anything up elsewhere. The
-- rows are the same `cited_unverified` data the person's own SF-07 screen shows.
create or replace function app.support_case_resources(p_operator uuid, p_case uuid)
returns table (resource_type text, name_en text, name_fr text, phone text, sms text, url text, status text)
language plpgsql
stable
security definer
set search_path = app, policy, pg_temp
as $fn$
declare c app.support_cases; v_j text;
begin
  c := app.support_require_case(p_operator, p_case, 'support.read');
  select jurisdiction_code into v_j from app.users where id = c.user_id;
  return query
  select r.resource_type, r.name_en, r.name_fr, r.phone, r.sms, r.url, r.status
    from app.safety_resources_in(v_j) r;
end;
$fn$;

revoke all on function app.support_case_resources(uuid, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- privacy-safe diagnostics
-- STATES AND COUNTS about the requester's own account, for answering "why can't I …?". The
-- key list is fixed here; anything not named is not returned. Audited, with the case as the
-- purpose, in the same transaction (rule 44).
create or replace function app.support_diagnostics(p_operator uuid, p_case uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = app, policy, pg_temp
as $fn$
declare c app.support_cases; u app.users; r record; v jsonb;
begin
  c := app.support_require_case(p_operator, p_case, 'support.diagnostics');
  select * into u from app.users where id = c.user_id;
  select * into r from app.profile_readiness(u.id);

  v := jsonb_build_object(
    'account_created_on', (u.created_at at time zone 'UTC')::date,
    'jurisdiction_code',  u.jurisdiction_code,
    'locale',             u.locale,
    'timezone',           u.timezone,
    'deletion_requested', u.deleted_at is not null,
    'last_active_on',     (u.last_active_at at time zone 'UTC')::date,
    -- The STATE only. Never the birth date, an age, or the evidence (rules 63, 64, 66).
    'age_eligibility',    u.age_eligibility_state,
    'interactive',        app.is_interactive(u.id),
    'profile', jsonb_build_object(
       'has_profile',      r.has_profile,
       'interest_count',   r.interest_count,
       'approved_media',   r.approved_media,
       'pending_media',    r.pending_media,
       'profile_complete', r.profile_complete),
    -- Whether a coarse position is held — never the position, the cell or a distance (rule 43).
    'has_location',       r.has_location,
    -- The profile-readiness endpoint's own definition: ready AND interactive.
    'discoverable',       coalesce(r.is_ready, false) and app.is_interactive(u.id),
    'notifications', jsonb_build_object(
       'push_enabled',     coalesce((select push_enabled from app.notification_preferences where user_id = u.id), true),
       'quiet_hours_set',  coalesce((select quiet_start is not null from app.notification_preferences where user_id = u.id), false),
       'active_devices',   (select jsonb_object_agg(platform, n) from (
                              select platform::text, count(*) n from app.device_tokens
                               where user_id = u.id and revoked_at is null group by platform) d)),
    -- COUNTS only: never who.
    'active_connections', (select count(*) from app.connections
                            where (user_a = u.id or user_b = u.id) and ended_at is null),
    'entitlements',       coalesce((select jsonb_agg(entitlement_key) from app.my_entitlements(u.id)), '[]'::jsonb),
    'open_support_cases', (select count(*) from app.support_cases where user_id = u.id and status <> 'resolved')
  );

  perform app.audit_write(
    p_event_type   => 'support.diagnostics_viewed',
    p_subject_type => 'support_case',
    p_subject_id   => c.id::text,
    p_actor_type   => 'operator',
    p_actor_id     => p_operator,
    p_reason       => 'support case ' || c.id::text);
  return v;
end;
$fn$;

revoke all on function app.support_diagnostics(uuid, uuid) from public, anon, authenticated;

commit;
