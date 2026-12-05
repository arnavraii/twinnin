-- 0093 — M11-B phase 4: the data EXPORT service (approved design, M11B-Export-Design.md) — DISABLED — and
-- the D-5 designation (2026-11-19).
--
-- ONE SERVICE, TWO FRONT DOORS: `privacy.create_export_request` is the shared core; the operator door
-- (`privacy.operator_request_data_export`) is built now; a self-service door can call the same core later
-- without rebuilding anything.
--
-- DISABLED THREE WAYS, separately: `export_requests` (recording a request), `export_execution` (building
-- one), `export_delivery` (issuing a link) — all OFF. The permission `data_rights.request_export` exists and
-- is held by NO role (designation undecided, register D-6). The object lifetime and link lifetime
-- (`privacy.export_settings`) are NULL (register D-4): nothing can be built or delivered without them.
--
-- REDACTION IS DATA: `privacy.export_rules` holds one rule per personal table — whose rows (the person's
-- OWN), which columns (an allowlist) — or an exclusion with its reason. A person never receives another
-- participant's private data because it sits in a shared row: only what they authored, never likes or
-- reports ABOUT them, never a counterpart's identifier, never a secret (call keys, room names, push
-- tokens, provider references), never operator-side content, never a third party's contact details.
-- Suite 450 fails if a personal table has no rule.
--
-- D-5 (product owner): `data_rights.request_deletion` may only ever be granted to `safety_lead` — enforced
-- here — and is NOT granted. Requesting stays separate from executing: no operator path reaches
-- `execute_account_deletion` or `run_retention`.
begin;

-- ---------------------------------------------------------------- D-5
create or replace function policy.data_rights_permission_designation() returns trigger
language plpgsql as $$
begin
  if new.permission = 'data_rights.request_deletion' and new.role::text <> 'safety_lead' then
    raise exception 'data_rights.request_deletion may only be granted to safety_lead (D-5)'
      using errcode = 'check_violation';
  end if;
  return new;
end $$;
create trigger operator_permissions_d5 before insert or update on policy.operator_permissions
  for each row execute function policy.data_rights_permission_designation();

-- ---------------------------------------------------------------- switches and settings
alter table privacy.execution_switches drop constraint execution_switches_name_check;
alter table privacy.execution_switches add constraint execution_switches_name_check
  check (name in ('account_deletion', 'retention', 'storage_cleanup', 'operator_deletion_requests',
                  'export_requests', 'export_execution', 'export_delivery'));
insert into privacy.execution_switches (name, enabled) values
  ('export_requests', false), ('export_execution', false), ('export_delivery', false);

create table privacy.export_settings (
  id          boolean primary key default true check (id),
  object_ttl  interval,      -- how long a built export is kept (D-4) — NULL: nothing can be built
  link_ttl    interval,      -- how long a delivery link lives (D-4) — NULL: nothing can be delivered
  decision_ref text,
  constraint settings_need_decision check ((object_ttl is null and link_ttl is null) or decision_ref is not null)
);
insert into privacy.export_settings (id) values (true);

-- ---------------------------------------------------------------- redaction rules
create table privacy.export_rules (
  table_name  text primary key,
  mode        text not null check (mode in ('own_rows', 'excluded')),
  own_filter  text,          -- predicate on alias t; $1 is the person
  columns     text[],        -- allowlist: nothing else leaves
  reason      text not null,
  constraint rule_is_complete check (
    (mode = 'own_rows' and own_filter is not null and cardinality(columns) > 0) or
    (mode = 'excluded' and own_filter is null and columns is null))
);

