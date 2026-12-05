-- 570_single_operator_mode.sql — CR-060 (approved 2026-11-26): single-operator mode.
--
--   A. THE OWNER ROLE: holds every permission any other role holds, plus data_rights.request_deletion (the
--      beta_invitations.* permissions were retired by CR-061); NOT the export permissions (D-6 stays ungranted). The designation triggers still
--      refuse every other role exactly as before.
--   B. THE EXCEPTION IS LIVE: true only for an ACTIVE owner while no OTHER active operator holds owner or safety_lead;
--      it switches off the moment one exists and back on when that operator is deactivated. Never for a safety lead.
--   C. WITH ANOTHER LEAD PRESENT, the owner is refused its own appeal exactly as any lead is (paired negative).
--   D. ALONE, the owner decides the appeal on its own restriction (positive control), and it is RECORDED AS NOT
--      INDEPENDENT on the case and in the ledger, in the same transaction (rule 44). A lift through an appeal is too.
--   E. THE OPERATOR VIEW says `applied_by_me`; the PERSON's view is unchanged (no operator, no independence field).
--   F. NOT CLIENT SURFACE.
--
-- Every other operator in the database is deactivated INSIDE this transaction (rolled back), so the suite tests the
-- exception by its own data, never by whatever operators happen to exist.
--
-- CR-060; M11-A decision 1; CR-057; D-5 / D-6; rules 44, 58, 74.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function pg_temp.chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

do $$
declare v_ver uuid; v_a uuid; v_b uuid; v_conv uuid; v_conn uuid; v_owner uuid; v_lead uuid; v_rep uuid;
        v_s1 uuid; v_s2 uuid;
begin
  update app.operators set active = false, deactivated_at = now() where active;

  v_ver := fixtures.seed_policy('CA-ON', 'flirty', 19::smallint);
  v_a := gen_random_uuid(); v_b := gen_random_uuid(); v_s1 := gen_random_uuid(); v_s2 := gen_random_uuid();
  insert into auth.users (id) values (v_a), (v_b), (v_s1), (v_s2);
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version,
                         declared_birth_date, timezone)
  values (v_a, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, (select version from policy.versions where id = v_ver), '1996-01-01', 'America/Toronto'),
         (v_b, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, (select version from policy.versions where id = v_ver), '1995-05-05', 'America/Toronto');
  insert into app.profiles (user_id, display_name, birth_date, gender_identity, matching_category)
  values (v_a, 'Ada', '1996-01-01', 'woman', 'women'), (v_b, 'Bo', '1995-05-05', 'man', 'men');
  insert into app.conversations (scope) values ('persistent') returning id into v_conv;
  insert into app.conversation_participants (conversation_id, user_id) values (v_conv, v_a), (v_conv, v_b);
  insert into app.connections (user_a, user_b, conversation_id)
  values (least(v_a, v_b), greatest(v_a, v_b), v_conv) returning id into v_conn;

  insert into app.operators (auth_subject, issuer, display_name, role)
  values (v_s1, 'supabase', 'Owner', 'owner') returning id into v_owner;
  insert into app.operators (auth_subject, issuer, display_name, role, active, deactivated_at)
  values (v_s2, 'supabase', 'Other Lead', 'safety_lead', false, now()) returning id into v_lead;

  select report_id into v_rep from app.report_user(v_a, v_b, 'harassment', 'narrative', null, null, false);

  create temporary table ids(a uuid, b uuid, owner uuid, lead uuid, rep uuid, restr uuid, appeal uuid) on commit drop;
  insert into ids (a, b, owner, lead, rep) values (v_a, v_b, v_owner, v_lead, v_rep);
end $$;

