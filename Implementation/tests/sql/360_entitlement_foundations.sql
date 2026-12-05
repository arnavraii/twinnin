-- 360_entitlement_foundations.sql — M10-A. Provider-independent entitlement foundations.
--
-- WHAT THIS SUITE DEFENDS:
--
--   A. SAFETY IS NEVER PAYWALLED, STRUCTURALLY: every protected capability resolves `allowed`
--      with reason `never_gated` for anybody, with or without entitlements; a protected
--      capability cannot be attached to an entitlement, made gatable, or removed.
--   B. NOTHING IS INVENTED: the entitlement catalogue and its capability map ship EMPTY; the
--      storefront source is locked.
--   C. THE RESOLVER, with a test-only entitlement (rolled back): unknown capability is an
--      error, an ungated one is allowed, a gated one follows active, dated and revoked grants.
--   D. SERVER-SIDE ONLY AND AUDITED: a user cannot grant or revoke; every change writes
--      `entitlement.changed` in the same transaction; an operator needs a reason; the owner's
--      view carries no provider reference; no client role reaches any of it.
--
-- FDD 5.15 / A6; TDD B1; rules 5, 6, 44.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

do $$
declare v_ver uuid; v_a uuid; v_b uuid;
begin
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-ON', 960, now() - interval '1 day', now() - interval '1 day', 'ent-test')
  returning id into v_ver;
  v_a := gen_random_uuid(); v_b := gen_random_uuid();
  insert into auth.users (id) values (v_a), (v_b);
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version,
                         declared_birth_date, timezone)
  values (v_a, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, 960, '1996-01-01', 'America/Toronto'),
         (v_b, 'US-NY', 'en-US', 'eligible', now(), v_ver, 960, '1995-05-05', 'America/New_York');
  create temporary table ids(a uuid, b uuid) on commit drop;
  insert into ids values (v_a, v_b);
end $$;

-- ====================================================================== A. never paywalled
do $$
declare v record; c record; v_bad integer := 0; v_err text;
begin
  select * into v from ids;
  for c in select key from policy.capabilities where never_gated loop
    if not exists (select 1 from app.capability_allowed(v.a, c.key) where allowed and reason = 'never_gated') then
      v_bad := v_bad + 1;
    end if;
  end loop;
  perform chk('A1 every protected capability is allowed, as never_gated, with no entitlement', v_bad = 0, v_bad::text);
  perform chk('A2 the protected set covers block, report, resources, check-in, account access and data rights, basic messaging',
              (select count(*) from policy.capabilities where never_gated and key in
                 ('safety.block', 'safety.report', 'safety.resources', 'safety.checkin',
                  'safety.trusted_share', 'account.access', 'account.data_rights',
                  'connection.basic_messaging')) = 8);

  insert into policy.entitlements (key, description) values ('t_tier', 'test only — rolled back');
  begin
    insert into policy.entitlement_capabilities values ('t_tier', 'safety.report');
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('A3 a protected capability can NEVER be attached to an entitlement', v_err = 'refused', v_err);
  begin
    update policy.capabilities set never_gated = false where key = 'safety.block';
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('A4 nor be made gatable in place', v_err = 'refused', v_err);
  begin
    delete from policy.capabilities where key = 'account.data_rights';
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('A5 nor be removed', v_err = 'refused', v_err);
end $$;

-- ====================================================================== B. nothing invented
do $$
declare v_err text;
begin
  perform chk('B1 the entitlement catalogue ships EMPTY (only this suite''s rolled-back test row)',
              (select count(*) from policy.entitlements where key <> 't_tier') = 0);
  perform chk('B2 and so does the capability map',
              (select count(*) from policy.entitlement_capabilities) = 0);
  perform chk('B3 only protected capabilities are seeded — no gatable one is invented',
              not exists (select 1 from policy.capabilities where not never_gated));
  perform chk('B4 no column anywhere in the entitlement schema holds a price, currency or SKU',
              not exists (select 1 from information_schema.columns
                           where (table_schema, table_name) in
                                 (('policy', 'entitlements'), ('policy', 'capabilities'),
                                  ('policy', 'entitlement_capabilities'), ('app', 'entitlement_grants'))
                             and column_name ~ '(price|amount|currency|sku|product_id|cost)'));
  begin
    insert into app.entitlement_grants (user_id, entitlement_key, source, provider, provider_ref)
    values ((select a from ids), 't_tier', 'store', 'any', 'ref');
    v_err := 'none';
  exception when check_violation then v_err := 'refused';
  end;
  perform chk('B5 the STORE source is locked until the storefront gate', v_err = 'refused', v_err);
end $$;

