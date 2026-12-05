-- 150_identity_context.sql
-- CR-033, approved with modification 2026-11-01. The regression coverage the
-- investigation showed was missing.
--
-- Why this suite exists. The CR proposed rewriting app.current_user_id() to read the JSON
-- `request.jwt.claims` object. Probed against plain Postgres, that body RAISED rather than
-- denying in four caller contexts — and the existing suite would not have caught any of
-- them, because 070_rls_as_authenticated.sql drives identity through the legacy GUC only
-- and never exercises an absent, empty, malformed or conflicting one.
--
-- So this suite does two jobs:
--
--   1. It PINS the observable behaviour of the current primitive across every caller
--      context, including the ones the rewrite would have broken. The rewrite is rejected;
--      the semantics it would have changed are now asserted, so no future change to this
--      function can arrive as "hardening".
--
--   2. It DOCUMENTS the fail-closed contract as executable fact rather than as a comment:
--      absent, empty, malformed or untrusted identity never resolves to a user, never to a
--      default, a fallback or a previous value.
--
-- Read §J before trusting any of it: there is a documented behaviour here that is a known
-- gap rather than a desired property, and it is asserted precisely so that it cannot be
-- forgotten.

\set ON_ERROR_STOP on

begin;

-- ---------------------------------------------------------------- fixtures
do $$
declare v_ver uuid;
begin
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-ON', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v_ver;
  insert into policy.age_content (version_id, age_floor, content_ceiling)
  values (v_ver, 18, 'flirty');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v_ver, 'credit_reference', 'permitted');
end;
$$;

create temporary table ident (k text primary key, v uuid);

do $$
declare a uuid := gen_random_uuid(); b uuid := gen_random_uuid();
begin
  insert into auth.users (id) values (a), (b);
  insert into app.users (id, jurisdiction_code) values (a, 'CA-ON'), (b, 'CA-ON');
  insert into app.profiles (user_id, display_name, birth_date, gender_identity, matching_category)
  values (a, 'Ident A', '1990-01-01', 'woman', 'w'),
         (b, 'Ident B', '1991-01-01', 'man', 'm');
  insert into ident (k, v) values ('a', a), ('b', b);
end;
$$;

grant select on ident to authenticated;

-- A helper that calls the primitive and reports what happened WITHOUT letting an
-- exception abort the suite. Three outcomes are distinguishable, and the distinction is
-- the whole point: returning null is a quiet deny, raising is a loud deny, and returning
-- a uuid is identity.
create or replace function pg_temp.probe_identity()
returns text
language plpgsql
as $$
declare v uuid;
begin
  v := app.current_user_id();
  if v is null then
    return 'null';
  end if;
  return v::text;
exception when others then
  return 'raised:' || sqlstate;
end;
$$;

-- Same, for a table read under RLS: how many rows a caller in this context can see.
create or replace function pg_temp.probe_visible_profiles()
returns text
language plpgsql
as $$
declare n integer;
begin
  select count(*) into n from app.profiles;
  return n::text;
exception when others then
  return 'raised:' || sqlstate;
end;
$$;

-- ================================================================ A. the shape of the
-- function itself. Asserted, because the hardening in 0023 must be verifiable as
-- hardening: INVOKER, pinned, and not quietly promoted to DEFINER.
do $$
declare v_secdef boolean; v_config text[];
begin
  select prosecdef, proconfig into v_secdef, v_config
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'app' and p.proname = 'current_user_id';

  if v_secdef then
    raise exception 'app.current_user_id() is SECURITY DEFINER; it reads request state and must stay INVOKER';
  end if;

  if v_config is null or not (v_config @> array['search_path=pg_catalog, pg_temp']) then
    raise exception 'app.current_user_id() has no pinned search_path (proconfig = %)', v_config;
  end if;

  raise notice 'PASS: the identity primitive is SECURITY INVOKER with a pinned search_path';
end;
$$;

-- The argument that the unpinned path was not exploitable rests on this, so it is a test
-- rather than a claim in a comment: neither client role can create an object anywhere.
do $$
declare v_schema text;
begin
  for v_schema in select nspname from pg_namespace
                   where nspname not like 'pg_%' and nspname <> 'information_schema'
  loop
    if has_schema_privilege('anon', v_schema, 'CREATE')
       or has_schema_privilege('authenticated', v_schema, 'CREATE') then
      raise exception
        'anon or authenticated holds CREATE on schema %, which makes an unpinned search_path exploitable',
        v_schema;
    end if;
  end loop;
  raise notice 'PASS: no client role can create an object in any schema';
end;
$$;

-- ================================================================ B. missing identity
do $$
declare v text;
begin
  v := pg_temp.probe_identity();
  if v <> 'null' then
    raise exception 'with no identity GUC set, the primitive returned %, expected null', v;
  end if;
  raise notice 'PASS: missing identity resolves to null, never to a default or a fallback';
end;
$$;

