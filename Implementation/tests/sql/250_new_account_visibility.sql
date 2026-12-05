-- 250_new_account_visibility.sql — a brand-new account is not invisible.
--
-- CR-042. The regression this suite exists for: **every genuinely new account
-- was excluded from every discovery feed**, because `app.profiles.birth_date`
-- had no source and `profile-upsert` stored `1900-01-01`, which puts a person
-- at 125 years old and outside every permitted age range.
--
-- It survived M6 and M7 because no test ever built an account from nothing. The
-- fixtures set a real birth date directly and the hosted suites replayed
-- accounts that already had one, so the one path a real new user takes was the
-- one path nothing exercised.
--
-- So this suite does not use `fixtures.seed_user`. It builds an account in the
-- order the CLIENT runs — account, eligibility, then profile — and asks whether
-- somebody can see them.
--
-- Every negative is paired with a positive control (rule 74): the placeholder
-- date is shown hiding a person, and the real date is shown revealing the same
-- person, so neither result can be an artefact of the feed being empty.

\set ON_ERROR_STOP on
begin;

create or replace function pg_temp.ok(p_name text, p_pass boolean) returns void
language plpgsql as $$
begin
  if p_pass then
    raise notice 'PASS: %', p_name;
  else
    raise exception 'FAIL: %', p_name;
  end if;
end;
$$;

select fixtures.seed_policy('CA-ON', 'flirty', 19::smallint);

-- A viewer who is already a finished, located profile. Not the subject of this
-- suite: somebody has to be looking.
do $$
declare v_viewer uuid;
begin
  select fixtures.seed_user('CA-ON', 'vis_viewer') into v_viewer;
  perform app.set_user_location(v_viewer, 43.6532, -79.3832);
  perform set_config('pg_temp.viewer', v_viewer::text, false);
end;
$$;

-- ---------------------------------------------------------------- A. the engine keeps the date
do $$
declare
  v_new uuid := gen_random_uuid();
  v_dob date := '1994-03-11';
  v_stored date;
begin
  -- An account, the way account-provision makes one. No profile yet: in the
  -- client's order the profile comes after eligibility, which is the whole
  -- reason the date had nowhere to go.
  insert into auth.users (id, email) values (v_new, 'vis_new@example.invalid');
  insert into app.users (id, jurisdiction_code, locale)
  values (v_new, 'CA-ON', 'en-CA');

  select declared_birth_date into v_stored from app.users where id = v_new;
  perform pg_temp.ok('A1 a new account has no claimed date yet',
    v_stored is null);

  perform app.mark_account_verified(v_new);
  perform app.evaluate_age_eligibility(
    p_user_id => v_new,
    p_declared_dob => v_dob,
    p_signal_available => 'not_requested');

  select declared_birth_date into v_stored from app.users where id = v_new;
  perform pg_temp.ok(
    'A2 the eligibility engine PERSISTS the claimed date it was given',
    v_stored = v_dob);

  -- And it is still not a claim about identity or a gate (rules 63, 64).
  perform pg_temp.ok('A3 the account is eligible by the state, not by the column',
    (select age_eligibility_state from app.users where id = v_new) = 'eligible');

  perform set_config('pg_temp.new_user', v_new::text, false);
  perform set_config('pg_temp.dob', v_dob::text, false);
end;
$$;

-- ---------------------------------------------------------------- B. the profile gets a real date
do $$
declare
  v_new uuid := current_setting('pg_temp.new_user')::uuid;
  v_dob date := current_setting('pg_temp.dob')::date;
  v_birth date;
