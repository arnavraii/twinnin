-- 650_photo_publication_all_dev.sql — CR-071 (product owner's final decision, 2026-12-05; 0130).
--
--   A. LOCKED TO DEV: an unmarked (or beta/production) database cannot choose `dev_all_auto`; the environment marker
--      is append-only and needs an approver and a reason.
--   B. In a database marked dev with `dev_all_auto`: a REAL (non-synthetic) account's clear upload is published
--      (positive control), audited with its policy version.
--   C. Moderation stays: a held upload, a null hold and a person with an open report are NOT published.
--   D. FAIL CLOSED AT PUBLICATION: re-marking the database `production` stops publication even though the mode row
--      still says dev_all_auto.
--   E. SECRET SPARK: a clear upload is approved at once — but approval is NOT visibility: nobody reads it until a share
--      after chat unlock; a held one waits; a report re-queues it; rejecting it on re-review revokes every share.
--   F. publish_waiting publishes eligible waiting photos of both kinds, and never a held or reported person's.
--   G. NOT CLIENT SURFACE.
--
-- Rules 6, 7, 44, 45, 58, 74. (640 keeps proving CR-070's synthetic-only mode.)

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function pg_temp.chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

do $$
declare v_ver uuid; a uuid; b uuid; c uuid; v_opauth uuid := gen_random_uuid(); v_op uuid;
        v_conv uuid; v_ab uuid; v_p1 uuid; v_p2 uuid; v_p3 uuid; v_p4 uuid; v_p5 uuid; s1 uuid; s2 uuid;
        v_state text; v_v integer; v_err text; v_n integer; r record;
begin
  v_ver := fixtures.seed_policy('CA-ON', 'flirty', 19::smallint);
  a := gen_random_uuid(); b := gen_random_uuid(); c := gen_random_uuid();
  insert into auth.users (id, email) values
    (a, 'pp650-real@example.com'),           -- NOT synthetic: an ordinary-looking address
    (b, 'pp650b@twinnin-dev.invalid'),
    (c, 'pp650-other@example.com');
  insert into auth.users (id) values (v_opauth);
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version, declared_birth_date, timezone)
  select id, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, (select version from policy.versions where id = v_ver),
         '1996-01-01', 'America/Toronto' from unnest(array[a, b, c]) id;
  insert into app.profiles (user_id, display_name, birth_date, gender_identity, matching_category)
  select id, 'Publish650', '1996-01-01', 'woman', 'women' from unnest(array[a, b, c]) id;
  insert into app.operators (auth_subject, issuer, display_name, role) values (v_opauth, 'supabase', 'Op650', 'owner')
    returning id into v_op;
  insert into app.conversations (scope) values ('persistent') returning id into v_conv;
  insert into app.connections (user_a, user_b, conversation_id) values (least(a, b), greatest(a, b), v_conv)
    returning id into v_ab;

  perform pg_temp.chk('P0 the fixture account is not synthetic', not app.is_synthetic_account(a));

  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at)
  values (a, a || '/1.jpg', 'image/jpeg', 1000, 0, 'pending_review', now()) returning id into v_p1;
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at)
  values (a, a || '/2.jpg', 'image/jpeg', 1000, 1, 'pending_review', now()) returning id into v_p2;
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at)
  values (a, a || '/3.jpg', 'image/jpeg', 1000, 2, 'pending_review', now()) returning id into v_p3;

  -- ================================================================ A. locked to dev
  perform pg_temp.chk('A1 a database nobody marked is `unmarked`', app.environment_kind() = 'unmarked');
  begin
    perform policy.set_photo_publication('dev_all_auto', 'owner', 'try');
    perform pg_temp.chk('A2 an UNMARKED database cannot choose dev_all_auto', false);
  exception when insufficient_privilege then perform pg_temp.chk('A2 an UNMARKED database cannot choose dev_all_auto', true); end;
  perform policy.mark_environment('production', 'owner (test)', 'suite 650');
  begin
    perform policy.set_photo_publication('dev_all_auto', 'owner', 'try');
    perform pg_temp.chk('A3 a PRODUCTION database cannot choose dev_all_auto', false);
  exception when insufficient_privilege then perform pg_temp.chk('A3 a PRODUCTION database cannot choose dev_all_auto', true); end;
  begin
    perform policy.mark_environment('dev', '', 'x');
    perform pg_temp.chk('A4 marking needs an approver', false);
  exception when others then perform pg_temp.chk('A4 marking needs an approver', true); end;
  begin
    update policy.environment set kind = 'dev';
    perform pg_temp.chk('A5 the marker is append-only', false);
  exception when insufficient_privilege then perform pg_temp.chk('A5 the marker is append-only', true); end;
  perform policy.mark_environment('dev', 'owner (test)', 'suite 650');
  v_v := policy.set_photo_publication('dev_all_auto', 'owner (test)', 'suite 650');
  perform pg_temp.chk('A6 POSITIVE CONTROL: marked dev, the mode can be chosen',
    (select mode from app.photo_publication_current()) = 'dev_all_auto');
  perform pg_temp.chk('A7 marking is audited', exists (select 1 from audit.events where event_type = 'environment.marked'));

  -- ================================================================ B. any account
  v_state := app.publish_on_upload(a, v_p1, false);
  perform pg_temp.chk('B1 POSITIVE CONTROL: an ordinary account''s clear upload is published', v_state = 'approved', v_state);
  perform pg_temp.chk('B2 ...recorded and audited with its policy version',
    (select published_by_policy from app.profile_media where id = v_p1) = v_v
    and exists (select 1 from audit.events where event_type = 'media.auto_published'
                  and after_state ->> 'photo_id' = v_p1::text and policy_version = v_v));
  perform pg_temp.chk('B3 another person is served it', exists (select 1 from app.servable_media(b, a) s where s.id = v_p1));

  -- ================================================================ C. moderation stays
  perform pg_temp.chk('C1 a HELD upload waits', app.publish_on_upload(a, v_p2, true) = 'pending_review');
  perform pg_temp.chk('C2 a NULL hold fails closed', app.publish_on_upload(a, v_p2, null) = 'pending_review');
  perform pg_temp.chk('C3 ...and nobody else is served it',
    not exists (select 1 from app.servable_media(b, a) s where s.id = v_p2));

  -- ================================================================ D. fail closed at publication
  perform policy.mark_environment('production', 'owner (test)', 'suite 650: re-marked');
  perform pg_temp.chk('D1 re-marked production: the mode row still says dev_all_auto',
    (select mode from app.photo_publication_current()) = 'dev_all_auto');
  perform pg_temp.chk('D2 ...but nothing is published', app.publish_on_upload(a, v_p3, false) = 'pending_review');
  perform policy.mark_environment('dev', 'owner (test)', 'suite 650: back');

  -- ================================================================ E. Secret Spark
  s1 := app.claim_secret_spark(a, a::text || '/s1.jpg', 'image/jpeg', 1000);
  perform app.confirm_secret_spark(a, s1);
  perform pg_temp.chk('E1 POSITIVE CONTROL: a clear Secret Spark upload is approved at once',
    app.publish_secret_spark_on_upload(a, s1, false) = 'approved');
  perform pg_temp.chk('E2 APPROVED IS NOT VISIBLE: nobody reads it without a share', app.secret_spark_access(b, a) is null);
  perform app.grant_secret_spark(a, v_ab);
  perform pg_temp.chk('E3 ...shared after chat unlock, the connection reads it', app.secret_spark_access(b, a) = a::text || '/s1.jpg');
  perform pg_temp.chk('E4 ...and a stranger still reads nothing', app.secret_spark_access(c, a) is null);
  s2 := app.claim_secret_spark(a, a::text || '/s2.jpg', 'image/jpeg', 1000);
  perform app.confirm_secret_spark(a, s2);
  perform pg_temp.chk('E5 a HELD Secret Spark waits', app.publish_secret_spark_on_upload(a, s2, true) = 'pending_review');
  perform pg_temp.chk('E6 ...and the replacement inherited no share', app.secret_spark_access(b, a) is null);
  perform app.review_secret_spark(s2, true, 'fixture-reviewer');
  update app.secret_sparks set published_by_policy = v_v, reviewed_by = 'policy:photo_publication:v' || v_v where id = s2;
  perform app.grant_secret_spark(a, v_ab);

  -- a report: both kinds re-queued
  insert into app.user_reports (reporter_id, subject_id, reason) values (c, a, 'inappropriate_content');
  perform pg_temp.chk('E7 a report re-queues the policy-approved Secret Spark',
    (select rereview_requested_at is not null from app.secret_sparks where id = s2));
  perform pg_temp.chk('E8 ...and the policy-published profile photo',
    (select rereview_requested_at is not null from app.profile_media where id = v_p1));
  perform pg_temp.chk('E9 the queue lists the Secret Spark as a re-review',
    exists (select 1 from jsonb_array_elements(app.media_review_queue_all(v_op)) e
             where e ->> 'photo_id' = s2::text and (e ->> 'rereview')::boolean));
  select * into r from app.media_review_decide_any(v_op, s2, false, 'breaks the rules');
  perform pg_temp.chk('E10 REJECT on re-review takes it down, returns its object and revokes every share',
    r.bucket = 'secret-spark' and r.rejected_path = a::text || '/s2.jpg'
    and (select state::text from app.secret_sparks where id = s2) = 'rejected'
    and app.secret_spark_access(b, a) is null
    and not exists (select 1 from app.secret_spark_grants where spark_id = s2 and revoked_at is null));
  perform pg_temp.chk('E11 a person with an open report is not published',
    app.publish_on_upload(a, v_p3, false) = 'pending_review');

  -- ================================================================ F. backfill
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at)
  values (c, c || '/1.jpg', 'image/jpeg', 1000, 0, 'pending_review', now()) returning id into v_p4;
  v_n := app.publish_waiting();
  perform pg_temp.chk('F1 POSITIVE CONTROL: an eligible waiting photo is published by the backfill',
    (select state::text from app.profile_media where id = v_p4) = 'approved', v_n::text);
  perform pg_temp.chk('F2 a reported person''s waiting photos stay waiting',
    (select state::text from app.profile_media where id = v_p2) = 'pending_review'
    and (select state::text from app.profile_media where id = v_p3) = 'pending_review');

  -- ================================================================ G. not client surface
  perform pg_temp.chk('G1 no client role may execute the new functions',
    not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                 where (n.nspname, p.proname) in (('app', 'environment_kind'), ('policy', 'mark_environment'),
                         ('app', 'policy_may_publish'), ('app', 'publish_secret_spark_on_upload'),
                         ('app', 'publish_waiting'))
                   and (has_function_privilege('authenticated', p.oid, 'execute')
                        or has_function_privilege('anon', p.oid, 'execute'))));
  perform pg_temp.chk('G2 POSITIVE CONTROL: those functions exist',
    (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
      where (n.nspname, p.proname) in (('app', 'environment_kind'), ('policy', 'mark_environment'),
              ('app', 'policy_may_publish'), ('app', 'publish_secret_spark_on_upload'), ('app', 'publish_waiting'))) = 5);
  perform pg_temp.chk('G3 no client role may read the environment marker',
    not has_table_privilege('authenticated', 'policy.environment', 'select'));
end $$;

select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by ok desc, name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '650_photo_publication_all_dev: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '650_photo_publication_all_dev FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: every account publishes on upload ONLY in a database marked dev; held and reported photos wait for a human';
end $$;

rollback;
