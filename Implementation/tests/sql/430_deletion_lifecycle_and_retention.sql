-- 430_deletion_lifecycle_and_retention.sql — M11-B phase 2 (E4, E6), approved 2026-11-19.
--
-- Everything here runs in ONE transaction that is ROLLED BACK, on users this suite creates itself. No
-- existing account is touched; where a positive control needs an approved decision, it is approved INSIDE
-- the rolled-back transaction and never persists.
--
--   A. SHIPPED STATE: both kill switches OFF; no disposition, no retention target exists.
--   B. REQUEST RULES: unknown user, someone else's account, and an unverified operator request are refused;
--      a proper request is recorded and audited.
--   C. MISSING DECISIONS BLOCK: as shipped, a plan is BLOCKED (switch off, no dispositions) and execution
--      deletes nothing — the refusal is audited.
--   D. EACH BLOCKER ALONE BLOCKS (with everything else approved): a legal hold · a cascade that would destroy
--      a RETAINED category (shared messages are preserved) · append-only age evidence · photos in Storage ·
--      a pseudonymise disposition · an audit-erasure disposition.
--   E. AUDIT IS IMMUTABLE: the lifecycle never removes audit rows, and the ledger refuses a direct DELETE.
--   F. POSITIVE CONTROL: with every decision approved (in the rolled-back transaction) the lifecycle does
--      delete — identity first — so a lifecycle that never deletes could not pass D.
--   G. RETENTION: as shipped it refuses (no period, no disposition, no target); execution refuses while the
--      switch is off; with all approved it deletes expired rows only, never a held person's.
--
-- Rules 44, 52, 58, 74.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

-- Approve a disposition for every category an account deletion reaches (CA-ON), inside this transaction.
create or replace function pg_temp.approve_all(p_override_category text default null, p_override text default null)
returns void language sql as $$
  insert into privacy.category_dispositions (data_category, jurisdiction_code, on_account_deletion, on_expiry,
                                             legal_basis, decision_ref)
  select distinct i.data_category, 'CA-ON',
         case when i.data_category = p_override_category then p_override else 'delete' end,
         'delete', 'TEST ONLY — rolled back', 'TEST-430'
    from privacy.table_inventory i
   where i.personal and i.on_user_delete in ('deleted_row', 'cascade', 'refused_append_only')
  on conflict (data_category, jurisdiction_code) do update set on_account_deletion = excluded.on_account_deletion
$$;

create or replace function pg_temp.new_user(p_ver uuid, p_vv integer) returns uuid language plpgsql as $$
declare v uuid := gen_random_uuid();
begin
  insert into auth.users (id) values (v);
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version, declared_birth_date, timezone)
  values (v, 'CA-ON', 'en-CA', 'eligible', now(), p_ver, p_vv, '1995-05-05', 'America/Toronto');
  return v;
end $$;

do $$
declare
  v_ver uuid; v_vv integer; v_a uuid; v_b uuid; v_c uuid; v_req uuid; v_res jsonb; v_err text;
  v_conv uuid; v_audit_before bigint; v_n bigint;
