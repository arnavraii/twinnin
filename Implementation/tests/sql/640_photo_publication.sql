-- 640_photo_publication.sql — CR-070 (product owner, 2026-12-05; 0129): photo publication policy.
--
--   A. THE DEFAULT is human review: with the seeded policy nothing is published on upload, synthetic or not.
--   B. synthetic_auto PUBLISHES a synthetic account's clear upload (positive control), audited with its policy
--      version, recorded on the row, and then served to another person.
--   C. synthetic_auto NEVER publishes: a REAL person's photo; a held photo (PhotoGuard flagged / uncertain); a null
--      hold (fails closed); a person with an open report; a stranger's photo; an unconfirmed upload.
--   D. A REPORT sends policy-published photos back to a human: they stay visible; the queue lists them as re-review;
--      keep clears the request; reject takes the photo down and returns its object path. A human-approved photo is
--      never re-queued by this rule.
--   E. publish_waiting_synthetic publishes waiting SYNTHETIC photos only, and nothing while the mode is human_review.
--   F. The policy is APPEND-ONLY, needs an approver and a reason, and every change is audited.
--   G. NOT CLIENT SURFACE.
--
-- Rules 6, 7, 44, 45, 58, 74.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function pg_temp.chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

do $$
declare v_ver uuid; v_syn uuid; v_real uuid; v_other uuid; v_rep uuid; v_s1 uuid := gen_random_uuid();
        v_owner uuid; v_p1 uuid; v_p2 uuid; v_p3 uuid; v_p4 uuid; v_p5 uuid; v_p6 uuid; v_p7 uuid; v_p8 uuid;
        v_state text; v_n integer; v_v integer; v_err text; v_q jsonb; v_path text;
