-- 590_photo_review.sql — CR-066 (approved 2026-11-28): photo review in the admin portal.
--
--   A. PERMISSIONS: media.review is held by owner only; a trigger refuses it to any other role; a moderator is refused
--      the queue and the decision (paired with the owner's positive control).
--   B. QUEUE: lists ONLY pending photos whose upload completed (not approved, rejected, removed or never-uploaded),
--      oldest first; opening it is AUDITED with the photo ids, never a name.
--   C. DECIDE: approve makes the photo `approved` (the only route to another user seeing it), named `operator:<id>`,
--      audited; reject needs a reason, returns the storage path (so the object is deleted), audited with the reason;
--      a photo already decided is refused (`not_reviewable`); an unknown photo is `no_data_found`.
--   D. NOT CLIENT SURFACE.
--
-- Rules 42, 44, 74; CR-066.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function pg_temp.chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

do $$
declare v_ver uuid; v_u uuid; v_s1 uuid; v_s2 uuid; v_owner uuid; v_mod uuid; v_err text; v jsonb; v_path text;
        v_pending uuid; v_pending2 uuid; v_approved uuid; v_never uuid; v_rejected uuid; v_state text; v_by text;
begin
  v_ver := fixtures.seed_policy('CA-ON', 'flirty', 19::smallint);
  v_u := gen_random_uuid(); v_s1 := gen_random_uuid(); v_s2 := gen_random_uuid();
  insert into auth.users (id, email) values (v_u, 'pr590@twinnin-dev.invalid');
  insert into auth.users (id) values (v_s1), (v_s2);
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version, declared_birth_date, timezone)
  values (v_u, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, (select version from policy.versions where id = v_ver),
          '1996-01-01', 'America/Toronto');
  insert into app.profiles (user_id, display_name, birth_date, gender_identity, matching_category)
  values (v_u, 'Phototest', '1996-01-01', 'woman', 'women');
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at)
  values (v_u, v_u::text || '/a.jpg', 'image/jpeg', 1000, 0, 'pending_review', now() - interval '2 hours')
  returning id into v_pending;
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at)
  values (v_u, v_u::text || '/b.jpg', 'image/jpeg', 1000, 1, 'pending_review', now() - interval '1 hour')
  returning id into v_pending2;
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at,
                                 reviewed_at, reviewed_by)
  values (v_u, v_u::text || '/c.jpg', 'image/jpeg', 1000, 2, 'approved', now(), now(), 'fixture')
  returning id into v_approved;
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state)
  values (v_u, v_u::text || '/d.jpg', 'image/jpeg', 1000, 3, 'pending_review') returning id into v_never;
  insert into app.operators (auth_subject, issuer, display_name, role) values (v_s1, 'supabase', 'Owner590', 'owner')
    returning id into v_owner;
  insert into app.operators (auth_subject, issuer, display_name, role) values (v_s2, 'supabase', 'Mod590', 'moderator')
    returning id into v_mod;

  -- ================================================================ A. permissions
  perform pg_temp.chk('A1 owner holds media.review',
    exists (select 1 from policy.operator_permissions where role::text = 'owner' and permission = 'media.review'));
  perform pg_temp.chk('A2 no other role holds media.review',
    not exists (select 1 from policy.operator_permissions where permission = 'media.review' and role::text <> 'owner'));
  begin insert into policy.operator_permissions (role, permission) values ('safety_lead', 'media.review');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('A3 the trigger refuses media.review to another role',
    v_err like '%may only be granted to owner%', coalesce(v_err, 'granted'));
  begin perform app.media_review_queue(v_mod); v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('A4 a moderator is refused the queue', v_err = 'operator_forbidden', coalesce(v_err, 'allowed'));
  begin perform app.media_review_decide(v_mod, v_pending, true, null); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('A5 a moderator is refused a decision', v_err = 'operator_forbidden', coalesce(v_err, 'allowed'));
  perform pg_temp.chk('A6 ...and the refused decision changed nothing',
    (select state::text from app.profile_media where id = v_pending) = 'pending_review');

  -- ================================================================ B. queue
  v := app.media_review_queue(v_owner);
  perform pg_temp.chk('B1 POSITIVE CONTROL: the owner sees both pending uploaded photos',
    exists (select 1 from jsonb_array_elements(v) e where e ->> 'photo_id' = v_pending::text)
    and exists (select 1 from jsonb_array_elements(v) e where e ->> 'photo_id' = v_pending2::text), v::text);
  perform pg_temp.chk('B2 an approved photo is not in the queue',
    not exists (select 1 from jsonb_array_elements(v) e where e ->> 'photo_id' = v_approved::text));
  perform pg_temp.chk('B3 a photo whose upload never completed is not in the queue',
    not exists (select 1 from jsonb_array_elements(v) e where e ->> 'photo_id' = v_never::text));
  perform pg_temp.chk('B4 oldest first',
    (select array_position(array_agg(e ->> 'photo_id'), v_pending::text)
            < array_position(array_agg(e ->> 'photo_id'), v_pending2::text)
       from jsonb_array_elements(v) e));
  perform pg_temp.chk('B5 each entry carries the name, slot and a storage path for the server to sign',
    exists (select 1 from jsonb_array_elements(v) e where e ->> 'photo_id' = v_pending::text
             and e ->> 'display_name' = 'Phototest' and (e ->> 'position')::int = 0
             and e ->> 'storage_path' = v_u::text || '/a.jpg'));
  perform pg_temp.chk('B6 opening the queue is audited with the photo ids, never a name',
    exists (select 1 from audit.events where event_type = 'media.review_queue_viewed' and actor_id = v_owner
             and after_state -> 'photo_ids' ? v_pending::text and position('Phototest' in after_state::text) = 0));

  -- ================================================================ C. decide
  v_path := app.media_review_decide(v_owner, v_pending, true, null);
  select state::text, reviewed_by into v_state, v_by from app.profile_media where id = v_pending;
  perform pg_temp.chk('C1 approve: the photo is approved, named to the operator, and nothing is returned to delete',
    v_state = 'approved' and v_by = 'operator:' || v_owner::text and v_path is null, v_state || ' ' || v_by);
  perform pg_temp.chk('C2 the approval is audited in the same transaction',
    exists (select 1 from audit.events where event_type = 'media.reviewed' and actor_id = v_owner
             and subject_id = v_u::text and after_state ->> 'photo_id' = v_pending::text
             and (after_state ->> 'approved')::boolean));

  begin perform app.media_review_decide(v_owner, v_pending2, false, '  '); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('C3 a rejection needs a reason', v_err = 'reason_required', coalesce(v_err, 'allowed'));
  v_path := app.media_review_decide(v_owner, v_pending2, false, 'TEST-590 not a photo of a person');
  select state::text into v_state from app.profile_media where id = v_pending2;
  perform pg_temp.chk('C4 reject: the photo is rejected and its storage path is returned for deletion',
    v_state = 'rejected' and v_path = v_u::text || '/b.jpg', coalesce(v_path, 'null'));
  perform pg_temp.chk('C5 the rejection is audited with its reason',
    exists (select 1 from audit.events where event_type = 'media.reviewed' and actor_id = v_owner
             and after_state ->> 'photo_id' = v_pending2::text and not (after_state ->> 'approved')::boolean
             and reason = 'TEST-590 not a photo of a person'));

  begin perform app.media_review_decide(v_owner, v_approved, false, 'x'); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('C6 an already-decided photo is refused (not_reviewable), and stays approved',
    v_err = 'not_reviewable' and (select state::text from app.profile_media where id = v_approved) = 'approved',
    coalesce(v_err, 'allowed'));
  begin perform app.media_review_decide(v_owner, v_never, true, null); v_err := null;
  exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('C7 a photo whose upload never completed cannot be approved', v_err = 'not_reviewable',
    coalesce(v_err, 'allowed'));
  begin perform app.media_review_decide(v_owner, gen_random_uuid(), true, null); v_err := null;
  exception when no_data_found then v_err := 'no_data_found'; when others then v_err := sqlerrm; end;
  perform pg_temp.chk('C8 an unknown photo is no_data_found', v_err = 'no_data_found', coalesce(v_err, 'allowed'));

  v := app.media_review_queue(v_owner);
  perform pg_temp.chk('C9 decided photos leave the queue',
    not exists (select 1 from jsonb_array_elements(v) e
                 where e ->> 'photo_id' in (v_pending::text, v_pending2::text)));

  -- ================================================================ D. grants
  perform pg_temp.chk('D1 no client role can execute a photo-review function',
    not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                 where n.nspname = 'app' and p.proname in ('media_review_queue', 'media_review_decide')
                   and (has_function_privilege('authenticated', p.oid, 'execute')
                        or has_function_privilege('anon', p.oid, 'execute'))));
end $$;

-- ------------------------------------------------------------------ report (failures sort last, for the runner excerpt)
select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by ok desc, name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '590_photo_review: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '590_photo_review FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: the owner sees pending photos and approves or rejects them; every step is audited';
end $$;

rollback;