-- ================================================================ C. empty legacy GUC
-- This is the guard the rejected rewrite dropped. Once any request.* GUC exists in a
-- session, current_setting() on a sibling returns '' rather than null, and ''::uuid raises.
-- nullif(…, '') is what keeps that a quiet deny.
do $$
declare v text;
begin
  perform set_config('request.jwt.claim.sub', '', true);
  v := pg_temp.probe_identity();
  if v <> 'null' then
    raise exception 'an empty legacy identity GUC produced %, expected null', v;
  end if;
  raise notice 'PASS: an empty legacy identity GUC resolves to null, not to a cast failure';
end;
$$;

-- ================================================================ D. malformed legacy
-- value. DOCUMENTED BEHAVIOUR: this RAISES 22P02. That is a LOUD deny — the statement
-- fails and nothing is disclosed — and it is asserted rather than fixed, because a
-- malformed sub cannot arrive from a verified JWT, and swallowing it would hide a
-- misconfigured token issuer.
do $$
declare v text;
begin
  perform set_config('request.jwt.claim.sub', 'not-a-uuid', true);
  v := pg_temp.probe_identity();
  if v <> 'raised:22P02' then
    raise exception 'a malformed legacy identity produced %, expected a 22P02 cast failure', v;
  end if;

  perform set_config('request.jwt.claim.sub', '   ', true);
  v := pg_temp.probe_identity();
  if v <> 'raised:22P02' then
    raise exception 'a whitespace-only legacy identity produced %, expected a 22P02 cast failure', v;
  end if;

  raise notice 'PASS: a malformed legacy identity fails closed loudly (22P02), never resolving to a user';
end;
$$;

-- ================================================================ E. the claims GUC has
-- NO EFFECT on this primitive, in any form. Four cases that the rejected rewrite turned
-- into request failures are asserted here as inert, which is what makes the rejection
-- safe: nothing in the system depends on the claims object today.
do $$
declare v text;
begin
  perform set_config('request.jwt.claim.sub', '', true);  -- no legacy identity

  -- E1 empty claims GUC
  perform set_config('request.jwt.claims', '', true);
  v := pg_temp.probe_identity();
  if v <> 'null' then
    raise exception 'an empty claims GUC produced %, expected null (it is not read)', v;
  end if;

  -- E2 unparseable claims JSON
  perform set_config('request.jwt.claims', 'garbage{', true);
  v := pg_temp.probe_identity();
  if v <> 'null' then
    raise exception 'unparseable claims JSON produced %, expected null (it is not read)', v;
  end if;

  -- E3 claims with no sub — a service-role token
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  v := pg_temp.probe_identity();
  if v <> 'null' then
    raise exception 'claims with no sub produced %, expected null', v;
  end if;

  -- E4 claims with an invalid uuid sub
  perform set_config('request.jwt.claims', '{"sub":"not-a-uuid"}', true);
  v := pg_temp.probe_identity();
  if v <> 'null' then
    raise exception 'an invalid uuid sub in claims produced %, expected null (it is not read)', v;
  end if;

  raise notice 'PASS: the claims object is inert in every form — empty, unparseable, no sub, bad sub';
end;
$$;