begin
  v_ver := fixtures.seed_policy('CA-ON', 'flirty', 19::smallint);
  v_syn := gen_random_uuid(); v_real := gen_random_uuid(); v_other := gen_random_uuid(); v_rep := gen_random_uuid();
  insert into auth.users (id, email) values
    (v_syn, 'pp640s@twinnin-dev.invalid'),
    (v_real, 'pp640-real@example.com'),          -- NOT synthetic: a real-looking address
    (v_other, 'pp640o@twinnin-dev.invalid'),
    (v_rep, 'pp640r@twinnin-dev.invalid');
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version, declared_birth_date, timezone)
  select id, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, (select version from policy.versions where id = v_ver),
         '1996-01-01', 'America/Toronto' from unnest(array[v_syn, v_real, v_other, v_rep]) id;
  insert into app.profiles (user_id, display_name, birth_date, gender_identity, matching_category)
  select id, 'Publish640', '1996-01-01', 'woman', 'women' from unnest(array[v_syn, v_real, v_other, v_rep]) id;
  insert into app.operators (auth_subject, issuer, display_name, role) values (v_s1, 'supabase', 'Owner640', 'owner')
    returning id into v_owner;

  perform pg_temp.chk('P0 the account fixtures are what they claim',
    app.is_synthetic_account(v_syn) and not app.is_synthetic_account(v_real));

  -- confirmed uploads (bytes arrived), each waiting for review
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at)
  values (v_syn, v_syn || '/1.jpg', 'image/jpeg', 1000, 0, 'pending_review', now()) returning id into v_p1;
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at)
  values (v_real, v_real || '/1.jpg', 'image/jpeg', 1000, 0, 'pending_review', now()) returning id into v_p2;
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at)
  values (v_syn, v_syn || '/2.jpg', 'image/jpeg', 1000, 1, 'pending_review', now()) returning id into v_p3;
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at)
  values (v_syn, v_syn || '/3.jpg', 'image/jpeg', 1000, 2, 'pending_review', now()) returning id into v_p4;
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state)
  values (v_syn, v_syn || '/never.jpg', 'image/jpeg', 1000, 3, 'pending_review') returning id into v_p5;
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at)
  values (v_rep, v_rep || '/1.jpg', 'image/jpeg', 1000, 0, 'pending_review', now()) returning id into v_p6;

  -- ================================================================ A. the default
  perform pg_temp.chk('A1 the seeded policy is human_review',
    (select mode from app.photo_publication_current()) = 'human_review');
  v_state := app.publish_on_upload(v_syn, v_p1, false);
  perform pg_temp.chk('A2 under human_review a synthetic clear upload still waits', v_state = 'pending_review', v_state);

  -- ================================================================ F. the policy
  begin
    perform policy.set_photo_publication('synthetic_auto', '', 'x');
    perform pg_temp.chk('F1 a change without an approver is refused', false);
  exception when others then perform pg_temp.chk('F1 a change without an approver is refused', true); end;
  begin
    perform policy.set_photo_publication('everyone_auto', 'owner', 'x');
    perform pg_temp.chk('F2 there is no mode that publishes real people', false);
  exception when check_violation then perform pg_temp.chk('F2 there is no mode that publishes real people', true); end;
  v_v := policy.set_photo_publication('synthetic_auto', 'product owner (test)', 'CR-070 suite 640');
  perform pg_temp.chk('F3 POSITIVE CONTROL: a change with approver and reason becomes the current version',
    (select version from app.photo_publication_current()) = v_v
    and (select mode from app.photo_publication_current()) = 'synthetic_auto');
  perform pg_temp.chk('F4 ...and is audited with its version',
    exists (select 1 from audit.events where event_type = 'photo_publication.changed' and policy_version = v_v));
  begin
    update policy.photo_publication set mode = 'human_review' where version = v_v;
    perform pg_temp.chk('F5 the policy is append-only (update refused)', false);
  exception when insufficient_privilege then perform pg_temp.chk('F5 the policy is append-only (update refused)', true); end;
  begin
    delete from policy.photo_publication where version = v_v;
    perform pg_temp.chk('F6 the policy is append-only (delete refused)', false);
  exception when insufficient_privilege then perform pg_temp.chk('F6 the policy is append-only (delete refused)', true); end;

  -- ================================================================ B. synthetic_auto publishes a synthetic clear upload
  v_state := app.publish_on_upload(v_syn, v_p1, false);
  perform pg_temp.chk('B1 POSITIVE CONTROL: a synthetic clear upload is published', v_state = 'approved', v_state);
  perform pg_temp.chk('B2 the row records the policy version and a policy reviewer, never a person',
    (select published_by_policy = v_v and reviewed_by = 'policy:photo_publication:v' || v_v
       from app.profile_media where id = v_p1));
  perform pg_temp.chk('B3 the publication is audited with its policy version',
    exists (select 1 from audit.events where event_type = 'media.auto_published' and subject_id = v_syn::text
              and policy_version = v_v and actor_type = 'service'));
  perform pg_temp.chk('B4 another person is now served it',
    exists (select 1 from app.servable_media(v_other, v_syn) s where s.id = v_p1));
  v_state := app.publish_on_upload(v_syn, v_p1, false);
  perform pg_temp.chk('B5 publishing twice is inert', v_state = 'approved'
    and (select count(*) from audit.events where event_type = 'media.auto_published'
          and after_state ->> 'photo_id' = v_p1::text) = 1);

  -- ================================================================ C. never
  v_state := app.publish_on_upload(v_real, v_p2, false);
  perform pg_temp.chk('C1 a REAL person''s clear upload is NOT published', v_state = 'pending_review', v_state);
  perform pg_temp.chk('C2 ...and nobody else is served it',
    not exists (select 1 from app.servable_media(v_other, v_real) s where s.id = v_p2));
  v_state := app.publish_on_upload(v_syn, v_p3, true);
  perform pg_temp.chk('C3 a HELD synthetic upload (PhotoGuard flagged or uncertain) waits for a human',
    v_state = 'pending_review', v_state);
  v_state := app.publish_on_upload(v_syn, v_p4, null);
  perform pg_temp.chk('C4 a NULL hold fails closed', v_state = 'pending_review', v_state);
  begin
    perform app.publish_on_upload(v_other, v_p4, false);
    perform pg_temp.chk('C5 a stranger cannot publish someone else''s photo', false);
  exception when no_data_found then perform pg_temp.chk('C5 a stranger cannot publish someone else''s photo', true); end;
  begin
    perform app.publish_on_upload(v_syn, v_p5, false);
    perform pg_temp.chk('C6 an unconfirmed upload is never published', false);
  exception when no_data_found then perform pg_temp.chk('C6 an unconfirmed upload is never published', true); end;
  insert into app.user_reports (reporter_id, subject_id, reason) values (v_other, v_rep, 'inappropriate_content');
  v_state := app.publish_on_upload(v_rep, v_p6, false);
  perform pg_temp.chk('C7 a person with an OPEN report is not auto-published', v_state = 'pending_review', v_state);

  -- ================================================================ D. a report sends policy-published photos to a human
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at,
                                 reviewed_at, reviewed_by)
  values (v_syn, v_syn || '/human.jpg', 'image/jpeg', 1000, 4, 'approved', now(), now(), 'operator:fixture')
  returning id into v_p7;
  insert into app.user_reports (reporter_id, subject_id, reason) values (v_other, v_syn, 'inappropriate_content');
  perform pg_temp.chk('D1 the report re-queues the policy-published photo',
    (select rereview_requested_at is not null from app.profile_media where id = v_p1));
  perform pg_temp.chk('D2 a HUMAN-approved photo is not re-queued by this rule',
    (select rereview_requested_at is null from app.profile_media where id = v_p7));
  perform pg_temp.chk('D3 the re-queued photo stays visible until a human decides',
    exists (select 1 from app.servable_media(v_other, v_syn) s where s.id = v_p1));
  v_q := app.media_review_queue_all(v_owner);
  perform pg_temp.chk('D4 the queue lists it as a re-review',
    exists (select 1 from jsonb_array_elements(v_q) e
             where e ->> 'photo_id' = v_p1::text and (e ->> 'rereview')::boolean));
  perform pg_temp.chk('D5 POSITIVE CONTROL: ordinary waiting photos are still listed, not as re-review',
    exists (select 1 from jsonb_array_elements(v_q) e
             where e ->> 'photo_id' = v_p2::text and not (e ->> 'rereview')::boolean));
  v_path := app.media_review_decide(v_owner, v_p1, true, null);
  perform pg_temp.chk('D6 KEEP clears the request and keeps the photo visible',
    v_path is null and (select state::text = 'approved' and rereview_requested_at is null
                          and reviewed_by = 'operator:' || v_owner from app.profile_media where id = v_p1));
  -- a second report, then take it down
  insert into app.user_reports (reporter_id, subject_id, reason) values (v_rep, v_syn, 'inappropriate_content');
  v_path := app.media_review_decide(v_owner, v_p1, false, 'not a profile photo');
  perform pg_temp.chk('D7 REJECT takes it down and returns the object path for deletion',
    v_path = v_syn || '/1.jpg' and (select state::text from app.profile_media where id = v_p1) = 'rejected'
    and not exists (select 1 from app.servable_media(v_other, v_syn) s where s.id = v_p1));
  begin
    perform app.media_review_decide(v_owner, v_p7, true, null);
    perform pg_temp.chk('D8 a human-approved photo with no request is not reviewable again', false);
  exception when invalid_parameter_value then
    perform pg_temp.chk('D8 a human-approved photo with no request is not reviewable again', true); end;
  perform pg_temp.chk('D9 every decision is audited',
    (select count(*) from audit.events where event_type = 'media.reviewed' and subject_id = v_syn::text) = 2);

  -- ================================================================ E. backfill
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at)
  values (v_other, v_other || '/w.jpg', 'image/jpeg', 1000, 0, 'pending_review', now()) returning id into v_p8;
  v_n := app.publish_waiting_synthetic();
  perform pg_temp.chk('E1 POSITIVE CONTROL: a waiting synthetic photo is published by the backfill',
    (select state::text from app.profile_media where id = v_p8) = 'approved', v_n::text);
  perform pg_temp.chk('E2 a real person''s waiting photo is untouched by the backfill',
    (select state::text from app.profile_media where id = v_p2) = 'pending_review');
  perform pg_temp.chk('E3 a reported synthetic person''s waiting photo is untouched by the backfill',
    (select state::text from app.profile_media where id = v_p3) = 'pending_review'
    and (select state::text from app.profile_media where id = v_p6) = 'pending_review');
  perform policy.set_photo_publication('human_review', 'product owner (test)', 'back to human review');
  update app.profile_media set state = 'pending_review', reviewed_at = null, reviewed_by = null,
         published_by_policy = null where id = v_p8;
  perform pg_temp.chk('E4 under human_review the backfill publishes nothing', app.publish_waiting_synthetic() = 0);

  -- ================================================================ G. not client surface
  perform pg_temp.chk('G1 no client role may execute the new functions',
    not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                 where (n.nspname, p.proname) in (('app', 'publish_on_upload'), ('app', 'publish_waiting_synthetic'),
                         ('app', 'photo_publication_current'), ('app', 'rereview_on_report'),
                         ('policy', 'set_photo_publication'), ('policy', 'photo_publication_append_only'))
                   and (has_function_privilege('authenticated', p.oid, 'execute')
                        or has_function_privilege('anon', p.oid, 'execute'))));
  perform pg_temp.chk('G2 POSITIVE CONTROL: the function list above names real functions',
    (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
      where (n.nspname, p.proname) in (('app', 'publish_on_upload'), ('app', 'publish_waiting_synthetic'),
              ('app', 'photo_publication_current'), ('app', 'rereview_on_report'),
              ('policy', 'set_photo_publication'), ('policy', 'photo_publication_append_only'))) = 6);
  perform pg_temp.chk('G3 no client role may read the policy table',
    not has_table_privilege('authenticated', 'policy.photo_publication', 'select')
    and not has_table_privilege('anon', 'policy.photo_publication', 'select'));
end $$;

-- ------------------------------------------------------------------ report (failures sort last, for the runner excerpt)
select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by ok desc, name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '640_photo_publication: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '640_photo_publication FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: only synthetic accounts are published on upload; real people, held photos and reported people wait for a human';
end $$;

rollback;
