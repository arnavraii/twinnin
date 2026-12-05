-- 420_privacy_inventory.sql — M11-B E1/E3 (approved 2026-11-19).
--
-- Replaces migration_lint's old retention check, which passed if ANY migration contained the word
-- "retention". This one tests the SCHEMA ITSELF:
--
--   A. COVERAGE: every base table in app, policy, audit and privacy has an inventory row, and every
--      inventory row names a table that exists. A new table without a classification fails CI.
--   B. NO MISCLASSIFICATION: a table holding a reference to a person — a foreign key to app.users or
--      auth.users, or an identity column by name — must be classified personal.
--   C. DELETION BEHAVIOUR IS PINNED: what deleting an app.users row does to each table is recomputed
--      from the live foreign keys and triggers and must equal what the inventory recorded. A new cascade
--      into safety evidence, shared data or anything else fails CI until the inventory is updated on
--      purpose. Positive controls: the computation does see a cascade, an append-only refusal and the
--      deleted row itself.
--   D. E3: the three attribution keys are SET NULL and nullable; the append-only evidence table still
--      refuses a DELETE (destructive execution stays disabled).
--   E. STORAGE: every bucket is inventoried — where a storage schema exists (hosted). Locally there is
--      none, and that is reported as NOT EXECUTED, never as a pass.
--   F. INTERNAL ONLY: no client role can read the inventory; no processor is marked active in production.
--
-- Rules 44, 52, 53, 58, 73, 74.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

