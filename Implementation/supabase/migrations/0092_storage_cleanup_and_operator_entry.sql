-- 0092 — M11-B phase 3: the Storage cleanup step and the operator entry point (2026-11-19).
--
-- BOTH DISABLED: two new switches, `storage_cleanup` and `operator_deletion_requests`, are OFF, and the new
-- operator permission `data_rights.request_deletion` is granted to NO role (which role may hold it is a
-- decision, not a default). The deletion and retention switches stay separate and OFF.
--
-- STORAGE CLEANUP is an explicit, audited step — never a cascade: one task per object, enqueued
-- idempotently (a retry never duplicates); a worker claims tasks only while the switch is on, removes the
-- object, and records `removed` or `failed` (attempts and the last error code kept — history is never
-- overwritten by a retry). The deletion PLAN now counts objects not yet removed: a failed or pending removal
-- BLOCKS the deletion, so an account deletion can never be reported complete while an object remains.
--
-- THE OPERATOR ENTRY POINT requires: the switch on · the permission, checked server-side on every call ·
-- the person's own `data_rights` support case (no search — M10-D) · an identity verification RECORDED on
-- that case by a permitted operator. A repeated request for the same case returns the same open request.
-- The verification METHOD is not chosen here (counsel decision D-1): it is recorded as given, never
-- validated against an invented list.
begin;

-- ---------------------------------------------------------------- switches and permission
alter table privacy.execution_switches drop constraint execution_switches_name_check;
alter table privacy.execution_switches add constraint execution_switches_name_check
  check (name in ('account_deletion', 'retention', 'storage_cleanup', 'operator_deletion_requests'));
insert into privacy.execution_switches (name, enabled) values
  ('storage_cleanup', false), ('operator_deletion_requests', false);
-- The permission exists so it can be checked; NO role holds it.

alter table privacy.deletion_requests add column case_id uuid;
create unique index deletion_requests_one_open_per_case on privacy.deletion_requests (case_id)
  where case_id is not null and state in ('requested', 'blocked', 'ready');

-- ---------------------------------------------------------------- identity verification records
create table privacy.identity_verifications (
  id           uuid primary key default gen_random_uuid(),
  case_id      uuid not null,
  user_id      uuid not null,
  method       text not null,
  evidence_ref text not null,
  verified_by  uuid not null,
  verified_at  timestamptz not null default now()
);
alter table privacy.identity_verifications enable row level security;

create or replace function privacy.require_operator_entry(p_operator uuid)
returns void language plpgsql stable security definer set search_path = privacy, app, pg_temp
as $$
begin
  if not (select enabled from privacy.execution_switches where name = 'operator_deletion_requests') then
    raise exception 'operator_entry_disabled' using errcode = 'insufficient_privilege';
  end if;
  perform app.require_operator_permission(p_operator, 'data_rights.request_deletion');
end $$;

create or replace function privacy.record_identity_verification(
  p_operator uuid, p_case uuid, p_method text, p_evidence_ref text
) returns uuid
language plpgsql security definer set search_path = privacy, app, audit, pg_temp
as $$
declare v_user uuid; v_id uuid;
begin
  perform privacy.require_operator_entry(p_operator);
  select c.user_id into v_user from app.support_cases c
   where c.id = p_case and c.category = 'data_rights';
  if v_user is null then
    raise exception 'data_rights_case_not_found' using errcode = 'no_data_found';
  end if;
  if coalesce(trim(p_method), '') = '' or coalesce(trim(p_evidence_ref), '') = '' then
    raise exception 'verification_incomplete' using errcode = 'invalid_parameter_value';
  end if;
  insert into privacy.identity_verifications (case_id, user_id, method, evidence_ref, verified_by)
  values (p_case, v_user, p_method, p_evidence_ref, p_operator) returning id into v_id;
  perform app.audit_write('data_rights.identity_verified', 'user', v_user::text, 'operator', p_operator,
                          null, jsonb_build_object('case_id', p_case, 'verification_id', v_id),
                          'identity verified for a data-rights request');
  return v_id;
end $$;

