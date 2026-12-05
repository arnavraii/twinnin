-- 370_moderation_review.sql — M10-B. Operators and the review of reports.
--
-- WHAT THIS SUITE DEFENDS:
--
--   A. OPERATORS ARE NOT USERS: a consumer account can never be an operator; an unknown,
--      inactive or consumer identity resolves to nothing; identity is subject + issuer.
--   B. ROLES ARE POLICY DATA, CHECKED SERVER-SIDE ON EVERY CALL: a moderator reads and
--      reviews but cannot reopen; a safety lead can; an inactive operator can do nothing.
--   C. THE QUEUE: open before reviewed, possible-danger and under-age reasons first, cross-border
--      flagged (stricter standard), prior reports counted — and no narrative in it.
--   D. READING IS AUDITED; DECIDING IS AUDITED; neither audit row carries the narrative or the
--      internal note. A decision marks the report reviewed (0044's reserved column) and is not
--      repeated unless reopened, which needs a reason.
--   E. NOT CLIENT SURFACE, AND NO ENFORCEMENT: no client role reaches any of it, and a review
--      changes nothing about the subject's account (rule 63 is untouched).
--
-- FDD 5.13; M0 9.4; rules 6, 44, 50, 63.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

do $$
declare v_ver uuid; v_a uuid; v_b uuid; v_c uuid; v_mod uuid; v_lead uuid; v_off uuid;
        v_r1 uuid; v_r2 uuid; v_r3 uuid;
begin
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-ON', 970, now() - interval '1 day', now() - interval '1 day', 'mod-test')
  returning id into v_ver;
  v_a := gen_random_uuid(); v_b := gen_random_uuid(); v_c := gen_random_uuid();
  insert into auth.users (id) values (v_a), (v_b), (v_c);
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version,
                         declared_birth_date, timezone)
  values (v_a, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, 970, '1996-01-01', 'America/Toronto'),
         (v_b, 'CA-QC', 'fr-CA', 'eligible', now(), v_ver, 970, '1995-05-05', 'America/Toronto'),
         (v_c, 'US-NY', 'en-US', 'eligible', now(), v_ver, 970, '1994-04-04', 'America/New_York');

  -- Operators: Auth subjects with NO app.users row.
  insert into auth.users (id) values (gen_random_uuid()), (gen_random_uuid()), (gen_random_uuid());
  insert into app.operators (auth_subject, issuer, display_name, role)
  select id, 'supabase', 'Mod', 'moderator' from auth.users
   where id not in (select id from app.users) and id not in (select auth_subject from app.operators)
   limit 1 returning id into v_mod;
  insert into app.operators (auth_subject, issuer, display_name, role)
  select id, 'supabase', 'Lead', 'safety_lead' from auth.users
   where id not in (select id from app.users) and id not in (select auth_subject from app.operators)
   limit 1 returning id into v_lead;
  insert into app.operators (auth_subject, issuer, display_name, role, active, deactivated_at)
  select id, 'supabase', 'Gone', 'safety_lead', false, now() from auth.users
   where id not in (select id from app.users) and id not in (select auth_subject from app.operators)
   limit 1 returning id into v_off;

  -- FIXTURE CHANGED BY CR-051 (F3, approved 2026-11-18): a report now needs an interaction
  -- context. A-B and A-C each get a conversation, so the reports below are filed exactly as
  -- before; the context rule itself is tested in 410.
  declare cv uuid; begin
    insert into app.conversations (scope) values ('persistent') returning id into cv;
    insert into app.conversation_participants (conversation_id, user_id) values (cv, v_a), (cv, v_b);
    insert into app.conversations (scope) values ('persistent') returning id into cv;
    insert into app.conversation_participants (conversation_id, user_id) values (cv, v_a), (cv, v_c);
  end;

  -- Reports: A reports B (same country, with a narrative and a block); C reports A
  -- (cross-border, under-age); B reports A (other).
  select report_id into v_r1 from app.report_user(v_a, v_b, 'harassment',
    'He kept messaging after I said no. <script>alert(1)</script>', null, null, true);
  select report_id into v_r2 from app.report_user(v_c, v_a, 'underage', null);
  select report_id into v_r3 from app.report_user(v_b, v_a, 'other', null);
  -- One transaction gives all three the same now(): set distinct times so "oldest first" is
  -- a real ordering, not a tie (the first draft read a tie as a failure).
  update app.user_reports set created_at = now() - interval '3 hours' where id = v_r1;
  update app.user_reports set created_at = now() - interval '2 hours' where id = v_r2;
  update app.user_reports set created_at = now() - interval '1 hour'  where id = v_r3;

  create temporary table ids(a uuid, b uuid, c uuid, md uuid, lead uuid, off_op uuid,
                             r1 uuid, r2 uuid, r3 uuid) on commit drop;
  insert into ids values (v_a, v_b, v_c, v_mod, v_lead, v_off, v_r1, v_r2, v_r3);
