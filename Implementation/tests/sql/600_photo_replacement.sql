-- 600_photo_replacement.sql — non-blocking photo onboarding and REPLACE (owner, 2026-12-04; 0124).
--
--   A. CLAIM changes nothing visible: the original stays served and counted; the claim is served to nobody.
--   B. SWAP at confirmation, in one transaction: the original is retired (never served again, row kept), the
--      replacement takes its place as `pending_review` with NO inherited review, and the swap is audited.
--   C. CANCELLED / FAILED uploads leave the original untouched; repeated claims abandon the earlier one; only ONE
--      confirmed replacement of any photo.
--   D. STALE: an original removed meanwhile is never swapped.
--   E. WHAT CAN BE REPLACED: waiting and not-approved photos (positive controls); an approved photo, a never-uploaded
--      one and a stranger's are refused.
--   F. REJECTED: shown to its owner (state only, no path) until replaced or dismissed; the six-photo limit holds.
--   G. VISIBILITY: another person sees APPROVED only, before and after a replacement; readiness never counts a
--      pending photo as discoverable.
--   H. NOT CLIENT SURFACE.
--
-- Rules 6, 42, 44, 47, 74; CR-066/068 unchanged (a human approves every photo).

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function pg_temp.chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

do $$
declare v_ver uuid; v_u uuid; v_v uuid; v_x uuid; v_err text; v_n integer;
        v_orig uuid; v_new uuid; v_new2 uuid; v_appr uuid; v_never uuid; v_rej uuid; v_pos smallint; v_pos_orig smallint;
        r record;
