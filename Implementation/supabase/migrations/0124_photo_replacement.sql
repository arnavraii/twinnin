-- 0124_photo_replacement.sql — non-blocking photo onboarding and REPLACE (owner, 2026-12-04).
--
-- The owner asked that a person can finish onboarding without waiting for a moderator, and can REPLACE a photo that
-- is waiting for review or was not approved. Moderation is unchanged: every photo arrives `pending_review`, only a
-- named human approves (`app.review_media`), and only `approved` media is served to anybody else.
--
-- WHAT A REPLACEMENT IS. A NEW photo row that names the row it replaces (`replaces`). Nothing is copied from the old
-- row — not its state, not its review, not its reviewer — so an unreviewed replacement can never inherit an earlier
-- approval. The new row is `pending_review` like any other upload.
--
-- WHY IT IS SAFE (no lost photo, no orphan, no accidental visibility):
--   * CLAIMING a replacement changes nothing the person or anybody else can see. The new row has no `uploaded_at`,
--     so it is served to nobody, counted nowhere and does not yet hold a position (the position index below ignores
--     an unconfirmed replacement). The original keeps its place.
--   * If the person cancels, or the upload fails, the original is untouched. The unconfirmed row is invisible; a
--     later replacement of the same photo abandons it (`removed`), and otherwise the retention job clears it like
--     any other upload that never arrived.
--   * The SWAP happens in ONE transaction, at confirmation (`app.complete_media_upload`): the original is locked,
--     re-checked, retired, and the new row confirmed into its place. If anything fails the whole swap rolls back
--     and the original stays exactly as it was.
--   * A retired original is `removed` (or, if it had been rejected, stays `rejected` and is marked retired). Neither
--     state is ever served again, so an old photo cannot reappear. Its row is KEPT for the record; its object is
--     deleted by the endpoint after the swap, best effort, exactly as `media-remove` does.
--   * Repeated taps: a second claim abandons the first unconfirmed one, the confirm locks the original, and a unique
--     index allows only ONE confirmed replacement of any photo.
--   * The swap is AUDITED in the same transaction (`media.replaced`: ids only, never a path or an image).
--
-- A REJECTED PHOTO STAYS VISIBLE TO ITS OWNER (as a state, with no image — the object was deleted at rejection) until
-- it is replaced or dismissed, so the person can see that it was not approved and replace it. `retired_at` records
-- when it stopped being shown to them.

begin;

alter table app.profile_media
  add column replaces   uuid references app.profile_media(id) on delete set null,
  add column retired_at timestamptz;

comment on column app.profile_media.replaces is
  'The photo this one replaces (owner, 2026-12-04). A reference only: NOTHING is inherited from it — this row is
   reviewed on its own, so an unreviewed replacement can never carry an earlier approval.';
comment on column app.profile_media.retired_at is
  'When this photo was superseded by a replacement, or (for a rejected photo) dismissed by its owner. A retired photo
   is never served to anybody, its owner included.';

-- An UNCONFIRMED replacement does not hold a position: the photo it replaces keeps its place until the swap.
drop index if exists app.profile_media_user_position;
create unique index profile_media_user_position
  on app.profile_media (user_id, position)
  where state in ('pending_review', 'approved') and (replaces is null or uploaded_at is not null);

-- At most ONE confirmed replacement of any photo, whatever the client sends twice.
create unique index profile_media_one_replacement
  on app.profile_media (replaces)
  where replaces is not null and uploaded_at is not null;

-- A photo is LIVE when it holds (or is about to hold) one of the six places. An unconfirmed replacement does not.
create or replace function app.media_is_live(m app.profile_media)
returns boolean
language sql
immutable
as $$
  select m.state in ('pending_review', 'approved') and (m.replaces is null or m.uploaded_at is not null);
$$;
revoke all on function app.media_is_live(app.profile_media) from public, anon, authenticated;

-- ---------------------------------------------------------------- claim (ordinary), restated for the live rule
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
  -- As 0035, except that an unconfirmed REPLACEMENT is not counted: it does not hold a place until it is swapped in.
  select count(*) into v_live
    from app.profile_media m
   where m.user_id = p_user_id and app.media_is_live(m);

  if v_live >= 6 then
    raise exception 'a profile may hold six photos'
      using errcode = 'check_violation';
  end if;

  select coalesce(max(m.position) + 1, 0) into v_next
    from app.profile_media m
   where m.user_id = p_user_id and app.media_is_live(m);

  return query
  insert into app.profile_media
      (user_id, storage_path, content_type, byte_size, position)
  values (p_user_id, p_storage_path, p_content_type, p_byte_size, v_next)
  returning app.profile_media.id, app.profile_media.position;
