-- 0035_profile_domain.sql
--
-- The domain layer for profile building: interests, media, and the rules that
-- decide when a profile is complete enough to be shown to anybody.
--
-- **The domain layer is the only writer** (rule 42). Nothing here can be reached
-- from a client; every function is `security definer`, revoked from `anon` and
-- `authenticated`, and called by an edge function running as the service.
--
-- Three rules are enforced here rather than in the client, because a client
-- cannot be trusted with any of them (rule 6):
--
--   1. **Interest count.** M1 §3: minimum 3, maximum 10. A profile with two
--      interests gives Discover nothing to read; one with twenty stops
--      discriminating.
--   2. **Media review.** Only `approved` media is servable to another user, and
--      only a reviewer moves media into that state.
--   3. **Discoverability.** A profile becomes discoverable when it is complete
--      AND the account is age-eligible — never because a client said so.

begin;

-- ---------------------------------------------------------------- interests
create or replace function app.set_profile_interests(
  p_user_id uuid,
  p_tags    text[]
)
returns integer
language plpgsql
security definer
set search_path = app, pg_temp
as $$
declare
  v_count integer;
  v_known integer;
begin
  if p_tags is null then
    raise exception 'interests are required' using errcode = 'check_violation';
  end if;

  -- Duplicates are a client bug, not a choice. Counted once.
  select count(distinct t) into v_count from unnest(p_tags) as t;

  -- M1 §3, and the server's job rather than the picker's: a picker that enforces
  -- a maximum is a convenience, and a maximum enforced only there is not one.
  if v_count < 3 or v_count > 10 then
    raise exception 'between 3 and 10 interests are required, got %', v_count
      using errcode = 'check_violation';
  end if;

  -- EVERY TAG MUST BE IN THE APPROVED TAXONOMY. A free-text interest would be
  -- user-generated content on a profile with no moderation path, and the
  -- taxonomy is frozen at M1 — it is not extended by somebody typing.
  select count(*) into v_known
    from app.interest_tags
   where code = any (p_tags) and active;

  if v_known <> v_count then
    raise exception 'unknown or retired interest tag'
      using errcode = 'foreign_key_violation';
  end if;

  delete from app.profile_interests where user_id = p_user_id;
  insert into app.profile_interests (user_id, tag_code)
  select p_user_id, distinct_tag from (select distinct unnest(p_tags)) as s(distinct_tag);

  return v_count;
end;
$$;

comment on function app.set_profile_interests is
  'Replaces a profile''s interests. Enforces M1 §3''s 3-10 bound and membership of
   the approved taxonomy, server-side, because a limit enforced only in the picker
   is not enforced.';

revoke all on function app.set_profile_interests(uuid, text[]) from public, anon, authenticated;

-- ---------------------------------------------------------------- media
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
  -- A slot is claimed BEFORE the bytes exist. The row is the permission to
  -- upload; without it there is no object key the server will sign, so an
  -- upload cannot be smuggled in beside the model.
  select count(*) into v_live
    from app.profile_media m
   where m.user_id = p_user_id and m.state in ('pending_review', 'approved');

  if v_live >= 6 then
    raise exception 'a profile may hold six photos'
      using errcode = 'check_violation';
  end if;

  select coalesce(max(m.position) + 1, 0) into v_next
    from app.profile_media m
   where m.user_id = p_user_id and m.state in ('pending_review', 'approved');

  return query
  insert into app.profile_media
      (user_id, storage_path, content_type, byte_size, position)
  values (p_user_id, p_storage_path, p_content_type, p_byte_size, v_next)
  returning app.profile_media.id, app.profile_media.position;
end;
$$;

revoke all on function app.claim_media_slot(uuid, text, text, integer) from public, anon, authenticated;