create or replace function privacy.operator_request_account_deletion(p_operator uuid, p_case uuid, p_verification uuid)
returns uuid
language plpgsql security definer set search_path = privacy, app, audit, pg_temp
as $$
declare v_user uuid; v_existing uuid; v_id uuid;
begin
  perform privacy.require_operator_entry(p_operator);
  select c.user_id into v_user from app.support_cases c
   where c.id = p_case and c.category = 'data_rights';
  if v_user is null then
    raise exception 'data_rights_case_not_found' using errcode = 'no_data_found';
  end if;
  if not exists (select 1 from privacy.identity_verifications v
                  where v.id = p_verification and v.case_id = p_case and v.user_id = v_user) then
    raise exception 'deletion_request_unverified' using errcode = 'insufficient_privilege';
  end if;
  -- Idempotent: a retry for the same case returns the request already open — history is kept, not redone.
  select id into v_existing from privacy.deletion_requests
   where case_id = p_case and state in ('requested', 'blocked', 'ready');
  if v_existing is not null then
    return v_existing;
  end if;
  v_id := privacy.request_account_deletion(v_user, 'operator_verified', p_verification::text, 'operator', p_operator);
  update privacy.deletion_requests set case_id = p_case where id = v_id;
  return v_id;
end $$;

-- ---------------------------------------------------------------- Storage cleanup
create type privacy.cleanup_state as enum ('pending', 'claimed', 'removed', 'failed');
create table privacy.storage_cleanup_tasks (
  id              uuid primary key default gen_random_uuid(),
  request_id      uuid not null references privacy.deletion_requests(id),
  bucket          text not null,
  object_path     text not null,
  state           privacy.cleanup_state not null default 'pending',
  attempts        integer not null default 0,
  last_error_code text,
  claimed_at      timestamptz,
  removed_at      timestamptz,
  created_at      timestamptz not null default now(),
  unique (request_id, bucket, object_path)
);
alter table privacy.storage_cleanup_tasks enable row level security;

create or replace function privacy.enqueue_storage_cleanup(p_request uuid)
returns integer
language plpgsql security definer set search_path = privacy, app, audit, pg_temp
as $$
declare v_req privacy.deletion_requests; v_n integer;
begin
  select * into v_req from privacy.deletion_requests where id = p_request;
  if v_req.id is null or v_req.state in ('completed', 'cancelled') then
    raise exception 'deletion_request_not_open' using errcode = 'invalid_parameter_value';
  end if;
  insert into privacy.storage_cleanup_tasks (request_id, bucket, object_path)
  select p_request, 'profile-media', m.storage_path from app.profile_media m where m.user_id = v_req.user_id
  on conflict (request_id, bucket, object_path) do nothing;
  get diagnostics v_n = row_count;
  perform app.audit_write('privacy.storage_cleanup_enqueued', 'user', v_req.user_id::text, 'service', null,
                          null, jsonb_build_object('request_id', p_request, 'new_tasks', v_n), null);
  return v_n;
end $$;

-- The worker's claim. Refuses while the switch is off; pending and previously FAILED tasks are claimable
-- (a retry), never a removed one.
create or replace function privacy.claim_storage_cleanup(p_limit integer default 25)
returns table (task_id uuid, bucket text, object_path text, attempt integer)
language plpgsql security definer set search_path = privacy, pg_temp
as $$
begin
  if not (select enabled from privacy.execution_switches where name = 'storage_cleanup') then
    raise exception 'storage_cleanup_disabled' using errcode = 'insufficient_privilege';
  end if;
  return query
  with c as (
    select t.id from privacy.storage_cleanup_tasks t
     where t.state in ('pending', 'failed')
     order by t.created_at limit p_limit for update skip locked
  )
  update privacy.storage_cleanup_tasks t
     set state = 'claimed', attempts = t.attempts + 1, claimed_at = now()
    from c where t.id = c.id
  returning t.id, t.bucket, t.object_path, t.attempts;
end $$;

