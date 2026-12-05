-- 0133 — CR-075 correction: a new photo takes the LOWEST FREE position, so a removed photo can always be replaced.
--
-- `app.claim_media_slot` (0035, restated in 0124) placed a new photo at `max(position) + 1`. Positions run 0-5
-- (`profile_media_position_range`). Remove any photo but the last from a full profile and the next claim lands on
-- position 6, which the range check refuses — reported to the person as `media_limit_reached` although they hold five
-- photos. Found by `tests/hosted/profile_minimums_e2e.py` on DEV the day CR-075 made six photos REQUIRED: "remove,
-- then add a replacement" (CR-075 point 7) is exactly the path that failed.
--
-- Now the claim takes the lowest position no live photo holds. Everything else is unchanged: the six-photo cap, what
-- "live" means (an unconfirmed replacement holds no place), and the unique (user, position) index over live photos.
-- Forward-only (rule 53).
begin;

create or replace function app.claim_media_slot(
  p_user_id      uuid,
  p_storage_path text,
  p_content_type text,
  p_byte_size    integer
)
returns table (id uuid, slot smallint)
language plpgsql
security definer
set search_path = app, pg_temp
as $$
declare
  v_next smallint;
  v_live integer;
begin
  -- As 0124: an unconfirmed REPLACEMENT is not counted; it does not hold a place until it is swapped in.
  select count(*) into v_live
    from app.profile_media m
   where m.user_id = p_user_id and app.media_is_live(m);

  if v_live >= 6 then
    raise exception 'a profile may hold six photos'
      using errcode = 'check_violation';
  end if;

  -- The LOWEST free position (0133), never max + 1: a gap left by a removed photo is filled first.
  select min(p)::smallint into v_next
    from generate_series(0, 5) p
   where not exists (select 1 from app.profile_media m
                      where m.user_id = p_user_id and app.media_is_live(m) and m.position = p);

  return query
  insert into app.profile_media
      (user_id, storage_path, content_type, byte_size, position)
  values (p_user_id, p_storage_path, p_content_type, p_byte_size, v_next)
  returning app.profile_media.id, app.profile_media.position;
end;
$$;

revoke all on function app.claim_media_slot(uuid, text, text, integer) from public, anon, authenticated;

commit;