-- ====================================================================== A. the owner role
do $$
declare v_err text;
begin
  perform pg_temp.chk('A1 owner holds every permission any other role holds',
    not exists (select permission from policy.operator_permissions where role::text <> 'owner'
                except select permission from policy.operator_permissions where role::text = 'owner'));
  -- RULE 58: A2 asserted the owner held beta_invitations.issue/.revoke. CR-061 (2026-11-27) retired those permissions
  -- for every role; A2 now asserts nobody, the owner included, holds them.
  perform pg_temp.chk('A2 NO role holds a beta_invitations permission (retired by CR-061)',
    not exists (select 1 from policy.operator_permissions where permission like 'beta_invitations.%'));
  perform pg_temp.chk('A3 owner holds data_rights.request_deletion; NO role holds the export permissions (D-6)',
    exists (select 1 from policy.operator_permissions where role::text = 'owner' and permission = 'data_rights.request_deletion')
    and not exists (select 1 from policy.operator_permissions
                     where permission in ('data_rights.request_export', 'data_rights.issue_export_link')));
  perform pg_temp.chk('A4 no role but owner holds request_deletion',
    not exists (select 1 from policy.operator_permissions
                 where permission = 'data_rights.request_deletion' and role::text <> 'owner'));
  begin insert into policy.operator_permissions (role, permission) values ('owner', 'data_rights.request_export');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('A5 owner cannot be given the export permissions (D-6 not reopened)',
    v_err like '%only be granted to safety_lead%', coalesce(v_err, 'granted'));
  begin insert into policy.operator_permissions (role, permission) values ('support_agent', 'beta_invitations.issue');
        v_err := null; exception when others then v_err := sqlerrm; end;
  -- RULE 58: the refusal message changed with CR-061 (the permissions are retired, not reserved to a role).
  perform pg_temp.chk('A6 any role is refused an invitation permission',
    v_err like 'beta_invitations permissions were retired%', coalesce(v_err, 'granted'));
  begin insert into policy.operator_permissions (role, permission) values ('moderator', 'data_rights.request_deletion');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('A7 any other role is still refused request_deletion',
    v_err like '%only be granted to safety_lead%', coalesce(v_err, 'granted'));
  perform pg_temp.chk('A8 the data-rights execution switches are all still OFF (C16)',
    not exists (select 1 from privacy.execution_switches where enabled));
end $$;

-- ====================================================================== B. the exception is live
do $$
declare v record;
begin
  select * into v from ids;
  perform pg_temp.chk('B1 the owner ALONE: the exception holds', app.sole_operator_exception(v.owner));
  update app.operators set active = true, deactivated_at = null where id = v.lead;
  perform pg_temp.chk('B2 another ACTIVE safety lead: it switches OFF', not app.sole_operator_exception(v.owner));
  perform pg_temp.chk('B3 and it never applies to a safety lead', not app.sole_operator_exception(v.lead));
  update app.operators set active = false, deactivated_at = now() where id = v.lead;
  perform pg_temp.chk('B4 that lead deactivated: back ON (computed, never stored)', app.sole_operator_exception(v.owner));
  update app.operators set active = false, deactivated_at = now() where id = v.owner;
  perform pg_temp.chk('B5 an INACTIVE owner has no exception', not app.sole_operator_exception(v.owner));
  update app.operators set active = true, deactivated_at = null where id = v.owner;
end $$;

-- ====================================================================== C. another lead present: refused
do $$
declare v record; v_id uuid; v_case uuid; v_err text;
begin
  select * into v from ids;
  perform app.review_report(v.owner, v.rep, 'violation_noted', null);
  v_id := app.apply_restriction(v.owner, v.rep, 'suspension', 'harassment', 30, 'repeated contact');
  v_case := app.restriction_appeal(v.b, 'I think this is a mistake.');
  update ids set restr = v_id, appeal = v_case;
  perform pg_temp.chk('C1 the owner applied a restriction and the person appealed',
    app.is_restricted(v.b) and (select status = 'escalated' from app.support_cases where id = v_case));

  update app.operators set active = true, deactivated_at = null where id = v.lead;
  begin perform app.decide_appeal(v.owner, v_case, false, 'stands'); v_err := 'none';
  exception when insufficient_privilege then v_err := sqlerrm; end;
  perform pg_temp.chk('C2 with another lead active, the owner is refused its own appeal (independence kept)',
    v_err = 'appeal_not_independent', v_err);
  begin perform app.lift_restriction(v.owner, v_id, 'self-review'); v_err := 'none';
  exception when insufficient_privilege then v_err := sqlerrm; end;
  perform pg_temp.chk('C3 ... nor lift around it', v_err = 'appeal_not_independent', v_err);
  update app.operators set active = false, deactivated_at = now() where id = v.lead;