end $$;

-- ====================================================================== A. not users
do $$
declare v record; v_err text; v_sub uuid;
begin
  select * into v from ids;
  begin
    insert into app.operators (auth_subject, issuer, display_name, role) values (v.a, 'supabase', 'X', 'moderator');
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('A1 a consumer account can NEVER be an operator', v_err = 'refused', v_err);

  select auth_subject into v_sub from app.operators where id = v.md;
  -- AMENDED AT M11-A, 2026-11-18 (CR-047, approved): a moderator may now read restrictions and
  -- apply a TEMPORARY one. Re-pinned exhaustively, so any further permission still fails here.
  perform chk('A2 POSITIVE CONTROL — an active operator resolves, with their role and permissions',
              (select role from app.operator_context(v_sub, 'supabase')) = 'moderator'
              and (select permissions from app.operator_context(v_sub, 'supabase'))
                  = array['enforcement.apply_temporary', 'enforcement.read', 'reports.read', 'reports.review']);
  begin
    perform * from app.operator_context(v_sub, 'some-other-idp');
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('A3 the same subject from another issuer is NOT that operator', v_err = 'refused', v_err);
  begin
    perform * from app.operator_context(v.a, 'supabase');
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('A4 a consumer identity resolves to no operator', v_err = 'refused', v_err);
  begin
    perform * from app.operator_context((select auth_subject from app.operators where id = v.off_op), 'supabase');
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('A5 an INACTIVE operator resolves to nothing', v_err = 'refused', v_err);
end $$;

-- ====================================================================== B. roles
do $$
declare v record; v_err text;
begin
  select * into v from ids;
  begin
    perform * from app.moderation_queue(v.off_op);
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('B1 an inactive operator can read nothing', v_err = 'refused', v_err);
  perform chk('B2 POSITIVE — a moderator reads the queue', (select count(*) from app.moderation_queue(v.md)) = 3);
end $$;

-- ====================================================================== C. the queue
do $$
declare v record; q record; v_keys text;
begin
  select * into v from ids;
  select string_agg(q2.reason, ',' order by q2.ord) into v_keys
    from app.moderation_queue(v.md) with ordinality q2(report_id, reason, created_at, reviewed_at,
      rj, sj, cb, so, st, ab, hn, pr, ord);
  perform chk('C1 possible danger / under-age first, then oldest', v_keys = 'underage,harassment,other', v_keys);
  select * into q from app.moderation_queue(v.md) where report_id = v.r2;
  perform chk('C2 a CA–US report is flagged cross-border (apply the stricter standard)', q.cross_border, q.subject_jurisdiction);
  select * into q from app.moderation_queue(v.md) where report_id = v.r3;
  perform chk('C3 a CA–CA report is not', not q.cross_border);
  perform chk('C4 prior reports on the subject are counted', q.subject_total_reports = 2, q.subject_total_reports::text);
  select * into q from app.moderation_queue(v.md) where report_id = v.r1;
  perform chk('C5 the queue says a narrative exists and the reporter also blocked — and carries no narrative',
              q.has_narrative and q.also_blocked
              and not exists (select 1 from information_schema.parameters p
                                join information_schema.routines r on r.specific_name = p.specific_name
                               where r.routine_name = 'moderation_queue' and p.parameter_mode = 'OUT'
                                 and p.parameter_name = 'narrative'));
end $$;