end;
$$;

revoke all on function app.claim_media_slot(uuid, text, text, integer) from public, anon, authenticated;

-- ---------------------------------------------------------------- claim a replacement
create or replace function app.claim_media_replacement(
  p_user_id      uuid,
  p_replaces     uuid,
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
  v_old  app.profile_media;
  v_pos  smallint;
  v_live integer;
begin
  -- The query is the ownership check as well as the lookup; a stranger's id and a nonexistent one look the same.
  select * into v_old from app.profile_media m
   where m.id = p_replaces and m.user_id = p_user_id
   for update;
  if not found then
    raise exception 'unknown photo' using errcode = 'no_data_found';
  end if;

  -- Only a photo WAITING for review (whose bytes arrived) or one NOT APPROVED (and not yet dismissed) is replaced.
  -- An approved photo is removed with media-remove, never swapped for an unreviewed one.
  if not (
       (v_old.state = 'pending_review' and v_old.uploaded_at is not null and app.media_is_live(v_old))
    or (v_old.state = 'rejected' and v_old.retired_at is null)
  ) then
    raise exception 'not_replaceable' using errcode = 'object_not_in_prerequisite_state';
  end if;

  -- REPEATED TAPS: an earlier replacement of this photo that never arrived is abandoned, so at most one is in flight.
  update app.profile_media m
     set state = 'removed', retired_at = now()
   where m.replaces = p_replaces and m.uploaded_at is null and m.state = 'pending_review';

  if v_old.state = 'pending_review' then
    -- The swap frees exactly this place, so the replacement takes it.
    v_pos := v_old.position;
  else
    -- A rejected photo holds no place: the replacement is an addition, within the six.
    select count(*) into v_live from app.profile_media m where m.user_id = p_user_id and app.media_is_live(m);
    if v_live >= 6 then
      raise exception 'a profile may hold six photos' using errcode = 'check_violation';
    end if;
    if exists (select 1 from app.profile_media m
                where m.user_id = p_user_id and app.media_is_live(m) and m.position = v_old.position) then
      select coalesce(max(m.position) + 1, 0) into v_pos
        from app.profile_media m where m.user_id = p_user_id and app.media_is_live(m);
    else
      v_pos := v_old.position;
    end if;
  end if;

  return query
  insert into app.profile_media
      (user_id, storage_path, content_type, byte_size, position, replaces)
  values (p_user_id, p_storage_path, p_content_type, p_byte_size, v_pos, p_replaces)
  returning app.profile_media.id, app.profile_media.position;
end;
$$;

revoke all on function app.claim_media_replacement(uuid, uuid, text, text, integer) from public, anon, authenticated;

comment on function app.claim_media_replacement is
  'Claims an upload that will REPLACE one of the caller''s own photos once it arrives (owner, 2026-12-04). Only a
   photo waiting for review or one not approved can be replaced. Nothing changes for the original until
   app.complete_media_upload swaps them in one transaction; nothing is inherited from it.';

-- ---------------------------------------------------------------- confirm (and swap)
create or replace function app.complete_media_upload(
  p_user_id uuid,
  p_id      uuid
)
returns table (confirmed boolean, retired_id uuid, retired_path text, retired_object_exists boolean)
language plpgsql
security definer
set search_path = app, pg_temp
as $$
declare
  v_new app.profile_media;
  v_old app.profile_media;
begin
  select * into v_new from app.profile_media m
   where m.id = p_id and m.user_id = p_user_id and m.state = 'pending_review' and m.uploaded_at is null
   for update;
  if not found then
    return query select false, null::uuid, null::text, null::boolean;
    return;
  end if;

  if v_new.replaces is null then
    update app.profile_media set uploaded_at = now() where id = p_id;
    return query select true, null::uuid, null::text, null::boolean;
    return;
  end if;

  -- THE SWAP. The original is locked and re-checked NOW: what was replaceable at claim time may have changed.
  select * into v_old from app.profile_media m where m.id = v_new.replaces for update;
  if v_old.retired_at is not null or v_old.state = 'removed' then
    -- The original was removed or already replaced meanwhile. Nothing is swapped; the new upload stays unconfirmed
    -- (served to nobody) and the endpoint deletes its object.
    raise exception 'replacement_stale' using errcode = 'object_not_in_prerequisite_state';
  end if;

  -- Retire the original FIRST, so its place is free for the replacement in the same transaction. A photo a reviewer
  -- approved after the claim is retired too: the person asked for it to be replaced, and the replacement does NOT
  -- inherit that approval.
  if v_old.state in ('pending_review', 'approved') then
    update app.profile_media set state = 'removed', retired_at = now() where id = v_old.id;
  else
    update app.profile_media set retired_at = now() where id = v_old.id; -- stays `rejected`: who decided is kept
  end if;

  update app.profile_media set uploaded_at = now() where id = p_id;

  perform app.audit_write(
    p_event_type => 'media.replaced', p_subject_type => 'user', p_subject_id => p_user_id::text,
    p_actor_type => 'user', p_actor_id => p_user_id,
    p_before => jsonb_build_object('photo_id', v_old.id, 'state', v_old.state),
    p_after  => jsonb_build_object('photo_id', p_id, 'state', 'pending_review'));

  -- A rejected original's object was deleted at rejection; a waiting (or approved) one is deleted by the endpoint.
  return query select true, v_old.id, v_old.storage_path, v_old.state <> 'rejected';
end;
$$;

revoke all on function app.complete_media_upload(uuid, uuid) from public, anon, authenticated;

comment on function app.complete_media_upload is
  'Marks the bytes as arrived — and, for a replacement, swaps it in for the original IN ONE TRANSACTION (owner,
   2026-12-04): the original is re-checked, retired (never served again, row kept) and the swap audited. Still
   `pending_review`: confirming is not approving.';