-- Records the outcome. Idempotent: an outcome for a task already `removed` changes nothing.
create or replace function privacy.complete_storage_cleanup(p_task uuid, p_removed boolean, p_error_code text default null)
returns privacy.cleanup_state
language plpgsql security definer set search_path = privacy, app, audit, pg_temp
as $$
declare v_t privacy.storage_cleanup_tasks; v_user uuid;
begin
  select * into v_t from privacy.storage_cleanup_tasks where id = p_task for update;
  if v_t.id is null then raise exception 'cleanup_task_unknown' using errcode = 'no_data_found'; end if;
  if v_t.state = 'removed' then return 'removed'; end if;
  if v_t.state <> 'claimed' then raise exception 'cleanup_task_not_claimed' using errcode = 'invalid_parameter_value'; end if;
  select user_id into v_user from privacy.deletion_requests where id = v_t.request_id;
  if p_removed then
    update privacy.storage_cleanup_tasks set state = 'removed', removed_at = now(), last_error_code = null where id = p_task;
  else
    update privacy.storage_cleanup_tasks set state = 'failed', last_error_code = coalesce(p_error_code, 'unknown') where id = p_task;
  end if;
  perform app.audit_write(case when p_removed then 'privacy.storage_object_removed' else 'privacy.storage_object_removal_failed' end,
                          'user', v_user::text, 'job', null, null,
                          jsonb_build_object('request_id', v_t.request_id, 'task_id', p_task, 'attempt', v_t.attempts,
                                             'error_code', p_error_code), null);
  return (select state from privacy.storage_cleanup_tasks where id = p_task);
end $$;

-- ---------------------------------------------------------------- the plan counts what is NOT removed
create or replace function privacy.storage_outstanding(p_request uuid, p_user uuid)
returns table (outstanding bigint, failed bigint)
language sql stable security definer set search_path = privacy, app, pg_temp
as $$
  select count(*) filter (where t.state is distinct from 'removed'),
         count(*) filter (where t.state = 'failed')
    from app.profile_media m
    left join privacy.storage_cleanup_tasks t
      on t.request_id = p_request and t.bucket = 'profile-media' and t.object_path = m.storage_path
   where m.user_id = p_user
$$;

-- ---------------------------------------------------------------- the plan, redefined (forward-only)
-- Identical to 0091 except the Storage section, which now reads the cleanup tasks.
create or replace function privacy.plan_account_deletion(p_request uuid)
returns jsonb
language plpgsql security definer set search_path = privacy, app, policy, audit, pg_temp
as $$
declare
  v_req     privacy.deletion_requests;
  v_jur     text;
  v_blk     text[] := '{}';
  r         record;
  v_n       bigint;
  v_disp    text;
  v_plan    jsonb;
  v_failed  bigint;