insert into privacy.export_rules (table_name, mode, own_filter, columns, reason) values
  ('app.users', 'own_rows', 't.id = $1', array['created_at','jurisdiction_code','locale','verification_state','age_eligibility_state','age_eligible_at','account_verified_at','declared_birth_date','timezone','comfort_ceiling','last_active_at'], 'the account'),
  ('app.profiles', 'own_rows', 't.user_id = $1', array['display_name','birth_date','bio','gender_identity','gender_self_describe','matching_category','updated_at'], 'the profile'),
  ('app.profile_preferences', 'own_rows', 't.user_id = $1', array['seeking_genders','age_min','age_max','max_distance_km','hide_distance','updated_at'], 'matching preferences'),
  ('app.profile_interests', 'own_rows', 't.user_id = $1', array['tag_code'], 'interests'),
  ('app.profile_media', 'own_rows', 't.user_id = $1', array['position','content_type','byte_size','state','uploaded_at','reviewed_at'], 'photo records; no storage path, no reviewer'),
  ('app.user_location_cells', 'own_rows', 't.user_id = $1', array['config_id','cell_lat_idx','cell_lon_idx','updated_at'], 'their own coarse cell'),
  ('app.age_eligibility_evidence', 'own_rows', 't.user_id = $1', array['method_class','satisfied','jurisdiction_code','observed_at'], 'eligibility evidence'),
  ('app.platform_age_signals', 'own_rows', 't.user_id = $1', array['signal_source','availability','asserts_meets_minimum','observed_at'], 'never the returned value (rule 66)'),
  ('app.assurance_attempts', 'own_rows', 't.user_id = $1', array['method_class','started_at','consumed_at'], 'never the provider reference (rule 56)'),
  ('app.assurance_consents', 'own_rows', 't.user_id = $1', array['method_class','notice_ref','notice_locale','granted_at','withdrawn_at'], 'consents'),
  ('app.assurance_results', 'own_rows', 't.user_id = $1', array['method_class','outcome','created_at','expires_at','artefact_destroyed_at'], 'never the provider reference (rule 56)'),
  ('app.discovery_decisions', 'own_rows', 't.actor_id = $1', array['decision','decided_at'], 'their own likes and passes ONLY — never who liked them, never whom'),
  ('app.matches', 'own_rows', '$1 in (t.user_lo, t.user_hi)', array['matched_at','ended_at','end_reason'], 'no counterpart id'),
  ('app.game_invitations', 'own_rows', '$1 in (t.inviter_id, t.invitee_id)', array['game_type','status','created_at','responded_at'], 'no counterpart id'),
  ('app.game_sessions', 'own_rows', '$1 in (t.user_lo, t.user_hi)', array['id','game_type','status','intensity_level','created_at','completed_at'], 'no counterpart id'),
  ('app.game_rounds', 'excluded', null, null, 'session structure; their own answers are exported from game_answers'),
  ('app.game_answers', 'own_rows', 't.user_id = $1', array['session_id','round_index','option_key','answered_at'], 'their own answers ONLY — never the other player''s'),
  ('app.keep_talking_decisions', 'own_rows', 't.user_id = $1', array['session_id','keep','decided_at'], 'their own decision ONLY — never the other''s (rule 78)'),
  ('app.connections', 'own_rows', '$1 in (t.user_a, t.user_b)', array['created_at','ended_at','end_reason'], 'no counterpart id'),
  ('app.conversations', 'own_rows', 't.id in (select p.conversation_id from app.conversation_participants p where p.user_id = $1)', array['id','scope','created_at','closed_at'], 'conversation metadata'),
  ('app.conversation_participants', 'own_rows', 't.user_id = $1', array['conversation_id','joined_at'], 'their own membership'),
  ('app.messages', 'own_rows', 't.sender_id = $1', array['conversation_id','body','created_at'], 'messages they SENT; others'' messages pending D-2'),
  ('app.calls', 'own_rows', '$1 in (t.initiator_id, t.recipient_id)', array['medium','state','end_reason','created_at','connected_at','ended_at'], 'never the room name or the E2EE key; no counterpart id'),
  ('app.date_plans', 'own_rows', 't.connection_id in (select c.id from app.connections c where $1 in (c.user_a, c.user_b))', array['created_at','confirmed_at','cancelled_at'], 'plans in their connections; no attribution of the other person'),
  ('app.date_plan_options', 'own_rows', 't.proposed_by = $1', array['venue_name','date_type','proposed_at','note','withdrawn_at'], 'options THEY proposed'),
  ('app.date_plan_option_votes', 'own_rows', 't.user_id = $1', array['option_id','voted_at'], 'their own votes'),
  ('app.date_option_acknowledgements', 'own_rows', 't.user_id = $1', array['option_id','kind','acknowledged_at'], 'their own acknowledgements'),
  ('app.date_bookings', 'excluded', null, null, 'provider booking state; no personal fields'),
  ('app.date_feedback', 'own_rows', 't.user_id = $1', array['plan_id','intent','created_at'], 'their own private feedback'),
  ('app.date_checkins', 'own_rows', 't.user_id = $1', array['due_at','state','share_time','share_venue','created_at'], 'never the trusted contact''s details (third party, pending D-2)'),
  ('app.trusted_contacts', 'own_rows', 't.owner_id = $1', array['channel','locale','state','requested_at','decided_at'], 'never the contact''s name or address (third party, pending D-2)'),
  ('app.notifications', 'own_rows', 't.recipient_id = $1', array['class','state','created_at','delivered_at'], 'no actor id'),
  ('app.device_tokens', 'own_rows', 't.user_id = $1', array['platform','created_at','last_seen_at','revoked_at'], 'never the token (a credential)'),
  ('app.notification_preferences', 'own_rows', 't.user_id = $1', array['quiet_start','quiet_end','push_enabled','updated_at'], 'settings'),
  ('app.user_reports', 'own_rows', 't.reporter_id = $1', array['reason','narrative','created_at','reviewed_at'], 'reports THEY made — never reports about them, never the subject'),
  ('app.user_report_additions', 'own_rows', 't.report_id in (select r.id from app.user_reports r where r.reporter_id = $1)', array['narrative','created_at'], 'their own further statements'),
  ('app.report_reviews', 'excluded', null, null, 'operator decisions and notes (CR-047: never reach the person)'),
  ('app.user_blocks', 'own_rows', 't.blocker_id = $1', array['created_at'], 'blocks THEY made — never who blocked them, never whom'),
  ('app.account_restrictions', 'own_rows', 't.user_id = $1', array['kind','category','effective_from','expires_at','lifted_at'], 'what they were told; never rationale, operator or report (CR-047)'),
  ('app.support_cases', 'own_rows', 't.user_id = $1', array['category','status','created_at','resolved_at','resolution'], 'their requests'),
  ('app.support_messages', 'own_rows', 't.internal = false and t.case_id in (select c.id from app.support_cases c where c.user_id = $1)', array['author_type','body','created_at'], 'the thread as they saw it; never internal notes or operator ids'),
  ('app.entitlement_grants', 'own_rows', 't.user_id = $1', array['entitlement_key','source','starts_at','ends_at','revoked_at'], 'entitlements'),
  ('app.rate_counters', 'excluded', null, null, 'transient operational windows'),
  ('app.operators', 'excluded', null, null, 'staff data, not a consumer''s'),
  ('app.chemistry_rules', 'excluded', null, null, 'staff ids on configuration'),
  ('app.prompt_sources', 'excluded', null, null, 'staff ids on configuration'),
  ('app.prompt_renderings', 'excluded', null, null, 'staff ids on configuration'),
  ('app.prompt_option_renderings', 'excluded', null, null, 'staff ids on configuration'),
  ('app.notification_templates', 'excluded', null, null, 'staff ids on configuration'),
  ('policy.versions', 'excluded', null, null, 'staff ids on configuration'),
  ('policy.flags', 'excluded', null, null, 'staff ids on configuration'),
  ('policy.drinking_age', 'excluded', null, null, 'staff ids on configuration'),
  ('policy.safety_resources', 'excluded', null, null, 'staff ids on configuration'),
  ('audit.events', 'excluded', null, null, 'audit ledger — carries operator ids and reasons; access treatment pending E-1 / D-2'),
  ('privacy.deletion_requests', 'own_rows', 't.user_id = $1', array['requested_via','state','created_at','completed_at'], 'their deletion requests'),
  ('privacy.identity_verifications', 'own_rows', 't.user_id = $1', array['method','verified_at'], 'never the evidence reference or the operator'),
  ('privacy.legal_holds', 'excluded', null, null, 'legal holds — disclosure is a counsel question'),
  ('privacy.storage_cleanup_tasks', 'excluded', null, null, 'operational tasks'),
  ('privacy.export_requests', 'own_rows', 't.user_id = $1', array['state','created_at','delivered_at'], 'their export requests');