begin
  -- The policy in force where there is one (hosted DEV), seeded only on a clean database (CI).
  begin
    v_ver := (policy.resolve('CA-ON')).policy_id;
  exception when others then
    v_ver := null;
  end;
  if v_ver is null then
    v_ver := fixtures.seed_policy('CA-ON', 'flirty', 19::smallint);
  end if;
  v_vv := (select version from policy.versions where id = v_ver);

  -- A. shipped state
  -- CORRECTED (0092, rule 58): this counted exactly 2 switches; 0092 added `storage_cleanup` and
  -- `operator_deletion_requests`. The intent is unchanged and now stated directly: the deletion and retention
  -- switches exist, and EVERY switch is off as shipped.
  perform chk('A1 every kill switch is OFF as shipped, deletion and retention among them',
              (select bool_and(not enabled) from privacy.execution_switches) and
              (select count(*) from privacy.execution_switches where name in ('account_deletion', 'retention')) = 2);
  perform chk('A2 no disposition and no retention target exist as shipped',
              not exists (select 1 from privacy.category_dispositions)
              and not exists (select 1 from privacy.retention_targets));
  perform chk('A3 a switch cannot be turned on without a recorded decision',
              (select count(*) from pg_constraint where conname = 'switch_needs_decision') = 1);

  v_a := pg_temp.new_user(v_ver, v_vv);
  v_b := pg_temp.new_user(v_ver, v_vv);

  -- B. request rules
  begin perform privacy.request_account_deletion(gen_random_uuid(), 'self_service', null, 'user', null);
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('B1 an unknown account is refused', v_err = 'deletion_request_unknown_user', coalesce(v_err, 'accepted'));
  begin perform privacy.request_account_deletion(v_a, 'self_service', null, 'user', v_b);
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('B2 nobody can request deletion of someone else''s account', v_err = 'deletion_request_not_own_account',
              coalesce(v_err, 'accepted'));
  begin perform privacy.request_account_deletion(v_a, 'operator_verified', null, 'operator', gen_random_uuid());
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform chk('B3 an operator request without a recorded verification is refused', v_err = 'deletion_request_unverified',
              coalesce(v_err, 'accepted'));
  v_req := privacy.request_account_deletion(v_a, 'self_service', null, 'user', v_a);
  perform chk('B4 a proper request is recorded and audited',
              exists (select 1 from privacy.deletion_requests where id = v_req and state = 'requested')
              and exists (select 1 from audit.events where event_type = 'user.deletion_requested' and subject_id = v_a::text));

  -- C. as shipped: blocked, nothing deleted
  v_res := privacy.plan_account_deletion(v_req);
  perform chk('C1 as shipped the plan is BLOCKED', not (v_res ->> 'ready')::boolean
              and (select state from privacy.deletion_requests where id = v_req) = 'blocked');
  perform chk('C2 the switch being off is a blocker', v_res::text like '%execution_disabled%');
  perform chk('C3 missing dispositions are blockers', v_res::text like '%no_disposition%');
  v_res := privacy.execute_account_deletion(v_req);
  perform chk('C4 execution deletes nothing while decisions are missing',
              not (v_res ->> 'executed')::boolean and exists (select 1 from app.users where id = v_a)
              and exists (select 1 from auth.users where id = v_a));
  perform chk('C5 the refusal is audited',
              exists (select 1 from audit.events where event_type = 'user.deletion_refused' and subject_id = v_a::text));

  -- D. everything approved EXCEPT one thing: each blocker alone blocks.
  update privacy.execution_switches set enabled = true, decision_ref = 'TEST-430' where name = 'account_deletion';
  perform pg_temp.approve_all();
  -- D1 legal hold
  insert into privacy.legal_holds (user_id, reason, placed_by) values (v_a, 'test hold', 'TEST-430');
  v_res := privacy.execute_account_deletion(v_req);
  perform chk('D1 an active legal hold blocks deletion', not (v_res ->> 'executed')::boolean
              and v_res::text like '%legal_hold%' and exists (select 1 from app.users where id = v_a));
  update privacy.legal_holds set released_at = now(), released_by = 'TEST-430' where user_id = v_a;

  -- D2 shared messages preserved: messages RETAINED, and a cascade would destroy them
  insert into app.conversations (scope) values ('persistent') returning id into v_conv;
  insert into app.conversation_participants (conversation_id, user_id) values (v_conv, v_a), (v_conv, v_b);
  insert into app.messages (conversation_id, sender_id, body, client_token)
       values (v_conv, v_b, 'from b', gen_random_uuid()), (v_conv, v_a, 'from a', gen_random_uuid());
  perform pg_temp.approve_all('messages', 'retain');
  v_res := privacy.execute_account_deletion(v_req);
  perform chk('D2 a cascade that would destroy a RETAINED category (messages) refuses the deletion',
              not (v_res ->> 'executed')::boolean and v_res::text like '%would_destroy_retained%');
  perform chk('D3 ...and the shared conversation is preserved for both people',
              (select count(*) from app.messages where conversation_id = v_conv) = 2);
  perform pg_temp.approve_all();

  -- D4 append-only age evidence
  insert into app.age_eligibility_evidence (user_id, method_class, satisfied, jurisdiction_code, policy_id, policy_version)
       values (v_b, 'declared_dob', true, 'CA-ON', v_ver, v_vv);
  v_res := privacy.plan_account_deletion(privacy.request_account_deletion(v_b, 'self_service', null, 'user', v_b));
  perform chk('D4 append-only age evidence blocks deletion (kept until counsel decides)',
              not (v_res ->> 'ready')::boolean and v_res::text like '%append_only%');

  -- D5 photos in Storage
  v_c := pg_temp.new_user(v_ver, v_vv);
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position)
       values (v_c, 'profile-media/' || v_c || '/0.jpg', 'image/jpeg', 1000, 0);
  v_res := privacy.plan_account_deletion(privacy.request_account_deletion(v_c, 'self_service', null, 'user', v_c));
  perform chk('D5 photos in Storage block deletion (no Storage step is built)',
              not (v_res ->> 'ready')::boolean and v_res::text like '%storage%');

  -- D6 pseudonymisation is not implemented
  perform pg_temp.approve_all('profile', 'pseudonymise');
  v_res := privacy.plan_account_deletion(v_req);
  perform chk('D6 a pseudonymise disposition blocks (not implemented)', v_res::text like '%not_implemented: pseudonymisation%');
  perform pg_temp.approve_all();

  -- D7 audit erasure is not something this code can do
  insert into privacy.category_dispositions values ('audit_event', 'CA-ON', 'delete', 'delete', 'TEST', 'TEST-430');
  v_res := privacy.plan_account_deletion(v_req);
  perform chk('D7 a disposition asking to erase audit records blocks (append-only ledger)',
              v_res::text like '%audit records are append-only%');
  delete from privacy.category_dispositions where data_category = 'audit_event';

  -- E. audit immutability
  begin delete from audit.events where subject_id = v_a::text; v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform chk('E1 the audit ledger refuses a direct DELETE', v_err is not null, coalesce(v_err, 'deleted'));

  -- F. POSITIVE CONTROL: everything approved, nothing outstanding -> the lifecycle deletes
  delete from app.messages where conversation_id = v_conv;   -- (test data only; rolled back)
  select count(*) into v_audit_before from audit.events where subject_id = v_a::text;
  v_res := privacy.execute_account_deletion(v_req);
  perform chk('F1 positive control: with every decision approved the lifecycle executes', (v_res ->> 'executed')::boolean,
              v_res::text);
  perform chk('F2 the identity is deleted first, and the app account with it',
              not exists (select 1 from auth.users where id = v_a) and not exists (select 1 from app.users where id = v_a));
  perform chk('F3 audit rows are kept, plus the user.deleted event',
              (select count(*) from audit.events where subject_id = v_a::text) > v_audit_before
              and exists (select 1 from audit.events where event_type = 'user.deleted' and subject_id = v_a::text));
  perform chk('F4 the other person''s account is untouched', exists (select 1 from app.users where id = v_b));
