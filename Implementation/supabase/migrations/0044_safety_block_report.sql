-- 0044 — M8-A. Block and report.
--
-- These ship WITH the connection surface and are NEVER paywalled (product owner, standing
-- instruction; M0 safety scope). There is no entitlement check anywhere in this file, and
-- there is no code path by which one could be added without being obvious.
--
-- What a block means here, stated so it cannot drift:
--
--   * it is ONE-DIRECTIONAL as a record and MUTUAL in effect. The blocker's row names the
--     blocker; the effect — invisibility, no match, no connection, no play — applies to
--     BOTH directions. A block that only hid the blocked person from the blocker would
--     leave the blocker visible to them, which is the opposite of what the control is for.
--   * it ENDS the live match and the live connection in the same transaction, and closes
--     the persistent conversation. A safety control that leaves the relationship intact
--     until a background job runs is not a safety control.
--   * **the blocked user is never told.** No notification, no state change they can
--     observe, no distinguishable error. They simply stop seeing the other person, the
--     same way they would if that person had deleted their account or become ineligible —
--     `pair_discoverable` already fails closed with one shape for every reason (TDD E2
--     disclosure parity), and a block is just one more reason.
--
-- A report narrative is the most sensitive free text in the product. Rule 50 names report
-- narratives explicitly: it is never logged, and it lives in a column that no client-facing
-- path reads.

begin;

-- ---------------------------------------------------------------- reasons
-- Reasons are an enum rather than free text so that triage, analytics and any future
-- jurisdictional reporting obligation read a stable key, never a rendered string
-- (the same discipline as prompt option keys, rule 35).
create type app.report_reason as enum (
  'harassment',
  'inappropriate_content',
  'fake_or_impersonation',
  'underage',
  'spam_or_scam',
  'off_platform_pressure',
  'safety_concern',
  'other'
);

comment on type app.report_reason is
  'Stable keys. The rendered label is a locale string in the client and is never stored,
   so a translation change can never alter what was reported (rule 35''s discipline).';

