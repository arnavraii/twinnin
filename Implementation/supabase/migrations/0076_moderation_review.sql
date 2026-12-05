-- 0076_moderation_review.sql — M10-B. Operators, and the review of reports.
--
-- Scope (product owner, 2026-11-18): START WITH THE EXISTING BLOCK/REPORT WORKFLOWS. This adds
-- who an OPERATOR is, what each role may do, and the review of `app.user_reports` — the
-- `reviewed_at` column 0044 reserved for exactly this. It adds NO enforcement against a user:
-- restricting an account would have to change `app.is_interactive()`, which rule 63 freezes to
-- age eligibility alone, so it is raised as a decision, not slipped in here.
--
-- OPERATORS ARE NOT USERS. Privileged capability never lives in the consumer app or in a
-- consumer account: an operator is resolved from an auth SUBJECT and ISSUER (so production can
-- move to a separate identity provider without a schema change), a consumer account can never
-- be one, and every check is made here, server-side, on every call.
--
-- EVERYTHING IS AUDITED in the same transaction (rule 44) — including READING a narrative,
-- the most sensitive free text in the product. Narratives and internal notes never reach a log
-- or an audit row (rule 50).

begin;

-- ---------------------------------------------------------------- roles and permissions
create type app.operator_role as enum ('moderator', 'safety_lead');

create table policy.operator_permissions (
  role       app.operator_role not null,
  permission text not null,
  primary key (role, permission),
  constraint operator_permission_fmt check (permission ~ '^[a-z_]+\.[a-z_]+$')
);

comment on table policy.operator_permissions is
  'M10-B. Which operator role may do what — policy data, read on every call. No personal data.';

insert into policy.operator_permissions (role, permission) values
  ('moderator',   'reports.read'),
  ('moderator',   'reports.review'),
  ('safety_lead', 'reports.read'),
  ('safety_lead', 'reports.review'),
  ('safety_lead', 'reports.reopen');

alter table policy.operator_permissions enable row level security;
revoke all on policy.operator_permissions from public, anon, authenticated;

-- ---------------------------------------------------------------- operators
create table app.operators (
  id              uuid primary key default gen_random_uuid(),
  -- WHO, as the identity provider states it. DEV: Supabase Auth. Production may differ.
  auth_subject    uuid not null,
  issuer          text not null,
  display_name    text not null,
  role            app.operator_role not null,
  active          boolean not null default true,
  created_at      timestamptz not null default now(),
  deactivated_at  timestamptz,
  constraint operators_identity unique (auth_subject, issuer),
  constraint operators_name_len check (char_length(btrim(display_name)) between 1 and 60),
  constraint operators_deactivation check (active = (deactivated_at is null))
);

comment on table app.operators is
  'PERSONAL DATA of staff. Purpose: authorizing moderation and support work and attributing
   it in the audit ledger. Retention: kept while the operator may act and for as long as the
   audit rows naming them are kept; deactivated, never deleted, so attribution survives.
   Provisioned by operations, not by any endpoint.';

-- A CONSUMER ACCOUNT IS NEVER AN OPERATOR.
create or replace function app.operators_not_consumers() returns trigger
language plpgsql as $fn$
begin
  if exists (select 1 from app.users u where u.id = new.auth_subject) then
    raise exception 'a consumer account cannot be an operator' using errcode = 'insufficient_privilege';
  end if;
  return new;
end;
$fn$;

create trigger operators_not_consumers
  before insert or update of auth_subject on app.operators
  for each row execute function app.operators_not_consumers();

alter table app.operators enable row level security;
revoke all on app.operators from public, anon, authenticated;

-- ---------------------------------------------------------------- reviews
create type app.review_outcome as enum ('no_violation', 'violation_noted', 'escalated', 'duplicate');

create table app.report_reviews (
  id            uuid primary key default gen_random_uuid(),
  report_id     uuid not null references app.user_reports(id) on delete cascade,
  operator_id   uuid not null references app.operators(id),
  outcome       app.review_outcome not null,
  -- INTERNAL. Operator-to-operator; never returned to the reporter or the subject, never
  -- logged, never in an audit row.
  internal_note text,
  created_at    timestamptz not null default now(),
  constraint report_reviews_note_len check (internal_note is null or char_length(internal_note) <= 1000)
);

create index report_reviews_report on app.report_reviews (report_id, created_at);

comment on table app.report_reviews is
  'PERSONAL DATA (it concerns a report about a person). Purpose: recording how a report was
   reviewed and by whom. Retention: follows the report it reviews (cascade) — the safety
   retention class in policy.retention (rule 52). Operator-only.';