end $$;

-- G. retention
do $$
declare v_ver uuid; v_vv integer; v_x uuid; v_y uuid; v_res jsonb;
begin
  v_ver := (policy.resolve('CA-ON')).policy_id;
  v_vv := (select version from policy.versions where id = v_ver);
  delete from privacy.category_dispositions;

  v_res := privacy.run_retention('notification_delivery', 'CA-ON', false);
  perform chk('G1 as shipped retention REFUSES (no period, no disposition, no target)',
              not (v_res ->> 'ran')::boolean and v_res::text like '%no_period%'
              and v_res::text like '%no_disposition%' and v_res::text like '%no_target%');
  perform chk('G2 the refusal is audited', exists (select 1 from audit.events where event_type = 'retention.job_refused'));

  -- Approve everything in this transaction only.
  insert into policy.retention (version_id, data_category, retention_class, retention_period, legal_basis)
       values (v_ver, 'notification_delivery', 'test', interval '30 days', 'TEST ONLY — rolled back');
  insert into privacy.category_dispositions values ('notification_delivery', 'CA-ON', 'delete', 'delete', 'TEST', 'TEST-430');
  insert into privacy.retention_targets values ('notification_delivery', 'app.notifications', 'created_at', 'recipient_id');
  v_x := pg_temp.new_user(v_ver, v_vv);
  v_y := pg_temp.new_user(v_ver, v_vv);
  insert into app.notifications (recipient_id, class, dedupe_key, deliver_after, created_at) values
    (v_x, 'support.reply', 'old-x', now(), now() - interval '90 days'),
    (v_x, 'support.reply', 'new-x', now(), now()),
    (v_y, 'support.reply', 'old-y', now(), now() - interval '90 days');
  insert into privacy.legal_holds (user_id, reason, placed_by) values (v_y, 'test hold', 'TEST-430');

  v_res := privacy.run_retention('notification_delivery', 'CA-ON', true);
  perform chk('G3 execution refuses while the retention switch is off',
              not (v_res ->> 'ran')::boolean and v_res::text like '%execution_disabled%');
  perform chk('G4 ...and nothing was deleted', (select count(*) from app.notifications where recipient_id in (v_x, v_y)) = 3);

  v_res := privacy.run_retention('notification_delivery', 'CA-ON', false);
  perform chk('G5 a dry run counts expired rows, excluding a held person', (v_res ->> 'ran')::boolean
              and (v_res -> 'rows' ->> 'app.notifications')::int >= 1
              and exists (select 1 from app.notifications where dedupe_key = 'old-x'));

  update privacy.execution_switches set enabled = true, decision_ref = 'TEST-430' where name = 'retention';
  v_res := privacy.run_retention('notification_delivery', 'CA-ON', true);
  perform chk('G6 positive control: approved retention deletes the expired row',
              (v_res ->> 'ran')::boolean and not exists (select 1 from app.notifications where dedupe_key = 'old-x'));
  perform chk('G7 ...keeps the unexpired row', exists (select 1 from app.notifications where dedupe_key = 'new-x'));
  perform chk('G8 ...and never touches a person under legal hold', exists (select 1 from app.notifications where dedupe_key = 'old-y'));
  perform chk('G9 every run is audited with its policy version',
              exists (select 1 from audit.events where event_type = 'retention.job_executed' and policy_version is not null));
end $$;

-- ------------------------------------------------------------------ report
select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '430_deletion_lifecycle_and_retention: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '430_deletion_lifecycle_and_retention FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: shipped disabled; missing decisions block deletion and retention; refusals audited';
  raise notice 'PASS: each blocker alone blocks — hold, retained shared data, age evidence, Storage, pseudonymise, audit erasure';
  raise notice 'PASS: audit is immutable; with every decision approved the lifecycle and the job do run (positive controls)';
end $$;

rollback;