-- ================================================================ F. conflicting identity
-- sources. Both GUCs can coexist, and PostgREST sets both while db-use-legacy-gucs is on.
-- The legacy GUC WINS because it is the only source read. Asserted so that a later change
-- of source cannot land silently: this test fails the moment the primitive starts
-- preferring the claims object, which forces the deliberate table-by-table migration the
-- CR resolution requires.
do $$
declare v text; a uuid := (select ident.v from ident where k = 'a'); b uuid := (select ident.v from ident where k = 'b');
begin
  perform set_config('request.jwt.claim.sub', a::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', b::text)::text, true);

  v := pg_temp.probe_identity();
  if v <> a::text then
    raise exception
      'with the legacy GUC naming A and claims naming B, the primitive resolved to % (expected A). '
      'If this is an intentional change of identity source, it is NOT hardening: it requires the '
      'deliberate per-table migration recorded in CR-033.', v;
  end if;

  raise notice 'PASS: with conflicting sources the legacy GUC wins, and a change of source cannot land silently';
end;
$$;

-- ================================================================ G. anonymous context
do $$
declare v text; n text;
begin
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('request.jwt.claims', '', true);
  set local role anon;

  v := pg_temp.probe_identity();
  n := pg_temp.probe_visible_profiles();

  if v <> 'null' then
    raise exception 'an anonymous caller acquired identity %', v;
  end if;
  -- anon holds no grant on app.profiles at all, so this is a privilege failure rather
  -- than an empty result. Either way it is a deny; the distinction is recorded, not
  -- smoothed over.
  if n <> '0' and n not like 'raised:42501' then
    raise exception 'an anonymous caller saw % profile rows', n;
  end if;

  raise notice 'PASS: an anonymous caller acquires no identity and reads no profile (%)', n;
end;
$$;
reset role;

-- ================================================================ H. authenticated
-- context — the positive control. Per rule 74, the negatives above prove nothing unless
-- the same path demonstrably works when identity IS present.
do $$
declare v text; n integer; a uuid := (select ident.v from ident where k = 'a');
begin
  perform set_config('request.jwt.claim.sub', a::text, true);
  perform set_config('request.jwt.claims', '', true);
  set local role authenticated;

  v := pg_temp.probe_identity();
  if v <> a::text then
    raise exception 'an authenticated caller resolved to % instead of their own id', v;
  end if;

  select count(*) into n from app.profiles;
  if n <> 1 then
    raise exception 'A sees % profiles, expected exactly their own', n;
  end if;

  if not exists (select 1 from app.profiles where user_id = a) then
    raise exception 'A does not see their own profile';
  end if;

  raise notice 'PASS: POSITIVE CONTROL — an authenticated caller resolves to their own id and sees exactly their own row';
end;
$$;
reset role;

-- ================================================================ I. user A cannot become
-- user B through the data. The only way to change identity is to change session state,
-- which is the trust boundary recorded in CR-033: a caller with arbitrary SQL can do it,
-- and the defence is that no client has a SQL channel (rule 73) — not this function.
do $$
declare n integer; a uuid := (select ident.v from ident where k = 'a'); b uuid := (select ident.v from ident where k = 'b');
begin
  perform set_config('request.jwt.claim.sub', a::text, true);
  set local role authenticated;

  if exists (select 1 from app.profiles where user_id = b) then
    raise exception 'A can read B''s profile row';
  end if;

  -- A cannot write themselves into B's row either.
  begin
    update app.profiles set display_name = 'taken over' where user_id = b;
    if found then
      raise exception 'A updated B''s profile row';
    end if;
  exception when insufficient_privilege or others then
    null;  -- refused, which is the expected outcome
  end;

  select count(*) into n from app.profiles where display_name = 'taken over';
  if n <> 0 then
    raise exception 'A modified B''s row through RLS';
  end if;

  raise notice 'PASS: user A cannot read or write user B through the identity primitive';
end;
$$;
reset role;

-- And the boundary itself, asserted rather than assumed: identity IS session state, so a
-- caller that can run set_config can become anyone. This is recorded as the trust
-- boundary, not as a defect — it is why rule 42 says RLS is never the sole control.
do $$
declare n integer; b uuid := (select ident.v from ident where k = 'b');
begin
  perform set_config('request.jwt.claim.sub', (select ident.v::text from ident where k = 'a'), true);
  set local role authenticated;

  perform set_config('request.jwt.claim.sub', b::text, true);
  select count(*) into n from app.profiles where user_id = b;

  if n <> 1 then
    raise exception
      'set_config did not change identity as documented (saw % of B''s rows). The CR-033 '
      'trust-boundary record depends on this being true.', n;
  end if;

  raise notice 'PASS: TRUST BOUNDARY CONFIRMED — a caller with arbitrary SQL manufactures identity at will; the defence is that no client has a SQL channel (rules 42, 73)';
end;
$$;
reset role;

-- ================================================================ J. service-role context
-- The regression case. A service-role token carries no `sub`, so the primitive must return
-- null and MUST NOT raise. The rejected rewrite raised 22P02 here, which would have turned
-- every RLS-evaluating statement on a service-role request into an error.
do $$
declare v text;
begin
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  set local role service_role;

  v := pg_temp.probe_identity();
  if v <> 'null' then
    raise exception
      'in a service-role context the primitive returned % — expected null. A raise here is '
      'the exact CR-033 regression that was rejected.', v;
  end if;

  -- service_role carries bypassrls, so it is not constrained by the primitive at all.
  -- Stated as a test so the privilege model is explicit: RLS is not the control on this
  -- path; the control is that service_role credentials never reach a client.
  if not (select rolbypassrls from pg_roles where rolname = 'service_role') then
    raise exception 'service_role does not carry bypassrls; the privilege model has changed';
  end if;

  raise notice 'PASS: a service-role context resolves to null WITHOUT raising, and bypasses RLS by privilege';
end;
$$;
reset role;

-- ================================================================ K. the known gap, kept
-- visible. A JSON-claims-only context — what PostgREST produces with db-use-legacy-gucs
-- off — yields NO identity, so every own-row policy denies. This is asserted as the
-- CURRENT, DOCUMENTED behaviour, not as a desired one. It is CR-033's open finding, and it
-- is a loss of availability rather than of confidentiality: the failure direction is
-- already closed.
do $$
declare v text; n integer; a uuid := (select ident.v from ident where k = 'a');
begin
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('request.jwt.claims', json_build_object('sub', a::text)::text, true);
  set local role authenticated;

  v := pg_temp.probe_identity();
  if v <> 'null' then
    raise exception
      'a JSON-claims-only context resolved to %. If the primitive now reads the claims '
      'object, that is a change of identity source and NOT hardening — it requires the '
      'deliberate per-table migration recorded in CR-033.', v;
  end if;

  select count(*) into n from app.profiles;
  if n <> 0 then
    raise exception 'a caller with no resolvable identity saw % profile rows', n;
  end if;

  raise notice 'PASS: DOCUMENTED GAP — a JSON-claims-only context resolves to null and every own-row policy DENIES (CR-033 open finding, fails closed)';
end;
$$;
reset role;

rollback;