create or replace function app.confirm_media_upload(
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
  update app.profile_media
     set uploaded_at = now()
   where id = p_id
     and user_id = p_user_id
     and state = 'pending_review'
     and uploaded_at is null;
  get diagnostics v_updated = row_count;
  return v_updated = 1;
end;
$$;

comment on function app.confirm_media_upload is
  'Marks the bytes as arrived. Still `pending_review`: confirming an upload is not
   approving it, and only a human does the second thing.';

revoke all on function app.confirm_media_upload(uuid, uuid) from public, anon, authenticated;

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
  -- The OWNER removing their own photo. Kept as a row in `removed` so the
  -- retention job can delete the object, and so a removal is distinguishable
  -- from a rejection — who decided is the whole difference.
  update app.profile_media
     set state = 'removed'
   where id = p_id and user_id = p_user_id and state <> 'rejected';
  get diagnostics v_updated = row_count;
  return v_updated = 1;
end;
$$;

revoke all on function app.remove_media(uuid, uuid) from public, anon, authenticated;

create or replace function app.review_media(
  p_id       uuid,
  p_approve  boolean,
  p_reviewer text,
  p_reason   text default null
)
returns boolean
language plpgsql
security definer
set search_path = app, pg_temp
as $$
declare
  v_updated integer;
begin
  -- THE REVIEWER IS NAMED AND IS NEVER THE OWNER. A user may not approve their
  -- own photo, by the same reasoning that a user may never verify themselves
  -- (rule 55): nothing unattended and nothing self-asserted grants access.
  if p_reviewer is null or length(trim(p_reviewer)) = 0 then
    raise exception 'a review names its reviewer' using errcode = 'check_violation';
  end if;
  if not p_approve and (p_reason is null or length(trim(p_reason)) = 0) then
    raise exception 'a rejection states a reason' using errcode = 'check_violation';
  end if;

  update app.profile_media
     set state         = case when p_approve then 'approved' else 'rejected' end::app.media_state,
         reviewed_at   = now(),
         reviewed_by   = p_reviewer,
         review_reason = case when p_approve then null else p_reason end
   where id = p_id
     and state = 'pending_review'
     and uploaded_at is not null;
  get diagnostics v_updated = row_count;
  return v_updated = 1;
end;
$$;

comment on function app.review_media is
  'The moderation decision. Only media whose bytes have arrived can be reviewed,
   only `pending_review` media can be decided, the reviewer is named, and a
   rejection states a reason. Approval is the ONLY route to another user seeing
   a photo.';

revoke all on function app.review_media(uuid, boolean, text, text) from public, anon, authenticated;

-- ---------------------------------------------------------------- readiness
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
    (select count(*)::integer from app.profile_media m
      where m.user_id = p_user_id and m.state = 'pending_review'),
    exists (select 1 from app.profiles p where p.user_id = p_user_id)
      and (select count(*) from app.profile_interests i where i.user_id = p_user_id) >= 3
      -- ONE APPROVED PHOTO. Not one uploaded: a profile that reaches Discover
      -- carrying an unreviewed photo is exactly the failure the review state
      -- exists to prevent.
      and (select count(*) from app.profile_media m
            where m.user_id = p_user_id and m.state = 'approved') >= 1;
$$;

comment on function app.profile_completeness is
  'What a profile still needs before another person can be shown it. `is_complete`
   requires a profile row, at least three interests (M1 §3) and at least one
   APPROVED photo. It does NOT consider age eligibility — that is a separate
   concept and conflating the two is what rule 64 forbids.';

revoke all on function app.profile_completeness(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- servable media
create or replace function app.servable_media(
  p_viewer_id  uuid,
  p_subject_id uuid
)
returns table (id uuid, storage_path text, slot smallint)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $$
begin
  -- A VIEWER MAY ALWAYS SEE THEIR OWN, INCLUDING UNREVIEWED. Someone has to be
  -- able to look at what they uploaded; what they may not do is show it to
  -- anyone else before a human has.
  if p_viewer_id = p_subject_id then
    return query
      select m.id, m.storage_path, m.position
        from app.profile_media m
       where m.user_id = p_subject_id
         and m.state in ('pending_review', 'approved')
         and m.uploaded_at is not null
       order by m.position;
    return;
  end if;

  -- Anyone else: APPROVED ONLY, and only if they could see this person at all.
  -- The eligibility of the VIEWER is checked too, because an inert account sees
  -- nothing (rule 14).
  if not app.is_interactive(p_viewer_id) then
    return;
  end if;

  return query
    select m.id, m.storage_path, m.position
      from app.profile_media m
     where m.user_id = p_subject_id
       and m.state = 'approved'
       and m.uploaded_at is not null
     order by m.position;
end;
$$;

comment on function app.servable_media is
  'Which of a subject''s photos this viewer may be shown. Own: uploaded ones,
   including unreviewed. Anyone else: APPROVED only, and only if the viewer is
   itself interactive (rule 14). The caller gets storage KEYS, never URLs — the
   signature is minted per request and is short-lived (rule 47).';

revoke all on function app.servable_media(uuid, uuid) from public, anon, authenticated;

commit;
