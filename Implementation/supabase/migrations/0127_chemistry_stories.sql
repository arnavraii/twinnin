-- 0127_chemistry_stories.sql — Chemistry Stories (TWINNIN_CHEMISTRY_STORIES_README, owner, 2026-12-04).
--
--   1. The 12 profile questions: ENGLISH approved by the product owner; French stays a draft (fr-CA ledger only).
--   2. Prompt answers: a REVISION so a stale editor cannot overwrite a newer save (`set_profile_prompts_checked`).
--   3. SECRET SPARK — one optional PRIVATE, non-explicit photo per person, never part of the public story:
--        * its own table and its own PRIVATE bucket (`secret-spark`), never `profile_media` and never `servable_media`;
--        * the same human review as every photo (pending_review -> approved / rejected; nothing automated approves);
--        * per-connection GRANTS, off by default, made only by the owner, only for an APPROVED image, only to a
--          connection whose chat is unlocked; revocable; a replacement image starts with NO grants;
--        * every read is authorised HERE (`secret_spark_access`): the viewer's identity, an active connection with an
--          open persistent conversation (chat unlocked by mutual Keep Talking), both interactive, neither restricted
--          from messaging, no block either way, an active grant for THIS viewer and THIS image version, approved.
--          A widget, a path, a flag or an id grants nothing.
--   4. Photo review: one queue for public photos AND Secret Sparks (`media_review_queue_all` / `media_review_decide_any`),
--      the 0123 functions left as they are.
--   5. Privacy registers, storage cleanup and deletion planning extended to the new bucket.

begin;

-- ================================================================ 1. the approved English questions
update app.profile_prompt_questions set status = 'approved'
 where code in ('ideal_sunday', 'ask_me_about', 'beat_you_at', 'green_flag', 'small_joy', 'best_trip', 'learning_now',
                'go_to_order', 'harmless_take', 'first_date', 'rewatch', 'weekend_plan');
comment on column app.profile_prompt_questions.status is
  'ENGLISH wording status. `approved` = the product owner approved the English text (12/12 on 2026-12-04). It says
   NOTHING about the French: `text_fr` is a draft until the fr-CA ledger records a named reviewer.';

-- ================================================================ 2. prompt answers: no stale overwrite
create or replace function app.prompt_revision(p_user_id uuid)
returns text
language sql stable security definer set search_path = app, pg_temp
as $$
  select coalesce(to_char(max(updated_at), 'YYYYMMDDHH24MISSUS') || ':' || count(*)::text, 'empty')
    from app.profile_prompt_answers where user_id = p_user_id;
$$;
revoke all on function app.prompt_revision(uuid) from public, anon, authenticated;

create or replace function app.set_profile_prompts_checked(p_user_id uuid, p_answers jsonb, p_expected text)
returns integer
language plpgsql security definer set search_path = app, pg_temp
as $$
begin
  -- One editor at a time per person, and only from the revision it loaded: a second device's newer save is never
  -- silently overwritten (README §4 "stale concurrent edits").
  perform pg_advisory_xact_lock(hashtext('prompts:' || p_user_id::text));
  if p_expected is not null and p_expected <> app.prompt_revision(p_user_id) then
    raise exception 'stale_edit' using errcode = 'object_not_in_prerequisite_state';
  end if;
  return app.set_profile_prompts(p_user_id, p_answers);
end;
$$;
revoke all on function app.set_profile_prompts_checked(uuid, jsonb, text) from public, anon, authenticated;

