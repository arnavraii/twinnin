-- 0115_single_operator_mode.sql — CR-060 (approved by the product owner 2026-11-26): single-operator mode, part 2.
--
-- The product owner is the only operator and chose "No outside approver, just me". So:
--
-- 1. THE `owner` ROLE holds every permission any role holds today, plus `beta_invitations.issue/revoke` (CR-057's
--    "assigned by a recorded decision" — CR-060 is that decision) and `data_rights.request_deletion` (D-5). The two
--    designation triggers are amended to admit `owner` and NOTHING else; every other refusal is unchanged.
--    `data_rights.request_export` and `.issue_export_link` stay UNGRANTED (D-6 is not reopened by CR-060), and every
--    data-rights EXECUTION switch stays OFF (C16), so holding `request_deletion` still refuses until counsel sets
--    retention. The owner is never a release-gate approver: those are `policy.named_approvers`, untouched here.
--
-- 2. APPEALS. An appeal against a restriction the deciding operator applied is refused (`appeal_not_independent`,
--    0085, M11-A decision 1) — EXCEPT for `owner`, and ONLY while no OTHER active operator holds `owner` or
--    `safety_lead`. That condition is evaluated LIVE on every call and never stored, so it switches itself off the
--    moment a second operator exists. Such a decision is RECORDED AS NOT INDEPENDENT, in the same transaction
--    (rule 44): `app.support_cases.appeal_independent = false` and `independent: false` in the audit ledger. Every
--    appeal decision now records the fact either way. For every other role the independence check is unchanged.
--
-- 3. The operator's case view says whether the restriction was applied by the viewing operator
--    (`applied_by_me`), so the console can warn before the decision. The PERSON is told nothing about who decided.
begin;

-- ---------------------------------------------------------------- 1. the designation triggers, amended
create or replace function policy.data_rights_permission_designation() returns trigger
language plpgsql as $$
begin
  -- D-5 / D-6: data-rights permissions may only ever be granted to safety_lead; CR-060 adds owner for
  -- request_deletion ONLY (export permissions stay safety_lead-only and ungranted).
  if new.permission in ('data_rights.request_deletion', 'data_rights.request_export', 'data_rights.issue_export_link')
     and new.role::text <> 'safety_lead'
     and not (new.role::text = 'owner' and new.permission = 'data_rights.request_deletion') then
    raise exception '% may only be granted to safety_lead (D-5 / D-6; owner for request_deletion, CR-060)', new.permission
      using errcode = 'check_violation';
  end if;
  return new;
end $$;

create or replace function policy.beta_operations_least_privilege() returns trigger
language plpgsql as $$
begin
  if new.permission like 'beta_invitations.%' and new.role::text not in ('beta_operations', 'owner') then
    raise exception 'beta_invitations permissions are held only by beta_operations (M11-G decision 2) or owner (CR-060)'
      using errcode = 'insufficient_privilege';
  end if;
  if new.role::text = 'beta_operations' and new.permission not in ('beta_invitations.issue', 'beta_invitations.revoke') then
    raise exception 'beta_operations holds only beta_invitations.issue and beta_invitations.revoke (M11-G decision 2)'
      using errcode = 'insufficient_privilege';
  end if;
  return new;
end $$;
revoke all on function policy.beta_operations_least_privilege() from public, anon, authenticated;

-- ---------------------------------------------------------------- the owner's permissions
insert into policy.operator_permissions (role, permission)
select distinct 'owner'::app.operator_role, permission from policy.operator_permissions
union
select 'owner'::app.operator_role, 'data_rights.request_deletion'
on conflict do nothing;

-- ---------------------------------------------------------------- 2. the sole-operator exception
-- True only for an active OWNER while no OTHER active operator holds owner or safety_lead. Read live; never stored.
create or replace function app.sole_operator_exception(p_operator uuid)
returns boolean
language sql
stable
security definer
set search_path = app, pg_temp
as $fn$
  select exists (select 1 from app.operators o where o.id = p_operator and o.active and o.role::text = 'owner')
     and not exists (select 1 from app.operators x
                      where x.id <> p_operator and x.active and x.role::text in ('owner', 'safety_lead'));
$fn$;
revoke all on function app.sole_operator_exception(uuid) from public, anon, authenticated;

