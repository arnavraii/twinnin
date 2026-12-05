-- 010_rls_and_write_paths.sql
-- M5 exit criterion 2: the domain layer is demonstrably the ONLY write path to
-- authoritative tables, verified by a negative test per table rather than by inspection.
-- Also the RLS policy inventory check (exit deliverable 4).
--
-- Run with: psql -v ON_ERROR_STOP=1 -f tests/sql/010_rls_and_write_paths.sql
-- Any assertion failure raises and aborts.

\set ON_ERROR_STOP on

begin;

do $$
declare
  v_missing text;
begin
  -- ---------------------------------------------------------------- RLS enabled
  -- Every table in app and policy must have RLS enabled. A table without it is a defect.
  select string_agg(format('%s.%s', n.nspname, c.relname), ', ')
    into v_missing
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
   where n.nspname in ('app', 'policy')
     and c.relkind = 'r'
     and not c.relrowsecurity;

  if v_missing is not null then
    raise exception 'RLS not enabled on: %', v_missing;
  end if;

  -- audit.events must have RLS enabled AND no policies at all.
  if not exists (
    select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace
     where n.nspname = 'audit' and c.relname = 'events' and c.relrowsecurity
  ) then
    raise exception 'RLS not enabled on audit.events';
  end if;

  if exists (
    select 1 from pg_policies where schemaname = 'audit' and tablename = 'events'
  ) then
    raise exception 'audit.events must have NO policies: it is not read through PostgREST';
  end if;

  raise notice 'PASS: RLS enabled on all app/policy/audit tables';
end;
$$;

do $$
declare
  v_bad text;
begin
  -- ---------------------------------------------------------------- write grants
  -- No client role may hold INSERT, UPDATE or DELETE on an authoritative table.
  -- The allowlist is the set of direct-write tables permitted by rule 42: profiles,
  -- preferences, interests (pure ownership predicates) and date-plan votes.
  select string_agg(format('%s on %s.%s to %s',
                           g.privilege_type, g.table_schema, g.table_name, g.grantee), '; ')
    into v_bad
    from information_schema.role_table_grants g
   where g.grantee in ('anon', 'authenticated')
     and g.privilege_type in ('INSERT', 'UPDATE', 'DELETE')
     and g.table_schema in ('app', 'policy', 'audit')
     and not (g.table_schema = 'app' and g.table_name in (
       'profiles', 'profile_preferences', 'profile_interests', 'date_plan_option_votes'
     ));

  if v_bad is not null then
    raise exception 'client roles hold write privileges on authoritative tables: %', v_bad;
  end if;

  raise notice 'PASS: no client write grants on authoritative tables';
end;
$$;

do $$
declare
  v_bad text;
begin
  -- ---------------------------------------------------------------- the critical columns
  -- verification_state must not be client-writable by ANY route. app.users has no
  -- client UPDATE grant at all, and no UPDATE policy.
  if exists (
    select 1 from information_schema.role_table_grants
     where table_schema = 'app' and table_name = 'users'
       and grantee in ('anon', 'authenticated')
       and privilege_type in ('INSERT', 'UPDATE', 'DELETE')
  ) then
    raise exception 'app.users must not be client-writable (verification_state)';
  end if;

  if exists (
    select 1 from pg_policies
     where schemaname = 'app' and tablename = 'users'
       and cmd in ('INSERT', 'UPDATE', 'DELETE', 'ALL')
  ) then
    raise exception 'app.users must have no INSERT/UPDATE/DELETE policy';
  end if;

  -- date_plans.confirmed_at / selected_option_id: server-decided only.
  if exists (
    select 1 from information_schema.role_table_grants
     where table_schema = 'app' and table_name = 'date_plans'
       and grantee in ('anon', 'authenticated')
       and privilege_type in ('INSERT', 'UPDATE', 'DELETE')
  ) then
    raise exception 'app.date_plans must not be client-writable (confirmation is server-decided)';
  end if;

  -- location cells: written only via app.set_user_location.
  if exists (
    select 1 from information_schema.role_table_grants
     where table_schema = 'app' and table_name = 'user_location_cells'
       and grantee in ('anon', 'authenticated')
       and privilege_type in ('INSERT', 'UPDATE', 'DELETE')
  ) then
    raise exception 'app.user_location_cells must not be client-writable';
  end if;

  -- assurance: results and consents are domain-layer writes (ordering and audit matter).
  if exists (
    select 1 from information_schema.role_table_grants
     where table_schema = 'app'
       and table_name in ('assurance_results', 'assurance_consents')
       and grantee in ('anon', 'authenticated')
       and privilege_type in ('INSERT', 'UPDATE', 'DELETE')
  ) then
    raise exception 'assurance tables must not be client-writable';
  end if;

  raise notice 'PASS: verification_state, date-plan confirmation, location and assurance are not client-writable';
