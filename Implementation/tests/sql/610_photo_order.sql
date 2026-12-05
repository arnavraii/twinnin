-- 610_photo_order.sql — REORDER and MAIN PHOTO (owner, 2026-12-04; 0125).
--
--   A. A full permutation of the caller's live photos is applied in one go (swaps included — the reason the position
--      rule became a DEFERRABLE constraint); position 0 is the main photo.
--   B. Anything that is not exactly the caller's live photos is refused and NOTHING moves: partial, duplicate,
--      another person's, a removed, a rejected or an unconfirmed photo.
--   C. ORDER IS NEVER APPROVAL: states are untouched; another person is served APPROVED photos only, in the new order.
--   D. The one-photo-per-place rule still holds immediately for every other writer (paired with a positive control).
--   E. Not client surface.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function pg_temp.chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

do $$
declare v_ver uuid; v_u uuid; v_v uuid; v_err text; v_ok boolean;
        a uuid; b uuid; c uuid; v_rej uuid; v_gone uuid; v_other uuid; v_unconf uuid;
begin
  v_ver := fixtures.seed_policy('CA-ON', 'flirty', 19::smallint);
  v_u := gen_random_uuid(); v_v := gen_random_uuid();
  insert into auth.users (id, email) values (v_u, 'po610u@twinnin-dev.invalid'), (v_v, 'po610v@twinnin-dev.invalid');
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version, declared_birth_date, timezone)
  select id, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, (select version from policy.versions where id = v_ver),
         '1996-01-01', 'America/Toronto' from unnest(array[v_u, v_v]) id;
  insert into app.profiles (user_id, display_name, birth_date, gender_identity, matching_category)
  select id, 'Order610', '1996-01-01', 'woman', 'women' from unnest(array[v_u, v_v]) id;

  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at,
                                 reviewed_at, reviewed_by)
  values (v_u, v_u::text || '/a.jpg', 'image/jpeg', 1000, 0, 'approved', now(), now(), 'fixture') returning id into a;
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at)
  values (v_u, v_u::text || '/b.jpg', 'image/jpeg', 1000, 1, 'pending_review', now()) returning id into b;
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at,
                                 reviewed_at, reviewed_by)
  values (v_u, v_u::text || '/c.jpg', 'image/jpeg', 1000, 2, 'approved', now(), now(), 'fixture') returning id into c;
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at,
                                 reviewed_at, reviewed_by, review_reason)
  values (v_u, v_u::text || '/r.jpg', 'image/jpeg', 1000, 3, 'rejected', now(), now(), 'fixture', 'x')
  returning id into v_rej;
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at)
  values (v_u, v_u::text || '/g.jpg', 'image/jpeg', 1000, 4, 'removed', now()) returning id into v_gone;
  insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at,
                                 reviewed_at, reviewed_by)
  values (v_v, v_v::text || '/o.jpg', 'image/jpeg', 1000, 0, 'approved', now(), now(), 'fixture') returning id into v_other;
  select id into v_unconf from app.claim_media_replacement(v_u, b, v_u::text || '/u.jpg', 'image/jpeg', 1000);

  -- ================================================================ A. a full permutation, swaps included
  perform pg_temp.chk('A1 POSITIVE CONTROL: the caller''s live photos are reordered (c, a, b)',
    app.reorder_media(v_u, array[c, a, b]));
  perform pg_temp.chk('A2 positions follow the order; c is the MAIN photo (position 0)',
    (select position from app.profile_media where id = c) = 0
    and (select position from app.profile_media where id = a) = 1
    and (select position from app.profile_media where id = b) = 2);
  -- The call runs on its own first: in one expression PostgreSQL evaluates the sub-select before the function.
  perform pg_temp.chk('A3 a straight swap of two places is accepted (b first, then c, a)',
    app.reorder_media(v_u, array[b, c, a]));
  perform pg_temp.chk('A4 ...and b is now the main photo', (select position from app.profile_media where id = b) = 0);

  -- ================================================================ B. refusals, and nothing moves
  begin perform app.reorder_media(v_u, array[c, a]); v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B1 a partial list is refused', v_err = 'order_invalid', coalesce(v_err, 'allowed'));
  begin perform app.reorder_media(v_u, array[a, a, c]); v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B2 a duplicate is refused', v_err = 'order_invalid', coalesce(v_err, 'allowed'));
  begin perform app.reorder_media(v_u, array[a, b, v_other]); v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B3 another person''s photo is refused', v_err = 'order_invalid', coalesce(v_err, 'allowed'));
  begin perform app.reorder_media(v_u, array[a, b, c, v_rej]); v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B4 a NOT-APPROVED photo holds no place', v_err = 'order_invalid', coalesce(v_err, 'allowed'));
  begin perform app.reorder_media(v_u, array[a, b, c, v_gone]); v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B5 a removed photo holds no place', v_err = 'order_invalid', coalesce(v_err, 'allowed'));
  begin perform app.reorder_media(v_u, array[a, b, c, v_unconf]); v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B6 an unconfirmed replacement holds no place', v_err = 'order_invalid', coalesce(v_err, 'allowed'));
  perform pg_temp.chk('B7 ...and after every refusal nothing moved (b, c, a)',
    (select position from app.profile_media where id = b) = 0
    and (select position from app.profile_media where id = c) = 1
    and (select position from app.profile_media where id = a) = 2);
  begin perform app.reorder_media(v_v, array[a, b, c]); v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B8 nobody can order someone else''s photos', v_err = 'order_invalid', coalesce(v_err, 'allowed'));

  -- ================================================================ C. order is never approval
  perform pg_temp.chk('C1 states are untouched by ordering',
    (select state::text from app.profile_media where id = b) = 'pending_review'
    and (select state::text from app.profile_media where id = a) = 'approved');
  perform pg_temp.chk('C2 another person is served APPROVED photos only, in the new order (c then a; b is waiting)',
    (select array_agg(s.id order by s.slot) from app.servable_media(v_v, v_u) s) = array[c, a]);
  perform pg_temp.chk('C3 the owner sees all three live photos in order, the waiting one first',
    (select array_agg(s.id order by s.slot) from app.servable_media(v_u, v_u) s) = array[b, c, a]);

  -- ================================================================ D. the place rule still holds immediately
  begin
    insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at)
    values (v_u, v_u::text || '/dup.jpg', 'image/jpeg', 1000, 0, 'pending_review', now());
    v_err := null;
  exception when others then v_err := sqlstate; end;
  perform pg_temp.chk('D1 a second live photo in an occupied place is refused at once (23P01)', v_err = '23P01',
    coalesce(v_err, 'inserted'));
  begin
    insert into app.profile_media (user_id, storage_path, content_type, byte_size, position, state, uploaded_at)
    values (v_u, v_u::text || '/free.jpg', 'image/jpeg', 1000, 5, 'pending_review', now());
    v_err := null;
  exception when others then v_err := sqlstate; end;
  perform pg_temp.chk('D2 POSITIVE CONTROL: a free place is accepted', v_err is null, coalesce(v_err, ''));
  perform pg_temp.chk('D3 the constraint is DEFERRABLE INITIALLY IMMEDIATE',
    exists (select 1 from pg_constraint where conname = 'profile_media_user_position_excl'
             and condeferrable and not condeferred));

  -- ================================================================ E. not client surface
  perform pg_temp.chk('E1 no client role may execute reorder_media',
    not has_function_privilege('authenticated', 'app.reorder_media(uuid, uuid[])', 'execute')
    and not has_function_privilege('anon', 'app.reorder_media(uuid, uuid[])', 'execute'));
end $$;

select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by ok desc, name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '610_photo_order: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '610_photo_order FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: photos are reordered in one go, never approved by it, and only approved photos reach anyone else';
end $$;

rollback;
