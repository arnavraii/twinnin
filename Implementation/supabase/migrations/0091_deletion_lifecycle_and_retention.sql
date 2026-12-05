-- 0091 — M11-B phase 2: the account-deletion LIFECYCLE (E4) and the retention JOB (E6), both FAIL-CLOSED
-- and DISABLED (product owner, 2026-11-19). Also CR-054's category names, as a reference list.
--
-- WHAT THIS AUTHORIZES: nothing runs. Both kill switches are OFF; there are NO approved dispositions, NO
-- retention periods and NO retention targets, so every request plans as BLOCKED and every retention run is
-- REFUSED. Turning any of it on needs an approved decision recorded here (decision_ref) — never a default.
--
-- THE LIFECYCLE, not a raw DELETE: request (verified, audited) -> plan (computed from the inventory and the
-- live schema; audited) -> execute (RE-PLANS — stored is not current — and refuses on ANY blocker; audited).
-- It refuses when: the switch is off · a legal hold is active · any table an account deletion would reach
-- has no approved disposition for the person's jurisdiction · a cascade would destroy a table whose
-- approved disposition is NOT 'delete' (shared conversations, safety evidence are preserved that way) ·
-- an append-only table holds the person's rows (age evidence) · photos remain in Storage (no Storage
-- worker yet) · a disposition asks for pseudonymisation (not implemented). It NEVER deletes or edits the
-- audit ledger. It deletes from auth.users (the identity, which cascades into app.users), never only the
-- app row, so no sign-in identity is left behind.
--
-- CR-054 is NAMES ONLY: no period, no disposition, no legal approval (C16 stays with counsel).
begin;

-- ---------------------------------------------------------------- CR-054: category names
create table privacy.data_categories (
  name        text primary key,
  description text not null
);
insert into privacy.data_categories (name, description) values
  ('account', 'the account record'),
  ('profile', 'profile, preferences, interests'),
  ('profile_media', 'profile photos and their review state'),
  ('location_cell', 'coarse discovery cell'),
  ('age_eligibility', 'append-only eligibility evidence'),
  ('platform_age_signal', 'platform age-range assertion (rule 66)'),
  ('assurance_result', 'assurance attempts and minimum outcomes'),
  ('assurance_consent', 'assurance consent records'),
  ('assurance_artefact', 'provider-side artefacts (never in the app DB, rule 46)'),
  ('discovery_activity', 'likes and passes'),
  ('match_and_game', 'matches, invitations, sessions, rounds, Keep Talking'),
  ('game_answers', 'game answers'),
  ('connection', 'connections'),
  ('messages', 'conversations, participants, messages'),
  ('call_metadata', 'call lifecycle metadata'),
  ('date_planning', 'date plans, options, votes, acknowledgements, bookings'),
  ('date_safety', 'check-ins and private date feedback'),
  ('trusted_contact', 'a third party''s contact details'),
  ('notification_delivery', 'notifications, device tokens, preferences'),
  ('safety_case', 'reports, reviews, additions, blocks, restrictions'),
  ('support_case', 'Help & support requests and threads'),
  ('entitlement', 'entitlement grants'),
  ('operational', 'operational records such as throttling windows'),
  ('operational_logs', 'platform operational logs (ids only, rule 50)'),
  ('operator_account', 'internal staff accounts'),
  ('operator_reference', 'staff ids on approved configuration'),
  ('audit_event', 'the append-only audit ledger'),
  ('abandoned_unverified_account', 'the abandoned-account lifecycle');

-- policy.retention may only name a CR-054 category (it is empty: no period exists).
alter table policy.retention drop constraint retention_category_known;
alter table policy.retention add constraint retention_category_known
  foreign key (data_category) references privacy.data_categories(name);
alter table privacy.table_inventory add constraint table_inventory_category_known
  foreign key (data_category) references privacy.data_categories(name);
alter table privacy.storage_inventory add constraint storage_inventory_category_known
  foreign key (data_category) references privacy.data_categories(name);

-- ---------------------------------------------------------------- switches, dispositions, holds
create table privacy.execution_switches (
  name         text primary key check (name in ('account_deletion', 'retention')),
  enabled      boolean not null default false,
  decision_ref text,
  changed_at   timestamptz not null default now(),
  constraint switch_needs_decision check (not enabled or decision_ref is not null)
);
insert into privacy.execution_switches (name, enabled) values ('account_deletion', false), ('retention', false);

-- What happens to a category, per jurisdiction — EMPTY until counsel and the product owner approve.
create table privacy.category_dispositions (
  data_category      text not null references privacy.data_categories(name),
  jurisdiction_code  text not null,
  on_account_deletion text not null check (on_account_deletion in ('delete', 'retain', 'pseudonymise')),
  on_expiry          text not null check (on_expiry in ('delete', 'pseudonymise', 'review')),
  legal_basis        text not null,
  decision_ref       text not null,
  approved_at        timestamptz not null default now(),
  primary key (data_category, jurisdiction_code)
);

