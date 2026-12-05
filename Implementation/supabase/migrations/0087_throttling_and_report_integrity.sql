-- 0087_throttling_and_report_integrity.sql — M11-F, CR-051 (approved 2026-11-18).
--
-- Three security findings from the M11-F automated tier, remediated together:
--
--   F1  REQUEST THROTTLING. Server-enforced, policy-driven, per person and bucket, fixed window.
--       `serve()` calls app.rate_limit_take() after eligibility and restriction (a THIRD gate,
--       never inside either — rules 63 and 82). Protected paths are never limited; that list
--       lives in `_shared/ratelimit.ts` with a coverage test, and nothing here decides it.
--   F2  REPORT DEDUPLICATION. The same reporter, about the same person, for the same reason and
--       the same context, while an earlier report is still OPEN, is MERGED — never discarded: a
--       repeat count, and any narrative kept as an additional statement. A new reason, a new
--       context or an already-reviewed report makes a NEW report.
--   F3  REPORT CONTEXT. A report needs an interaction the reporter actually had with that person.
--       Without one there is ONE refusal, identical for a stranger and for an id that does not
--       exist — so the endpoint is no longer an account-existence oracle.
--
-- app.report_user is re-created from 0044's text with those two changes; its RETURN SHAPE IS
-- UNCHANGED, so a merged report and a new one acknowledge identically.

begin;

-- ======================================================================== F1 — throttling
create table policy.rate_limits (
  bucket          text primary key check (bucket ~ '^[a-z][a-z_]*$'),
  window_seconds  integer not null check (window_seconds between 1 and 86400),
  max_requests    integer not null check (max_requests between 1 and 100000),
  -- Rule 45: every refusal can name the policy version that produced it (stored per counter).
  version         integer not null default 1,
  review_due      date    not null,
  note            text
);

comment on table policy.rate_limits is
  'CR-051 (F1). Per-person request ceilings by bucket. PROVISIONAL, review-due dated — sized for
   ordinary use with headroom, not measured yet; revisit with beta telemetry. No personal data.
   Retention: permanent policy configuration. Which endpoint draws on which bucket is the
   classification in _shared/ratelimit.ts; protected safety paths draw on none.';

-- Internal at any grant level (rule 73); RLS on with no policy, as for every table (010).
alter table policy.rate_limits enable row level security;
revoke all on policy.rate_limits from public, anon, authenticated;

create or replace function policy.rate_limits_version()
returns trigger
language plpgsql
as $fn$
begin
  new.version := old.version + 1;
  return new;
end;
$fn$;

create trigger rate_limits_version before update on policy.rate_limits
  for each row execute function policy.rate_limits_version();

insert into policy.rate_limits (bucket, window_seconds, max_requests, review_due, note) values
  ('general',               60,   600, date '2027-05-18', 'every limited endpoint; abusive request patterns'),
  ('chat_send_minute',      60,    30, date '2027-05-18', 'messages sent'),
  ('chat_send_day',      86400,  2000, date '2027-05-18', 'messages sent'),
  ('discovery_feed_minute', 60,    20, date '2027-05-18', 'feed pages; scraping'),
  ('discovery_decide_minute', 60,  60, date '2027-05-18', 'likes and passes'),
  ('discovery_decide_day', 86400, 1000, date '2027-05-18', 'likes and passes'),
  ('game_invite_hour',    3600,    30, date '2027-05-18', 'game invitations sent'),
  ('call_start_hour',     3600,    20, date '2027-05-18', 'calls started'),
  ('date_write_minute',     60,    30, date '2027-05-18', 'plans, options, votes'),
  ('venue_search_minute',   60,    20, date '2027-05-18', 'venue search (provider quota)'),
  ('profile_write_minute',  60,    20, date '2027-05-18', 'profile, interests, preferences, location'),
  ('media_write_minute',    60,    20, date '2027-05-18', 'photo slots and confirmations');

create table app.rate_counters (
  user_id         uuid        not null references app.users(id) on delete cascade,
  bucket          text        not null references policy.rate_limits(bucket),
  window_start    timestamptz not null,
  hits            integer     not null default 0,
  refused         integer     not null default 0,
  policy_version  integer     not null,
  primary key (user_id, bucket, window_start)
);

