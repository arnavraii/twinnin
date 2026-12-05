-- 0040_declared_birth_date.sql
--
-- The claimed date of birth had nowhere to live, so every new account was born
-- in 1900 and was invisible to everybody.
--
-- CR-042. FDD B1 / FDD E4 / rule 14 (D-UX-02) / rule 45. Forward-only (rule 53).
--
-- THE DEFECT, AND HOW IT HID. `app.profiles.birth_date` is not nullable, and
-- `profile-upsert` inserts `date '1900-01-01'` when it cannot find an existing
-- one. Its comment says "the eligibility flow sets the real one" — and the
-- eligibility engine **never writes it.** `app.evaluate_age_eligibility` takes
-- the declared date as an argument, decides on it, records in
-- `app.age_eligibility_evidence` that a declared date was evaluated, and keeps
-- only whether it was satisfied. The date itself was discarded.
--
-- In the order the client actually runs — jurisdiction, account, eligibility,
-- profile — the profile row is created *after* eligibility, so there is no
-- existing birth date to find and the placeholder is what gets stored. Then
-- `app.discovery_feed` filters on
--
--     extract(year from age(now(), p.birth_date)) between age_min and age_max
--
-- and a person born in 1900 is 125, which is outside every permitted range. So
-- **every genuinely new account was silently excluded from every feed**, while
-- `profile-readiness` correctly reported them discoverable, because
-- completeness has nothing to do with the age filter.
--
-- Nothing caught it because no test had ever built an account from nothing: the
-- fixtures set a real birth date directly, and the hosted suites replayed
-- accounts that already had one. It was found by
-- `tests/hosted/new_user_match_e2e.py` on its first run.
--
-- THE FIX HERE. The declared date is persisted on the account row, by the
-- engine that already receives it, in the same transaction as the decision it
-- produced (rule 44's principle). `profile-upsert` then sources the profile's
-- birth date from it instead of inventing one.
--
-- WHAT THIS LEAVES OPEN, AND IS NOT PRETENDING TO SETTLE. Rule 14 (D-UX-02)
-- states the approved order as "account and profile are built before age
-- assurance". The implementation does the reverse, and that inversion is the
-- root cause: with the approved order the profile would already exist and carry
-- a real date, and none of this would be needed. Restoring the order means
-- changing an approved, frozen M1 screen sequence, which is a UX change request
-- for the product owner — not something a correctness fix decides. Until then
-- `app.users.declared_birth_date` is authoritative and
-- `app.profiles.birth_date` is a display copy derived from it. **The
-- duplication is a recorded consequence of the inverted order, not a design
-- preference.**

begin;

alter table app.users
  add column declared_birth_date date;

comment on column app.users.declared_birth_date is
  'CR-042. The date of birth the user CLAIMED, as evaluated by
   app.evaluate_age_eligibility. **Not age assurance**: the 18+ gate is
   app.users.age_eligibility_state and nothing here establishes it (rules 63,
   64). Purpose: to give app.profiles.birth_date a real source, so that a new
   account is not filtered out of discovery by a placeholder. Retention
   category: `profile` — it is claimed profile data on the account row and
   shares that lifecycle, and it is removed with the account.';

-- A claim about an adult, by a product that is 18+. A date in the future, or
-- one implying an impossible age, is not a claim worth storing.
alter table app.users
  add constraint users_declared_dob_plausible
  check (declared_birth_date is null
         or (declared_birth_date > date '1900-01-02'
             and declared_birth_date <= current_date));

-- ---------------------------------------------------------------- it does not ride along
-- `0004` grants table-level SELECT on `app.users` to `authenticated`, so a
-- column added here would be readable by a client role the moment anything
-- exposes the `app` schema. Nothing does today — `db_schema` is
-- `public,graphql_public` (rule 73) — but `M5-Final-Architecture.md` §3 does
-- contemplate opening direct client reads of profile and settings later, and
-- that opening is supposed to be deliberate, with designed grants and its own
-- tests. A claimed date of birth joining it as a **side effect of this
-- migration** is exactly what rule 73 forbids.
--
-- Postgres will not let a single column be revoked from a table-level grant, so
-- the grant is narrowed to the columns it already covered and the new one is
-- left out. Enumerated from the catalogue rather than typed, so a column added
-- by a later migration is not silently dropped from the list by this one.
do $$
declare v_cols text;
begin
  select string_agg(quote_ident(column_name), ', ' order by ordinal_position)
    into v_cols
    from information_schema.columns
   where table_schema = 'app'
     and table_name = 'users'
     and column_name <> 'declared_birth_date';

  revoke select on app.users from authenticated;
  execute format('grant select (%s) on app.users to authenticated', v_cols);
end;
$$;

-- ---------------------------------------------------------------- the engine records it
-- Appended to the evidence section of app.evaluate_age_eligibility. The whole
-- function is replaced because `create or replace` is the only way to amend a
-- body; the change is the one UPDATE marked below.
--
-- It is written in the SAME transaction as the eligibility decision. A decision
-- that recorded a state without the date it was made on would be a decision
-- that cannot explain itself (rule 45's principle, applied to the input rather
-- than the policy version).
create or replace function app.record_declared_birth_date(
  p_user_id uuid,
  p_dob     date
)
returns void
language plpgsql
security definer
set search_path = app, pg_temp
as $$
begin
  if p_dob is null then
    return;
  end if;

  update app.users
     set declared_birth_date = p_dob,
         updated_at = now()
   where id = p_user_id;

  -- Where a profile already exists, its display copy is brought into line in
  -- the same statement sequence, so the two cannot disagree. Where it does not
  -- exist yet, `profile-upsert` reads the column above.
  update app.profiles
     set birth_date = p_dob,
         updated_at = now()
   where user_id = p_user_id
     and birth_date <> p_dob;
end;
$$;

comment on function app.record_declared_birth_date is
  'CR-042. Persists the CLAIMED date of birth on the account row, and brings an
   existing profile''s display copy into line. Establishes nothing about age:
   the gate is app.users.age_eligibility_state (rule 63).';

revoke all on function app.record_declared_birth_date from public, anon, authenticated;

commit;