create table privacy.legal_holds (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null,
  reason       text not null,
  placed_by    text not null,
  placed_at    timestamptz not null default now(),
  released_at  timestamptz,
  released_by  text,
  constraint release_is_attributed check ((released_at is null) = (released_by is null))
);
create index legal_holds_active on privacy.legal_holds (user_id) where released_at is null;

-- Which table and clock a category's retention applies to — EMPTY: no target is assumed.
create table privacy.retention_targets (
  data_category  text not null references privacy.data_categories(name),
  table_name     text not null,
  clock_column   text not null,
  subject_column text not null,
  primary key (data_category, table_name)
);

create type privacy.deletion_state as enum ('requested', 'blocked', 'ready', 'completed', 'cancelled');
create table privacy.deletion_requests (
  id               uuid primary key default gen_random_uuid(),
  user_id          uuid not null,
  requested_via    text not null check (requested_via in ('operator_verified', 'self_service')),
  verification_ref text,
  state            privacy.deletion_state not null default 'requested',
  blockers         text[] not null default '{}',
  plan             jsonb,
  created_at       timestamptz not null default now(),
  planned_at       timestamptz,
  completed_at     timestamptz,
  constraint operator_request_is_verified
    check (requested_via <> 'operator_verified' or verification_ref is not null)
);

alter table privacy.execution_switches enable row level security;
alter table privacy.category_dispositions enable row level security;
alter table privacy.legal_holds enable row level security;
alter table privacy.retention_targets enable row level security;
alter table privacy.deletion_requests enable row level security;
alter table privacy.data_categories enable row level security;
revoke all on all tables in schema privacy from public, anon, authenticated;

insert into privacy.table_inventory (table_name, personal, subject, data_category, purpose, disposition) values
  ('privacy.data_categories', false, 'none', null, 'CR-054 category names', 'not_applicable'),
  ('privacy.execution_switches', false, 'none', null, 'kill switches for deletion and retention (off)', 'not_applicable'),
  ('privacy.category_dispositions', false, 'none', null, 'approved dispositions per category and jurisdiction (empty)', 'not_applicable'),
  ('privacy.retention_targets', false, 'none', null, 'retention targets per category (empty)', 'not_applicable'),
  ('privacy.legal_holds', true, 'user', 'account', 'legal holds that stop deletion and retention for a person', 'pending_policy'),
  ('privacy.deletion_requests', true, 'user', 'account', 'account-deletion requests and their plans', 'pending_policy');

-- ---------------------------------------------------------------- the lifecycle
create or replace function privacy.request_account_deletion(
  p_user uuid, p_via text, p_verification_ref text, p_actor_type audit.actor_type, p_actor uuid
) returns uuid
language plpgsql security definer set search_path = privacy, app, audit, pg_temp
as $$
declare v_id uuid;
begin
  if not exists (select 1 from app.users where id = p_user) then
    raise exception 'deletion_request_unknown_user' using errcode = 'no_data_found';
  end if;
  -- Self-service: only the person, as themselves. Operator: only with a recorded verification.
  if p_via = 'self_service' and (p_actor_type <> 'user' or p_actor is distinct from p_user) then
    raise exception 'deletion_request_not_own_account' using errcode = 'insufficient_privilege';
  end if;
  if p_via = 'operator_verified' and (p_actor_type <> 'operator' or coalesce(p_verification_ref, '') = '') then
    raise exception 'deletion_request_unverified' using errcode = 'insufficient_privilege';
  end if;
  insert into privacy.deletion_requests (user_id, requested_via, verification_ref)
  values (p_user, p_via, p_verification_ref) returning id into v_id;
  perform app.audit_write('user.deletion_requested', 'user', p_user::text, p_actor_type, p_actor,
                          null, jsonb_build_object('request_id', v_id, 'via', p_via), null);
  return v_id;
end $$;

-- Computes the plan and its blockers. Pure with respect to personal data: it reads, never changes it.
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

  -- Storage objects are outside every cascade; there is no Storage worker yet.
  select count(*) into v_n from app.profile_media where user_id = v_req.user_id;
  if v_n > 0 then
    v_blk := v_blk || format('storage: %s photo object(s) must be removed by a Storage step that is not built', v_n);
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
      'Storage: profile-media objects (worker not built)',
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