-- ================================================================ 3. Secret Spark
create table app.secret_sparks (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null references app.users(id) on delete cascade,
  -- The key in the PRIVATE `secret-spark` bucket. Never a public URL, never returned to a client.
  storage_path  text not null unique,
  content_type  text not null check (content_type in ('image/jpeg', 'image/png', 'image/webp')),
  byte_size     integer not null check (byte_size > 0 and byte_size <= 8388608),
  state         app.media_state not null default 'pending_review',
  uploaded_at   timestamptz,
  reviewed_at   timestamptz,
  reviewed_by   text,
  review_reason text,
  -- Superseded by a replacement or removed by its owner: never served again, row kept for the record.
  retired_at    timestamptz,
  created_at    timestamptz not null default now(),
  constraint secret_sparks_reviewed_pairing check (
    (state = 'pending_review' and reviewed_at is null)
    or (state in ('approved', 'rejected') and reviewed_at is not null)
    or state = 'removed'),
  constraint secret_sparks_reason_only_on_reject check (review_reason is null or state = 'rejected')
);
-- At most ONE live Secret Spark per person (uploaded, not retired, waiting or approved).
create unique index secret_sparks_one_live on app.secret_sparks (user_id)
  where uploaded_at is not null and retired_at is null and state in ('pending_review', 'approved');

comment on table app.secret_sparks is
  'SECRET SPARK (owner, 2026-12-04): one optional PRIVATE, non-explicit photo per person. PERSONAL DATA. Bytes in
   the private `secret-spark` bucket. Never part of the public story, never served by servable_media or media-list,
   readable by another person ONLY through app.secret_spark_access.';

create table app.secret_spark_grants (
  spark_id    uuid not null references app.secret_sparks(id) on delete cascade,
  owner_id    uuid not null references app.users(id) on delete cascade,
  grantee_id  uuid not null references app.users(id) on delete cascade,
  granted_at  timestamptz not null default now(),
  revoked_at  timestamptz,
  primary key (spark_id, grantee_id),
  constraint secret_spark_grants_not_self check (owner_id <> grantee_id)
);
comment on table app.secret_spark_grants is
  'Per-connection permission to see ONE Secret Spark image version. Made only by the owner, revocable; a
   replacement image has no grants. Never inferred from a match, a game, a purchase or a subscription.';

alter table app.secret_sparks enable row level security;
alter table app.secret_spark_grants enable row level security;
revoke all on app.secret_sparks from anon, authenticated;
revoke all on app.secret_spark_grants from anon, authenticated;
create policy secret_sparks_owner_reads on app.secret_sparks for select using (user_id = app.current_user_id());
create policy secret_spark_grants_owner_reads on app.secret_spark_grants for select using (owner_id = app.current_user_id());

-- ---------------------------------------------------------------- is this connection's chat unlocked for both?
create or replace function app.chat_unlocked(p_user uuid, p_other uuid)
returns uuid
language plpgsql stable security definer set search_path = app, pg_temp
as $$
declare v_conn app.connections; v_scope app.conversation_scope; v_closed timestamptz;
begin
  select * into v_conn from app.connections
   where user_a = least(p_user, p_other) and user_b = greatest(p_user, p_other);
  if v_conn.id is null or v_conn.ended_at is not null then return null; end if;
  -- Chat is unlocked only by a PERSISTENT, open conversation (rule 16: mutual Keep Talking created it).
  select c.scope, c.closed_at into v_scope, v_closed from app.conversations c where c.id = v_conn.conversation_id;
  if v_scope is distinct from 'persistent' or v_closed is not null then return null; end if;
  if not app.is_interactive(p_user) or not app.is_interactive(p_other) then return null; end if;
  if app.restricted_for(p_user, 'connection.basic_messaging')
     or app.restricted_for(p_other, 'connection.basic_messaging') then return null; end if;
  if app.pair_blocked(p_user, p_other) then return null; end if;
  return v_conn.id;