-- ---------------------------------------------------------------- requests
create type privacy.export_state as enum ('requested', 'building', 'ready', 'failed', 'delivered', 'expired', 'cancelled');
create table privacy.export_requests (
  id               uuid primary key default gen_random_uuid(),
  user_id          uuid not null,
  case_id          uuid,
  requested_via    text not null check (requested_via in ('operator_verified', 'self_service')),
  verification_id  uuid,
  state            privacy.export_state not null default 'requested',
  attempts         integer not null default 0,
  last_error_code  text,
  object_path      text,
  content_sha256   text,
  byte_size        bigint,
  built_at         timestamptz,
  expires_at       timestamptz,
  delivered_at     timestamptz,
  created_at       timestamptz not null default now(),
  constraint operator_export_is_verified check (requested_via <> 'operator_verified' or verification_id is not null),
  constraint ready_has_object check (state not in ('ready', 'delivered') or (object_path is not null and expires_at is not null))
);
create unique index export_requests_one_open_per_case on privacy.export_requests (case_id)
  where case_id is not null and state in ('requested', 'building', 'ready', 'failed');

alter table privacy.export_settings enable row level security;
alter table privacy.export_rules enable row level security;
alter table privacy.export_requests enable row level security;
revoke all on all tables in schema privacy from public, anon, authenticated;