create or replace function privacy.execute_account_deletion(p_request uuid)
returns jsonb
language plpgsql security definer set search_path = privacy, app, audit, pg_temp
as $$
declare v_plan jsonb; v_user uuid;
begin
  -- RE-PLAN: what was ready yesterday is not ready today until it is checked again.
  v_plan := privacy.plan_account_deletion(p_request);
  select user_id into v_user from privacy.deletion_requests where id = p_request;
  if not (v_plan ->> 'ready')::boolean then
    perform app.audit_write('user.deletion_refused', 'user', v_user::text, 'service', null, null,
                            jsonb_build_object('request_id', p_request, 'blockers', v_plan -> 'blockers'), null);
    return jsonb_build_object('executed', false, 'blockers', v_plan -> 'blockers');
  end if;
  -- The identity first: it cascades into app.users and on through the approved closure.
  delete from auth.users where id = v_user;
  if exists (select 1 from app.users where id = v_user) then
    delete from app.users where id = v_user;
  end if;
  update privacy.deletion_requests set state = 'completed', completed_at = now() where id = p_request;
  perform app.audit_write('user.deleted', 'user', v_user::text, 'service', null, null,
                          jsonb_build_object('request_id', p_request), 'account deletion lifecycle');
  return jsonb_build_object('executed', true);
end $$;

-- ---------------------------------------------------------------- the retention job
create or replace function privacy.run_retention(p_category text, p_jurisdiction text, p_execute boolean default false)
returns jsonb
language plpgsql security definer set search_path = privacy, app, policy, audit, pg_temp
as $$
declare
  v_blk    text[] := '{}';
  v_policy policy.resolved;
  v_period interval;
  v_disp   privacy.category_dispositions;
  r        record;
  v_n      bigint;
  v_total  bigint := 0;
  v_counts jsonb := '{}';
begin
  if not exists (select 1 from privacy.data_categories where name = p_category) then
    raise exception 'retention_unknown_category' using errcode = 'invalid_parameter_value';
  end if;
  begin
    v_policy := policy.resolve(p_jurisdiction);
    select r2.retention_period into v_period from policy.retention r2
     where r2.version_id = v_policy.policy_id and r2.data_category = p_category;
  exception when others then
    v_period := null;
  end;
  if v_period is null then
    v_blk := v_blk || format('no_period: no established retention period for %s in %s (C16)', p_category, p_jurisdiction);
  end if;
  select * into v_disp from privacy.category_dispositions
   where data_category = p_category and jurisdiction_code = p_jurisdiction;
  if v_disp.data_category is null then
    v_blk := v_blk || format('no_disposition: %s has no approved disposition for %s', p_category, p_jurisdiction);
  elsif v_disp.on_expiry <> 'delete' then
    v_blk := v_blk || format('not_implemented: on-expiry %s for %s', v_disp.on_expiry, p_category);
  end if;
  if not exists (select 1 from privacy.retention_targets where data_category = p_category) then
    v_blk := v_blk || format('no_target: no retention target is defined for %s', p_category);
  end if;
  if p_execute and not (select enabled from privacy.execution_switches where name = 'retention') then
    v_blk := v_blk || 'execution_disabled: retention is switched off'::text;
  end if;

  if cardinality(v_blk) > 0 then
    perform app.audit_write('retention.job_refused', 'retention', p_category, 'job', null, null,
                            jsonb_build_object('jurisdiction', p_jurisdiction, 'blockers', cardinality(v_blk)), null);
    return jsonb_build_object('ran', false, 'blockers', to_jsonb(v_blk));
  end if;

  -- Expired rows of people in this jurisdiction, never anyone under an active legal hold.
  for r in select * from privacy.retention_targets where data_category = p_category loop
    execute format(
      'select count(*) from %s t join app.users u on u.id = t.%I
        where u.jurisdiction_code = $1 and t.%I < now() - $2
          and not exists (select 1 from privacy.legal_holds h where h.user_id = t.%I and h.released_at is null)',
      r.table_name, r.subject_column, r.clock_column, r.subject_column)
      into v_n using p_jurisdiction, v_period;
    if p_execute and v_n > 0 then
      execute format(
        'delete from %s t using app.users u where u.id = t.%I and u.jurisdiction_code = $1 and t.%I < now() - $2
           and not exists (select 1 from privacy.legal_holds h where h.user_id = t.%I and h.released_at is null)',
        r.table_name, r.subject_column, r.clock_column, r.subject_column)
        using p_jurisdiction, v_period;
    end if;
    v_counts := v_counts || jsonb_build_object(r.table_name, v_n);
    v_total := v_total + v_n;
  end loop;
  perform app.audit_write('retention.job_executed', 'retention', p_category, 'job', null, null,
                          jsonb_build_object('jurisdiction', p_jurisdiction, 'execute', p_execute,
                                             'rows', v_total, 'policy_version', v_policy.policy_version), null,
                          v_policy.policy_id, v_policy.policy_version);
  return jsonb_build_object('ran', true, 'executed', p_execute, 'rows', v_counts);
end $$;

revoke all on function privacy.request_account_deletion(uuid, text, text, audit.actor_type, uuid) from public, anon, authenticated;
revoke all on function privacy.plan_account_deletion(uuid) from public, anon, authenticated;
revoke all on function privacy.execute_account_deletion(uuid) from public, anon, authenticated;
revoke all on function privacy.run_retention(text, text, boolean) from public, anon, authenticated;

commit;