begin
  select * into v_req from privacy.deletion_requests where id = p_request for update;
  if v_req.id is null then raise exception 'deletion_request_unknown' using errcode = 'no_data_found'; end if;
  select jurisdiction_code into v_jur from app.users where id = v_req.user_id;

  if not (select enabled from privacy.execution_switches where name = 'account_deletion') then
    v_blk := v_blk || 'execution_disabled: account deletion is switched off'::text;
  end if;
  if exists (select 1 from privacy.legal_holds where user_id = v_req.user_id and released_at is null) then
    v_blk := v_blk || 'legal_hold: an active legal hold applies to this account'::text;
  end if;

  -- Every table the deletion would reach needs an approved disposition; anything not 'delete' that a
  -- cascade would destroy refuses the whole deletion (shared data and safety evidence are preserved).
  for r in
    select i.table_name, i.data_category, i.on_user_delete
      from privacy.table_inventory i
     where i.personal and i.on_user_delete in ('deleted_row', 'cascade', 'refused_append_only')
  loop
    select d.on_account_deletion into v_disp from privacy.category_dispositions d
     where d.data_category = r.data_category and d.jurisdiction_code = v_jur;
    if v_disp is null then
      v_blk := v_blk || format('no_disposition: %s (%s) has no approved disposition for %s',
                               r.table_name, r.data_category, coalesce(v_jur, '?'));
    elsif v_disp = 'pseudonymise' then
      v_blk := v_blk || format('not_implemented: pseudonymisation of %s', r.table_name);
    elsif v_disp = 'retain' then
      v_blk := v_blk || format('would_destroy_retained: the cascade would delete %s, whose disposition is retain',
                               r.table_name);
    end if;
  end loop;

  -- Append-only tables that hold this person's rows refuse the deletion at the database (age evidence).
  for r in
    select i.table_name, a.attname
      from privacy.table_inventory i
      join pg_constraint c on c.conrelid = to_regclass(i.table_name) and c.contype = 'f'
                          and c.confrelid = 'app.users'::regclass
      join pg_attribute a on a.attrelid = c.conrelid and a.attnum = c.conkey[1]
     where i.on_user_delete = 'refused_append_only'
  loop
    execute format('select count(*) from %s where %I = $1', r.table_name, r.attname) into v_n using v_req.user_id;
    if v_n > 0 then
      v_blk := v_blk || format('append_only: %s holds %s row(s) for this account', r.table_name, v_n);
    end if;
  end loop;

  -- Storage objects are outside every cascade (0092): each must have a cleanup task in state `removed`.
  -- Pending, claimed and FAILED removals all block, so a deletion is never complete while an object remains.
  select s.outstanding, s.failed into v_n, v_failed from privacy.storage_outstanding(p_request, v_req.user_id) s;
  if v_n > 0 then
    v_blk := v_blk || format('storage: %s photo object(s) not yet removed (%s failed)', v_n, v_failed);
  end if;

  -- The audit ledger is never deleted by this lifecycle (append-only). If a disposition says otherwise, that
  -- is a decision this code cannot carry out — refuse rather than silently keep or break the ledger.
  if exists (select 1 from privacy.category_dispositions
              where data_category = 'audit_event' and jurisdiction_code = v_jur
                and on_account_deletion <> 'retain') then
    v_blk := v_blk || 'not_implemented: audit records are append-only; erasure of audit records is not implemented'::text;
  end if;

  v_plan := jsonb_build_object(
    'jurisdiction', v_jur,
    'identity', 'auth.users row deleted; app.users and its cascade follow',
    'external_steps', jsonb_build_array(
      'Storage: profile-media objects removed by explicit, audited cleanup tasks (0092)',
      'FCM: device tokens are dropped with the account; no provider call',
      'LiveKit: provider-side call records per X11 terms',
      'Platform logs and backups: retained per their own policies (rule 52)'),
    'audit', 'never deleted or edited by this lifecycle');

  update privacy.deletion_requests
     set state = case when cardinality(v_blk) = 0 then 'ready' else 'blocked' end::privacy.deletion_state,
         blockers = v_blk, plan = v_plan, planned_at = now()
   where id = p_request;
  perform app.audit_write('user.deletion_planned', 'user', v_req.user_id::text, 'service', null, null,
                          jsonb_build_object('request_id', p_request, 'blockers', cardinality(v_blk)), null);
  return jsonb_build_object('ready', cardinality(v_blk) = 0, 'blockers', to_jsonb(v_blk), 'plan', v_plan);
end $$;


revoke all on function privacy.require_operator_entry(uuid) from public, anon, authenticated;
revoke all on function privacy.record_identity_verification(uuid, uuid, text, text) from public, anon, authenticated;
revoke all on function privacy.operator_request_account_deletion(uuid, uuid, uuid) from public, anon, authenticated;
revoke all on function privacy.enqueue_storage_cleanup(uuid) from public, anon, authenticated;
revoke all on function privacy.claim_storage_cleanup(integer) from public, anon, authenticated;
revoke all on function privacy.complete_storage_cleanup(uuid, boolean, text) from public, anon, authenticated;
revoke all on function privacy.storage_outstanding(uuid, uuid) from public, anon, authenticated;

insert into privacy.table_inventory (table_name, personal, subject, data_category, purpose, disposition) values
  ('privacy.identity_verifications', true, 'user', 'account', 'identity verifications recorded for data-rights requests', 'pending_policy'),
  ('privacy.storage_cleanup_tasks', true, 'user', 'profile_media', 'per-object Storage removal tasks for a deletion request', 'pending_policy');

commit;