-- The 0035 entry point, kept for its callers: the same decision.
create or replace function app.confirm_media_upload(
  p_user_id uuid,
  p_id      uuid
)
returns boolean
language sql
security definer
set search_path = app, pg_temp
as $$
  select c.confirmed from app.complete_media_upload(p_user_id, p_id) c;
$$;

revoke all on function app.confirm_media_upload(uuid, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- remove: a rejected photo can be DISMISSED
create or replace function app.remove_media(
  p_user_id uuid,
  p_id      uuid
)
returns boolean
language plpgsql
security definer
set search_path = app, pg_temp
as $$
declare
  v_updated integer;
begin
  -- As 0035 for a live photo. A REJECTED photo is not "removed" (who decided matters, so it stays `rejected`); its
  -- owner dismissing it from their own list marks it retired.
  update app.profile_media
     set state = 'removed', retired_at = coalesce(retired_at, now())
   where id = p_id and user_id = p_user_id and state in ('pending_review', 'approved');
  get diagnostics v_updated = row_count;
  if v_updated = 0 then
    update app.profile_media
       set retired_at = now()
     where id = p_id and user_id = p_user_id and state = 'rejected' and retired_at is null;
    get diagnostics v_updated = row_count;
  end if;
  return v_updated = 1;
end;
$$;

revoke all on function app.remove_media(uuid, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- the owner's own not-approved photos
create or replace function app.own_rejected_media(p_user_id uuid)
returns table (id uuid, slot smallint)
language sql
stable
security definer
set search_path = app, pg_temp
as $$
  -- States only, NEVER a path: the object was deleted at rejection, and the reason is the reviewer's, not served.
  select m.id, m.position
    from app.profile_media m
   where m.user_id = p_user_id and m.state = 'rejected' and m.retired_at is null
   order by m.reviewed_at desc
   limit 6;
$$;

revoke all on function app.own_rejected_media(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- readiness counts, restated for the live rule
create or replace function app.profile_completeness(p_user_id uuid)
returns table (
  has_profile    boolean,
  interest_count integer,
  approved_media integer,
  pending_media  integer,
  is_complete    boolean
)
language sql
stable
security definer
set search_path = app, pg_temp
as $$
  select
    exists (select 1 from app.profiles p where p.user_id = p_user_id),
    (select count(*)::integer from app.profile_interests i where i.user_id = p_user_id),
    (select count(*)::integer from app.profile_media m
      where m.user_id = p_user_id and m.state = 'approved'),
    -- As 0035, except that an unconfirmed REPLACEMENT is not a second waiting photo.
    (select count(*)::integer from app.profile_media m
      where m.user_id = p_user_id and m.state = 'pending_review' and app.media_is_live(m)),
    exists (select 1 from app.profiles p where p.user_id = p_user_id)
      and (select count(*) from app.profile_interests i where i.user_id = p_user_id) >= 3
      -- ONE APPROVED PHOTO, unchanged: a pending photo never makes a profile discoverable.
      and (select count(*) from app.profile_media m
            where m.user_id = p_user_id and m.state = 'approved') >= 1;
$$;

revoke all on function app.profile_completeness(uuid) from public, anon, authenticated;

commit;