alter table app.report_reviews enable row level security;
revoke all on app.report_reviews from public, anon, authenticated;

insert into audit.sensitive_event_types (event_type, rationale) values
  ('moderation.report_reviewed', 'An operator recorded a review outcome for a report'),
  ('moderation.report_reopened', 'An operator reopened a reviewed report')
on conflict (event_type) do nothing;

-- ---------------------------------------------------------------- operator resolution
-- From the identity provider's subject to an ACTIVE operator and their role. Unknown,
-- inactive, or a consumer account: refused. Every admin call goes through this.
create or replace function app.operator_context(p_auth_subject uuid, p_issuer text)
returns table (operator_id uuid, role text, display_name text, permissions text[])
language plpgsql
stable
security definer
set search_path = app, policy, pg_temp
as $fn$
declare o app.operators;
begin
  if exists (select 1 from app.users u where u.id = p_auth_subject) then
    raise exception 'not an operator' using errcode = 'insufficient_privilege';
  end if;
  select * into o from app.operators
   where auth_subject = p_auth_subject and issuer = p_issuer and active;
  if o.id is null then
    raise exception 'not an operator' using errcode = 'insufficient_privilege';
  end if;
  return query
  select o.id, o.role::text, o.display_name,
         coalesce(array_agg(p.permission order by p.permission), '{}')
    from policy.operator_permissions p where p.role = o.role;
end;
$fn$;

revoke all on function app.operator_context(uuid, text) from public, anon, authenticated;

create or replace function app.require_operator_permission(p_operator uuid, p_permission text)
returns app.operators
language plpgsql
stable
security definer
set search_path = app, policy, pg_temp
as $fn$
declare o app.operators;
begin
  select * into o from app.operators where id = p_operator and active;
  if o.id is null or not exists (select 1 from policy.operator_permissions p
                                  where p.role = o.role and p.permission = p_permission) then
    raise exception 'operator_forbidden' using errcode = 'insufficient_privilege';
  end if;
  return o;
end;
$fn$;

revoke all on function app.require_operator_permission(uuid, text) from public, anon, authenticated;

-- ---------------------------------------------------------------- the queue
-- Open reports first; the reasons that may mean a person is in danger or under age first
-- within that; then oldest. CROSS-BORDER is flagged so the stricter standard of the two
-- jurisdictions is applied (M0 9.4 / FDD A4). No narrative here: the queue is triage.
create or replace function app.moderation_queue(
  p_operator         uuid,
  p_include_reviewed boolean default false,
  p_limit            integer default 50
)
returns table (
  report_id uuid, reason text, created_at timestamptz, reviewed_at timestamptz,
  reporter_jurisdiction text, subject_jurisdiction text, cross_border boolean,
  subject_open_reports integer, subject_total_reports integer, also_blocked boolean,
  has_narrative boolean, priority boolean
)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
begin
  perform app.require_operator_permission(p_operator, 'reports.read');
  return query
  select r.id, r.reason::text, r.created_at, r.reviewed_at,
         ru.jurisdiction_code, su.jurisdiction_code,
         split_part(ru.jurisdiction_code, '-', 1) <> split_part(su.jurisdiction_code, '-', 1),
         (select count(*)::int from app.user_reports x where x.subject_id = r.subject_id and x.reviewed_at is null),
         (select count(*)::int from app.user_reports x where x.subject_id = r.subject_id),
         exists (select 1 from app.user_blocks b where b.blocker_id = r.reporter_id and b.blocked_id = r.subject_id),
         r.narrative is not null,
         r.reason in ('underage', 'safety_concern')
    from app.user_reports r
    join app.users ru on ru.id = r.reporter_id
    join app.users su on su.id = r.subject_id
   where p_include_reviewed or r.reviewed_at is null
   order by (r.reviewed_at is null) desc, (r.reason in ('underage', 'safety_concern')) desc, r.created_at
   limit least(greatest(coalesce(p_limit, 50), 1), 200);
end;
$fn$;

revoke all on function app.moderation_queue(uuid, boolean, integer) from public, anon, authenticated;

