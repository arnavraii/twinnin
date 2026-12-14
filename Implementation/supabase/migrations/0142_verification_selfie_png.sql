-- 0142 — CR-086: the reference SELFIE may be image/png. The device re-encodes the camera's JPEG to strip ALL of its
-- metadata (EXIF: device, time, orientation tags) before upload; Flutter re-encodes only to PNG. The video part is
-- unchanged. Forward-only (rule 53): 0141's function is replaced here.
begin;

create or replace function app.verification_claim_part(p_user uuid, p_attempt uuid, p_part text, p_content_type text)
returns text
language plpgsql volatile security definer set search_path = app, pg_temp
as $$
declare v_path text;
begin
  if not ((p_part = 'selfie' and p_content_type in ('image/jpeg', 'image/png'))
          or (p_part = 'video' and p_content_type in ('video/mp4', 'image/jpeg'))) then
    raise exception 'content_type_invalid' using errcode = 'TWV09';
  end if;
  v_path := p_user::text || '/' || gen_random_uuid()::text
            || case p_content_type when 'video/mp4' then '.mp4' when 'image/png' then '.png' else '.jpg' end;
  if p_part = 'selfie' then
    update app.photo_verification_attempts set selfie_path = v_path
     where id = p_attempt and user_id = p_user and state = 'issued' and expires_at > now() and selfie_path is null;
  else
    update app.photo_verification_attempts set capture_path = v_path, capture_content_type = p_content_type
     where id = p_attempt and user_id = p_user and state = 'issued' and expires_at > now() and capture_path is null;
  end if;
  if not found then raise exception 'attempt_not_open' using errcode = 'TWV10'; end if;
  return v_path;
end $$;
revoke all on function app.verification_claim_part(uuid, uuid, text, text) from public, anon, authenticated;

do $$
begin
  if to_regclass('storage.buckets') is not null then
    update storage.buckets set allowed_mime_types = array['video/mp4', 'image/jpeg', 'image/png']
     where id in ('verification-captures', 'training-captures');
  end if;
end $$;

commit;
