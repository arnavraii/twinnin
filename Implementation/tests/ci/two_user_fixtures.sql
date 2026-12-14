-- two_user_fixtures.sql — reusable synthetic two-user fixtures.
--
-- M5 exit criterion 1: a stable integration environment with two-user fixtures in CI.
-- M6 and M7 exit gates are literally "two-user match E2E passes" and "two-user game E2E
-- passes", and harnessing two concurrent authenticated identities is awkward to retrofit
-- and cheap to build now.
--
-- SYNTHETIC ONLY. No real personal information, no biometric data, no production
-- credentials. Every address is on the reserved .invalid TLD so a fixture can never
-- accidentally reach a real person.

begin;

create schema if not exists fixtures;

-- CR-075: a FINISHED profile is six approved photos and three answers, through the same domain functions a person's
-- would use. Every suite that needs a discoverable fixture calls this rather than restating it.
create schema if not exists fixtures;
create or replace function fixtures.finish_profile(p_user uuid)
returns void language plpgsql as $$
declare v_media uuid;
begin
  perform app.set_profile_interests(p_user, array['hiking', 'cooking', 'wine']);
  for i in 1 .. 6 loop
    select id into v_media from app.claim_media_slot(
      p_user, p_user::text || '/fixture-' || i || '.jpg', 'image/jpeg', 1000);
    perform app.confirm_media_upload(p_user, v_media);
    perform app.review_media(v_media, true, 'fixtures');
  end loop;
  perform app.set_profile_prompts(p_user, '[{"question":"ideal_sunday","answer":"A long walk."},
    {"question":"ask_me_about","answer":"Sourdough."},{"question":"small_joy","answer":"Fresh snow."}]'::jsonb);
  -- CR-079 (rule 58: the fixture moves to meet the product): "Looking for" is required for Discover.
  -- CR-082 (0139): height and the three lifestyle answers are essentials too.
  perform app.set_profile_details(p_user,
    '{"intent":"long_term","height_cm":175,"smoking":"never","drinking":"socially","cannabis":"never"}'::jsonb);
end $$;

create or replace function fixtures.seed_policy(
  p_jurisdiction text,
  p_ceiling app.intensity_level default 'flirty',
  p_drinking_age smallint default 19
)
returns uuid
language plpgsql
as $$
declare v_ver uuid;
begin
  insert into policy.versions
    (jurisdiction_code, version, effective_from, published_at, published_by)
  values (p_jurisdiction,
          coalesce((select max(version) + 1 from policy.versions
                     where jurisdiction_code = p_jurisdiction), 1),
          now() - interval '1 day', now() - interval '1 day', 'fixtures')
  returning id into v_ver;

  insert into policy.age_content (version_id, age_floor, drinking_age, content_ceiling)
  values (v_ver, 18, p_drinking_age, p_ceiling);

  -- A non-biometric path always exists (M0 C4).
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v_ver, 'credit_reference', 'permitted'),
         (v_ver, 'document', 'permitted');

  insert into policy.locales (version_id, locale, required)
  values (v_ver, 'en-CA', false);

  insert into policy.retention
    (version_id, data_category, retention_class, retention_period, legal_basis)
  values (v_ver, 'abandoned_unverified_account', 'short', interval '30 days', 'fixture'),
         (v_ver, 'operational_logs', 'short', interval '14 days', 'fixture');

  insert into policy.consent_rules (version_id, withdrawal_revokes_verification)
  values (v_ver, true);

  -- CR-027: the MVP age-eligibility combination. No biometric method anywhere.
  insert into policy.age_assurance_requirements
    (version_id, require_declared_dob, require_account_verification,
     platform_signal_required_when_available, platform_signal_storage_permitted,
     require_step_up)
  values (v_ver, true, true, false, false, false);

  return v_ver;
end;
$$;

-- A verified user, created through the real domain path rather than by direct insert, so
-- the fixture exercises the same code the product does.
create or replace function fixtures.seed_user(
  p_jurisdiction text,
  p_handle       text,
  p_verified     boolean default true,
  p_locale       text default 'en-CA',
  -- False for a suite that is TESTING profile completeness and needs to watch
  -- it be built up.
  p_complete     boolean default true
)
returns uuid
language plpgsql
as $$
declare
  v_id uuid := gen_random_uuid();
  v_policy policy.resolved;