-- Verification is recorded once per case for EITHER right — gated by whichever entry point is on and a
-- permission for it. (Replaces the 0092 version, which knew only deletion.)
create or replace function privacy.record_identity_verification(
  p_operator uuid, p_case uuid, p_method text, p_evidence_ref text
) returns uuid
language plpgsql security definer set search_path = privacy, app, audit, pg_temp
as $$
declare v_user uuid; v_id uuid; v_del boolean; v_exp boolean;
begin
  select (select enabled from privacy.execution_switches where name = 'operator_deletion_requests'),
         (select enabled from privacy.execution_switches where name = 'export_requests') into v_del, v_exp;
  if not (v_del or v_exp) then
    raise exception 'operator_entry_disabled' using errcode = 'insufficient_privilege';
  end if;
  if not exists (
    select 1 from app.operators o join policy.operator_permissions p on p.role = o.role
     where o.id = p_operator and o.active
       and ((v_del and p.permission = 'data_rights.request_deletion')
         or (v_exp and p.permission = 'data_rights.request_export'))) then
    raise exception 'operator_forbidden' using errcode = 'insufficient_privilege';
  end if;
  select c.user_id into v_user from app.support_cases c where c.id = p_case and c.category = 'data_rights';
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

-- The shared core. Self-service: only the person, as themselves. Operator: a verification on the case.
create or replace function privacy.create_export_request(
  p_user uuid, p_via text, p_verification uuid, p_actor_type audit.actor_type, p_actor uuid, p_case uuid
) returns uuid
language plpgsql security definer set search_path = privacy, app, audit, pg_temp
as $$
declare v_id uuid;
begin
  if not (select enabled from privacy.execution_switches where name = 'export_requests') then
    raise exception 'export_requests_disabled' using errcode = 'insufficient_privilege';
  end if;
  if not exists (select 1 from app.users where id = p_user) then
    raise exception 'export_request_unknown_user' using errcode = 'no_data_found';
  end if;
  if p_via = 'self_service' and (p_actor_type <> 'user' or p_actor is distinct from p_user) then
    raise exception 'export_request_not_own_account' using errcode = 'insufficient_privilege';
  end if;
  if p_via = 'operator_verified' and not exists (
       select 1 from privacy.identity_verifications v
        where v.id = p_verification and v.case_id = p_case and v.user_id = p_user) then
    raise exception 'export_request_unverified' using errcode = 'insufficient_privilege';
  end if;
  if p_case is not null then
    select id into v_id from privacy.export_requests
     where case_id = p_case and state in ('requested', 'building', 'ready', 'failed');
    if v_id is not null then return v_id; end if;   -- idempotent: the open request, history kept
  end if;
  insert into privacy.export_requests (user_id, case_id, requested_via, verification_id)
  values (p_user, p_case, p_via, p_verification) returning id into v_id;
  perform app.audit_write('user.data_export_requested', 'user', p_user::text, p_actor_type, p_actor, null,
                          jsonb_build_object('request_id', v_id, 'via', p_via), null);
  return v_id;
end $$;

