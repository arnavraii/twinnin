-- realtime_publication.sql — item 5, the part that needs a service-role query.
--
-- Realtime is a TRANSPORT for server-authored changes (TDD E2). A client must never be
-- able to subscribe to a table whose contents it could not otherwise read, and never to
-- one it could write. Publication membership is the control that decides this, and it is
-- set by the platform rather than by our migrations — which is exactly why it has to be
-- observed rather than assumed.
--
-- Run with the service role against hosted DEV:
--   psql "$SUPABASE_DB_URL" -f tests/hosted/realtime_publication.sql

\set ON_ERROR_STOP on

\echo '=== realtime publications present ==='
select pubname, puballtables, pubinsert, pubupdate, pubdelete
  from pg_publication
 order by pubname;

\echo ''
\echo '=== tables published to realtime ==='
select p.pubname, n.nspname as schema, c.relname as table
  from pg_publication p
  join pg_publication_rel pr on pr.prpubid = p.oid
  join pg_class c on c.oid = pr.prrelid
  join pg_namespace n on n.oid = c.relnamespace
 order by 1, 2, 3;

\echo ''
\echo '=== ASSERTION: no authoritative table is published without a deliberate decision ==='
do $$
declare
  v_published text;
  v_all_tables boolean;
begin
  -- A publication covering ALL tables would silently include every authoritative table,
  -- including the audit ledger and the assurance attempt mapping.
  select exists (select 1 from pg_publication where puballtables)
    into v_all_tables;

  if v_all_tables then
    raise exception
      'A realtime publication covers ALL TABLES. This exposes the audit ledger, assurance '
      'attempts and policy tables to any subscriber. Record as a blocking deviation (CR).';
  end if;

  select string_agg(format('%s.%s', n.nspname, c.relname), ', ' order by n.nspname, c.relname)
    into v_published
    from pg_publication p
    join pg_publication_rel pr on pr.prpubid = p.oid
    join pg_class c on c.oid = pr.prrelid
    join pg_namespace n on n.oid = c.relnamespace
   where n.nspname in ('app', 'audit', 'policy')
     -- Nothing is deliberately published at M5: there is no live game surface yet, and
     -- the game session tables that will need realtime do not exist until M7.
     and true;

  if v_published is not null then
    raise exception
      'Authoritative tables are published to realtime at M5, when nothing should be: %. '
      'The game-session tables that will legitimately need realtime are M7. Record as a '
      'deviation (CR) rather than accepting it.', v_published;
  end if;

  raise notice 'PASS: no app/audit/policy table is published to realtime';
end;
$$;

\echo ''
\echo '=== record: replica identity on authoritative tables ==='
-- Relevant for when realtime IS used in M7: FULL replica identity sends whole old rows
-- over the wire, which for a table holding answers would publish the answers.
select n.nspname as schema, c.relname as table,
       case c.relreplident
         when 'd' then 'default (primary key)'
         when 'n' then 'nothing'
         when 'f' then 'FULL - sends whole old row'
         when 'i' then 'index'
       end as replica_identity
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
 where n.nspname in ('app','audit','policy') and c.relkind = 'r'
   and c.relreplident = 'f'
 order by 1, 2;

\echo 'If any row appears above, note it: FULL replica identity on a table holding'
\echo 'intimate content would publish that content to subscribers in M7.'
