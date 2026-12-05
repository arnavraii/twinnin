-- ================================================================ the conversation gates
-- SENDING (and, through it, every date WRITE) is restricted on both sides: behaviour A. The
-- actor's own restriction is named to the actor; the counterparty's is `unavailable`.
create or replace function app.conversation_send_eligibility(
  p_actor           uuid,
  p_conversation_id uuid
)
returns table (permitted boolean, reason text, counterparty_id uuid, connection_id uuid)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare e record;
begin
  select * into e from app.conversation_access(p_actor, p_conversation_id);
  if e.permitted and app.restricted_for(p_actor, 'connection.basic_messaging') then
    return query select false, 'account_restricted'::text, e.counterparty_id, e.connection_id;
    return;
  end if;
  if e.permitted and app.restricted_for(e.counterparty_id, 'connection.basic_messaging') then
    return query select false, 'unavailable'::text, e.counterparty_id, e.connection_id;
    return;
  end if;
  return query select e.permitted, e.reason, e.counterparty_id, e.connection_id;
end;
$fn$;

revoke all on function app.conversation_send_eligibility(uuid, uuid) from public, anon, authenticated;

-- Date WRITES: the access gate plus `dates.participate`, both sides. Every write path already
-- calls this, so a future write fails closed by default; reads use date_plan_access.
create or replace function app.date_plan_eligibility(
  p_actor           uuid,
  p_conversation_id uuid
)
returns table (permitted boolean, reason text, counterparty_id uuid, connection_id uuid)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare e record;
begin
  select * into e from app.conversation_access(p_actor, p_conversation_id);
  if e.permitted and app.restricted_for(p_actor, 'dates.participate') then
    return query select false, 'account_restricted'::text, e.counterparty_id, e.connection_id;
    return;
  end if;
  if e.permitted and app.restricted_for(e.counterparty_id, 'dates.participate') then
    return query select false, 'unavailable'::text, e.counterparty_id, e.connection_id;
    return;
  end if;
  return query select e.permitted, e.reason, e.counterparty_id, e.connection_id;
end;
$fn$;

revoke all on function app.date_plan_eligibility(uuid, uuid) from public, anon, authenticated;

-- Date READS, CANCEL and the SAFETY check-in: exactly the pre-restriction answer.
create or replace function app.date_plan_access(
  p_actor           uuid,
  p_conversation_id uuid
)
returns table (permitted boolean, reason text, counterparty_id uuid, connection_id uuid)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
begin
  return query select * from app.conversation_access(p_actor, p_conversation_id);
end;
$fn$;

revoke all on function app.date_plan_access(uuid, uuid) from public, anon, authenticated;

-- ================================================================ applying and lifting
-- ENFORCEMENT FOLLOWS A REVIEW: a restriction is applied to the SUBJECT OF A REVIEWED REPORT
-- whose latest outcome found a violation or escalated it — never to an arbitrary account, and
-- there is no search. Applying ends a live call (`unavailable`, no attribution) and closes any
-- active game session as `abandoned` (never `complete`), in the same transaction. Connections,
-- conversations and date plans are NOT destroyed: they belong to the other person too.
create or replace function app.apply_restriction(
  p_operator  uuid,
  p_report_id uuid,
  p_kind      app.restriction_kind,
  p_category  app.restriction_category,
  p_days      integer,
  p_rationale text
)
returns uuid
language plpgsql
volatile
security definer
set search_path = app, policy, pg_temp
as $fn$
declare
  o app.operators; r app.user_reports; v_review app.report_reviews; s policy.restriction_settings;
  v_id uuid; v_expires timestamptz; v_calls integer; v_sessions integer; v_max integer;