begin
  v_ver := fixtures.seed_policy('CA-ON', 'flirty', 19::smallint);
  v_u := gen_random_uuid(); v_v := gen_random_uuid(); v_x := gen_random_uuid();
  insert into auth.users (id, email) values (v_u, 'pr600u@twinnin-dev.invalid'), (v_v, 'pr600v@twinnin-dev.invalid'),
                                            (v_x, 'pr600x@twinnin-dev.invalid');
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version, declared_birth_date, timezone)
  select id, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, (select version from policy.versions where id = v_ver),
         '1996-01-01', 'America/Toronto' from unnest(array[v_u, v_v, v_x]) id;
  insert into app.profiles (user_id, display_name, birth_date, gender_identity, matching_category)
  select id, 'Replace600', '1996-01-01', 'woman', 'women' from unnest(array[v_u, v_v, v_x]) id;

  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at)
  values (v_u, v_u::text || '/orig.jpg', 'image/jpeg', 1000, 0, 'pending_review', now()) returning id, position
    into v_orig, v_pos_orig;
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at,
                                 reviewed_at, reviewed_by)
  values (v_u, v_u::text || '/appr.jpg', 'image/jpeg', 1000, 1, 'approved', now(), now(), 'fixture')
  returning id into v_appr;
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state)
  values (v_u, v_u::text || '/never.jpg', 'image/jpeg', 1000, 2, 'pending_review') returning id into v_never;

  -- ================================================================ A. claim
  select id, slot into v_new, v_pos
    from app.claim_media_replacement(v_u, v_orig, v_u::text || '/new.jpg', 'image/jpeg', 2000);
  perform pg_temp.chk('A1 POSITIVE CONTROL: a waiting photo can be replaced (claim returns a row)', v_new is not null);
  perform pg_temp.chk('A2 the claim takes the original''s place', v_pos = v_pos_orig, v_pos::text);
  perform pg_temp.chk('A3 the original is still served to its owner while the replacement is in flight',
    exists (select 1 from app.servable_media(v_u, v_u) s where s.id = v_orig)
    and not exists (select 1 from app.servable_media(v_u, v_u) s where s.id = v_new));
  perform pg_temp.chk('A4 an in-flight replacement is not a second waiting photo',
    (select pending_media from app.profile_completeness(v_u)) = 2,  -- orig + never-uploaded (0035 counts both)
    (select pending_media from app.profile_completeness(v_u))::text);

  -- ================================================================ C. repeated claim, then the swap
  select id into v_new2 from app.claim_media_replacement(v_u, v_orig, v_u::text || '/new2.jpg', 'image/jpeg', 2000);
  perform pg_temp.chk('C1 a second claim (a repeated tap) abandons the first',
    (select state::text from app.profile_media where id = v_new) = 'removed');
  perform pg_temp.chk('C2 the abandoned claim can no longer be confirmed',
    (select confirmed from app.complete_media_upload(v_u, v_new)) = false);
  perform pg_temp.chk('C3 ...and the original is still untouched',
    (select state::text from app.profile_media where id = v_orig) = 'pending_review'
    and (select retired_at from app.profile_media where id = v_orig) is null);

  select count(*) into v_n from audit.events where event_type = 'media.replaced' and subject_id = v_u::text;
  select * into r from app.complete_media_upload(v_u, v_new2);
  perform pg_temp.chk('B1 the swap confirms and names the retired original and its object', r.confirmed
    and r.retired_id = v_orig and r.retired_path = v_u::text || '/orig.jpg' and r.retired_object_exists);
  perform pg_temp.chk('B2 the original is retired: removed, never served again, row KEPT',
    (select state::text from app.profile_media where id = v_orig) = 'removed'
    and (select retired_at from app.profile_media where id = v_orig) is not null
    and not exists (select 1 from app.servable_media(v_u, v_u) s where s.id = v_orig));
  perform pg_temp.chk('B3 the replacement is served to its owner, in the original''s place',
    exists (select 1 from app.servable_media(v_u, v_u) s where s.id = v_new2 and s.slot = v_pos_orig));
  perform pg_temp.chk('B4 NO INHERITANCE: the replacement is pending_review with no review recorded',
    (select state::text from app.profile_media where id = v_new2) = 'pending_review'
    and (select reviewed_at is null and reviewed_by is null from app.profile_media where id = v_new2));
  perform pg_temp.chk('B5 the swap is audited in the same transaction, ids only',
    (select count(*) from audit.events where event_type = 'media.replaced' and subject_id = v_u::text) = v_n + 1
    and not exists (select 1 from audit.events where event_type = 'media.replaced' and subject_id = v_u::text
                     and (coalesce(before_state::text, '') || coalesce(after_state::text, '')) like '%.jpg%'));
  perform pg_temp.chk('B6 the replacement is in the review queue; the original is not',
    exists (select 1 from app.profile_media where id = v_new2 and state = 'pending_review' and uploaded_at is not null));
  perform pg_temp.chk('C4 a confirmation repeated after the swap does nothing',
    (select confirmed from app.complete_media_upload(v_u, v_new2)) = false);
  begin perform app.claim_media_replacement(v_u, v_orig, v_u::text || '/again.jpg', 'image/jpeg', 2000);
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('C5 an already-replaced original cannot be replaced again (it can never come back)',
    v_err = 'not_replaceable', coalesce(v_err, 'allowed'));

  -- ================================================================ D. stale
  select id into v_new from app.claim_media_replacement(v_u, v_new2, v_u::text || '/stale.jpg', 'image/jpeg', 2000);
  perform app.remove_media(v_u, v_new2);
  begin perform app.complete_media_upload(v_u, v_new); v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('D1 an original removed meanwhile is never swapped', v_err = 'replacement_stale',
    coalesce(v_err, 'swapped'));
  perform pg_temp.chk('D2 ...and the stale upload is served to nobody',
    not exists (select 1 from app.servable_media(v_u, v_u) s where s.id = v_new)
    and not exists (select 1 from app.servable_media(v_v, v_u) s where s.id = v_new));

  -- ================================================================ E. what can be replaced
  begin perform app.claim_media_replacement(v_u, v_appr, v_u::text || '/x1.jpg', 'image/jpeg', 2000);
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('E1 an APPROVED photo is not swapped for an unreviewed one', v_err = 'not_replaceable',
    coalesce(v_err, 'allowed'));
  begin perform app.claim_media_replacement(v_u, v_never, v_u::text || '/x2.jpg', 'image/jpeg', 2000);
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('E2 a photo whose bytes never arrived is not replaceable', v_err = 'not_replaceable',
    coalesce(v_err, 'allowed'));
  begin perform app.claim_media_replacement(v_x, v_appr, v_x::text || '/x3.jpg', 'image/jpeg', 2000);
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('E3 a stranger''s photo is unknown to them', v_err = 'unknown photo', coalesce(v_err, 'allowed'));

  -- An approval arriving between claim and confirm: retired anyway, and NOT inherited.
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at)
  values (v_u, v_u::text || '/race.jpg', 'image/jpeg', 1000, 3, 'pending_review', now()) returning id into v_orig;
  select id into v_new from app.claim_media_replacement(v_u, v_orig, v_u::text || '/race2.jpg', 'image/jpeg', 2000);
  perform app.review_media(v_orig, true, 'fixture-reviewer');
  select * into r from app.complete_media_upload(v_u, v_new);
  perform pg_temp.chk('E4 approved during the upload: the original is retired, the replacement is still pending',
    r.confirmed and (select state::text from app.profile_media where id = v_orig) = 'removed'
    and (select state::text from app.profile_media where id = v_new) = 'pending_review'
    and (select reviewed_at from app.profile_media where id = v_new) is null);

  -- ================================================================ F. rejected
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at)
  values (v_u, v_u::text || '/rej.jpg', 'image/jpeg', 1000, 4, 'pending_review', now()) returning id into v_rej;
  perform app.review_media(v_rej, false, 'fixture-reviewer', 'not a photo of a person');
  perform pg_temp.chk('F1 a rejected photo is listed to its owner (state only)',
    exists (select 1 from app.own_rejected_media(v_u) o where o.id = v_rej));
  perform pg_temp.chk('F2 ...and to nobody else, and never with a path',
    not exists (select 1 from app.own_rejected_media(v_v) o where o.id = v_rej)
    and not exists (select 1 from information_schema.routines r2
                     where r2.routine_schema = 'app' and r2.routine_name = 'own_rejected_media'
                       and r2.routine_definition like '%storage_path%'));
  select id into v_new from app.claim_media_replacement(v_u, v_rej, v_u::text || '/rej2.jpg', 'image/jpeg', 2000);
  select * into r from app.complete_media_upload(v_u, v_new);
  perform pg_temp.chk('F3 replacing a rejected photo keeps it REJECTED (who decided is kept) and retires it',
    r.confirmed and not r.retired_object_exists
    and (select state::text from app.profile_media where id = v_rej) = 'rejected'
    and (select retired_at from app.profile_media where id = v_rej) is not null
    and not exists (select 1 from app.own_rejected_media(v_u) o where o.id = v_rej));

  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at)
  values (v_u, v_u::text || '/rej3.jpg', 'image/jpeg', 1000, 5, 'pending_review', now()) returning id into v_rej;
  perform app.review_media(v_rej, false, 'fixture-reviewer', 'not a photo of a person');
  -- The call runs FIRST, on its own: inside one expression PostgreSQL evaluates the sub-selects (init plans) before
  -- the function call, so they would read the state from before the dismissal.
  perform pg_temp.chk('F4a the owner can dismiss a rejected photo', app.remove_media(v_u, v_rej));
  perform pg_temp.chk('F4 ...it stays rejected and is no longer listed',
    (select state::text from app.profile_media where id = v_rej) = 'rejected'
    and not exists (select 1 from app.own_rejected_media(v_u) o where o.id = v_rej));

  -- Six live photos: replacing a REJECTED one would be a seventh.
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at)
  values (v_x, v_x::text || '/r.jpg', 'image/jpeg', 1000, 0, 'pending_review', now()) returning id into v_rej;
  perform app.review_media(v_rej, false, 'fixture-reviewer', 'not a photo of a person');
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at)
  select v_x, v_x::text || '/l' || g || '.jpg', 'image/jpeg', 1000, g, 'pending_review', now() from generate_series(0, 5) g;
  begin perform app.claim_media_replacement(v_x, v_rej, v_x::text || '/r2.jpg', 'image/jpeg', 2000);
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('F5 the six-photo limit holds for a rejected photo''s replacement',
    v_err = 'a profile may hold six photos', coalesce(v_err, 'allowed'));
  select id into v_new from app.claim_media_replacement(v_x, (select id from app.profile_media
                                                              where user_id = v_x and position = 0
                                                                and state = 'pending_review'),
                                                        v_x::text || '/l0b.jpg', 'image/jpeg', 2000);
  perform pg_temp.chk('F6 POSITIVE CONTROL: with six photos, a WAITING one can still be replaced (a swap, not an add)',
    v_new is not null and (select confirmed from app.complete_media_upload(v_x, v_new)));

  -- ================================================================ G. visibility
  perform pg_temp.chk('G1 another person sees the APPROVED photo only',
    (select array_agg(s.id) from app.servable_media(v_v, v_u) s) = array[v_appr]);
  perform pg_temp.chk('G2 POSITIVE CONTROL: the owner sees waiting photos too',
    (select count(*) from app.servable_media(v_u, v_u)) > 1);
  perform pg_temp.chk('G3 waiting photos never make a profile complete',
    not (select is_complete from app.profile_completeness(v_x)));

  -- ================================================================ H. not client surface
  perform pg_temp.chk('H1 no client role may execute the new functions',
    not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                 where n.nspname = 'app'
                   and p.proname in ('claim_media_replacement', 'complete_media_upload', 'own_rejected_media',
                                     'media_is_live')
                   and (has_function_privilege('authenticated', p.oid, 'execute')
                        or has_function_privilege('anon', p.oid, 'execute'))));
end $$;

-- ------------------------------------------------------------------ report (failures sort last, for the runner excerpt)
select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by ok desc, name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '600_photo_replacement: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '600_photo_replacement FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: a photo is replaced in one transaction, inherits nothing, and only approved photos reach anyone else';
end $$;

rollback;
