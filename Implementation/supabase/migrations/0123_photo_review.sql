-- 0123 — CR-066 (approved by the product owner 2026-11-28): PHOTO REVIEW in the admin portal.
--
-- Until now a profile photo stayed `pending_review` until a test script or the reviewer-secret endpoint
-- (`media-review`) decided it: there was no place for a person to LOOK at a photo and decide. This adds that place,
-- for the `owner` role only, exactly as CR-062 did for the user directory.
--
--   * `media.review` — held by owner only; a trigger refuses it to any other role.
--   * `app.media_review_queue` — the photos waiting for review whose bytes have arrived, oldest first, at most 50.
--     Opening the queue is AUDITED (rule 44) with the photo ids shown, never their content. The storage path is
--     returned to the SERVER (the endpoint signs a short-lived read link from it and strips it); it is never shown.
--   * `app.media_review_decide` — approve or reject ONE photo through the existing `app.review_media` (so the same
--     rules hold: only `pending_review` media whose upload completed, the reviewer is named, a rejection states a
--     reason). The reviewer is recorded as `operator:<id>`; the decision is AUDITED in the same transaction.
--     Approval remains the ONLY route to another user seeing a photo.
--
-- NEVER returned: the date of birth, messages, location, anything beyond what deciding a photo needs (the person's
-- display name and the photo's slot and upload time).
begin;

-- ---------------------------------------------------------------- 1. permission: owner only
insert into policy.operator_permissions (role, permission) values ('owner', 'media.review')
on conflict do nothing;

create or replace function policy.media_review_permission_designation() returns trigger
language plpgsql as $$
begin
  if new.permission = 'media.review' and new.role::text <> 'owner' then
    raise exception '% may only be granted to owner (CR-066)', new.permission using errcode = 'insufficient_privilege';
  end if;
  return new;
end $$;
revoke all on function policy.media_review_permission_designation() from public, anon, authenticated;
create trigger operator_permissions_media_review before insert or update on policy.operator_permissions
  for each row execute function policy.media_review_permission_designation();

-- ---------------------------------------------------------------- 2. the queue (audited)
create or replace function app.media_review_queue(p_operator uuid, p_limit integer default 50)
returns jsonb
language plpgsql volatile security definer set search_path = app, pg_temp
as $fn$
declare v jsonb; v_limit integer := least(greatest(coalesce(p_limit, 50), 1), 50);
begin
  perform app.require_operator_permission(p_operator, 'media.review');

  select coalesce(jsonb_agg(r order by (r ->> 'uploaded_at')), '[]'::jsonb) into v
    from (
      select jsonb_build_object(
               'photo_id', m.id, 'user_id', m.user_id, 'display_name', p.display_name,
               'position', m.position, 'uploaded_at', m.uploaded_at, 'content_type', m.content_type,
               'storage_path', m.storage_path,
               'waiting', (select count(*) from app.profile_media w
                            where w.state = 'pending_review' and w.uploaded_at is not null)) r
        from app.profile_media m
        left join app.profiles p on p.user_id = m.user_id
       where m.state = 'pending_review' and m.uploaded_at is not null
       order by m.uploaded_at
       limit v_limit) s;

  -- WHICH photos were shown, never their content or their owner's name.
  perform app.audit_write(
    p_event_type => 'media.review_queue_viewed', p_subject_type => 'operator', p_subject_id => p_operator::text,
    p_actor_type => 'operator', p_actor_id => p_operator,
    p_after => jsonb_build_object('photo_ids', coalesce((select jsonb_agg(e -> 'photo_id')
                                                           from jsonb_array_elements(v) e), '[]'::jsonb)),
    -- A sensitive operator event carries a reason (0002); opening the review queue IS the reason.
    p_reason => 'photo review queue opened (CR-066)');
  return v;
end;
$fn$;
revoke all on function app.media_review_queue(uuid, integer) from public, anon, authenticated;

-- ---------------------------------------------------------------- 3. the decision (audited, same transaction)
-- Returns the storage path of a REJECTED photo so the endpoint can delete the object (a rejected photo is not kept);
-- null for an approval.
create or replace function app.media_review_decide(p_operator uuid, p_photo uuid, p_approve boolean, p_reason text)
returns text
language plpgsql volatile security definer set search_path = app, pg_temp
as $fn$
declare o app.operators; v_user uuid; v_path text; v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
begin
  o := app.require_operator_permission(p_operator, 'media.review');
  if p_approve is null then
    raise exception 'decision_required' using errcode = 'invalid_parameter_value';
  end if;
  if not p_approve and v_reason is null then
    raise exception 'reason_required' using errcode = 'invalid_parameter_value';
  end if;
  if v_reason is not null and length(v_reason) > 300 then
    raise exception 'reason_required' using errcode = 'invalid_parameter_value';
  end if;
  select user_id, storage_path into v_user, v_path from app.profile_media where id = p_photo;
  if v_user is null then raise exception 'unknown photo' using errcode = 'no_data_found'; end if;

  -- THE SAME DECISION AS `media-review`: only pending media whose bytes arrived; the reviewer named.
  if not app.review_media(p_photo, p_approve, 'operator:' || o.id::text, v_reason) then
    raise exception 'not_reviewable' using errcode = 'invalid_parameter_value';
  end if;

  perform app.audit_write(
    p_event_type => 'media.reviewed', p_subject_type => 'user', p_subject_id => v_user::text,
    p_actor_type => 'operator', p_actor_id => p_operator,
    p_after => jsonb_build_object('photo_id', p_photo, 'approved', p_approve),
    -- An approval needs no typed reason; the ledger still records why the operator acted.
    p_reason => coalesce(v_reason, 'approved in photo review (CR-066)'));
  return case when p_approve then null else v_path end;
end;
$fn$;
revoke all on function app.media_review_decide(uuid, uuid, boolean, text) from public, anon, authenticated;

insert into audit.sensitive_event_types (event_type, rationale) values
  ('media.review_queue_viewed', 'An operator looked at photos waiting for review (CR-066)'),
  ('media.reviewed',            'An operator approved or rejected a person''s photo (CR-066)')
on conflict do nothing;

commit;