begin
  o := app.require_operator_permission(p_operator, case p_kind
         when 'temporary_restriction' then 'enforcement.apply_temporary'
         when 'suspension' then 'enforcement.apply_suspension'
         else 'enforcement.apply_permanent' end);
  select * into s from policy.restriction_settings;
  if coalesce(btrim(p_rationale), '') = '' then
    raise exception 'rationale_required' using errcode = 'invalid_parameter_value';
  end if;
  if p_category is null then
    raise exception 'category_required' using errcode = 'invalid_parameter_value';
  end if;

  select * into r from app.user_reports where id = p_report_id;
  if r.id is null then
    raise exception 'unknown report' using errcode = 'no_data_found';
  end if;
  select * into v_review from app.report_reviews where report_id = r.id order by created_at desc limit 1;
  if r.reviewed_at is null or v_review.id is null
     or v_review.outcome not in ('violation_noted', 'escalated') then
    raise exception 'review_required' using errcode = 'invalid_parameter_value';
  end if;

  -- Computed first: a PL/pgSQL IF condition ends at its first THEN, and a CASE has one.
  v_max := case p_kind when 'temporary_restriction' then s.temporary_max_days
                       else s.suspension_max_days end;
  if p_kind = 'permanent' then
    if p_days is not null then
      raise exception 'duration_invalid' using errcode = 'invalid_parameter_value';
    end if;
  elsif p_days is null or p_days < 1 or p_days > v_max then
    raise exception 'duration_invalid' using errcode = 'invalid_parameter_value';
  else
    v_expires := now() + make_interval(days => p_days);
  end if;

  -- One restriction at a time: changing one is lift-then-apply, each audited.
  perform 1 from app.users where id = r.subject_id for update;
  if app.is_restricted(r.subject_id) then
    raise exception 'already_restricted' using errcode = 'invalid_parameter_value';
  end if;

  insert into app.account_restrictions
    (user_id, kind, category, internal_rationale, report_id, review_id, applied_by, expires_at)
  values (r.subject_id, p_kind, p_category, btrim(p_rationale), r.id, v_review.id, o.id, v_expires)
  returning id into v_id;

  -- Rows 7 and 4, immediately.
  update app.calls
     set state = 'ended', ended_at = now(), end_reason = 'unavailable', ended_by = null, e2ee_key = null
   where state <> 'ended' and (initiator_id = r.subject_id or recipient_id = r.subject_id);
  get diagnostics v_calls = row_count;
  update app.game_sessions
     set status = 'abandoned'
   where status = 'active' and (user_lo = r.subject_id or user_hi = r.subject_id);
  get diagnostics v_sessions = row_count;

  -- THE CATEGORY KEY IS THE REASON; the rationale never enters the ledger (rule 50).
  perform app.audit_write(
    p_event_type   => 'moderation.restriction_applied',
    p_subject_type => 'account_restriction',
    p_subject_id   => v_id::text,
    p_actor_type   => 'operator',
    p_actor_id     => o.id,
    p_after        => jsonb_build_object('user_id', r.subject_id, 'kind', p_kind, 'category', p_category,
                                         'expires_at', v_expires, 'report_id', r.id,
                                         'calls_ended', v_calls, 'sessions_abandoned', v_sessions),
    p_reason       => p_category::text);
  return v_id;
end;
$fn$;

revoke all on function app.apply_restriction(uuid, uuid, app.restriction_kind, app.restriction_category, integer, text)
  from public, anon, authenticated;

create or replace function app.lift_restriction(p_operator uuid, p_restriction_id uuid, p_reason text)
returns void
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare o app.operators; r app.account_restrictions;
begin
  o := app.require_operator_permission(p_operator, 'enforcement.lift');
  if coalesce(btrim(p_reason), '') = '' then
    raise exception 'reason_required' using errcode = 'invalid_parameter_value';
  end if;
  select * into r from app.account_restrictions where id = p_restriction_id for update;
  if r.id is null then
    raise exception 'unknown restriction' using errcode = 'no_data_found';
  end if;
  if r.lifted_at is not null then
    raise exception 'already_lifted' using errcode = 'invalid_parameter_value';
  end if;
  -- While an appeal is OPEN, only an independent safety lead decides it (decision 1).
  if r.applied_by = o.id and exists (select 1 from app.support_cases
                                      where restriction_id = r.id and status <> 'resolved') then
    raise exception 'appeal_not_independent' using errcode = 'insufficient_privilege';
  end if;
  update app.account_restrictions
     set lifted_at = now(), lifted_by = o.id, lift_reason = btrim(p_reason)
   where id = r.id;
  perform app.audit_write(
    p_event_type   => 'moderation.restriction_lifted',
    p_subject_type => 'account_restriction',
    p_subject_id   => r.id::text,
    p_actor_type   => 'operator',
    p_actor_id     => o.id,
    p_before       => jsonb_build_object('lifted', false),
    p_after        => jsonb_build_object('lifted', true, 'user_id', r.user_id),
    p_reason       => btrim(p_reason));
end;
$fn$;

revoke all on function app.lift_restriction(uuid, uuid, text) from public, anon, authenticated;

-- The operator's view, reached from a report: the subject's restrictions, newest first.
create or replace function app.restrictions_for_report(p_operator uuid, p_report_id uuid)
returns table (
  restriction_id uuid, kind text, category text, effective_from timestamptz, expires_at timestamptz,
  lifted_at timestamptz, active boolean, rationale text, applied_by text, lift_reason text
)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare v_subject uuid;
begin
  perform app.require_operator_permission(p_operator, 'enforcement.read');
  select subject_id into v_subject from app.user_reports where id = p_report_id;
  if v_subject is null then
    raise exception 'unknown report' using errcode = 'no_data_found';
  end if;
  return query
  select r.id, r.kind::text, r.category::text, r.effective_from, r.expires_at, r.lifted_at,
         r.id = (app.active_restriction(v_subject)).id, r.internal_rationale,
         (select display_name from app.operators where id = r.applied_by), r.lift_reason
    from app.account_restrictions r
   where r.user_id = v_subject
   order by r.effective_from desc;
end;
$fn$;

revoke all on function app.restrictions_for_report(uuid, uuid) from public, anon, authenticated;