alter table app.support_cases add column appeal_independent boolean;
comment on column app.support_cases.appeal_independent is
  'CR-060. Set when an appeal is decided: false when the deciding operator applied the restriction (the owner, alone). '
  'Never shown to the person.';

-- Re-created from 0085 with ONE change: the independence refusal yields to the sole-operator exception.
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
                  where r.id = c.restriction_id and r.applied_by = p_operator)
     and not app.sole_operator_exception(p_operator) then
    raise exception 'appeal_not_independent' using errcode = 'insufficient_privilege';
  end if;
  return c;
end;
$fn$;
revoke all on function app.support_require_case(uuid, uuid, text) from public, anon, authenticated;

-- Re-created from 0085: the same exception, and a lift around an open appeal by its author is audited as such.
create or replace function app.lift_restriction(p_operator uuid, p_restriction_id uuid, p_reason text)
returns void
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare o app.operators; r app.account_restrictions; v_self_review boolean := false;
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
  -- While an appeal is OPEN, only an independent safety lead decides it (decision 1) — or the owner, alone (CR-060).
  if r.applied_by = o.id and exists (select 1 from app.support_cases
                                      where restriction_id = r.id and status <> 'resolved') then
    if not app.sole_operator_exception(o.id) then
      raise exception 'appeal_not_independent' using errcode = 'insufficient_privilege';
    end if;
    v_self_review := true;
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
    p_after        => jsonb_build_object('lifted', true, 'user_id', r.user_id)
                      || case when v_self_review then jsonb_build_object('independent', false) else '{}'::jsonb end,
    p_reason       => btrim(p_reason));
end;
$fn$;
revoke all on function app.lift_restriction(uuid, uuid, text) from public, anon, authenticated;

-- Re-created from 0085: every appeal decision now RECORDS whether it was independent, on the case and in the ledger.
create or replace function app.decide_appeal(p_operator uuid, p_case uuid, p_lift boolean, p_reason text)
returns void
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare c app.support_cases; v_independent boolean;
begin
  c := app.support_require_case(p_operator, p_case, 'support.handle');
  if c.category <> 'appeal' then
    raise exception 'not_an_appeal' using errcode = 'invalid_parameter_value';
  end if;
  if coalesce(btrim(p_reason), '') = '' then
    raise exception 'reason_required' using errcode = 'invalid_parameter_value';
  end if;
  v_independent := not exists (select 1 from app.account_restrictions r
                                where r.id = c.restriction_id and r.applied_by = p_operator);
  if p_lift then
    perform app.lift_restriction(p_operator, c.restriction_id, p_reason);
  end if;
  perform app.support_move(c.id, 'resolved', 'safety_lead',
                           case when p_lift then 'restriction_lifted'::app.support_resolution
                                else 'restriction_upheld'::app.support_resolution end);
  update app.support_cases set appeal_independent = v_independent where id = c.id;
  perform app.audit_write(
    p_event_type   => 'moderation.appeal_decided',
    p_subject_type => 'support_case',
    p_subject_id   => c.id::text,
    p_actor_type   => 'operator',
    p_actor_id     => p_operator,
    p_after        => jsonb_build_object('lifted', p_lift, 'restriction_id', c.restriction_id,
                                         'independent', v_independent),
    p_reason       => btrim(p_reason));
end;
$fn$;
revoke all on function app.decide_appeal(uuid, uuid, boolean, text) from public, anon, authenticated;

-- ---------------------------------------------------------------- 3. the operator's case view
-- Re-created from 0085 with `applied_by_me` and `appeal_independent` added to what OPERATORS see.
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
    'appeal_independent', c.appeal_independent,
    'jurisdiction_code', u.jurisdiction_code, 'locale', u.locale,
    'assigned_to', (select display_name from app.operators where id = c.assigned_operator),
    -- M11-A. An appeal shows the restriction it concerns — to OPERATORS only.
    'restriction', (select jsonb_build_object(
                       'restriction_id', r.id, 'kind', r.kind, 'category', r.category,
                       'effective_from', r.effective_from, 'expires_at', r.expires_at,
                       'lifted_at', r.lifted_at, 'rationale', r.internal_rationale,
                       'applied_by', (select display_name from app.operators where id = r.applied_by),
                       'applied_by_me', r.applied_by = p_operator)
                      from app.account_restrictions r where r.id = c.restriction_id),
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

commit;