create or replace function privacy.operator_request_data_export(p_operator uuid, p_case uuid, p_verification uuid)
returns uuid
language plpgsql security definer set search_path = privacy, app, pg_temp
as $$
declare v_user uuid;
begin
  if not (select enabled from privacy.execution_switches where name = 'export_requests') then
    raise exception 'export_requests_disabled' using errcode = 'insufficient_privilege';
  end if;
  perform app.require_operator_permission(p_operator, 'data_rights.request_export');
  select c.user_id into v_user from app.support_cases c where c.id = p_case and c.category = 'data_rights';
  if v_user is null then
    raise exception 'data_rights_case_not_found' using errcode = 'no_data_found';
  end if;
  return privacy.create_export_request(v_user, 'operator_verified', p_verification, 'operator', p_operator, p_case);
end $$;

-- ---------------------------------------------------------------- build
create or replace function privacy.claim_export_build(p_limit integer default 5)
returns table (request_id uuid, attempt integer)
language plpgsql security definer set search_path = privacy, pg_temp
as $$
begin
  if not (select enabled from privacy.execution_switches where name = 'export_execution') then
    raise exception 'export_execution_disabled' using errcode = 'insufficient_privilege';
  end if;
  if (select object_ttl from privacy.export_settings) is null then
    raise exception 'export_object_ttl_undefined' using errcode = 'insufficient_privilege';
  end if;
  return query
  with c as (select r.id from privacy.export_requests r where r.state in ('requested', 'failed')
              order by r.created_at limit p_limit for update skip locked)
  update privacy.export_requests r set state = 'building', attempts = r.attempts + 1
    from c where r.id = c.id
  returning r.id, r.attempts;
end $$;

-- The document: the person's OWN rows, allowlisted columns only, from the rules. Pure read.
create or replace function privacy.build_export_document(p_request uuid)
returns jsonb
language plpgsql security definer set search_path = privacy, app, pg_temp
as $$
declare v_req privacy.export_requests; r record; v_rows jsonb; v_doc jsonb := '{}'; v_excl jsonb := '{}'; v_cols text;
begin
  if not (select enabled from privacy.execution_switches where name = 'export_execution') then
    raise exception 'export_execution_disabled' using errcode = 'insufficient_privilege';
  end if;
  select * into v_req from privacy.export_requests where id = p_request;
  if v_req.state is distinct from 'building' then
    raise exception 'export_not_building' using errcode = 'invalid_parameter_value';
  end if;
  for r in select * from privacy.export_rules order by table_name loop
    if r.mode = 'excluded' then
      v_excl := v_excl || jsonb_build_object(r.table_name, r.reason);
      continue;
    end if;
    select string_agg(format('%L, t.%I', c, c), ', ') into v_cols from unnest(r.columns) c;
    execute format('select coalesce(jsonb_agg(jsonb_build_object(%s)), ''[]''::jsonb) from %s t where %s',
                   v_cols, r.table_name, r.own_filter) into v_rows using v_req.user_id;
    v_doc := v_doc || jsonb_build_object(r.table_name, v_rows);
  end loop;
  return jsonb_build_object('format', 'twinnin-export-v1', 'generated_at', now(),
                            'data', v_doc, 'not_included', v_excl);
end $$;

-- Outcome of a build. Only a stored object makes it `ready`; anything else is `failed` (retryable, history kept).
create or replace function privacy.complete_export_build(
  p_request uuid, p_ok boolean, p_object_path text default null, p_sha256 text default null,
  p_bytes bigint default null, p_error_code text default null
) returns privacy.export_state
language plpgsql security definer set search_path = privacy, app, audit, pg_temp
as $$
declare v_req privacy.export_requests; v_ttl interval;
begin
  select * into v_req from privacy.export_requests where id = p_request for update;
  if v_req.id is null then raise exception 'export_unknown' using errcode = 'no_data_found'; end if;
  if v_req.state in ('ready', 'delivered') then return v_req.state; end if;     -- idempotent
  if v_req.state <> 'building' then raise exception 'export_not_building' using errcode = 'invalid_parameter_value'; end if;
  select object_ttl into v_ttl from privacy.export_settings;
  if p_ok and coalesce(p_object_path, '') <> '' and v_ttl is not null then
    update privacy.export_requests set state = 'ready', object_path = p_object_path, content_sha256 = p_sha256,
           byte_size = p_bytes, built_at = now(), expires_at = now() + v_ttl, last_error_code = null
     where id = p_request;
  else
    update privacy.export_requests set state = 'failed',
           last_error_code = coalesce(p_error_code, case when v_ttl is null then 'object_ttl_undefined' else 'not_stored' end)
     where id = p_request;
  end if;
  perform app.audit_write(case when p_ok then 'user.data_export_built' else 'user.data_export_failed' end,
                          'user', v_req.user_id::text, 'job', null, null,
                          jsonb_build_object('request_id', p_request, 'attempt', v_req.attempts, 'error_code', p_error_code), null);
  return (select state from privacy.export_requests where id = p_request);