comment on table app.rate_counters is
  'PERSONAL DATA (an opaque per-person count). CR-051 (F1). Purpose: abuse throttling. Holds no
   content, no target, no endpoint and no IP — only how many requests a person made in one window
   of one bucket. Retention class: operational — a row is removed once its window has ended
   (pruned by app.rate_limit_take on later requests), and with the account (cascade).';

alter table app.rate_counters enable row level security;
revoke all on app.rate_counters from public, anon, authenticated;

-- Takes one request from each named bucket (comma-separated: the server passes text, never an
-- array it would have to type). Refuses if ANY bucket is over its maximum. An unknown bucket is
-- a build defect and raises — it never silently means "unlimited".
create or replace function app.rate_limit_take(p_user uuid, p_buckets text)
returns table (allowed boolean, bucket text, retry_after integer)
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
-- The OUT column `bucket` shares a name with the counter's column; inside this body a bare
-- `bucket` always means the column.
#variable_conflict use_column
declare
  v_names   text[] := string_to_array(p_buckets, ',');
  r         policy.rate_limits;
  v_start   timestamptz;
  v_hits    integer;
  v_blocked text;
  v_retry   integer := 0;
begin
  if p_user is null or v_names is null or cardinality(v_names) = 0 then
    raise exception 'rate_limit_take needs a user and at least one bucket'
      using errcode = 'invalid_parameter_value';
  end if;
  if exists (select 1 from unnest(v_names) n
              where n not in (select l.bucket from policy.rate_limits l)) then
    raise exception 'unknown rate bucket' using errcode = 'invalid_parameter_value';
  end if;

  -- Retention: ended windows go, bounded so one request never pays for a backlog.
  delete from app.rate_counters c
   where c.ctid in (
     select x.ctid from app.rate_counters x
       join policy.rate_limits l on l.bucket = x.bucket
      where x.window_start + make_interval(secs => l.window_seconds) <= now()
      limit 200);

  for r in select * from policy.rate_limits l where l.bucket = any (v_names) order by l.bucket loop
    v_start := to_timestamp(floor(extract(epoch from now()) / r.window_seconds) * r.window_seconds);
    insert into app.rate_counters as c (user_id, bucket, window_start, hits, policy_version)
    values (p_user, r.bucket, v_start, 1, r.version)
    on conflict (user_id, bucket, window_start)
      do update set hits = c.hits + 1, policy_version = excluded.policy_version
    returning c.hits into v_hits;

    if v_hits > r.max_requests then
      update app.rate_counters c set refused = c.refused + 1
       where c.user_id = p_user and c.bucket = r.bucket and c.window_start = v_start;
      v_blocked := coalesce(v_blocked, r.bucket);
      v_retry := greatest(v_retry, ceil(extract(epoch from
                   (v_start + make_interval(secs => r.window_seconds) - now())))::integer);
    end if;
  end loop;

  return query select v_blocked is null, v_blocked, v_retry;
end;
$fn$;

revoke all on function app.rate_limit_take(uuid, text) from public, anon, authenticated;

comment on function app.rate_limit_take is
  'CR-051 (F1). One request against each named bucket; allowed only if every bucket is within
   its policy maximum. Called by serve() for limited endpoints only — protected safety paths are
   never passed here (classification and coverage test in _shared/ratelimit.ts).';

-- ======================================================================== F2 — merged reports
alter table app.user_reports
  add column repeat_count     integer not null default 1 check (repeat_count >= 1),
  add column last_repeated_at timestamptz;

comment on column app.user_reports.repeat_count is
  'CR-051 (F2). How many submissions this report stands for: the same reporter, subject, reason
   and context while it was open. Merged, never discarded — each submission is also audited.';

create table app.user_report_additions (
  id          uuid primary key default gen_random_uuid(),
  report_id   uuid not null references app.user_reports(id) on delete cascade,
  narrative   text not null check (char_length(narrative) between 1 and 2000),
  created_at  timestamptz not null default now()
);

