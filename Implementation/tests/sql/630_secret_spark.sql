-- 630_secret_spark.sql — SECRET SPARK authorisation (TWINNIN_CHEMISTRY_STORIES_README §5; 0127).
--
-- Every path the README names, against the ONE read check (`app.secret_spark_access`), each refusal paired with a
-- positive control (rule 74):
--   A. waiting images are never revealed and cannot be shared; an approved, granted image is (positive control);
--   B. no unlocked chat (temporary conversation), a stranger, the owner themself: nothing;
--   C. revoke, re-grant; REPLACEMENT retires the image and inherits NO grant and NO approval;
--   D. a block, an ended connection, a removal: nothing, and the grants are marked revoked;
--   E. rejected images are never revealed; the review queue carries Secret Sparks with their bucket;
--   F. one live image per person; nothing here is client surface; the teaser says only THAT one exists.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function pg_temp.chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

do $$
declare v_ver uuid; a uuid; b uuid; c uuid; d uuid; v_conv uuid; v_tmp uuid; v_ab uuid; v_ac uuid;
        s1 uuid; s2 uuid; s3 uuid; v_err text; v_path text; v_op uuid; v_opauth uuid; v jsonb; r record;
begin
  v_ver := fixtures.seed_policy('CA-ON', 'flirty', 19::smallint);
  a := gen_random_uuid(); b := gen_random_uuid(); c := gen_random_uuid(); d := gen_random_uuid();
  v_opauth := gen_random_uuid();
  insert into auth.users (id, email) values (a, 'ss630a@twinnin-dev.invalid'), (b, 'ss630b@twinnin-dev.invalid'),
    (c, 'ss630c@twinnin-dev.invalid'), (d, 'ss630d@twinnin-dev.invalid');
  insert into auth.users (id) values (v_opauth);
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version, declared_birth_date, timezone)
  select id, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, (select version from policy.versions where id = v_ver),
         '1996-01-01', 'America/Toronto' from unnest(array[a, b, c, d]) id;
  insert into app.profiles (user_id, display_name, birth_date, gender_identity, matching_category)
  select id, 'Spark630', '1996-01-01', 'woman', 'women' from unnest(array[a, b, c, d]) id;

  -- A and B: chat UNLOCKED (persistent conversation). A and C: connected through a TEMPORARY conversation only.
  insert into app.conversations (scope) values ('persistent') returning id into v_conv;
  insert into app.connections (user_a, user_b, conversation_id)
  values (least(a, b), greatest(a, b), v_conv) returning id into v_ab;
  insert into app.conversations (scope) values ('temporary_match') returning id into v_tmp;
  insert into app.connections (user_a, user_b, conversation_id)
  values (least(a, c), greatest(a, c), v_tmp) returning id into v_ac;

  insert into app.operators (auth_subject, issuer, display_name, role) values (v_opauth, 'supabase', 'Op630', 'owner')
  returning id into v_op;

  -- ================================================================ A
  s1 := app.claim_secret_spark(a, a::text || '/s1.jpg', 'image/jpeg', 1000);
  perform app.confirm_secret_spark(a, s1);
  perform pg_temp.chk('A1 a confirmed Secret Spark waits for review', (select state::text from app.secret_sparks where id = s1) = 'pending_review');
  perform pg_temp.chk('A2 a WAITING image is never revealed', app.secret_spark_access(b, a) is null);
  begin perform app.grant_secret_spark(a, v_ab); v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('A3 a WAITING image cannot be shared', v_err = 'not_approved', coalesce(v_err, 'granted'));
  perform pg_temp.chk('A4 the teaser says nothing while it waits', not app.has_secret_spark(a));
  perform app.review_secret_spark(s1, true, 'fixture-reviewer');
  perform pg_temp.chk('A5 ...and nothing is revealed by approval alone (off by default)', app.secret_spark_access(b, a) is null);
  perform app.grant_secret_spark(a, v_ab);
  perform pg_temp.chk('A6 POSITIVE CONTROL: approved + granted + chat unlocked -> the key', app.secret_spark_access(b, a) = a::text || '/s1.jpg');
  perform pg_temp.chk('A7 the teaser now says ONLY that one exists', app.has_secret_spark(a));
  perform pg_temp.chk('A8 the owner sees who has access',
    jsonb_array_length(app.secret_spark_status(a) -> 'grants') = 1
    and (app.secret_spark_status(a) -> 'grants' -> 0 ->> 'connection_id')::uuid = v_ab);
  perform pg_temp.chk('A9 the grantee is offered it in their chat',
    exists (select 1 from app.secret_sparks_shared_with(b) x where x.connection_id = v_ab));

  -- ================================================================ B
  begin perform app.grant_secret_spark(a, v_ac); v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B1 no share before chat is unlocked (temporary conversation only)', v_err = 'not_shareable', coalesce(v_err, 'granted'));
  perform pg_temp.chk('B2 ...and no read for that person', app.secret_spark_access(c, a) is null);
  perform pg_temp.chk('B3 a stranger reads nothing', app.secret_spark_access(d, a) is null);
  perform pg_temp.chk('B4 the owner is not a "viewer" (they use their own path)', app.secret_spark_access(a, a) is null);
  begin perform app.grant_secret_spark(d, v_ab); v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B5 nobody can share through a connection that is not theirs', v_err = 'not_shareable', coalesce(v_err, 'granted'));
  perform pg_temp.chk('B6 the grantee cannot use their grant to read anyone else', app.secret_spark_access(b, c) is null);

  -- ================================================================ C
  -- 0128: with the chat CLOSED the share still exists — and the owner is still given its connection to withdraw it.
  update app.conversations set closed_at = now() where id = v_conv;
  perform pg_temp.chk('B7 a closed chat reads nothing, but the owner can still find the share to withdraw it',
    app.secret_spark_access(b, a) is null
    and (app.secret_spark_status(a) -> 'grants' -> 0 ->> 'connection_id')::uuid = v_ab);
  update app.conversations set closed_at = null where id = v_conv;
  perform app.revoke_secret_spark(a, v_ab);
  perform pg_temp.chk('C1 a revoked share reads nothing', app.secret_spark_access(b, a) is null);
  perform app.grant_secret_spark(a, v_ab);
  perform pg_temp.chk('C2 POSITIVE CONTROL: re-granted, it reads again', app.secret_spark_access(b, a) is not null);
  s2 := app.claim_secret_spark(a, a::text || '/s2.jpg', 'image/jpeg', 1000);
  perform pg_temp.chk('C3 a claim in flight changes nothing (the approved image still reads)', app.secret_spark_access(b, a) = a::text || '/s1.jpg');
  select * into r from app.confirm_secret_spark(a, s2);
  perform pg_temp.chk('C4 REPLACING retires the old image and hands back its object to delete',
    r.confirmed and r.retired_path = a::text || '/s1.jpg'
    and (select retired_at is not null from app.secret_sparks where id = s1));
  perform pg_temp.chk('C5 ...the old grant is revoked and the new image waits: nothing reads',
    app.secret_spark_access(b, a) is null
    and (select revoked_at is not null from app.secret_spark_grants where spark_id = s1 and grantee_id = b));
  perform app.review_secret_spark(s2, true, 'fixture-reviewer');
  perform pg_temp.chk('C6 NO INHERITED GRANT: the approved replacement still reads nothing', app.secret_spark_access(b, a) is null);
  perform app.grant_secret_spark(a, v_ab);
  perform pg_temp.chk('C7 POSITIVE CONTROL: granted again, the NEW image reads', app.secret_spark_access(b, a) = a::text || '/s2.jpg');

  -- ================================================================ D
  insert into app.user_blocks (blocker_id, blocked_id) values (b, a);
  perform pg_temp.chk('D1 a block (either way) reads nothing and revokes the grant',
    app.secret_spark_access(b, a) is null
    and (select revoked_at is not null from app.secret_spark_grants where spark_id = s2 and grantee_id = b));
  delete from app.user_blocks where blocker_id = b and blocked_id = a;
  perform pg_temp.chk('D2 ...and an unblock does not bring it back', app.secret_spark_access(b, a) is null);
  perform app.grant_secret_spark(a, v_ab);
  update app.connections set ended_at = now(), end_reason = 'unmatched' where id = v_ab;
  perform pg_temp.chk('D3 an ENDED connection (unmatch) reads nothing and revokes the grant',
    app.secret_spark_access(b, a) is null
    and (select revoked_at is not null from app.secret_spark_grants where spark_id = s2 and grantee_id = b));
  update app.connections set ended_at = null, end_reason = null where id = v_ab;
  perform pg_temp.chk('D4 ...and re-opening it does not bring it back', app.secret_spark_access(b, a) is null);
  perform app.grant_secret_spark(a, v_ab);
  perform pg_temp.chk('D5 POSITIVE CONTROL: granted again it reads', app.secret_spark_access(b, a) is not null);
  perform pg_temp.chk('D6 removing it hands back its object', app.remove_secret_spark(a) = a::text || '/s2.jpg');
  perform pg_temp.chk('D7 ...and nothing reads, no teaser, no shares listed',
    app.secret_spark_access(b, a) is null and not app.has_secret_spark(a)
    and not exists (select 1 from app.secret_sparks_shared_with(b)));

  -- ================================================================ E
  s3 := app.claim_secret_spark(a, a::text || '/s3.jpg', 'image/jpeg', 1000);
  perform app.confirm_secret_spark(a, s3);
  v := app.media_review_queue_all(v_op);
  perform pg_temp.chk('E1 the review queue carries the Secret Spark, labelled, with its bucket',
    exists (select 1 from jsonb_array_elements(v) e where (e ->> 'photo_id')::uuid = s3
             and e ->> 'kind' = 'secret_spark' and e ->> 'bucket' = 'secret-spark'));
  select * into r from app.media_review_decide_any(v_op, s3, false, 'not within the photo rules');
  perform pg_temp.chk('E2 a rejection returns the object to delete from the PRIVATE bucket',
    r.bucket = 'secret-spark' and r.rejected_path = a::text || '/s3.jpg');
  begin perform app.grant_secret_spark(a, v_ab); v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('E3 a REJECTED image can never be shared or read', v_err = 'not_approved' and app.secret_spark_access(b, a) is null, coalesce(v_err, 'granted'));
  perform pg_temp.chk('E4 the owner sees it was not approved', app.secret_spark_status(a) ->> 'state' = 'rejected');
  perform pg_temp.chk('E5 the operator decision is audited',
    exists (select 1 from audit.events where event_type = 'media.reviewed' and after_state ->> 'kind' = 'secret_spark'
             and (after_state ->> 'photo_id')::uuid = s3));

  -- ================================================================ F
  s1 := app.claim_secret_spark(a, a::text || '/s4.jpg', 'image/jpeg', 1000);
  perform app.confirm_secret_spark(a, s1);
  perform pg_temp.chk('F1 one live image per person (the rejected one was retired by the new upload)',
    (select count(*) from app.secret_sparks where user_id = a and uploaded_at is not null and retired_at is null) = 1);
  perform pg_temp.chk('F2 a Secret Spark is never a public profile photo',
    not exists (select 1 from app.profile_media where storage_path like a::text || '/s%.jpg'));
  perform pg_temp.chk('F3 no client role may execute any Secret Spark function',
    not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                 where n.nspname = 'app' and p.proname like '%secret_spark%'
                   and (has_function_privilege('authenticated', p.oid, 'execute')
                        or has_function_privilege('anon', p.oid, 'execute'))));
  perform pg_temp.chk('F4 no client role may read the Secret Spark tables directly',
    not has_table_privilege('authenticated', 'app.secret_sparks', 'select')
    and not has_table_privilege('authenticated', 'app.secret_spark_grants', 'select'));
  perform pg_temp.chk('F5 the private bucket is in the storage inventory and the tables in the privacy inventory',
    exists (select 1 from privacy.storage_inventory where bucket = 'secret-spark')
    and (select count(*) from privacy.table_inventory where table_name in ('app.secret_sparks', 'app.secret_spark_grants')) = 2);
end $$;

select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by ok desc, name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '630_secret_spark: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '630_secret_spark FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: a Secret Spark reads only for a granted, unlocked, unblocked connection, approved, this version';
end $$;

rollback;