do $$
declare v_missing text; v_stale text; v_mis text; v_drift text; v_n integer;
begin
  -- A. coverage, both directions
  select string_agg(n.nspname || '.' || c.relname, ', ') into v_missing
    from pg_class c join pg_namespace n on n.oid = c.relnamespace
   where n.nspname in ('app', 'policy', 'audit', 'privacy') and c.relkind = 'r'
     and not exists (select 1 from privacy.table_inventory i where i.table_name = n.nspname || '.' || c.relname);
  perform chk('A1 every table is classified', v_missing is null, coalesce('unclassified: ' || v_missing, ''));

  select string_agg(i.table_name, ', ') into v_stale from privacy.table_inventory i
   where to_regclass(i.table_name) is null;
  perform chk('A2 no inventory row for a table that does not exist', v_stale is null, coalesce(v_stale, ''));

  select count(*) into v_n from privacy.table_inventory;
  perform chk('A3 positive control: the inventory is not empty', v_n > 100, v_n || ' rows');

  -- B. a person-referencing table is never classified as not personal
  select string_agg(distinct x.tbl, ', ') into v_mis from (
    select c.conrelid::regclass::text tbl from pg_constraint c
     where c.contype = 'f' and c.confrelid in ('app.users'::regclass, 'auth.users'::regclass)
    union
    select k.table_schema || '.' || k.table_name from information_schema.columns k
     where k.table_schema in ('app', 'policy', 'audit')
       and k.column_name in ('user_id', 'user_lo', 'user_hi', 'user_a', 'user_b', 'actor_id', 'subject_id',
                             'recipient_id', 'sender_id', 'operator_id', 'subject_user_id', 'applied_by',
                             'lifted_by', 'reviewed_by', 'approved_by', 'created_by', 'proposed_by',
                             'cancelled_by', 'ended_by', 'verified_by', 'checked_by', 'published_by',
                             'contact_name', 'contact_address', 'address', 'display_name', 'auth_subject',
                             'assigned_operator')
  ) x join privacy.table_inventory i on i.table_name = x.tbl
   where not i.personal;
  perform chk('B1 every table referencing a person is classified personal', v_mis is null, coalesce(v_mis, ''));

  select count(*) into v_n from privacy.table_inventory where personal and data_category is null;
  perform chk('B2 every personal table names a (proposed) data category', v_n = 0, v_n || ' without');

  -- C. deletion behaviour: recomputed == recorded
  select string_agg(i.table_name || ' recorded=' || i.on_user_delete || ' now=' || coalesce(p.path, 'not_linked'), '; ')
    into v_drift
    from privacy.table_inventory i left join privacy.user_deletion_paths() p on p.tbl = i.table_name
   where i.on_user_delete <> coalesce(p.path, 'not_linked');
  perform chk('C1 what an account deletion does to each table is exactly what the inventory records',
              v_drift is null, coalesce(v_drift, ''));
  perform chk('C2 positive control: the computation sees the deleted row itself',
              exists (select 1 from privacy.user_deletion_paths() where tbl = 'app.users' and path = 'deleted_row'));
  perform chk('C3 positive control: it sees a cascade (profiles)',
              exists (select 1 from privacy.user_deletion_paths() where tbl = 'app.profiles' and path = 'cascade'));
  perform chk('C4 positive control: it sees an append-only refusal (age evidence)',
              exists (select 1 from privacy.user_deletion_paths()
                       where tbl = 'app.age_eligibility_evidence' and path = 'refused_append_only'));
  -- Pinned FINDINGS, so they cannot be lost: shared and safety data are in the cascade today, and the
  -- audit ledger is not linked (it keeps ids). Each is awaiting an approved policy, not endorsed here.
  perform chk('C5 recorded finding: safety evidence (reports, blocks) is in the cascade today',
              (select count(*) from privacy.table_inventory where data_category = 'safety_case'
                  and on_user_delete = 'cascade') >= 4);
  perform chk('C6 recorded finding: the audit ledger is not reached by a deletion (ids remain)',
              (select on_user_delete from privacy.table_inventory where table_name = 'audit.events') = 'not_linked');

  -- D. E3
  perform chk('D1 the three attribution keys are ON DELETE SET NULL',
              (select count(*) from pg_constraint where contype = 'f' and confdeltype = 'n'
                  and conname in ('date_plans_created_by_fkey', 'date_plans_cancelled_by_fkey',
                                  'date_plan_options_proposed_by_fkey')) = 3);
  perform chk('D2 the attribution columns are nullable',
              (select count(*) from information_schema.columns where table_schema = 'app'
                  and ((table_name = 'date_plans' and column_name = 'created_by')
                    or (table_name = 'date_plan_options' and column_name = 'proposed_by'))
                  and is_nullable = 'YES') = 2);
  perform chk('D3 no NO ACTION / RESTRICT key onto app.users remains',
              not exists (select 1 from pg_constraint where contype = 'f' and confrelid = 'app.users'::regclass
                             and confdeltype in ('a', 'r')));
  perform chk('D4 destructive execution stays disabled: append-only evidence still refuses DELETE',
              exists (select 1 from pg_trigger where tgrelid = 'app.age_eligibility_evidence'::regclass
                         and not tgisinternal and (tgtype & 8) <> 0));

  -- F. internal only
  perform chk('F1 no client role can read the inventory',
              not has_table_privilege('anon', 'privacy.table_inventory', 'select')
              and not has_table_privilege('authenticated', 'privacy.table_inventory', 'select')
              and not has_table_privilege('authenticated', 'privacy.processor_inventory', 'select')
              and not has_schema_privilege('authenticated', 'privacy', 'usage'));
  perform chk('F2 an inventory entry activates nothing: no processor is active in production',
              not exists (select 1 from privacy.processor_inventory where active_in_production));

  -- G. M11-G decision 8 (2026-11-24): a table that references an appointed person (policy.named_approvers) holds an
  -- operator's personal data and must be classified as such. It found policy.jurisdiction_gate_status classified
  -- `not personal` while gate_write_guard copied each approver's name into it; 0105 reclassified it.
  perform chk('G1 every table referencing policy.named_approvers is classified operator personal data',
              not exists (
                select 1 from pg_constraint c
                  join pg_class r on r.oid = c.conrelid join pg_namespace n on n.oid = r.relnamespace
                 where c.contype = 'f' and c.confrelid = 'policy.named_approvers'::regclass
                   and not exists (select 1 from privacy.table_inventory i
                                    where i.table_name = n.nspname || '.' || r.relname
                                      and i.personal and i.subject = 'operator')),
              (select string_agg(distinct n.nspname || '.' || r.relname, ', ') from pg_constraint c
                 join pg_class r on r.oid = c.conrelid join pg_namespace n on n.oid = r.relnamespace
                where c.contype = 'f' and c.confrelid = 'policy.named_approvers'::regclass));
  perform chk('G2 positive control: at least the two gate registers reference policy.named_approvers',
              (select count(distinct c.conrelid) from pg_constraint c
                where c.contype = 'f' and c.confrelid = 'policy.named_approvers'::regclass) >= 2);
end $$;

-- E. storage — only where it exists
do $$
declare v_missing text;
begin
  if to_regclass('storage.buckets') is null then
    raise notice 'UNKNOWN: E1 storage buckets — no storage schema in this database; NOT EXECUTED here (run hosted)';
  else
    execute $q$select string_agg(b.id, ', ') from storage.buckets b
                where not exists (select 1 from privacy.storage_inventory s where s.bucket = b.id)$q$
      into v_missing;
    perform chk('E1 every storage bucket is inventoried', v_missing is null, coalesce(v_missing, ''));
  end if;
end $$;

-- ------------------------------------------------------------------ report
select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '420_privacy_inventory: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '420_privacy_inventory FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: every table classified, none stale, person-referencing tables marked personal';
  raise notice 'PASS: account-deletion behaviour per table is pinned to the live schema';
  raise notice 'PASS: attribution blockers removed; append-only evidence still refuses (destruction disabled)';
  raise notice 'PASS: the inventory is internal; no processor is active in production';
end $$;

rollback;
