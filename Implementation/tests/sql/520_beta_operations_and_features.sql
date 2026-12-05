-- 520_beta_operations_and_features.sql — M11-G decisions 2, 4 (R-1) and 8 (2026-11-24).
--
--   A. THE RETIRED beta_operations ROLE (CR-061): holds nothing; no role may be given an invitation permission; the
--      role may be given nothing (trigger, insert and update); an ordinary grant still passes (positive control).
--   B. FEATURE AVAILABILITY (R-1): calls is policy data, AVAILABLE on DEV; an unknown feature is unavailable; changing
--      it needs an approver and a reason, is audited, and an unknown feature cannot be created by the setter.
--   C. RECLASSIFICATION (decision 8): the public gate register is operator personal data, never exported.
--   D. GRANTS.
--
-- Rules 7, 44, 58; CR-057 (retired by CR-061); M11-G decisions 2, 4, 8.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function pg_temp.chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

do $$
declare v_err text;
begin
  -- ================================================================ A. the retired beta_operations role
  -- RULE 58: A1-A8 proved CR-057's least privilege for beta_operations (holds exactly issue + revoke, can issue and
  -- revoke). CR-061 (product owner, 2026-11-27) REMOVED server-side invitations, so the role is RETIRED: it holds
  -- nothing, nobody may be given an invitation permission, and the role may be given nothing. The enum value stays
  -- (PostgreSQL cannot drop one safely). Each refusal keeps a paired positive control (A6).
  perform pg_temp.chk('A1 beta_operations holds NOTHING (retired by CR-061)',
    not exists (select 1 from policy.operator_permissions where role::text = 'beta_operations'));
  perform pg_temp.chk('A2 no operator holds the role',
    not exists (select 1 from app.operators where role::text = 'beta_operations'));
  begin insert into policy.operator_permissions (role, permission) values ('owner', 'beta_invitations.issue');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('A3 NO role may be given an invitation permission, not even owner', v_err like 'beta_invitations permissions were retired%', coalesce(v_err, 'granted'));
  begin insert into policy.operator_permissions (role, permission) values ('beta_operations', 'reports.read');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('A4 beta_operations may be given nothing', v_err like 'the beta_operations role was retired%', coalesce(v_err, 'granted'));
  begin update policy.operator_permissions set permission = 'beta_invitations.issue'
         where role::text = 'owner' and permission = 'reports.read';
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('A5 ...nor reintroduced by an update', v_err like 'beta_invitations permissions were retired%', coalesce(v_err, 'widened'));
  begin insert into policy.operator_permissions (role, permission) values ('product_lead', 'reports.read');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('A6 POSITIVE CONTROL: an ordinary grant still passes the trigger (rolled back)', v_err is null, coalesce(v_err, ''));
  perform pg_temp.chk('A7 the invitation table and functions are gone',
    to_regclass('app.beta_invitations') is null
    and to_regprocedure('app.issue_beta_invitation(uuid, text, timestamptz, text)') is null
    and to_regprocedure('app.revoke_beta_invitation(uuid, uuid, text)') is null
    and to_regprocedure('app.provision_user_invited(uuid, text, text, uuid, text)') is null);

  -- ================================================================ B. feature availability (R-1)
  perform pg_temp.chk('B1 calls is AVAILABLE on DEV (seed)', app.feature_available('calls') = true);
  perform pg_temp.chk('B2 an unknown feature is UNAVAILABLE (fail closed)', app.feature_available('no_such_feature') = false);
  begin perform policy.set_feature_availability('calls', false, ' ', 'x'); v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B3 a change needs a named approver', v_err = 'feature_change_requires_approver', coalesce(v_err, 'changed'));
  begin perform policy.set_feature_availability('calls', false, 'TEST-520', ''); v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B4 a change needs a reason', v_err = 'feature_change_requires_reason', coalesce(v_err, 'changed'));
  begin perform policy.set_feature_availability('no_such_feature', true, 'TEST-520', 'x'); v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B5 the setter cannot create a feature', v_err = 'feature_unknown', coalesce(v_err, 'created'));
  perform policy.set_feature_availability('calls', false, 'TEST-520', 'TEST-520 calls off');
  perform pg_temp.chk('B6 calls OFF takes effect at once and is audited with before and after',
    app.feature_available('calls') = false
    and exists (select 1 from audit.events where event_type = 'feature.availability_changed' and subject_id = 'calls'
                 and (before_state ->> 'available')::boolean = true and (after_state ->> 'available')::boolean = false));
  perform policy.set_feature_availability('calls', true, 'TEST-520', 'TEST-520 calls back on');
  perform pg_temp.chk('B7 ...and back on', app.feature_available('calls') = true);

  -- ================================================================ C. reclassification (decision 8)
  perform pg_temp.chk('C1 the public gate register is operator personal data, pending policy',
    exists (select 1 from privacy.table_inventory where table_name = 'policy.jurisdiction_gate_status'
             and personal and subject = 'operator' and data_category = 'operator_reference' and disposition = 'pending_policy'));
  perform pg_temp.chk('C2 ...and never exported to a consumer',
    exists (select 1 from privacy.export_rules where table_name = 'policy.jurisdiction_gate_status' and mode = 'excluded'));

  -- ================================================================ D. grants
  perform pg_temp.chk('D1 no client role can read feature availability or execute the feature functions',
    not has_table_privilege('authenticated', 'policy.feature_availability', 'select')
    and not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                     where (n.nspname, p.proname) in (('app', 'feature_available'), ('policy', 'set_feature_availability'),
                                                      ('policy', 'beta_operations_least_privilege'))
                       and (has_function_privilege('authenticated', p.oid, 'execute')
                            or has_function_privilege('anon', p.oid, 'execute'))));
end $$;

-- ------------------------------------------------------------------ report (failures sort last, for the runner excerpt)
select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by ok desc, name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '520_beta_operations_and_features: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '520_beta_operations_and_features FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: beta operations is least-privilege and held by nobody; calls availability is audited policy data';
end $$;

rollback;