-- ================================================================ the person's side
-- What the restricted person sees (SF-09): kind, category, start, end, and their appeal's
-- state. NEVER the rationale, the operator, the report or the reporter. NOT gated on
-- anything — the notice and the appeal are protected (row 12).
create or replace function app.my_restriction(p_actor uuid)
returns table (kind text, category text, effective_from timestamptz, expires_at timestamptz, appeal text)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare r app.account_restrictions; v_appeal text;
begin
  r := app.active_restriction(p_actor);
  if r.id is null then
    return;
  end if;
  select case when bool_or(status <> 'resolved') then 'open' when count(*) > 0 then 'decided' else 'none' end
    into v_appeal
    from app.support_cases where restriction_id = r.id and user_id = p_actor;
  return query select r.kind::text, r.category::text, r.effective_from, r.expires_at, coalesce(v_appeal, 'none');
end;
$fn$;

revoke all on function app.my_restriction(uuid) from public, anon, authenticated;

-- The appeal (decision 1): a support case of category `appeal`, concerning the active
-- restriction, routed straight to safety leads. One open appeal at a time.
create or replace function app.restriction_appeal(p_actor uuid, p_body text)
returns uuid
language plpgsql
volatile
security definer
set search_path = app, policy, pg_temp
as $fn$
declare r app.account_restrictions; s policy.support_settings; v_id uuid;
begin
  select * into s from policy.support_settings;
  r := app.active_restriction(p_actor);
  if r.id is null then
    raise exception 'not_restricted' using errcode = 'invalid_parameter_value';
  end if;
  if coalesce(char_length(btrim(p_body)), 0) = 0 or char_length(p_body) > s.max_body_chars then
    raise exception 'body_invalid' using errcode = 'invalid_parameter_value';
  end if;
  if exists (select 1 from app.support_cases where restriction_id = r.id and status <> 'resolved') then
    raise exception 'appeal_open' using errcode = 'invalid_parameter_value';
  end if;
  insert into app.support_cases (user_id, category, status, urgent, restriction_id)
  values (p_actor, 'appeal', 'escalated', true, r.id)
  returning id into v_id;
  insert into app.support_messages (case_id, author_type, body) values (v_id, 'user', p_body);
  perform app.audit_write(
    p_event_type   => 'support.case_opened',
    p_subject_type => 'support_case',
    p_subject_id   => v_id::text,
    p_actor_type   => 'user',
    p_actor_id     => p_actor,
    p_after        => jsonb_build_object('category', 'appeal', 'restriction_id', r.id));
  return v_id;
end;
$fn$;

revoke all on function app.restriction_appeal(uuid, text) from public, anon, authenticated;

-- Appeals are safety-lead work, and never the work of the operator who applied the
-- restriction: re-created from 0081 with those two checks added.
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
  if (c.status = 'escalated' or c.category = 'appeal') and p_permission <> 'support.read' then
    perform app.require_operator_permission(p_operator, 'support.escalations');
  end if;
  if c.category = 'appeal' and p_permission <> 'support.read'
     and exists (select 1 from app.account_restrictions r
                  where r.id = c.restriction_id and r.applied_by = p_operator) then
    raise exception 'appeal_not_independent' using errcode = 'insufficient_privilege';
  end if;
  return c;
end;
$fn$;

revoke all on function app.support_require_case(uuid, uuid, text) from public, anon, authenticated;

-- The appeal decision: UPHOLD (the restriction stands) or LIFT (it ends now, with a reason).
-- Either way the case is resolved with the matching resolution, in one transaction.
create or replace function app.decide_appeal(p_operator uuid, p_case uuid, p_lift boolean, p_reason text)
returns void
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare c app.support_cases;
begin
  c := app.support_require_case(p_operator, p_case, 'support.handle');
  if c.category <> 'appeal' then
    raise exception 'not_an_appeal' using errcode = 'invalid_parameter_value';
  end if;
  if coalesce(btrim(p_reason), '') = '' then
    raise exception 'reason_required' using errcode = 'invalid_parameter_value';
  end if;
  if p_lift then
    perform app.lift_restriction(p_operator, c.restriction_id, p_reason);
  end if;
  perform app.support_move(c.id, 'resolved', 'safety_lead',
                           case when p_lift then 'restriction_lifted'::app.support_resolution
                                else 'restriction_upheld'::app.support_resolution end);
  perform app.audit_write(
    p_event_type   => 'moderation.appeal_decided',
    p_subject_type => 'support_case',
    p_subject_id   => c.id::text,
    p_actor_type   => 'operator',
    p_actor_id     => p_operator,
    p_after        => jsonb_build_object('lifted', p_lift, 'restriction_id', c.restriction_id),
    p_reason       => btrim(p_reason));
end;
$fn$;

revoke all on function app.decide_appeal(uuid, uuid, boolean, text) from public, anon, authenticated;

-- Appeals have a first-response target like every other category (provisional).
insert into policy.support_targets (category, first_response_hours, review_due)
values ('appeal', 72, date '2027-05-18');

commit;