create index user_report_additions_report_idx on app.user_report_additions (report_id, created_at);

comment on table app.user_report_additions is
  'PERSONAL DATA — as sensitive as app.user_reports.narrative. CR-051 (F2). A further account of
   the same incident, given while the report was open; kept, never discarded. Purpose and
   retention class: those of the report it belongs to (safety; periods are policy data, rule 52).
   Never logged, never in the audit ledger, never returned to the subject (rule 50).';

alter table app.user_report_additions enable row level security;
revoke all on app.user_report_additions from public, anon, authenticated;

-- ======================================================================== F3 — report context
-- An interaction the reporter actually had with this person. A supplied conversation or session
-- must contain BOTH; otherwise any recorded relationship counts, including historical ones —
-- an ended connection, an archived or temporary conversation, a past game or invitation, a
-- match, or the reporter's OWN discovery decision about them (never the subject's about the
-- reporter: that is not something the reporter saw).
create or replace function app.report_context_exists(
  p_reporter        uuid,
  p_subject         uuid,
  p_conversation_id uuid default null,
  p_session_id      uuid default null
)
returns boolean
language sql
stable
security definer
set search_path = app, pg_temp
as $fn$
  select case
    when p_conversation_id is not null or p_session_id is not null then
      (p_conversation_id is null or (
         exists (select 1 from app.conversation_participants
                  where conversation_id = p_conversation_id and user_id = p_reporter)
         and exists (select 1 from app.conversation_participants
                      where conversation_id = p_conversation_id and user_id = p_subject)))
      and
      (p_session_id is null or exists (
         select 1 from app.game_sessions s
          where s.id = p_session_id
            and s.user_lo = least(p_reporter, p_subject)
            and s.user_hi = greatest(p_reporter, p_subject)))
    else
      exists (select 1 from app.connections c
               where (c.user_a = p_reporter and c.user_b = p_subject)
                  or (c.user_a = p_subject and c.user_b = p_reporter))
      or exists (select 1 from app.conversation_participants me
                   join app.conversation_participants them
                     on them.conversation_id = me.conversation_id and them.user_id = p_subject
                  where me.user_id = p_reporter)
      or exists (select 1 from app.game_sessions s
                  where s.user_lo = least(p_reporter, p_subject)
                    and s.user_hi = greatest(p_reporter, p_subject))
      or exists (select 1 from app.game_invitations i
                  where (i.inviter_id = p_reporter and i.invitee_id = p_subject)
                     or (i.inviter_id = p_subject and i.invitee_id = p_reporter))
      or exists (select 1 from app.matches m
                  where m.user_lo = least(p_reporter, p_subject)
                    and m.user_hi = greatest(p_reporter, p_subject))
      or exists (select 1 from app.discovery_decisions d
                  where d.actor_id = p_reporter and d.subject_id = p_subject)
  end;
$fn$;

revoke all on function app.report_context_exists(uuid, uuid, uuid, uuid)
  from public, anon, authenticated;

-- 0044's app.report_user, re-created with the F3 context gate and the F2 merge. Everything else —
-- the self check, the separate also-block decision, the narrative never reaching the ledger — is
-- 0044's text.
create or replace function app.report_user(
  p_actor           uuid,
  p_subject         uuid,
  p_reason          app.report_reason,
  p_narrative       text    default null,
  p_conversation_id uuid    default null,
  p_session_id      uuid    default null,
  p_also_block      boolean default false
)
returns table (report_id uuid, blocked boolean)
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_report_id uuid;
  v_blocked   boolean := false;
  v_narrative text := nullif(btrim(coalesce(p_narrative, '')), '');
  v_merged    boolean := false;