end;
$$;

do $$
begin
  -- ---------------------------------------------------------------- policy exposure
  -- Clients read nothing from the policy schema directly (rule 45), with exactly ONE
  -- reviewed exception: policy.jurisdiction_names, needed during onboarding before a
  -- user row exists so that someone can say where they are.
  if exists (
    select 1 from information_schema.role_table_grants
     where table_schema = 'policy'
       and grantee in ('anon', 'authenticated')
       and table_name <> 'jurisdiction_names'
  ) then
    raise exception 'policy schema must not be client-readable; use the resolver';
  end if;

  -- And that exception must expose no policy VALUE and no release state: whether a
  -- jurisdiction is open, and what its ceiling is, are server decisions (rule 6).
  if exists (
    select 1 from information_schema.columns
     where table_schema = 'policy' and table_name = 'jurisdiction_names'
       and column_name not in
           ('code', 'country', 'subdivision', 'display_name_en', 'display_name_fr')
  ) then
    raise exception
      'policy.jurisdiction_names exposes more than codes and display names';
  end if;

  -- Cell resolution is an attack-relevant parameter (D-M5-07).
  if exists (
    select 1 from information_schema.role_table_grants
     where table_schema = 'app' and table_name = 'location_cell_configs'
       and grantee in ('anon', 'authenticated')
  ) then
    raise exception 'app.location_cell_configs must not be client-readable';
  end if;

  raise notice 'PASS: policy tables and cell configuration are not client-readable';
end;
$$;

do $$
begin
  -- ---------------------------------------------------------------- append-only ledger
  if not exists (
    select 1 from pg_trigger t join pg_class c on c.oid = t.tgrelid
      join pg_namespace n on n.oid = c.relnamespace
     where n.nspname = 'audit' and c.relname = 'events'
       and t.tgname = 'events_no_update' and not t.tgisinternal
  ) then
    raise exception 'audit.events is missing its no-update trigger';
  end if;

  if not exists (
    select 1 from pg_trigger t join pg_class c on c.oid = t.tgrelid
      join pg_namespace n on n.oid = c.relnamespace
     where n.nspname = 'audit' and c.relname = 'events'
       and t.tgname = 'events_no_delete' and not t.tgisinternal
  ) then
    raise exception 'audit.events is missing its no-delete trigger';
  end if;

  raise notice 'PASS: audit ledger is append-only';
end;
$$;

-- Prove the append-only triggers actually fire, rather than merely existing.
do $$
declare
  v_id bigint;
  v_blocked boolean := false;
begin
  v_id := app.audit_write(
    p_event_type   => 'policy.row_changed',
    p_subject_type => 'test',
    p_subject_id   => 'append-only-probe',
    p_actor_type   => 'service',
    p_reason       => 'test probe'
  );

  begin
    update audit.events set reason = 'tampered' where id = v_id;
  exception when others then
    v_blocked := true;
  end;
  if not v_blocked then
    raise exception 'audit.events accepted an UPDATE';
  end if;

  v_blocked := false;
  begin
    delete from audit.events where id = v_id;
  exception when others then
    v_blocked := true;
  end;
  if not v_blocked then
    raise exception 'audit.events accepted a DELETE';
  end if;

  raise notice 'PASS: audit ledger rejects UPDATE and DELETE in practice';
end;
$$;

rollback;
