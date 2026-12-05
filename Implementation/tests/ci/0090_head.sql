create schema if not exists privacy;
revoke all on schema privacy from public;
comment on schema privacy is
  'M11-B: the personal-data inventory as data. Internal — never on the Data API, no client grant (rule 73).';

create table privacy.table_inventory (
  table_name     text primary key,
  personal       boolean not null,
  subject        text not null
    check (subject in ('user', 'shared', 'third_party', 'operator', 'aggregate', 'none')),
  -- PROPOSED category (CR-054). A category is a name, never a period: periods stay in policy.retention,
  -- empty until counsel establishes them (rule 52).
  data_category  text,
  purpose        text not null,
  -- What deleting an app.users row does to this table, recorded when the inventory was written and
  -- recomputed by tests/sql/420 — a change fails CI until the inventory is updated on purpose.
  on_user_delete text not null default 'not_linked'
    check (on_user_delete in ('deleted_row', 'cascade', 'set_null', 'refused_append_only', 'not_linked')),
  -- Every personal table waits for an approved disposition (retention, legal hold, shared data, audit).
  disposition    text not null check (disposition in ('pending_policy', 'not_applicable')),
  constraint personal_is_classified check (
    not personal or (data_category is not null and subject in ('user', 'shared', 'third_party', 'operator'))
  ),
  constraint personal_waits_for_policy check (personal = (disposition = 'pending_policy'))
);

create table privacy.storage_inventory (
  bucket          text primary key,
  personal        boolean not null,
  subject         text not null,
  data_category   text,
  purpose         text not null,
  deletion_dependency text not null
);

create table privacy.processor_inventory (
  c17_id      text primary key,
  processor   text not null,
  data_flows  text not null,
  status      text not null,
  -- An inventory entry never activates a provider (product owner, 2026-11-19).
  active_in_dev boolean not null,
  active_in_production boolean not null default false
);

alter table privacy.table_inventory enable row level security;
alter table privacy.storage_inventory enable row level security;
alter table privacy.processor_inventory enable row level security;
revoke all on all tables in schema privacy from public, anon, authenticated;

-- What deleting one app.users row does, table by table, computed from the live schema: the cascade
-- closure (ON DELETE CASCADE, followed transitively), tables only reached by SET NULL, and the tables in
-- the closure that refuse a DELETE with an append-only trigger.
create or replace function privacy.user_deletion_paths()
returns table (tbl text, path text)
language sql stable
set search_path = pg_catalog
as $$
  with recursive closure(t) as (
    select 'app.users'::regclass
    union
    select c.conrelid from pg_constraint c join closure on c.confrelid = closure.t
     where c.contype = 'f' and c.confdeltype = 'c'
  ),
  refusing as (
    select distinct tg.tgrelid from pg_trigger tg join pg_proc p on p.oid = tg.tgfoid
     where not tg.tgisinternal and (tg.tgtype & 8) <> 0
       and p.proname ~ '(reject|append|immutable|refuse|forbid)'
  )
  select t::regclass::text,
         case when t = 'app.users'::regclass then 'deleted_row'
              when t in (select tgrelid from refusing) then 'refused_append_only'
              else 'cascade' end
    from closure
  union
  select distinct c.conrelid::regclass::text, 'set_null'
    from pg_constraint c
   where c.contype = 'f' and c.confdeltype = 'n'
     and c.confrelid in (select t from closure)
     and c.conrelid not in (select t from closure)
$$;
revoke all on function privacy.user_deletion_paths() from public, anon, authenticated;