end;
$$;
revoke all on function app.chat_unlocked(uuid, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- upload: claim, then confirm (swap in one txn)
create or replace function app.claim_secret_spark(p_user_id uuid, p_storage_path text, p_content_type text, p_byte_size integer)
returns uuid
language plpgsql security definer set search_path = app, pg_temp
as $$
declare v_id uuid;
begin
  -- An earlier claim whose bytes never arrived is abandoned (repeated taps start ONE upload).
  update app.secret_sparks set state = 'removed', retired_at = now()
   where user_id = p_user_id and uploaded_at is null and state = 'pending_review';
  insert into app.secret_sparks (user_id, storage_path, content_type, byte_size)
  values (p_user_id, p_storage_path, p_content_type, p_byte_size) returning id into v_id;
  return v_id;
end;
$$;
revoke all on function app.claim_secret_spark(uuid, text, text, integer) from public, anon, authenticated;

create or replace function app.confirm_secret_spark(p_user_id uuid, p_id uuid)
returns table (confirmed boolean, retired_path text)
language plpgsql security definer set search_path = app, pg_temp
as $$
declare v_new app.secret_sparks; v_old app.secret_sparks;
begin
  select * into v_new from app.secret_sparks
   where id = p_id and user_id = p_user_id and uploaded_at is null and state = 'pending_review' for update;
  if not found then return query select false, null::text; return; end if;

  -- The previous image (if any) is RETIRED and its grants REVOKED in the same transaction: a replacement inherits no
  -- approval and no grant (README §5.1).
  select * into v_old from app.secret_sparks
   where user_id = p_user_id and uploaded_at is not null and retired_at is null and id <> p_id for update;
  if found then
    update app.secret_spark_grants set revoked_at = now() where spark_id = v_old.id and revoked_at is null;
    update app.secret_sparks
       set retired_at = now(), state = case when state = 'rejected' then state else 'removed' end
     where id = v_old.id;
  end if;
  update app.secret_sparks set uploaded_at = now() where id = p_id;
  perform app.audit_write(p_event_type => 'secret_spark.uploaded', p_subject_type => 'user',
    p_subject_id => p_user_id::text, p_actor_type => 'user', p_actor_id => p_user_id,
    p_after => jsonb_build_object('spark_id', p_id, 'replaced', v_old.id));
  return query select true, case when v_old.id is not null and v_old.state <> 'rejected' then v_old.storage_path end;
end;
$$;
revoke all on function app.confirm_secret_spark(uuid, uuid) from public, anon, authenticated;

create or replace function app.remove_secret_spark(p_user_id uuid)
returns text
language plpgsql security definer set search_path = app, pg_temp
as $$
declare v_old app.secret_sparks;
begin
  select * into v_old from app.secret_sparks
   where user_id = p_user_id and uploaded_at is not null and retired_at is null for update;
  if not found then return null; end if;
  update app.secret_spark_grants set revoked_at = now() where spark_id = v_old.id and revoked_at is null;
  update app.secret_sparks
     set retired_at = now(), state = case when state = 'rejected' then state else 'removed' end
   where id = v_old.id;
  perform app.audit_write(p_event_type => 'secret_spark.removed', p_subject_type => 'user',
    p_subject_id => p_user_id::text, p_actor_type => 'user', p_actor_id => p_user_id,
    p_after => jsonb_build_object('spark_id', v_old.id));
  return case when v_old.state <> 'rejected' then v_old.storage_path end;
end;
$$;
revoke all on function app.remove_secret_spark(uuid) from public, anon, authenticated;

-- The owner's current Secret Spark (live or the latest rejected one not yet replaced) and who can see it.
create or replace function app.secret_spark_status(p_user_id uuid)
returns jsonb
language sql stable security definer set search_path = app, pg_temp
as $$
  with cur as (
    select s.* from app.secret_sparks s
     where s.user_id = p_user_id and s.uploaded_at is not null and s.retired_at is null
     order by s.created_at desc limit 1)
  select jsonb_build_object(
    'spark_id', (select id from cur),
    'state', (select state::text from cur),
    'grants', coalesce((
      select jsonb_agg(jsonb_build_object(
               'connection_id', app.chat_unlocked(p_user_id, g.grantee_id),
               'display_name', p.display_name,
               'granted_at', g.granted_at) order by g.granted_at)
        from app.secret_spark_grants g
        join cur on cur.id = g.spark_id
        left join app.profiles p on p.user_id = g.grantee_id
       where g.revoked_at is null), '[]'::jsonb));
$$;
revoke all on function app.secret_spark_status(uuid) from public, anon, authenticated;

create or replace function app.secret_spark_own_path(p_user_id uuid)
returns text
language sql stable security definer set search_path = app, pg_temp
as $$
  -- The OWNER may always see their own waiting or approved image (never another person's).
  select s.storage_path from app.secret_sparks s
   where s.user_id = p_user_id and s.uploaded_at is not null and s.retired_at is null
     and s.state in ('pending_review', 'approved');
$$;
revoke all on function app.secret_spark_own_path(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- grants
create or replace function app.grant_secret_spark(p_owner uuid, p_connection_id uuid)
returns boolean
language plpgsql security definer set search_path = app, pg_temp
as $$
declare v_conn app.connections; v_other uuid; v_spark app.secret_sparks;
begin
  select * into v_conn from app.connections where id = p_connection_id;
  if v_conn.id is null or (v_conn.user_a <> p_owner and v_conn.user_b <> p_owner) then
    raise exception 'not_shareable' using errcode = 'object_not_in_prerequisite_state';
  end if;
  v_other := case when v_conn.user_a = p_owner then v_conn.user_b else v_conn.user_a end;
  -- CHAT MUST BE UNLOCKED (mutual Keep Talking) and the pair still able to talk.
  if app.chat_unlocked(p_owner, v_other) is distinct from p_connection_id then
    raise exception 'not_shareable' using errcode = 'object_not_in_prerequisite_state';
  end if;
  -- ONLY AN APPROVED IMAGE can be shared.
  select * into v_spark from app.secret_sparks
   where user_id = p_owner and uploaded_at is not null and retired_at is null and state = 'approved';
  if not found then raise exception 'not_approved' using errcode = 'object_not_in_prerequisite_state'; end if;

  insert into app.secret_spark_grants (spark_id, owner_id, grantee_id)
  values (v_spark.id, p_owner, v_other)
  on conflict (spark_id, grantee_id) do update set revoked_at = null, granted_at = now();
  perform app.audit_write(p_event_type => 'secret_spark.granted', p_subject_type => 'user',
    p_subject_id => p_owner::text, p_actor_type => 'user', p_actor_id => p_owner,
    p_after => jsonb_build_object('spark_id', v_spark.id, 'connection_id', p_connection_id));
  return true;
end;
$$;
revoke all on function app.grant_secret_spark(uuid, uuid) from public, anon, authenticated;

create or replace function app.revoke_secret_spark(p_owner uuid, p_connection_id uuid)
returns boolean
language plpgsql security definer set search_path = app, pg_temp
as $$
declare v_conn app.connections; v_other uuid; v_n integer;
begin
  select * into v_conn from app.connections where id = p_connection_id;
  if v_conn.id is null or (v_conn.user_a <> p_owner and v_conn.user_b <> p_owner) then return false; end if;
  v_other := case when v_conn.user_a = p_owner then v_conn.user_b else v_conn.user_a end;
  -- Revocation is NEVER blocked: it works even after the chat closed (the owner withdraws what they gave).
  update app.secret_spark_grants set revoked_at = now()
   where owner_id = p_owner and grantee_id = v_other and revoked_at is null;
  get diagnostics v_n = row_count;
  perform app.audit_write(p_event_type => 'secret_spark.revoked', p_subject_type => 'user',
    p_subject_id => p_owner::text, p_actor_type => 'user', p_actor_id => p_owner,
    p_after => jsonb_build_object('connection_id', p_connection_id, 'revoked', v_n));
  return true;
end;
$$;
revoke all on function app.revoke_secret_spark(uuid, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- THE read check (every view, every time)
create or replace function app.secret_spark_access(p_viewer uuid, p_owner uuid)
returns text
language plpgsql stable security definer set search_path = app, pg_temp
as $$
declare v_spark app.secret_sparks;
begin
  if p_viewer is null or p_owner is null or p_viewer = p_owner then return null; end if;
  -- An unlocked, still-active chat between exactly these two people (connection, persistent conversation, both
  -- interactive, neither restricted from messaging, no block either way).
  if app.chat_unlocked(p_viewer, p_owner) is null then return null; end if;
  -- The owner's CURRENT image, APPROVED by a human. Waiting, rejected, removed or replaced images are never revealed.
  select * into v_spark from app.secret_sparks
   where user_id = p_owner and uploaded_at is not null and retired_at is null and state = 'approved';
  if not found then return null; end if;
  -- An ACTIVE grant for THIS viewer and THIS image version.
  if not exists (select 1 from app.secret_spark_grants g
                  where g.spark_id = v_spark.id and g.grantee_id = p_viewer and g.owner_id = p_owner
                    and g.revoked_at is null) then
    return null;
  end if;
  return v_spark.storage_path;
end;
$$;
revoke all on function app.secret_spark_access(uuid, uuid) from public, anon, authenticated;
comment on function app.secret_spark_access is
  'THE Secret Spark read authorisation, evaluated on EVERY view. Returns the storage key only when every condition
   holds; null otherwise (one indistinguishable answer). The key is signed by the endpoint for a short time and
   never returned to a client.';

-- Who has shared an image with me (so a chat can offer "View Secret Spark") — answered by the same check.
create or replace function app.secret_sparks_shared_with(p_viewer uuid)
returns table (connection_id uuid)
language sql stable security definer set search_path = app, pg_temp
as $$
  select app.chat_unlocked(p_viewer, g.owner_id)
    from app.secret_spark_grants g
   where g.grantee_id = p_viewer and g.revoked_at is null
     and app.secret_spark_access(p_viewer, g.owner_id) is not null;
$$;
revoke all on function app.secret_sparks_shared_with(uuid) from public, anon, authenticated;

-- Discover's locked teaser: only THAT an approved one exists — never anything about the image.
create or replace function app.has_secret_spark(p_owner uuid)
returns boolean
language sql stable security definer set search_path = app, pg_temp
as $$
  select exists (select 1 from app.secret_sparks s
                  where s.user_id = p_owner and s.uploaded_at is not null and s.retired_at is null
                    and s.state = 'approved');
$$;
revoke all on function app.has_secret_spark(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- a block or an ended connection revokes grants
create or replace function app.secret_spark_revoke_on_block() returns trigger
language plpgsql security definer set search_path = app, pg_temp
as $$
begin
  update app.secret_spark_grants set revoked_at = now()
   where revoked_at is null
     and ((owner_id = new.blocker_id and grantee_id = new.blocked_id)
       or (owner_id = new.blocked_id and grantee_id = new.blocker_id));
  return new;
end;
$$;
revoke all on function app.secret_spark_revoke_on_block() from public, anon, authenticated;
create trigger secret_spark_revoke_on_block after insert on app.user_blocks
  for each row execute function app.secret_spark_revoke_on_block();

create or replace function app.secret_spark_revoke_on_end() returns trigger
language plpgsql security definer set search_path = app, pg_temp
as $$
begin
  if new.ended_at is not null and old.ended_at is null then
    update app.secret_spark_grants set revoked_at = now()
     where revoked_at is null
       and ((owner_id = new.user_a and grantee_id = new.user_b) or (owner_id = new.user_b and grantee_id = new.user_a));
  end if;
  return new;
end;
$$;
revoke all on function app.secret_spark_revoke_on_end() from public, anon, authenticated;
create trigger secret_spark_revoke_on_end after update of ended_at on app.connections
  for each row execute function app.secret_spark_revoke_on_end();

-- ---------------------------------------------------------------- review (the same human rule as every photo)
create or replace function app.review_secret_spark(p_id uuid, p_approve boolean, p_reviewer text, p_reason text default null)
returns boolean
language plpgsql security definer set search_path = app, pg_temp
as $$
declare v_updated integer;
begin
  if p_reviewer is null or length(trim(p_reviewer)) = 0 then
    raise exception 'a review names its reviewer' using errcode = 'check_violation';
  end if;
  if not p_approve and (p_reason is null or length(trim(p_reason)) = 0) then
    raise exception 'a rejection states a reason' using errcode = 'check_violation';
  end if;
  update app.secret_sparks
     set state = case when p_approve then 'approved' else 'rejected' end::app.media_state,
         reviewed_at = now(), reviewed_by = p_reviewer,
         review_reason = case when p_approve then null else p_reason end
   where id = p_id and state = 'pending_review' and uploaded_at is not null and retired_at is null;
  get diagnostics v_updated = row_count;
  return v_updated = 1;
end;
$$;
revoke all on function app.review_secret_spark(uuid, boolean, text, text) from public, anon, authenticated;

-- One queue for public photos and Secret Sparks; each item says which (`kind`) and which bucket holds it.
create or replace function app.media_review_queue_all(p_operator uuid, p_limit integer default 50)
returns jsonb
language plpgsql volatile security definer set search_path = app, pg_temp
as $fn$
declare v jsonb; v_limit integer := least(greatest(coalesce(p_limit, 50), 1), 50);
begin
  perform app.require_operator_permission(p_operator, 'media.review');
  select coalesce(jsonb_agg(r order by (r ->> 'uploaded_at')), '[]'::jsonb) into v
    from (
      select * from (
        select jsonb_build_object('photo_id', m.id, 'kind', 'profile', 'bucket', 'profile-media',
                 'user_id', m.user_id, 'display_name', p.display_name, 'position', m.position,
                 'uploaded_at', m.uploaded_at, 'content_type', m.content_type, 'storage_path', m.storage_path) r
          from app.profile_media m left join app.profiles p on p.user_id = m.user_id
         where m.state = 'pending_review' and m.uploaded_at is not null
        union all
        select jsonb_build_object('photo_id', s.id, 'kind', 'secret_spark', 'bucket', 'secret-spark',
                 'user_id', s.user_id, 'display_name', p.display_name, 'position', null,
                 'uploaded_at', s.uploaded_at, 'content_type', s.content_type, 'storage_path', s.storage_path)
          from app.secret_sparks s left join app.profiles p on p.user_id = s.user_id
         where s.state = 'pending_review' and s.uploaded_at is not null and s.retired_at is null
      ) u order by (r ->> 'uploaded_at') limit v_limit) s;
  v := coalesce((select jsonb_agg(e || jsonb_build_object('waiting',
         (select count(*) from app.profile_media w where w.state = 'pending_review' and w.uploaded_at is not null)
         + (select count(*) from app.secret_sparks w where w.state = 'pending_review' and w.uploaded_at is not null
              and w.retired_at is null)))
         from jsonb_array_elements(v) e), '[]'::jsonb);
  perform app.audit_write(
    p_event_type => 'media.review_queue_viewed', p_subject_type => 'operator', p_subject_id => p_operator::text,
    p_actor_type => 'operator', p_actor_id => p_operator,
    p_after => jsonb_build_object('photo_ids', coalesce((select jsonb_agg(e -> 'photo_id')
                                                           from jsonb_array_elements(v) e), '[]'::jsonb)),
    p_reason => 'photo review queue opened (CR-066)');
  return v;
end;
$fn$;
revoke all on function app.media_review_queue_all(uuid, integer) from public, anon, authenticated;

create or replace function app.media_review_decide_any(p_operator uuid, p_photo uuid, p_approve boolean, p_reason text)
returns table (bucket text, rejected_path text)
language plpgsql volatile security definer set search_path = app, pg_temp
as $fn$
declare o app.operators; v_user uuid; v_path text; v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
begin
  if exists (select 1 from app.profile_media where id = p_photo) then
    return query select 'profile-media'::text, app.media_review_decide(p_operator, p_photo, p_approve, p_reason);
    return;
  end if;
  o := app.require_operator_permission(p_operator, 'media.review');
  if p_approve is null then raise exception 'decision_required' using errcode = 'invalid_parameter_value'; end if;
  if not p_approve and v_reason is null then raise exception 'reason_required' using errcode = 'invalid_parameter_value'; end if;
  if v_reason is not null and length(v_reason) > 300 then
    raise exception 'reason_required' using errcode = 'invalid_parameter_value';
  end if;
  select user_id, storage_path into v_user, v_path from app.secret_sparks where id = p_photo;
  if v_user is null then raise exception 'unknown photo' using errcode = 'no_data_found'; end if;
  if not app.review_secret_spark(p_photo, p_approve, 'operator:' || o.id::text, v_reason) then
    raise exception 'not_reviewable' using errcode = 'invalid_parameter_value';
  end if;
  perform app.audit_write(
    p_event_type => 'media.reviewed', p_subject_type => 'user', p_subject_id => v_user::text,
    p_actor_type => 'operator', p_actor_id => p_operator,
    p_after => jsonb_build_object('photo_id', p_photo, 'kind', 'secret_spark', 'approved', p_approve),
    p_reason => coalesce(v_reason, 'approved in photo review (CR-066)'));
  return query select 'secret-spark'::text, case when p_approve then null else v_path end;
end;
$fn$;
revoke all on function app.media_review_decide_any(uuid, uuid, boolean, text) from public, anon, authenticated;

insert into audit.sensitive_event_types (event_type, rationale) values
  ('secret_spark.granted', 'A person shared their private Secret Spark with one connection'),
  ('secret_spark.revoked', 'A person withdrew a Secret Spark share')
on conflict do nothing;

-- ================================================================ 5. privacy registers, cleanup, deletion planning
insert into privacy.table_inventory (table_name, personal, subject, data_category, purpose, on_user_delete, disposition)
values
  ('app.secret_sparks', true, 'user', 'profile_media',
   'one optional private, non-explicit photo and its review state (bytes in the secret-spark bucket)', 'cascade',
   'pending_policy'),
  ('app.secret_spark_grants', true, 'shared', 'profile_media',
   'which connection a person shared their Secret Spark with, and when it was withdrawn', 'cascade', 'pending_policy');

insert into privacy.export_rules (table_name, mode, own_filter, columns, reason) values
  ('app.secret_sparks', 'own_rows', 't.user_id = $1',
   array['content_type', 'byte_size', 'state', 'uploaded_at', 'reviewed_at', 'retired_at'],
   'their own Secret Spark records; no storage path, no reviewer'),
  ('app.secret_spark_grants', 'own_rows', 't.owner_id = $1', array['granted_at', 'revoked_at'],
   'shares THEY made — never the other person''s id');

insert into privacy.storage_inventory (bucket, personal, subject, data_category, purpose, deletion_dependency) values
  ('secret-spark', true, 'user', 'profile_media',
   'Secret Spark bytes; PRIVATE, signed per authorised view for 60 s, never public, never in notifications',
   'NOT reached by any database cascade: objects must be removed by the deletion lifecycle itself');

create or replace function privacy.enqueue_storage_cleanup(p_request uuid)
returns integer
language plpgsql security definer set search_path = privacy, app, audit, pg_temp
as $$
declare v_req privacy.deletion_requests; v_n integer;
begin
  select * into v_req from privacy.deletion_requests where id = p_request;
  if v_req.id is null or v_req.state in ('completed', 'cancelled') then
    raise exception 'deletion_request_not_open' using errcode = 'invalid_parameter_value';
  end if;
  insert into privacy.storage_cleanup_tasks (request_id, bucket, object_path)
  select p_request, 'profile-media', m.storage_path from app.profile_media m where m.user_id = v_req.user_id
  union all
  -- 0127: Secret Spark objects too — every image this person ever uploaded there.
  select p_request, 'secret-spark', s.storage_path from app.secret_sparks s where s.user_id = v_req.user_id
  on conflict (request_id, bucket, object_path) do nothing;
  get diagnostics v_n = row_count;
  perform app.audit_write('privacy.storage_cleanup_enqueued', 'user', v_req.user_id::text, 'service', null,
                          null, jsonb_build_object('request_id', p_request, 'new_tasks', v_n), null);
  return v_n;
end $$;

create or replace function privacy.storage_outstanding(p_request uuid, p_user uuid)
returns table (outstanding bigint, failed bigint)
language sql stable security definer set search_path = privacy, app, pg_temp
as $$
  select count(*) filter (where t.state is distinct from 'removed'),
         count(*) filter (where t.state = 'failed')
    from (select 'profile-media'::text as bucket, m.storage_path from app.profile_media m where m.user_id = p_user
          union all
          select 'secret-spark', s.storage_path from app.secret_sparks s where s.user_id = p_user) o
    left join privacy.storage_cleanup_tasks t
      on t.request_id = p_request and t.bucket = o.bucket and t.object_path = o.storage_path
$$;

commit;