begin
  -- Exactly what profile-upsert now does: the existing profile's date, else the
  -- claimed one, else the placeholder.
  insert into app.profiles
    (user_id, display_name, birth_date, bio, gender_identity, matching_category)
  values (v_new, 'Newcomer',
          coalesce((select birth_date from app.profiles where user_id = v_new),
                   (select declared_birth_date from app.users where id = v_new),
                   date '1900-01-01'),
          null, 'prefer_not_to_say', 'unspecified');

  select birth_date into v_birth from app.profiles where user_id = v_new;
  perform pg_temp.ok(
    'B1 a profile created AFTER eligibility carries the claimed date',
    v_birth = v_dob);
  perform pg_temp.ok('B2 and specifically NOT the 1900 placeholder',
    v_birth <> date '1900-01-01');

  -- Finish the profile so that nothing else can be the reason they are hidden.
  perform app.set_profile_interests(v_new, array['hiking', 'cooking', 'wine']);
  declare v_media uuid;
  begin
    select id into v_media from app.claim_media_slot(
      v_new, v_new::text || '/first.jpg', 'image/jpeg', 1000);
    perform app.confirm_media_upload(v_new, v_media);
    perform app.review_media(v_media, true, 'suite-250');
  end;
  perform app.set_user_location(v_new, 43.6610, -79.3900);  -- ~1 km from the viewer
end;
$$;

-- ---------------------------------------------------------------- C. somebody can actually see them
do $$
declare
  v_viewer uuid := current_setting('pg_temp.viewer')::uuid;
  v_new    uuid := current_setting('pg_temp.new_user')::uuid;
  v_ready  record;
begin
  select * into v_ready from app.profile_readiness(v_new);
  perform pg_temp.ok('C1 the server reports the new account ready',
    v_ready.is_ready is true);

  -- THE REGRESSION. This is the assertion whose absence cost two milestones.
  perform pg_temp.ok(
    'C2 THE NEW ACCOUNT APPEARS IN A FEED',
    exists (select 1 from app.discovery_feed_expanding(v_viewer) f
             where f.subject_id = v_new));

  perform pg_temp.ok(
    'C3 and is served at a sensible age, not 125',
    (select extract(year from age(now(), p.birth_date))::integer
       from app.profiles p where p.user_id = v_new) between 18 and 99);

  -- THE PAIRED CONTROL. Put the placeholder back and the same person vanishes,
  -- which is what proves C2 is about the date and not about the feed happening
  -- to contain somebody.
  update app.profiles set birth_date = date '1900-01-01' where user_id = v_new;
  perform pg_temp.ok(
    'C4 with the placeholder restored they are hidden again (control for C2)',
    not exists (select 1 from app.discovery_feed_expanding(v_viewer) f
                 where f.subject_id = v_new));
  update app.profiles set birth_date = current_setting('pg_temp.dob')::date
   where user_id = v_new;
  perform pg_temp.ok(
    'C5 and visible once more once the real date returns',
    exists (select 1 from app.discovery_feed_expanding(v_viewer) f
             where f.subject_id = v_new));
end;
$$;

-- ---------------------------------------------------------------- D. the column's own limits
do $$
declare v_new uuid := current_setting('pg_temp.new_user')::uuid;
begin
  begin
    update app.users set declared_birth_date = current_date + 1 where id = v_new;
    perform pg_temp.ok('D1 a date in the future is refused', false);
  exception when check_violation then
    perform pg_temp.ok('D1 a date in the future is refused', true);
  end;

  begin
    update app.users set declared_birth_date = date '1900-01-01' where id = v_new;
    perform pg_temp.ok('D2 the placeholder itself is refused as a CLAIM', false);
  exception when check_violation then
    perform pg_temp.ok('D2 the placeholder itself is refused as a CLAIM', true);
  end;

  -- Control for D1 and D2: an ordinary date updates, so the refusals above are
  -- about the values and not about the column rejecting everything.
  update app.users set declared_birth_date = date '1990-01-01' where id = v_new;
  perform pg_temp.ok('D3 an ordinary date is accepted (control for D1, D2)',
    (select declared_birth_date from app.users where id = v_new) = date '1990-01-01');

  perform pg_temp.ok(
    'D4 neither the column nor its writer is client surface (rule 73)',
    not exists (
      select 1 from information_schema.column_privileges
       where table_schema = 'app' and table_name = 'users'
         and column_name = 'declared_birth_date'
         and grantee in ('anon', 'authenticated'))
    and not exists (
      select 1 from information_schema.routine_privileges
       where routine_schema = 'app'
         and routine_name = 'record_declared_birth_date'
         and grantee in ('anon', 'authenticated')));
end;
$$;

rollback;
