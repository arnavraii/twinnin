-- platform_shim.sql — the minimum platform surface the migrations expect.
--
-- CI runs against plain Postgres. The platform supplies auth.users and the anon /
-- authenticated roles; this stands in a minimal equivalent so migrations and tests run
-- without a cloud project. It is a TEST FIXTURE and is never applied to any environment.

begin;

create schema if not exists auth;

-- Minimal stand-in for the platform's auth.users. Only the id is referenced by app tables.
create table if not exists auth.users (
  id         uuid primary key default gen_random_uuid(),
  email      text,
  created_at timestamptz not null default now()
);

do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'anon') then
    create role anon nologin;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then
    create role authenticated nologin;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'service_role') then
    create role service_role nologin bypassrls;
  end if;
end;
$$;

create extension if not exists pgcrypto;

commit;