end $$;

-- ---------------------------------------------------------------- delivery: one link, once, while unexpired
create or replace function privacy.issue_export_link(p_operator uuid, p_request uuid)
returns table (object_path text, link_ttl_seconds integer)
language plpgsql security definer set search_path = privacy, app, audit, pg_temp
as $$
declare v_req privacy.export_requests; v_ttl interval;
begin
  if not (select enabled from privacy.execution_switches where name = 'export_delivery') then
    raise exception 'export_delivery_disabled' using errcode = 'insufficient_privilege';
  end if;
  perform app.require_operator_permission(p_operator, 'data_rights.request_export');
  select link_ttl into v_ttl from privacy.export_settings;
  if v_ttl is null then
    raise exception 'export_link_ttl_undefined' using errcode = 'insufficient_privilege';
  end if;
  select * into v_req from privacy.export_requests where id = p_request for update;
  if v_req.id is null then raise exception 'export_unknown' using errcode = 'no_data_found'; end if;
  if v_req.state = 'delivered' then raise exception 'export_already_delivered' using errcode = 'invalid_parameter_value'; end if;
  if v_req.state <> 'ready' then raise exception 'export_not_ready' using errcode = 'invalid_parameter_value'; end if;
  if v_req.expires_at <= now() then
    update privacy.export_requests set state = 'expired' where id = p_request;
    raise exception 'export_expired' using errcode = 'invalid_parameter_value';
  end if;
  update privacy.export_requests set state = 'delivered', delivered_at = now() where id = p_request;
  perform app.audit_write('user.data_exported', 'user', v_req.user_id::text, 'operator', p_operator, null,
                          jsonb_build_object('request_id', p_request), 'verified data-rights export delivered');
  return query select v_req.object_path, extract(epoch from v_ttl)::integer;
end $$;

-- Expiry: built exports past their lifetime are marked expired; their objects are returned for removal.
create or replace function privacy.expire_exports()
returns table (request_id uuid, object_path text)
language plpgsql security definer set search_path = privacy, app, audit, pg_temp
as $$
begin
  return query
  update privacy.export_requests r set state = 'expired'
   where r.state in ('ready', 'delivered') and r.expires_at <= now()
  returning r.id, r.object_path;
end $$;

revoke all on function policy.data_rights_permission_designation() from public, anon, authenticated;
revoke all on function privacy.create_export_request(uuid, text, uuid, audit.actor_type, uuid, uuid) from public, anon, authenticated;
revoke all on function privacy.operator_request_data_export(uuid, uuid, uuid) from public, anon, authenticated;
revoke all on function privacy.claim_export_build(integer) from public, anon, authenticated;
revoke all on function privacy.build_export_document(uuid) from public, anon, authenticated;
revoke all on function privacy.complete_export_build(uuid, boolean, text, text, bigint, text) from public, anon, authenticated;
revoke all on function privacy.issue_export_link(uuid, uuid) from public, anon, authenticated;
revoke all on function privacy.expire_exports() from public, anon, authenticated;
revoke all on function privacy.record_identity_verification(uuid, uuid, text, text) from public, anon, authenticated;

insert into privacy.table_inventory (table_name, personal, subject, data_category, purpose, disposition) values
  ('privacy.export_settings', false, 'none', null, 'export object and link lifetimes (NULL until D-4)', 'not_applicable'),
  ('privacy.export_rules', false, 'none', null, 'per-table export redaction rules', 'not_applicable'),
  ('privacy.export_requests', true, 'user', 'account', 'data-rights export requests and their lifecycle', 'pending_policy');

commit;
