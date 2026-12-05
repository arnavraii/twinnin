-- 0015_public_onboarding_view.sql
-- Expose jurisdiction CODES AND NAMES ONLY, through the public schema.
--
-- Found by the first hosted verification run: `policy.jurisdiction_names` returned
-- HTTP 406 because the `policy` schema is correctly NOT exposed over the API. That is the
-- right posture -- but onboarding needs jurisdiction names BEFORE a user row exists, so a
-- client has to be able to read them somehow.
--
-- This was predicted in M5-Hosted-Verification-Plan.md section 5 and classified in advance
-- as "a gap to resolve, not a deviation": the architecture is unchanged, the policy schema
-- stays unexposed, and no policy VALUE becomes readable. Only the public surface changes.
--
-- Spec: rule 45 (policy is read only through the resolver -- unchanged; this exposes no
-- policy value), rule 6 (release state is a server decision).

begin;

-- A view in `public`, which IS exposed through the API. It runs with the owner's
-- privileges (security_invoker defaults to false), so it can read the policy schema that
-- clients cannot reach directly.
create or replace view public.jurisdiction_names as
  select code, country, subdivision, display_name_en, display_name_fr
    from policy.jurisdictions;

comment on view public.jurisdiction_names is
  'Onboarding reference data ONLY: codes and display names. Deliberately excludes release
   state, age floor, drinking age, content ceiling, AV methods, locales and retention.
   Whether a jurisdiction is open, and what its ceiling is, are server decisions (rule 6)
   -- a client able to read release state could read the launch plan.';

grant select on public.jurisdiction_names to anon, authenticated;

-- Guard: fail at migration time if anyone ever widens this view. The whole point is that
-- it is the ONLY policy data a client may read, and that it carries no policy value.
do $$
declare v_extra text;
begin
  select string_agg(column_name, ', ')
    into v_extra
    from information_schema.columns
   where table_schema = 'public' and table_name = 'jurisdiction_names'
     and column_name not in
         ('code', 'country', 'subdivision', 'display_name_en', 'display_name_fr');

  if v_extra is not null then
    raise exception
      'public.jurisdiction_names exposes more than codes and names: %', v_extra;
  end if;
end;
$$;

commit;