end $$;

-- ====================================================================== D. alone: decided, recorded as NOT independent
do $$
declare v record; v_case2 uuid;
begin
  select * into v from ids;
  perform app.decide_appeal(v.owner, v.appeal, false, 'reviewed: the restriction stands');
  perform pg_temp.chk('D1 POSITIVE CONTROL — alone, the owner upholds the appeal on its own restriction',
    (select status = 'resolved' and resolution = 'restriction_upheld' from app.support_cases where id = v.appeal)
    and app.is_restricted(v.b));
  perform pg_temp.chk('D2 the case records appeal_independent = false',
    (select appeal_independent = false from app.support_cases where id = v.appeal));
  perform pg_temp.chk('D3 the ledger records independent: false, as the owner',
    exists (select 1 from audit.events where event_type = 'moderation.appeal_decided' and subject_id = v.appeal::text
              and actor_id = v.owner and (after_state ->> 'independent') = 'false'));

  v_case2 := app.restriction_appeal(v.b, 'Please look again.');
  perform app.decide_appeal(v.owner, v_case2, true, 'contact was mutual; lifted');
  perform pg_temp.chk('D4 alone, the owner LIFTS on a second appeal; both records say not independent',
    not app.is_restricted(v.b)
    and (select appeal_independent = false and resolution = 'restriction_lifted' from app.support_cases where id = v_case2)
    and exists (select 1 from audit.events where event_type = 'moderation.restriction_lifted'
                  and subject_id = v.restr::text and (after_state ->> 'independent') = 'false'));
end $$;

-- ====================================================================== E. views
do $$
declare v record; j jsonb;
begin
  select * into v from ids;
  j := app.support_case(v.owner, v.appeal);
  perform pg_temp.chk('E1 the operator view says the restriction was applied by me, and the decision not independent',
    (j -> 'restriction' ->> 'applied_by_me') = 'true' and (j ->> 'appeal_independent') = 'false');
  update app.operators set active = true, deactivated_at = null where id = v.lead;
  j := app.support_case(v.lead, v.appeal);
  perform pg_temp.chk('E2 another operator viewing it: applied_by_me is false',
    (j -> 'restriction' ->> 'applied_by_me') = 'false');
  update app.operators set active = false, deactivated_at = now() where id = v.lead;
  perform pg_temp.chk('E3 the PERSON''s own view is unchanged: no operator, no independence (by its shape)',
    (select array_agg(p.parameter_name::text order by p.ordinal_position)
       from information_schema.routines r
       join information_schema.parameters p on p.specific_name = r.specific_name
      where r.routine_schema = 'app' and r.routine_name = 'my_restriction' and p.parameter_mode = 'OUT')
    = array['kind', 'category', 'effective_from', 'expires_at', 'appeal']);
end $$;

-- ====================================================================== F. not client surface
do $$
begin
  perform pg_temp.chk('F1 no client role may execute the exception check',
    not has_function_privilege('authenticated', 'app.sole_operator_exception(uuid)', 'execute')
    and not has_function_privilege('anon', 'app.sole_operator_exception(uuid)', 'execute'));
end $$;

-- ------------------------------------------------------------------ report (failures sort last, for the runner excerpt)
select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by ok desc, name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '570_single_operator_mode: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '570_single_operator_mode FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: the owner holds every permission; it decides its own appeals only while alone, recorded as not independent';
end $$;

rollback;