-- ---------------------------------------------------------------- blocks
create table app.user_blocks (
  blocker_id  uuid not null references app.users(id) on delete cascade,
  blocked_id  uuid not null references app.users(id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  constraint user_blocks_not_self check (blocker_id <> blocked_id)
);

create index user_blocks_blocked_idx on app.user_blocks (blocked_id);

comment on table app.user_blocks is
  'PERSONAL DATA. Purpose: user safety — suppressing all mutual visibility and interaction
   between two accounts. Retention class: retained for the life of the blocking account,
   because a block that expires is a safety control with a timer on it; removed when
   either account is deleted (on delete cascade). Never disclosed to the blocked user.';

-- ---------------------------------------------------------------- reports
create table app.user_reports (
  id            uuid primary key default gen_random_uuid(),
  reporter_id   uuid not null references app.users(id) on delete cascade,
  subject_id    uuid not null references app.users(id) on delete cascade,
  reason        app.report_reason not null,
  narrative     text,

  -- Where it happened, when the reporter was in a context. Opaque ids only: no message
  -- content, no answers, no prompt text (rule 50).
  conversation_id uuid references app.conversations(id) on delete set null,
  session_id      uuid references app.game_sessions(id) on delete set null,

  created_at    timestamptz not null default now(),
  reviewed_at   timestamptz,

  constraint user_reports_not_self check (reporter_id <> subject_id),
  constraint user_reports_narrative_len
    check (narrative is null or char_length(narrative) <= 2000)
);

create index user_reports_subject_idx on app.user_reports (subject_id, created_at desc);
create index user_reports_open_idx on app.user_reports (created_at)
  where reviewed_at is null;

comment on table app.user_reports is
  'PERSONAL DATA, and the narrative is the most sensitive free text in the product.
   Purpose: safety triage and any applicable reporting obligation. Retention class:
   safety — periods are policy data (policy.retention), never hardcoded here, and a null
   period means the job refuses to run rather than assume one (rule 52).
   Rule 50 names report narratives by hand: a narrative NEVER reaches an operational log.';

comment on column app.user_reports.narrative is
  'Free text written by the reporter. Never logged, never returned to the subject, never
   included in any client-facing response about the subject.';

-- Reviewer workflow is M10 operations. The column exists so a reviewed report can be
-- marked without a later destructive change; nothing writes it yet.
comment on column app.user_reports.reviewed_at is
  'Set by the safety review workflow (M10 Operations). Deliberately unwritten in M8-A —
   the column exists so that adding the workflow is not a schema change to a table holding
   personal data.';

-- ---------------------------------------------------------------- audit registry
insert into audit.sensitive_event_types (event_type, rationale) values
  ('safety.block_created',   'A user blocked another user'),
  ('safety.report_submitted','A user reported another user')
on conflict (event_type) do nothing;

-- ---------------------------------------------------------------- the pair predicate
create or replace function app.pair_blocked(p_a uuid, p_b uuid)
returns boolean
language sql
stable
security definer
set search_path = app, pg_temp
as $fn$
  select exists (
    select 1 from app.user_blocks b
     where (b.blocker_id = p_a and b.blocked_id = p_b)
        or (b.blocker_id = p_b and b.blocked_id = p_a)
  )
$fn$;

revoke all on function app.pair_blocked(uuid, uuid) from public, anon, authenticated;

comment on function app.pair_blocked is
  'True when EITHER has blocked the other. One-directional record, mutual effect: a block
   that only hid the blocked person from the blocker would leave the blocker visible to
   them.';

-- ---------------------------------------------------------------- discovery
-- 0019's body with one added clause. Copied mechanically rather than retyped, so the
-- fail-closed behaviour and the disclosure parity cannot drift (the discipline of 0041).
create or replace function app.pair_discoverable(
  p_a uuid,
  p_b uuid,
  p_at timestamptz default now()
)
returns boolean
language plpgsql
stable
security definer
set search_path = app, policy, pg_temp
as $fn$
declare
  a app.users;
  b app.users;
  ra policy.resolved;
  rb policy.resolved;
begin
  select * into a from app.users where id = p_a;
  select * into b from app.users where id = p_b;

  if a.id is null or b.id is null then
    return false;  -- fails closed
  end if;

  -- M8-A. A blocked pair is invisible to each other, and this returns the SAME false as
  -- every other reason. The blocked user learns nothing (TDD E2 disclosure parity).
  if app.pair_blocked(p_a, p_b) then
    return false;
  end if;

  -- Rule 63, both directions. An ineligible account is inert AND invisible.
  if a.age_eligibility_state <> 'eligible' or b.age_eligibility_state <> 'eligible' then
    return false;
  end if;

  if a.deleted_at is not null or b.deleted_at is not null then
    return false;
  end if;

  ra := policy.resolve(a.jurisdiction_code, p_at);
  rb := policy.resolve(b.jurisdiction_code, p_at);

  -- A jurisdiction whose release state does not permit discovery hides its users from
  -- everyone, including from each other. Release state is per-jurisdiction, not global
  -- (M0 7.2), and which states permit discovery is policy data, not a conditional here.
  if not exists (
        select 1 from policy.release_state_capabilities c
         where c.release_state = ra.release_state and c.discovery_permitted)
     or not exists (
        select 1 from policy.release_state_capabilities c
         where c.release_state = rb.release_state and c.discovery_permitted) then
    return false;
  end if;

  return true;
end;
$fn$;

revoke all on function app.pair_discoverable from public, anon, authenticated;

comment on function app.pair_discoverable is
  'M0 9.2 cross-border eligibility, plus the M8-A block check. Fails closed on an unknown
   user, a BLOCKED pair, an ineligible user on EITHER side, a deleted user, or a
   jurisdiction not open for discovery — all with the same false, so no reason is
   distinguishable from another. Deliberately separate from the content ceiling.';

-- ---------------------------------------------------------------- blocking
create or replace function app.block_user(
  p_actor   uuid,
  p_subject uuid
)
returns table (blocked boolean, connection_ended boolean, match_ended boolean)
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_lo         uuid;
  v_hi         uuid;
  v_conn       app.connections;
  v_conn_ended boolean := false;
  v_match      integer := 0;
begin
  if p_actor = p_subject then
    raise exception 'a user may not block themselves' using errcode = 'check_violation';
  end if;

  if not exists (select 1 from app.users where id = p_subject and deleted_at is null) then
    -- Same shape as a successful block. Whether an account exists is not something a
    -- caller may probe through the safety control (TDD E2 disclosure parity).
    return query select true, false, false;
    return;
  end if;

  insert into app.user_blocks (blocker_id, blocked_id)
  values (p_actor, p_subject)
  on conflict (blocker_id, blocked_id) do nothing;

  v_lo := least(p_actor, p_subject);
  v_hi := greatest(p_actor, p_subject);

  -- The live connection ends NOW, in this transaction, and its persistent conversation
  -- closes with it.
  select * into v_conn
    from app.connections
   where user_a = v_lo and user_b = v_hi and ended_at is null
     for update;

  if v_conn.id is not null then
    update app.connections
       set ended_at = now(), end_reason = 'blocked'
     where id = v_conn.id;

    update app.conversations
       set closed_at = now()
     where id = v_conn.conversation_id and closed_at is null;

    v_conn_ended := true;
  end if;

  -- The live match ends too. A match grants play; a block must not leave it granted.
  update app.matches
     set ended_at = now(), end_reason = 'blocked'
   where user_lo = v_lo and user_hi = v_hi and ended_at is null;
  get diagnostics v_match = row_count;

  -- Same transaction as the state change (rule 44). The subject id is an opaque uuid and
  -- no narrative, message or content of any kind is recorded here.
  perform app.audit_write(
    p_event_type   => 'safety.block_created',
    p_subject_type => 'user',
    p_subject_id   => p_subject::text,
    p_actor_type   => 'user',
    p_actor_id     => p_actor,
    p_after        => jsonb_build_object(
                        'connection_ended', v_conn_ended,
                        'match_ended', v_match > 0));

  return query select true, v_conn_ended, v_match > 0;
end;
$fn$;

revoke all on function app.block_user(uuid, uuid) from public, anon, authenticated;

comment on function app.block_user is
  'Blocks, ends the live connection and its conversation, and ends the live match, in ONE
   transaction. Idempotent. NEVER paywalled and never entitlement-checked. Returns the
   same shape whether or not the subject exists, so the control cannot be used to probe
   for accounts. The blocked user is not told.';

-- ---------------------------------------------------------------- reporting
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
begin
  if p_actor = p_subject then
    raise exception 'a user may not report themselves' using errcode = 'check_violation';
  end if;

  if not exists (select 1 from app.users where id = p_subject) then
    raise exception 'no such user' using errcode = 'no_data_found';
  end if;

  insert into app.user_reports (
      reporter_id, subject_id, reason, narrative, conversation_id, session_id)
  values (
      p_actor, p_subject, p_reason, nullif(btrim(coalesce(p_narrative, '')), ''),
      p_conversation_id, p_session_id)
  returning id into v_report_id;

  -- Reporting and blocking are SEPARATE decisions, offered together because a person who
  -- needs one usually wants the other. The report is never silently a block, and the
  -- block is never silently a report.
  if p_also_block then
    perform app.block_user(p_actor, p_subject);
    v_blocked := true;
  end if;

  -- The audit row records THAT a report was made and under which reason key. It does not
  -- carry the narrative: the ledger is durable and append-only, and a free-text account of
  -- an incident does not belong in a record that can never be corrected (rule 44, rule 50).
  perform app.audit_write(
    p_event_type   => 'safety.report_submitted',
    p_subject_type => 'user',
    p_subject_id   => p_subject::text,
    p_actor_type   => 'user',
    p_actor_id     => p_actor,
    p_after        => jsonb_build_object(
                        'report_id', v_report_id,
                        'reason', p_reason::text,
                        'also_blocked', v_blocked));

  return query select v_report_id, v_blocked;
end;
$fn$;

revoke all on function app.report_user(uuid, uuid, app.report_reason, text, uuid, uuid, boolean)
  from public, anon, authenticated;

comment on function app.report_user is
  'Records a report and optionally blocks, in one transaction. NEVER paywalled. The
   narrative is stored once, in app.user_reports, and reaches no log and no audit row.';

-- ---------------------------------------------------------------- connection guard
-- 0043's function with one added guard. A pair who blocked each other between completing
-- a session and deciding Keep Talking must not be connected by that decision.
create or replace function app.create_connection_for_pair(
  p_session_id uuid
)
returns uuid
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_session       app.game_sessions;
  v_connection    app.connections;
  v_conversation  uuid;
  v_connection_id uuid;
  v_level         app.intensity_level;
begin
  select * into v_session from app.game_sessions where id = p_session_id;
  if v_session.id is null then
    raise exception 'no such game session' using errcode = 'no_data_found';
  end if;

  -- M8-A. A block outranks a mutual decision, whichever came first. Returning null rather
  -- than raising keeps the caller's outcome shape intact: `record_keep_talking` still
  -- answers `mutual` or `closed` and still tells neither participant anything about the
  -- other's actions.
  if app.pair_blocked(v_session.user_lo, v_session.user_hi) then
    return null;
  end if;

  v_level := v_session.intensity_level;
  if v_level = 'spicy' then
    raise exception 'a spicy session cannot carry its level into a conversation'
      using errcode = 'restrict_violation';
  end if;

  select * into v_connection
    from app.connections
   where user_a = v_session.user_lo and user_b = v_session.user_hi
     for update;

  if v_connection.id is not null and v_connection.ended_at is null then
    return v_connection.id;     -- already connected; idempotent
  end if;

  insert into app.conversations (scope, origin_session_id, carried_level)
  values ('persistent', p_session_id, v_level)
  returning id into v_conversation;

  insert into app.conversation_participants (conversation_id, user_id)
  values (v_conversation, v_session.user_lo),
         (v_conversation, v_session.user_hi);

  if v_connection.id is null then
    insert into app.connections (user_a, user_b, conversation_id, origin_session_id)
    values (v_session.user_lo, v_session.user_hi, v_conversation, p_session_id)
    returning id into v_connection_id;
  else
    v_connection_id := v_connection.id;

    update app.conversations
       set closed_at = now()
     where id = v_connection.conversation_id and closed_at is null;

    update app.connections
       set ended_at = null,
           end_reason = null,
           conversation_id = v_conversation,
           origin_session_id = p_session_id,
           created_at = now()
     where id = v_connection_id;
  end if;

  perform app.audit_write(
    p_event_type   => 'connection.created',
    p_subject_type => 'connection',
    p_subject_id   => v_connection_id::text,
    p_actor_type   => 'service',
    p_after        => jsonb_build_object(
                        'conversation_id', v_conversation,
                        'origin_session_id', p_session_id));

  return v_connection_id;
end;
$fn$;

revoke all on function app.create_connection_for_pair(uuid)
  from public, anon, authenticated;

-- ---------------------------------------------------------------- the decision, again
-- 0043's body with one consequence of the guard above: when no connection is created,
-- the outcome is `closed`.
--
-- WHY. `mutual` is not merely "both said yes" — rule 75 binds the branded copy to it, and
-- "You're both Twinnin!" on a pair who cannot reach each other would be a lie told to
-- whichever of them is still looking at the screen. `closed` already covers four
-- realities on purpose (rule 78); a blocked pair is a fifth, and it is indistinguishable
-- from the others, which is exactly what a blocked user must not be able to tell apart.
create or replace function app.record_keep_talking(
  p_session_id uuid,
  p_user_id    uuid,
  p_keep       boolean
)
returns table (outcome text)
language plpgsql
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_session    app.game_sessions;
  v_other      uuid;
  v_existing   boolean;
  v_mutual     boolean;
  v_connection uuid;
begin
  select * into v_session from app.game_sessions s
   where s.id = p_session_id
     and (s.user_lo = p_user_id or s.user_hi = p_user_id);

  if v_session.id is null then
    raise exception 'no such game session' using errcode = 'no_data_found';
  end if;

  if v_session.status <> 'complete' then
    raise exception 'Keep Talking is decided after a session completes'
      using errcode = 'invalid_parameter_value';
  end if;

  v_other := case when v_session.user_lo = p_user_id
                  then v_session.user_hi else v_session.user_lo end;

  select k.keep into v_existing
    from app.keep_talking_decisions k
   where k.session_id = p_session_id and k.user_id = p_user_id;

  if v_existing is not null then
    if v_existing <> p_keep then
      raise exception 'a Keep Talking decision is final once recorded'
        using errcode = 'invalid_parameter_value';
    end if;
  else
    insert into app.keep_talking_decisions (session_id, user_id, keep)
    values (p_session_id, p_user_id, p_keep);
  end if;

  select coalesce(
           (select k.keep from app.keep_talking_decisions k
             where k.session_id = p_session_id and k.user_id = p_user_id), false)
         and
         coalesce(
           (select k.keep from app.keep_talking_decisions k
             where k.session_id = p_session_id and k.user_id = v_other), false)
    into v_mutual;

  if v_mutual then
    v_connection := app.create_connection_for_pair(p_session_id);
    if v_connection is null then
      -- Blocked. The decision stands as recorded — it is final (rule 78) and is not
      -- rewritten — but no connection exists, so no mutual outcome is reported.
      v_mutual := false;
    end if;
  end if;

  return query select case when v_mutual then 'mutual' else 'closed' end;
end;
$fn$;

revoke all on function app.record_keep_talking(uuid, uuid, boolean)
  from public, anon, authenticated;

comment on function app.record_keep_talking is
  'Returns `mutual` only on an AUTHORITATIVE both-said-yes THAT PRODUCED A CONNECTION, and
   `closed` for every other state — the other declined, both declined, the caller
   declined, the other has not decided, or the pair is blocked. Those five are one value
   on purpose: PL-30 is non-attributing, and a `pending` or a distinguishable `blocked`
   would make the private decision observable (rule 29).

   M8-A: a mutual outcome creates the connection and a NEW persistent conversation in the
   same transaction (rule 16). The RETURN SHAPE IS UNCHANGED — no connection id, no
   counterparty field, no timestamp.

   Rule 75 binds the copy to THIS result: "You''re both Twinnin!" may render only on
   `mutual`, and "You''ve been buzzed off." must NEVER render on `closed`.';

-- ---------------------------------------------------------------- RLS
-- Both tables are personal data and NEITHER is on the client-facing Data API (rule 73).
-- RLS is enabled with no policy and no grant: defence in depth under a schema that is not
-- published at all, which is the posture rule 74 insists be stated rather than assumed.
alter table app.user_blocks  enable row level security;
alter table app.user_reports enable row level security;

commit;
