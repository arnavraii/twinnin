-- 0131 — CR-075 (product owner's approved decision, 2026-12-05): MANDATORY PROFILE COMPLETION.
--
-- "Every user must provide a minimum of 6 public photos and 3 answered profile questions." Before this, a profile
-- reached Discover with ONE approved photo (0036/0124) and answers were optional (0126).
--
--   * `policy.profile_requirements` — the two minimums as VERSIONED, APPEND-ONLY policy data, never compiled in.
--     Seeded at 6 public photos and 3 answers. The caps are structural (six photo slots, three answers), so a minimum
--     can never exceed them.
--   * `app.profile_completeness` — the ONE definition of "complete" that `app.discovery_feed` (0037, subject side) and
--     Game Now's pairing (0110, both people) already call. Its shape is unchanged (a returns-table change needs a drop,
--     rule 53); only `is_complete` now also needs the minimums. So every Discover and Game Now path is enforced on the
--     server by this one change, and a profile that drops below the minimums leaves Discover until it is restored.
--     COUNTED FOR DISCOVER: APPROVED photos only — a photo waiting for review never makes a profile discoverable.
--   * `app.profile_requirements_status` — the person's own progress: photos counted for ONBOARDING (approved + live
--     waiting; never rejected, removed, or an unconfirmed replacement), photos counted for DISCOVER (approved), valid
--     answers (active questions only), the minimums and the policy version that set them (rule 45).
--
-- A Secret Spark lives in `app.secret_sparks`, not `app.profile_media`, so it can never count toward the six.
-- Forward-only; nothing is dropped.
begin;

-- ================================================================ 1. the minimums, as policy data
create table policy.profile_requirements (
  version           integer primary key check (version >= 1),
  min_public_photos smallint not null check (min_public_photos between 1 and 6),
  min_answers       smallint not null check (min_answers between 0 and 3),
  approver          text not null check (btrim(approver) <> ''),
  reason            text not null check (btrim(reason) <> ''),
  decided_at        timestamptz not null default now()
);
comment on table policy.profile_requirements is
  'CR-075. The minimum public photos and answered profile questions a profile needs to finish onboarding and to
   appear in Discover. Append-only; the highest version is current.';
alter table policy.profile_requirements enable row level security;
revoke all on policy.profile_requirements from public, anon, authenticated;

create or replace function policy.profile_requirements_append_only() returns trigger
language plpgsql as $$
begin
  raise exception 'policy.profile_requirements is append-only (CR-075)' using errcode = 'insufficient_privilege';
end $$;
revoke all on function policy.profile_requirements_append_only() from public, anon, authenticated;
create trigger profile_requirements_append_only before update or delete on policy.profile_requirements
  for each row execute function policy.profile_requirements_append_only();

insert into policy.profile_requirements (version, min_public_photos, min_answers, approver, reason) values
  (1, 6, 3, 'product owner', 'CR-075, 2026-12-05: every user provides 6 public photos and 3 answered questions.');

create or replace function app.profile_requirements_current()
returns table (version integer, min_public_photos smallint, min_answers smallint)
language sql stable security definer set search_path = policy, pg_temp
as $$
  select r.version, r.min_public_photos, r.min_answers
    from policy.profile_requirements r order by r.version desc limit 1
$$;
revoke all on function app.profile_requirements_current() from public, anon, authenticated;

-- ================================================================ 1b. finishing onboarding, recorded by the server
-- Onboarding is finished ONCE, by `app.complete_onboarding`, which refuses unless the minimums are met (approved +
-- waiting photos count here; Discover still needs them approved). After that, dropping below the minimums never sends
-- the person back through onboarding: their profile simply leaves Discover until it is restored (CR-075 points 7, 9).
alter table app.profiles add column onboarding_completed_at timestamptz;
comment on column app.profiles.onboarding_completed_at is
  'CR-075. When the server recorded that this person finished onboarding with the minimums met. Never set by a client.';

-- EXISTING profiles already went through onboarding under the old rule (a profile, three interests and a photo).
-- They are marked finished so they are DIRECTED to Edit Your Story rather than sent back through onboarding
-- (CR-075 point 8); until they meet the minimums they are out of Discover like anyone else.
update app.profiles p set onboarding_completed_at = now()
 where (select count(*) from app.profile_interests i where i.user_id = p.user_id) >= 3
   and exists (select 1 from app.profile_media m where m.user_id = p.user_id and app.media_is_live(m));

-- ================================================================ 2. the person's progress
create or replace function app.profile_requirements_status(p_user_id uuid)
returns table (
  photos_counted    integer,   -- approved + live waiting: what ONBOARDING counts
  photos_approved   integer,   -- approved only: what DISCOVER counts
  answers           integer,   -- valid answers to ACTIVE questions
  min_public_photos integer,
  min_answers       integer,
  onboarding_met    boolean,
  discover_met      boolean,
  policy_version    integer,
  onboarding_completed boolean  -- the server's record that this person finished onboarding (below)
)
language sql stable security definer set search_path = app, pg_temp
as $$
  with req as (select * from app.profile_requirements_current()),
       c as (
         select
           (select count(*)::integer from app.profile_media m
             where m.user_id = p_user_id and m.retired_at is null and app.media_is_live(m)) as counted,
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
  'CR-075. The person''s own progress toward the minimums. Onboarding counts approved AND waiting photos; Discover
   counts APPROVED photos only. Rejected, removed and unconfirmed-replacement photos never count; a Secret Spark is a
   different table and never counts.';
revoke all on function app.profile_requirements_status(uuid) from public, anon, authenticated;

create or replace function app.complete_onboarding(p_user_id uuid)
returns timestamptz
language plpgsql security definer set search_path = app, pg_temp
as $$
declare v_at timestamptz;
begin
  select onboarding_completed_at into v_at from app.profiles where user_id = p_user_id for update;
  if not found then
    raise exception 'profile_incomplete' using errcode = 'check_violation';
  end if;
  if v_at is not null then
    return v_at;                       -- idempotent: finished once, stays finished
  end if;
  if (select count(*) from app.profile_interests i where i.user_id = p_user_id) < 3
     or not (select s.onboarding_met from app.profile_requirements_status(p_user_id) s) then
    raise exception 'profile_incomplete' using errcode = 'check_violation';
  end if;
  update app.profiles set onboarding_completed_at = now() where user_id = p_user_id
    returning onboarding_completed_at into v_at;
  return v_at;
end $$;
comment on function app.complete_onboarding is
  'CR-075. Records that the person finished onboarding — ONLY when a profile, three interests and the minimums
   (six public photos counting waiting ones, three answers) are met. Idempotent.';
revoke all on function app.complete_onboarding(uuid) from public, anon, authenticated;

-- ================================================================ 3. completeness: the Discover / Game Now condition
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
      where m.user_id = p_user_id and m.state = 'pending_review' and app.media_is_live(m)),
    exists (select 1 from app.profiles p where p.user_id = p_user_id)
      and (select count(*) from app.profile_interests i where i.user_id = p_user_id) >= 3
      -- CR-075: the policy minimums, APPROVED photos only (a waiting photo never makes a profile discoverable).
      and (select s.discover_met from app.profile_requirements_status(p_user_id) s);
$$;
revoke all on function app.profile_completeness(uuid) from public, anon, authenticated;

insert into privacy.table_inventory (table_name, personal, subject, data_category, purpose, disposition) values
  ('policy.profile_requirements', false, 'none', null,
   'the minimum public photos and profile answers a profile needs (CR-075)', 'not_applicable');

commit;
