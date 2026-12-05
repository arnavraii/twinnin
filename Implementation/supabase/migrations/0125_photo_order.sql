-- 0125_photo_order.sql — REORDER and MAIN PHOTO for My Photos (owner, 2026-12-04).
--
-- The owner asked My Photos to offer Reorder and "choose your main photo". Neither existed: a photo's `position` was
-- set once, at upload. This adds ONE domain function that sets the order of the caller's own live photos. The main
-- photo is simply position 0 — no new column, no new concept.
--
-- WHAT IT DOES NOT CHANGE (the moderation rules stand):
--   * Order is not approval. Moving a photo changes nothing about its review state, and another person is still served
--     APPROVED photos only (`app.servable_media`, unchanged), in this order. So a WAITING photo placed first is the main
--     photo for its owner now, and for everybody else only once a reviewer approves it; until then others see the first
--     APPROVED photo. The client says exactly that.
--   * Only LIVE photos (waiting or approved, uploaded) can be ordered. A not-approved photo holds no place.
--
-- WHY THE POSITION RULE BECOMES A DEFERRABLE CONSTRAINT. "One photo per place" was a partial UNIQUE INDEX, which
-- PostgreSQL checks row by row: swapping two photos collides half-way through, even inside one statement. The same rule
-- as an EXCLUDE constraint (btree, `=`) with the same predicate is identical in what it allows, and can be DEFERRED to
-- the end of the reordering transaction. It stays IMMEDIATE everywhere else, so every other writer behaves as before
-- (a violation is SQLSTATE 23P01 instead of 23505; the one endpoint that classified it is updated alongside).

begin;

alter table app.profile_media
  add constraint profile_media_user_position_excl
  exclude using btree (user_id with =, position with =)
  where (state in ('pending_review', 'approved') and (replaces is null or uploaded_at is not null))
  deferrable initially immediate;

-- The index it replaces enforces exactly the same rule; keeping both would make the deferral useless.
drop index if exists app.profile_media_user_position;

create or replace function app.reorder_media(
  p_user_id uuid,
  p_order   uuid[]
)
returns boolean
language plpgsql
security definer
set search_path = app, pg_temp
as $$
declare
  v_live uuid[];
begin
  -- The caller's live photos, locked so a concurrent upload or removal cannot interleave with the new order.
  select coalesce(array_agg(m.id order by m.id), '{}') into v_live
    from (select m.id from app.profile_media m
           where m.user_id = p_user_id and m.uploaded_at is not null and app.media_is_live(m)
           for update) m;

  -- THE ORDER MUST NAME EXACTLY THOSE PHOTOS, each once: never another person's, never a removed, rejected or
  -- unconfirmed one, never a partial list. Anything else is refused and nothing moves.
  if p_order is null
     or cardinality(p_order) <> cardinality(v_live)
     or (select count(distinct x) from unnest(p_order) x) <> cardinality(p_order)
     or (select coalesce(array_agg(x order by x), '{}') from unnest(p_order) x) <> v_live then
    raise exception 'order_invalid' using errcode = 'invalid_parameter_value';
  end if;

  set constraints app.profile_media_user_position_excl deferred;
  update app.profile_media m
     set position = (array_position(p_order, m.id) - 1)::smallint
   where m.id = any(p_order) and m.user_id = p_user_id;
  set constraints app.profile_media_user_position_excl immediate;
  return true;
end;
$$;

revoke all on function app.reorder_media(uuid, uuid[]) from public, anon, authenticated;

comment on function app.reorder_media is
  'Sets the order of the caller''s own LIVE photos (owner, 2026-12-04); position 0 is the main photo. Order is never
   approval: another person is still served approved photos only, in this order.';

commit;