begin
  insert into auth.users (id, email) values (v_id, p_handle || '@example.invalid');
  insert into app.users (id, jurisdiction_code, locale) values (v_id, p_jurisdiction, p_locale);
  insert into app.profiles
    (user_id, display_name, birth_date, gender_identity, matching_category)
  values (v_id, p_handle, '1995-06-15', 'prefer_not_to_say', 'unspecified');
  insert into app.profile_preferences (user_id) values (v_id);

  if p_verified then
    -- CR-027: eligibility through the REAL standard-onboarding path -- declared DOB plus
    -- account verification. No assurance attempt, no consent record, no biometric.
    perform app.mark_account_verified(v_id);
    perform app.evaluate_age_eligibility(
      p_user_id => v_id,
      p_declared_dob => '1995-06-15'::date,
      p_signal_available => 'not_requested');
  end if;

  -- A FINISHED PROFILE, where one was asked for.
  --
  -- Since 0036 a profile reaches Discover only once it is complete: three
  -- interests and an APPROVED photo. A fixture user who is meant to be
  -- discoverable must therefore be a real profile, not a row with a name.
  -- Before 0036 the discovery suites passed because nothing checked; the
  -- requirement is the product's, and the fixtures move to meet it rather than
  -- the assertions moving to accommodate them (rule 58).
  if p_complete then
    -- CR-075: six approved photos and three answers (rule 58: the fixture moves to meet the product).
    perform fixtures.finish_profile(v_id);
  end if;

  return v_id;
end;
$$;

-- A connected pair with a persistent conversation: the starting point for M6/M7 E2E.
create or replace function fixtures.seed_connected_pair(
  p_jurisdiction_a text default 'CA-ON',
  p_jurisdiction_b text default 'CA-ON'
)
returns table (user_a uuid, user_b uuid, conversation_id uuid, connection_id uuid)
language plpgsql
as $$
declare
  a uuid; b uuid; v_conv uuid; v_conn uuid;
begin
  a := fixtures.seed_user(p_jurisdiction_a, 'fixture_a_' || substr(gen_random_uuid()::text, 1, 8));
  b := fixtures.seed_user(p_jurisdiction_b, 'fixture_b_' || substr(gen_random_uuid()::text, 1, 8));

  insert into app.conversations (scope) values ('persistent') returning id into v_conv;
  insert into app.conversation_participants (conversation_id, user_id)
  values (v_conv, a), (v_conv, b);
  insert into app.connections (user_a, user_b, conversation_id)
  values (least(a, b), greatest(a, b), v_conv) returning id into v_conn;

  return query select a, b, v_conv, v_conn;
end;
$$;

-- Place a pair near each other without either of them having a stored coordinate.
create or replace function fixtures.place_pair_nearby(p_a uuid, p_b uuid)
returns void
language plpgsql
as $$
begin
  perform app.set_user_location(p_a, 43.6532, -79.3832);  -- Toronto
  perform app.set_user_location(p_b, 43.6610, -79.3900);  -- ~1 km away
end;
$$;

-- 0137 (owner, 2026-12-10): a REQUEST (Spark, Game Now) needs the sender's profile essentials (ten since 0139). A suite whose
-- bare users send one gives them the essentials here — the same domain functions a person's actions reach.
create or replace function fixtures.give_essentials(p_user uuid)
returns void
language plpgsql
as $$
begin
  insert into app.profile_preferences (user_id) values (p_user) on conflict (user_id) do nothing;
  -- CR-082 (0139): height and the three lifestyle answers are essentials too.
  perform app.set_profile_details(p_user,
    '{"intent":"long_term","height_cm":175,"smoking":"never","drinking":"socially","cannabis":"never"}'::jsonb);
  perform app.set_user_location(p_user, 43.6532, -79.3832);  -- Toronto
end;
$$;

comment on schema fixtures is
  'Synthetic test fixtures. NEVER installed in production: tests/sql/090 asserts that a
   production-like database has no fixtures schema.';

commit;