-- ====================================================================== D. read, decide, reopen
do $$
declare v record; d record; v_err text; v_n integer;
begin
  select * into v from ids;
  select * into d from app.moderation_report(v.md, v.r1);
  perform chk('D1 the operator reads the narrative as stored — not interpreted', d.narrative ~ '<script>');
  perform chk('D2 READING IS AUDITED, by the operator',
              exists (select 1 from audit.events where event_type = 'moderation.report_viewed'
                         and subject_id = v.r1::text and actor_type = 'operator' and actor_id = v.md));
  perform chk('D3 and the audit row carries no narrative',
              not exists (select 1 from audit.events where subject_id = v.r1::text
                             and (coalesce(after_state::text, '') ~ 'messaging' or coalesce(reason, '') ~ 'messaging')));

  perform app.review_report(v.md, v.r1, 'violation_noted', 'Pattern of contact after refusal; watch.');
  perform chk('D4 a decision marks the report reviewed', (select reviewed_at from app.user_reports where id = v.r1) is not null);
  perform chk('D5 deciding is audited with the outcome as its reason, and no note',
              exists (select 1 from audit.events where event_type = 'moderation.report_reviewed'
                         and subject_id = v.r1::text and reason = 'violation_noted'
                         and coalesce(after_state::text, '') !~ 'watch'));
  begin
    perform app.review_report(v.md, v.r1, 'no_violation');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('D6 a reviewed report is not reviewed again', v_err = 'already_reviewed', v_err);
  begin
    perform app.reopen_report(v.md, v.r1, 'second look');
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('D7 a MODERATOR cannot reopen', v_err = 'refused', v_err);
  begin
    perform app.reopen_report(v.lead, v.r1, '  ');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('D8 reopening needs a reason', v_err = 'reason_required', v_err);
  perform app.reopen_report(v.lead, v.r1, 'second look requested');
  perform chk('D9 a SAFETY LEAD reopens it, audited',
              (select reviewed_at from app.user_reports where id = v.r1) is null
              and exists (select 1 from audit.events where event_type = 'moderation.report_reopened'
                             and subject_id = v.r1::text and actor_id = v.lead));
  perform app.review_report(v.lead, v.r1, 'escalated');
  select count(*) into v_n from app.report_reviews where report_id = v.r1;
  perform chk('D10 the history keeps both reviews', v_n = 2, v_n::text);
  perform chk('D11 the queue hides reviewed reports by default, and shows them when asked',
              not exists (select 1 from app.moderation_queue(v.md) where report_id = v.r1)
              and exists (select 1 from app.moderation_queue(v.md, true) where report_id = v.r1));
end $$;

-- ====================================================================== E. access and no enforcement
do $$
declare v record;
begin
  select * into v from ids;
  perform chk('E1 a review changes nothing about the subject''s account (rule 63 untouched)',
              app.is_interactive(v.b));
  perform chk('E2 no client role reads operators, reviews or reports',
              not has_table_privilege('authenticated', 'app.operators', 'select')
              and not has_table_privilege('authenticated', 'app.report_reviews', 'select')
              and not has_table_privilege('authenticated', 'app.user_reports', 'select'));
  perform chk('E3 no client role calls the queue, the report or a decision',
              not has_function_privilege('authenticated', 'app.moderation_queue(uuid, boolean, integer)', 'execute')
              and not has_function_privilege('authenticated', 'app.moderation_report(uuid, uuid)', 'execute')
              and not has_function_privilege('authenticated', 'app.review_report(uuid, uuid, app.review_outcome, text)', 'execute')
              and not has_function_privilege('anon', 'app.operator_context(uuid, text)', 'execute'));
end $$;

-- ------------------------------------------------------------------ report
select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '370_moderation_review: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '370_moderation_review FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: operators are not users — subject + issuer, active only, never a consumer account';
  raise notice 'PASS: roles are policy data checked on every call';
  raise notice 'PASS: the queue — open first, danger first, cross-border flagged, no narrative';
  raise notice 'PASS: reading and deciding audited without the narrative or note; reopen needs a lead and a reason';
  raise notice 'PASS: not client surface, and no enforcement';
end $$;

rollback;