-- ====================================================================== C. the resolver
do $$
declare v record; r record; v_err text; v_g uuid; v_g2 uuid;
begin
  select * into v from ids;
  begin
    perform * from app.capability_allowed(v.a, 'nothing.like_this');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := 'refused';
  end;
  perform chk('C1 an UNKNOWN capability is an error, never a silent allow', v_err = 'refused', v_err);

  insert into policy.capabilities (key, description) values ('t.feature', 'test only — rolled back');
  select * into r from app.capability_allowed(v.a, 't.feature');
  perform chk('C2 a known capability no entitlement unlocks is not gated', r.allowed and r.reason = 'not_gated', r.reason);

  insert into policy.entitlement_capabilities values ('t_tier', 't.feature');
  select * into r from app.capability_allowed(v.a, 't.feature');
  perform chk('C3 once gated, no grant means not entitled', not r.allowed and r.reason = 'not_entitled', r.reason);

  v_g := app.grant_entitlement(v.a, 't_tier', 'promotion', 'service', null, null,
                               now() - interval '1 hour', now() + interval '1 day');
  select * into r from app.capability_allowed(v.a, 't.feature');
  perform chk('C4 an active grant entitles', r.allowed and r.reason = 'entitled', r.reason);
  select * into r from app.capability_allowed(v.b, 't.feature');
  perform chk('C5 and only its own person', not r.allowed, r.reason);
  select * into r from app.capability_allowed(v.a, 't.feature', now() + interval '2 days');
  perform chk('C6 after its end, it no longer does', not r.allowed, r.reason);
  select * into r from app.capability_allowed(v.a, 'safety.block', now() + interval '2 days');
  perform chk('C7 PAIRED — the protected capability is unaffected either way', r.allowed and r.reason = 'never_gated', r.reason);

  v_g2 := app.grant_entitlement(v.a, 't_tier', 'support', 'operator', null, 'goodwill after an outage');
  perform chk('C8 an open-ended grant outlasts a dated one in the owner''s view',
              (select ends_at from app.my_entitlements(v.a) where entitlement_key = 't_tier') is null);

  perform app.revoke_entitlement(v_g, 'test', 'service');
  perform app.revoke_entitlement(v_g2, 'test', 'service');
  select * into r from app.capability_allowed(v.a, 't.feature');
  perform chk('C9 a revoked grant no longer entitles', not r.allowed, r.reason);
  perform app.revoke_entitlement(v_g2, 'again', 'service');
  perform chk('C10 revoking twice is idempotent',
              (select revoke_reason from app.entitlement_grants where id = v_g2) = 'test');

  create temporary table grants(g uuid, g2 uuid) on commit drop;
  insert into grants values (v_g, v_g2);
end $$;

-- ====================================================================== D. server-side, audited
do $$
declare v record; g record; v_err text;
begin
  select * into v from ids;
  select * into g from grants;
  begin
    perform app.grant_entitlement(v.a, 't_tier', 'promotion', 'user', v.a);
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('D1 a user can never grant an entitlement — not even to themselves', v_err = 'refused', v_err);
  begin
    perform app.revoke_entitlement(g.g, 'x', 'user', v.a);
    v_err := 'none';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('D2 nor revoke one', v_err = 'refused', v_err);

  perform chk('D3 every grant and revocation is audited in the same transaction (rule 44)',
              (select count(*) from audit.events where event_type = 'entitlement.changed'
                 and subject_id in (g.g::text, g.g2::text)) = 4);
  perform chk('D4 the audit row names the actor type',
              exists (select 1 from audit.events where event_type = 'entitlement.changed'
                         and subject_id = g.g2::text and actor_type = 'operator'));
  begin
    perform app.grant_entitlement(v.a, 't_tier', 'support', 'operator');
    v_err := 'none';
  exception when others then v_err := sqlerrm;
  end;
  -- PINNED to the audit ledger's own refusal, so the check cannot pass on an unrelated error.
  perform chk('D5 an operator grant without a reason is refused by the audit ledger',
              v_err ~ 'requires a reason', v_err);
  perform chk('D6 a revocation without a reason is refused',
              (select count(*) from app.entitlement_grants where revoked_at is not null and revoke_reason is null) = 0);
  perform chk('D7 the owner''s view has no provider or reference column',
              not exists (select 1 from information_schema.routines r
                            join information_schema.parameters p on p.specific_name = r.specific_name
                           where r.routine_schema = 'app' and r.routine_name = 'my_entitlements'
                             and p.parameter_mode = 'OUT' and p.parameter_name ~ 'provider|ref|source'));
  perform chk('D8 no client role reads grants or calls the resolver or the grant',
              not has_table_privilege('authenticated', 'app.entitlement_grants', 'select')
              and not has_function_privilege('authenticated', 'app.capability_allowed(uuid, text, timestamptz)', 'execute')
              and not has_function_privilege('authenticated',
                    'app.grant_entitlement(uuid, text, app.entitlement_source, audit.actor_type, uuid, text, timestamptz, timestamptz)', 'execute')
              and not has_table_privilege('anon', 'policy.entitlements', 'select'));
end $$;

-- ------------------------------------------------------------------ report
select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '360_entitlement_foundations: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '360_entitlement_foundations FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: never paywalled — protected capabilities always allowed and can never be gated, unprotected or removed';
  raise notice 'PASS: nothing invented — empty catalogue, empty map, no price columns, store source locked';
  raise notice 'PASS: the resolver — unknown is an error, ungated allowed, gated follows active, dated and revoked grants';
  raise notice 'PASS: server-side and audited — no user grants, every change audited, operators give reasons, no client access';
end $$;

rollback;