-- ONE REPORT, in full — and READING IT IS AUDITED, because the narrative is the most
-- sensitive free text in the product. The audit row records THAT it was read, never what.
create or replace function app.moderation_report(p_operator uuid, p_report_id uuid)
returns table (
  report_id uuid, reason text, narrative text, created_at timestamptz, reviewed_at timestamptz,
  reporter_id uuid, subject_id uuid, reporter_jurisdiction text, subject_jurisdiction text,
  cross_border boolean, conversation_id uuid, session_id uuid, also_blocked boolean,
  reviews jsonb
)
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare o app.operators;
begin
  o := app.require_operator_permission(p_operator, 'reports.read');
  if not exists (select 1 from app.user_reports where id = p_report_id) then
    raise exception 'unknown report' using errcode = 'no_data_found';
  end if;
  perform app.audit_write(
    p_event_type   => 'moderation.report_viewed',
    p_subject_type => 'user_report',
    p_subject_id   => p_report_id::text,
    p_actor_type   => 'operator',
    p_actor_id     => o.id);
  return query
  select r.id, r.reason::text, r.narrative, r.created_at, r.reviewed_at,
         r.reporter_id, r.subject_id, ru.jurisdiction_code, su.jurisdiction_code,
         split_part(ru.jurisdiction_code, '-', 1) <> split_part(su.jurisdiction_code, '-', 1),
         r.conversation_id, r.session_id,
         exists (select 1 from app.user_blocks b where b.blocker_id = r.reporter_id and b.blocked_id = r.subject_id),
         coalesce((select jsonb_agg(jsonb_build_object(
                     'outcome', v.outcome, 'note', v.internal_note, 'at', v.created_at,
                     'operator', op.display_name) order by v.created_at)
                     from app.report_reviews v join app.operators op on op.id = v.operator_id
                    where v.report_id = r.id), '[]'::jsonb)
    from app.user_reports r
    join app.users ru on ru.id = r.reporter_id
    join app.users su on su.id = r.subject_id
   where r.id = p_report_id;
end;
$fn$;

revoke all on function app.moderation_report(uuid, uuid) from public, anon, authenticated;

-- A DECISION: one fixed outcome and an optional internal note. Marks the report reviewed.
-- A reviewed report is not reviewed again unless a safety lead reopens it.
create or replace function app.review_report(
  p_operator  uuid,
  p_report_id uuid,
  p_outcome   app.review_outcome,
  p_note      text default null
)
returns uuid
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare o app.operators; v_id uuid; r app.user_reports;
begin
  o := app.require_operator_permission(p_operator, 'reports.review');
  select * into r from app.user_reports where id = p_report_id for update;
  if r.id is null then
    raise exception 'unknown report' using errcode = 'no_data_found';
  end if;
  if r.reviewed_at is not null then
    raise exception 'already_reviewed' using errcode = 'invalid_parameter_value';
  end if;
  if p_outcome is null then
    raise exception 'outcome_required' using errcode = 'invalid_parameter_value';
  end if;
  insert into app.report_reviews (report_id, operator_id, outcome, internal_note)
  values (r.id, o.id, p_outcome, nullif(btrim(coalesce(p_note, '')), ''))
  returning id into v_id;
  update app.user_reports set reviewed_at = now() where id = r.id;

  -- THE OUTCOME KEY IS THE REASON; the note never enters the ledger (rule 50).
  perform app.audit_write(
    p_event_type   => 'moderation.report_reviewed',
    p_subject_type => 'user_report',
    p_subject_id   => r.id::text,
    p_actor_type   => 'operator',
    p_actor_id     => o.id,
    p_after        => jsonb_build_object('outcome', p_outcome, 'review_id', v_id),
    p_reason       => p_outcome::text);
  return v_id;
end;
$fn$;

revoke all on function app.review_report(uuid, uuid, app.review_outcome, text) from public, anon, authenticated;

create or replace function app.reopen_report(p_operator uuid, p_report_id uuid, p_reason text)
returns void
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare o app.operators;
begin
  o := app.require_operator_permission(p_operator, 'reports.reopen');
  if coalesce(btrim(p_reason), '') = '' then
    raise exception 'reason_required' using errcode = 'invalid_parameter_value';
  end if;
  update app.user_reports set reviewed_at = null where id = p_report_id and reviewed_at is not null;
  if not found then
    raise exception 'not_reviewed' using errcode = 'invalid_parameter_value';
  end if;
  perform app.audit_write(
    p_event_type   => 'moderation.report_reopened',
    p_subject_type => 'user_report',
    p_subject_id   => p_report_id::text,
    p_actor_type   => 'operator',
    p_actor_id     => o.id,
    p_reason       => btrim(p_reason));
end;
$fn$;

revoke all on function app.reopen_report(uuid, uuid, text) from public, anon, authenticated;

commit;
