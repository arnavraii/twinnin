-- 0132 — CR-075 correction: a CLAIMED slot whose upload never happened is not a photo.
--
-- 0131 counted every live `pending_review` row toward onboarding. A row exists from the moment a slot is CLAIMED
-- (`app.claim_media_slot`), before any file is uploaded or confirmed — so an abandoned upload counted as a photo, and
-- six claims with no files could finish onboarding. Found on DEV the day 0131 was applied: three test accounts held
-- four claimed-but-never-uploaded slots each and were counted at six.
--
-- Now ONBOARDING counts a waiting photo only once its upload is confirmed (`uploaded_at`); Discover still counts
-- approved photos only (an approved photo was always uploaded). Forward-only (rule 53): 0131 is not edited.
begin;

create or replace function app.profile_requirements_status(p_user_id uuid)
returns table (
  photos_counted    integer,
  photos_approved   integer,
  answers           integer,
  min_public_photos integer,
  min_answers       integer,
  onboarding_met    boolean,
  discover_met      boolean,
  policy_version    integer,
  onboarding_completed boolean
)
language sql stable security definer set search_path = app, pg_temp
as $$
  with req as (select * from app.profile_requirements_current()),
       c as (
         select
           (select count(*)::integer from app.profile_media m
             where m.user_id = p_user_id and m.retired_at is null and app.media_is_live(m)
               and m.uploaded_at is not null) as counted,
           (select count(*)::integer from app.profile_media m
             where m.user_id = p_user_id and m.retired_at is null and m.state = 'approved') as approved,
           (select count(*)::integer from app.profile_prompt_answers a
              join app.profile_prompt_questions q on q.code = a.question_code and q.active
             where a.user_id = p_user_id and btrim(a.answer) <> '') as answers)
  select c.counted, c.approved, c.answers, req.min_public_photos, req.min_answers,
         c.counted >= req.min_public_photos and c.answers >= req.min_answers,
         c.approved >= req.min_public_photos and c.answers >= req.min_answers,
         req.version,
         exists (select 1 from app.profiles p where p.user_id = p_user_id and p.onboarding_completed_at is not null)
    from c, req;
$$;
comment on function app.profile_requirements_status is
  'CR-075 (0132). The person''s own progress toward the minimums. Onboarding counts approved photos and UPLOADED
   waiting ones (a claimed slot with no confirmed upload never counts); Discover counts APPROVED photos only. Rejected,
   removed and unconfirmed-replacement photos never count; a Secret Spark is a different table and never counts.';
revoke all on function app.profile_requirements_status(uuid) from public, anon, authenticated;

commit;