begin
  if p_actor = p_subject then
    raise exception 'a user may not report themselves' using errcode = 'check_violation';
  end if;

  -- CR-051 (F3). ONE refusal for "no interaction" — a stranger and an id that does not exist
  -- arrive here identically, because neither can have a context. The old 'no such user' branch
  -- (an existence oracle) is gone: an id with a context is necessarily a user.
  if not app.report_context_exists(p_actor, p_subject, p_conversation_id, p_session_id) then
    raise exception 'report_context_required' using errcode = 'insufficient_privilege';
  end if;

  -- CR-051 (F2). Serialise one reporter's reports about one person, so two identical
  -- submissions in flight cannot both become new reports.
  perform pg_advisory_xact_lock(hashtextextended(p_actor::text || ':' || p_subject::text, 51));

  select r.id into v_report_id
    from app.user_reports r
   where r.reporter_id = p_actor
     and r.subject_id = p_subject
     and r.reason = p_reason
     and r.conversation_id is not distinct from p_conversation_id
     and r.session_id is not distinct from p_session_id
     and r.reviewed_at is null
   order by r.created_at
   limit 1
   for update;

  if v_report_id is not null then
    -- Merged: counted, and anything new that was said is kept beside the original.
    update app.user_reports
       set repeat_count = repeat_count + 1, last_repeated_at = now()
     where id = v_report_id;
    if v_narrative is not null then
      insert into app.user_report_additions (report_id, narrative) values (v_report_id, v_narrative);
    end if;
    v_merged := true;
  else
    insert into app.user_reports (
        reporter_id, subject_id, reason, narrative, conversation_id, session_id)
    values (
        p_actor, p_subject, p_reason, v_narrative, p_conversation_id, p_session_id)
    returning id into v_report_id;
  end if;

  -- Reporting and blocking are SEPARATE decisions, offered together because a person who
  -- needs one usually wants the other. The report is never silently a block, and the
  -- block is never silently a report.
  if p_also_block then
    perform app.block_user(p_actor, p_subject);
    v_blocked := true;
  end if;

  -- The audit row records THAT a report was made and under which reason key — every
  -- submission, merged or not. It does not carry the narrative: the ledger is durable and
  -- append-only, and a free-text account of an incident does not belong in a record that can
  -- never be corrected (rule 44, rule 50).
  perform app.audit_write(
    p_event_type   => 'safety.report_submitted',
    p_subject_type => 'user',
    p_subject_id   => p_subject::text,
    p_actor_type   => 'user',
    p_actor_id     => p_actor,
    p_after        => jsonb_build_object(
                        'report_id', v_report_id,
                        'reason', p_reason::text,
                        'also_blocked', v_blocked,
                        'merged', v_merged));

  return query select v_report_id, v_blocked;
end;
$fn$;

revoke all on function app.report_user(uuid, uuid, app.report_reason, text, uuid, uuid, boolean)
  from public, anon, authenticated;

comment on function app.report_user is
  'Records a report and optionally blocks, in one transaction. NEVER paywalled. CR-051: needs an
   interaction context (one refusal, no existence oracle); a repeat while open is merged, never
   discarded. The narrative is stored once and reaches no log and no audit row.';

-- What a moderator sees beside the report: how many submissions it stands for, and every
-- additional statement. READ IS AUDITED, like the narrative it sits beside (0076).
create or replace function app.moderation_report_additions(p_operator uuid, p_report_id uuid)
returns table (repeat_count integer, last_repeated_at timestamptz, additions jsonb)
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare o app.operators;
begin
  o := app.require_operator_permission(p_operator, 'reports.read');
  if not exists (select 1 from app.user_reports where id = p_report_id) then
    raise exception 'unknown report' using errcode = 'no_data_found';
  end if;
  perform app.audit_write(
    p_event_type   => 'moderation.report_viewed',
    p_subject_type => 'user_report',
    p_subject_id   => p_report_id::text,
    p_actor_type   => 'operator',
    p_actor_id     => o.id,
    p_after        => jsonb_build_object('part', 'additional_statements'));
  return query
  select r.repeat_count, r.last_repeated_at,
         coalesce((select jsonb_agg(jsonb_build_object('narrative', a.narrative, 'at', a.created_at)
                                    order by a.created_at)
                     from app.user_report_additions a where a.report_id = r.id), '[]'::jsonb)
    from app.user_reports r
   where r.id = p_report_id;
end;
$fn$;

revoke all on function app.moderation_report_additions(uuid, uuid) from public, anon, authenticated;

commit;
