-- 0053 — M8-D: the call lifecycle, server-authoritative and provider-independent.
--
-- 0046 decided the BOUNDARY — active connection + persistent conversation + both users
-- interaction-eligible — and deliberately minted nothing, because the provider sub-gate had
-- not been passed. It has now: the product owner selected LiveKit (M8D-Provider-Decision,
-- rev 2) and authorized development integration. This migration adds the lifecycle that
-- boundary guards, and it is STILL provider-independent:
--
--     NOTHING IN THIS FILE NAMES LIVEKIT, AND NOTHING HERE MINTS A PROVIDER TOKEN.
--
-- A room is a `text` name this schema generates. The JWT that admits somebody to it is
-- signed in the edge layer, from a secret the database never holds, AFTER this schema has
-- said the call is permitted. That split is the whole point of the product owner's
-- instruction that "LiveKit must never decide TWINNIN eligibility": the provider is handed
-- a decision, never asked for one. If the provider changes, the signing helper changes and
-- this file does not.
--
-- THE FIVE THINGS THIS SCHEMA MAKES STRUCTURAL
--
--   1. **There is no column for call content.** No recording reference, no transcript, no
--      egress target, no media URL, no duration-of-speech, no volume sample. Recording and
--      transcription are OFF for MVP, and the way to keep them off is to have nowhere to
--      put their output (the 0049 argument: a rule somebody must remember is weaker than a
--      schema with no field for it).
--   2. **One live call per connection**, by partial unique index. Two people tapping "call"
--      at the same moment is the normal case, not an edge case, and the second tap must
--      join the first call rather than start a rival one.
--   3. **Eligibility is re-read at every step**, never cached on the row. Stored is not
--      current (rule 78): a block between "ringing" and "accept" must refuse the accept.
--   4. **The end reason collapses to `unavailable`** wherever naming it would disclose a
--      block or a counterparty's account state (rules 64, 78; TDD E2).
--   5. **The E2EE key is cleared when the call ends**, enforced by a check constraint, so
--      a finished call leaves no key behind.
--
-- ABOUT THE E2EE KEY, HONESTLY. Media is end-to-end encrypted with a 256-bit key this
-- schema generates per call and hands to the two participants over TLS. The PROVIDER never
-- receives it, so the SFU relays ciphertext it cannot read — which is the threat this
-- control is for. It is NOT a claim that TWINNIN itself could not decrypt: our own domain
-- layer mints the key. It never sees the media, the key is cleared on end, and no media is
-- stored anywhere, so there is nothing to decrypt later; but the accurate statement is
-- "the provider cannot read the media", not "nobody could".
--
-- WHY NO AUDIT LEDGER ROW. Rule 44 names the audited event types: verification state,
-- consent, biometric notices, policy edits, release state, deletion and destruction, and
-- entitlement. A call is none of them. Writing "A called B at 02:14" into an APPEND-ONLY
-- ledger would create a permanent, undeletable record of a relationship in the one table
-- designed never to forget — the opposite of minimization. Calls live on a table that
-- cascades with either account.

begin;

-- ---------------------------------------------------------------- vocabulary
create type app.call_medium as enum ('voice', 'video');

comment on type app.call_medium is
  'What the call started as. Voice and video are separate entry points because they are
   separate decisions — "answer with video" is not a setting to discover mid-ring.';

create type app.call_state as enum (
  'ringing',    -- offered, not yet answered
  'connected',  -- the recipient accepted
  'ended'       -- terminal, for every reason
);

create type app.call_end_reason as enum (
  'completed',    -- a connected call that a participant ended
  'declined',     -- the recipient refused while it was ringing
  'cancelled',    -- the initiator gave up while it was ringing
  'missed',       -- nobody answered before the ring deadline
  'unavailable'   -- the pair stopped being callable: a block, or lost eligibility
);

comment on type app.call_end_reason is
  'Why a call is over. `unavailable` is the COLLAPSED reason and covers a block in either
   direction and a loss of eligibility on either side, because naming which would tell a
   blocked user they were blocked (rules 64, 78; TDD E2 disclosure parity). `declined` and
   `missed` are distinguishable, and deliberately: refusing a ringing call is not a private
   mutual-consent decision like Keep Talking — the ringing stops either way, and telephony
   that cannot tell "they said no" from "they were not there" is worse for both people.';

-- ---------------------------------------------------------------- the call
create table app.calls (
  id              uuid primary key default gen_random_uuid(),

  -- Both, not either. Rule 16: a call checks for an active connection AND a persistent
  -- conversation, and storing both means a later read never has to re-derive the pair.
  connection_id   uuid not null references app.connections(id)   on delete cascade,
  conversation_id uuid not null references app.conversations(id) on delete cascade,

  initiator_id    uuid not null references app.users(id) on delete cascade,
  recipient_id    uuid not null references app.users(id) on delete cascade,

  medium          app.call_medium not null,

  -- The provider's room identifier. Generated here, opaque, and never derived from a user
  -- id or a connection id: a room name that embedded either would leak one to anybody who
  -- saw a token, and a guessable name is a room somebody can try to join.
  room_name       text not null unique,

  -- The per-call media key. NEVER sent to the provider. Cleared on end, by constraint.
  e2ee_key        text,

  state           app.call_state not null default 'ringing',
  end_reason      app.call_end_reason,
  ended_by        uuid references app.users(id) on delete set null,

  -- How long it rings. A deadline rather than a duration, so expiry is a comparison any
  -- reader can make without knowing when the row was written.
  ring_expires_at timestamptz not null,

  created_at      timestamptz not null default now(),
  connected_at    timestamptz,
  ended_at        timestamptz,

  constraint calls_distinct_participants check (initiator_id <> recipient_id),
  constraint calls_room_not_empty        check (char_length(btrim(room_name)) > 0),

  -- The state machine, as constraints rather than as a convention.
  constraint calls_ended_is_terminal
    check (state <> 'ended' or (ended_at is not null and end_reason is not null)),
  constraint calls_live_has_no_ending
    check (state = 'ended' or (ended_at is null and end_reason is null and ended_by is null)),
  constraint calls_connected_has_time
    check (state <> 'connected' or connected_at is not null),

  -- THE KEY DOES NOT SURVIVE THE CALL. A finished call with a live media key is a secret
  -- kept for no purpose; the constraint means it cannot be left behind by a forgotten
  -- update path.
  constraint calls_ended_has_no_key
    check (state <> 'ended' or e2ee_key is null)
);

-- ONE LIVE CALL PER CONNECTION. Two people tapping at the same moment is ordinary, and
-- the index is what makes the second tap join the first call instead of racing it.
create unique index calls_one_live_per_connection
  on app.calls (connection_id) where state <> 'ended';

create index calls_recipient_ringing_idx
  on app.calls (recipient_id) where state = 'ringing';

create index calls_conversation_idx on app.calls (conversation_id, created_at desc);

comment on table app.calls is
  'Voice and video calls on a connection. PERSONAL DATA — that A called B at a time is a
   record of a relationship. Purpose: placing, answering and ending calls, and showing a
   conversation its call history. Retention class: deleted with either account (on delete
   cascade), and NOT written to the append-only audit ledger, which would make it
   undeletable (rule 44 does not name calls).
   IT HOLDS NO CALL CONTENT. There is no recording reference, transcript, egress target or
   media URL column, and there is no migration that adds one: recording and transcription
   are OFF at MVP and the absence of a destination is the control (rule 50).';

alter table app.calls enable row level security;
-- No policy, deliberately. `app` is not on the Data API (rule 73) and every read of this
-- table goes through a domain function below. RLS enabled with no policy is deny-all,
-- which is the correct default for a table no client reaches.

-- ---------------------------------------------------------------- the notification link
-- A call notification must be suppressed if the call stopped ringing while it waited, and
-- the dispatcher cannot know that without the call. `connection_id` is not enough: a
-- connection outlives a call by design.
alter table app.notifications
  add column call_id uuid references app.calls(id) on delete cascade;

comment on column app.notifications.call_id is
  'The call a `call.incoming` notification is about. Opaque, and the reason the dispatcher
   can suppress a notification whose ring already ended — a push saying somebody is calling
   you, delivered after they stopped, is worse than no push at all.';

-- ---------------------------------------------------------------- expiry
-- A ringing call nobody answered.
--
-- Written by this function and read by every status path, so "expired" has one definition.
-- It is called INLINE by the read functions rather than only by a scheduled job: a job
-- that has not run yet would leave a stale call ringing on both screens, and a correctness
-- property should not depend on cron latency.
create or replace function app.expire_stale_calls(p_now timestamptz default now())
returns integer
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare v_count integer;
begin
  update app.calls
     set state      = 'ended',
         ended_at   = p_now,
         end_reason = 'missed',
         -- Cleared, not kept: the constraint requires it, and a key for a call that never
         -- happened is a secret with no purpose.
         e2ee_key   = null
   where state = 'ringing'
     and ring_expires_at <= p_now;
  get diagnostics v_count = row_count;
  return v_count;
end;
$fn$;

revoke all on function app.expire_stale_calls(timestamptz) from public, anon, authenticated;

comment on function app.expire_stale_calls is
  'Ends ringing calls past their deadline as `missed`. Idempotent and safe to run often.
   Called inline by the call read paths as well as by the maintenance job, because a
   correctness property must not depend on when cron last ran.';

-- ---------------------------------------------------------------- termination for a pair
-- Used by the safety path. A block must not leave a call up.
create or replace function app.terminate_live_calls_for_pair(
  p_a uuid,
  p_b uuid
)
returns integer
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare v_count integer;
begin
  update app.calls
     set state      = 'ended',
         ended_at   = now(),
         -- COLLAPSED. The blocked participant's screen says the call is unavailable and
         -- does not say why; `end_reason = 'blocked'` would be a disclosure with a name on
         -- it (rules 64, 78).
         end_reason = 'unavailable',
         ended_by   = null,
         e2ee_key   = null
   where state <> 'ended'
     and ((initiator_id = p_a and recipient_id = p_b)
       or (initiator_id = p_b and recipient_id = p_a));
  get diagnostics v_count = row_count;
  return v_count;
end;
$fn$;

revoke all on function app.terminate_live_calls_for_pair(uuid, uuid)
  from public, anon, authenticated;

comment on function app.terminate_live_calls_for_pair is
  'Ends every live call between two users, with the collapsed reason `unavailable`.
   `ended_by` is deliberately NULL: recording who ended it would tell the other
   participant which of them acted, which is the one thing a block never says.';

-- ---------------------------------------------------------------- start
create or replace function app.start_call(
  p_actor         uuid,
  p_connection_id uuid,
  p_medium        app.call_medium
)
returns table (
  call_id         uuid,
  room_name       text,
  medium          app.call_medium,
  state           app.call_state,
  is_initiator    boolean,
  counterparty_id uuid,
  e2ee_key        text,
  ring_expires_at timestamptz,
  reused          boolean
)
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_elig  record;
  v_conn  app.connections;
  v_other uuid;
  v_live  app.calls;
  v_id    uuid;
  v_room  text;
  v_key   text;
  v_ring  timestamptz;
begin
  perform app.expire_stale_calls();

  -- THE BOUNDARY, UNCHANGED AND UNDUPLICATED. 0046 is the single definition of whether a
  -- call is permitted; this function asks it rather than restating it, so there is no way
  -- for the two to drift.
  select * into v_elig from app.call_eligibility(p_actor, p_connection_id);

  if not v_elig.permitted then
    if v_elig.reason = 'no_connection' then
      -- Indistinguishable from a connection that does not exist (TDD E2).
      raise exception 'no such connection' using errcode = 'no_data_found';
    end if;
    -- Everything else is one refusal. The REASON IS NOT RAISED: `unavailable` already
    -- collapses a block with an ineligible counterparty inside 0046, and re-splitting it
    -- here would undo that for the sake of a nicer error.
    raise exception 'call not permitted' using errcode = 'insufficient_privilege';
  end if;

  select * into v_conn from app.connections where id = p_connection_id;
  v_other := case when v_conn.user_a = p_actor then v_conn.user_b else v_conn.user_a end;

  -- ALREADY RINGING OR CONNECTED? Join it. Two people tapping at the same instant produce
  -- one call, and a double tap produces one call. Which of them is the initiator is
  -- whoever got there first, and the second caller is told they are not — their client
  -- routes to the incoming screen rather than the outgoing one.
  -- Aliased, and it has to be: this function's OUT parameters are named `state`, `medium`
  -- and `room_name`, so an unqualified `state` in its own body is ambiguous between the
  -- parameter and the column.
  select * into v_live
    from app.calls k
   where k.connection_id = p_connection_id and k.state <> 'ended'
   for update;

  if v_live.id is not null then
    -- The LIVE call's medium wins. Honouring a second caller's `video` on a voice call
    -- already in progress would change the first participant's camera state from another
    -- device, which nothing has decided.
    return query select v_live.id, v_live.room_name, v_live.medium, v_live.state,
                        v_live.initiator_id = p_actor,
                        case when v_live.initiator_id = p_actor
                             then v_live.recipient_id else v_live.initiator_id end,
                        v_live.e2ee_key, v_live.ring_expires_at, true;
    return;
  end if;

  -- Opaque, unguessable, and derived from NOTHING about the pair. A room name is visible
  -- inside a provider token; one built from a connection id would hand the provider — and
  -- anybody who read a token — a stable identifier for the relationship.
  -- BOTH VALUES COME FROM pg_catalog ONLY, and deliberately. `gen_random_bytes` is
  -- pgcrypto, which lives in `public` locally and in `extensions` on the platform; reaching
  -- it would mean putting one of those on the search_path of a SECURITY DEFINER function,
  -- and a writable schema on a definer's path is a name-resolution hijack waiting to
  -- happen. `gen_random_uuid` and `sha256` are built in, and both resolve under
  -- `search_path = app, pg_temp`.
  v_room := 'c_' || replace(gen_random_uuid()::text, '-', '');
  -- 32 bytes, base64 — a 256-bit key derived from two v4 UUIDs. Each carries 122 bits from
  -- pg_strong_random (the same source pgcrypto would use), and sha256 spreads the 244 bits
  -- across the full key width rather than leaving UUID version and variant bits sitting at
  -- fixed offsets in the material. Generated per call and never reused.
  v_key  := encode(
              sha256(convert_to(gen_random_uuid()::text || gen_random_uuid()::text, 'utf8')),
              'base64');
  v_ring := now() + interval '45 seconds';

  insert into app.calls (connection_id, conversation_id, initiator_id, recipient_id,
                         medium, room_name, e2ee_key, ring_expires_at)
  values (p_connection_id, v_conn.conversation_id, p_actor, v_other,
          p_medium, v_room, v_key, v_ring)
  returning id into v_id;

  -- The intent exists; whether a push leaves the building is the FCM gate's business.
  perform app.notify_incoming_call(v_id);

  return query select v_id, v_room, p_medium, 'ringing'::app.call_state,
                      true, v_other, v_key, v_ring, false;
end;
$fn$;

revoke all on function app.start_call(uuid, uuid, app.call_medium)
  from public, anon, authenticated;

comment on function app.start_call is
  'Places a call on a connection, after app.call_eligibility (0046) permits it. Idempotent
   on a live call: a second start on the same connection RETURNS THE EXISTING CALL with
   reused = true, whoever initiated it, because two simultaneous taps must produce one call
   rather than two rival rooms. Raises no_data_found for a connection the caller is not
   part of and insufficient_privilege for every other refusal, with the reason deliberately
   withheld.';

-- ---------------------------------------------------------------- status
create or replace function app.call_status(
  p_actor   uuid,
  p_call_id uuid
)
returns table (
  call_id            uuid,
  connection_id      uuid,
  conversation_id    uuid,
  state              app.call_state,
  medium             app.call_medium,
  end_reason         app.call_end_reason,
  is_initiator       boolean,
  counterparty_id    uuid,
  counterparty_name  text,
  created_at         timestamptz,
  connected_at       timestamptz,
  ended_at           timestamptz,
  ring_expires_at    timestamptz
)
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare v_call app.calls;
begin
  perform app.expire_stale_calls();

  select * into v_call from app.calls where id = p_call_id;

  -- A call the caller is not in reads exactly like a call that does not exist.
  if v_call.id is null
     or (v_call.initiator_id <> p_actor and v_call.recipient_id <> p_actor) then
    raise exception 'no such call' using errcode = 'no_data_found';
  end if;

  return query
  select v_call.id, v_call.connection_id, v_call.conversation_id,
         v_call.state, v_call.medium, v_call.end_reason,
         v_call.initiator_id = p_actor,
         case when v_call.initiator_id = p_actor
              then v_call.recipient_id else v_call.initiator_id end,
         p.display_name,
         v_call.created_at, v_call.connected_at, v_call.ended_at, v_call.ring_expires_at
    from app.profiles p
   where p.user_id = case when v_call.initiator_id = p_actor
                          then v_call.recipient_id else v_call.initiator_id end;
end;
$fn$;

revoke all on function app.call_status(uuid, uuid) from public, anon, authenticated;

comment on function app.call_status is
  'The authoritative state of one call, for a participant. The CLIENT NEVER DECIDES a call
   is connected or over (rule 6): it polls this. Expires stale ringing calls first, so a
   deadline that has passed reads as `missed` whether or not the maintenance job has run.
   Returns no_data_found for a call belonging to anybody else.';

-- ---------------------------------------------------------------- the incoming call
-- Polled, because there is no push (C17 X5 is open) and because a ringing call must appear
-- within a second or two of being placed. Recorded with CR-046 as part of the same
-- chat-and-call delivery decision carried to M11.
create or replace function app.incoming_call(p_actor uuid)
returns table (
  call_id           uuid,
  connection_id     uuid,
  conversation_id   uuid,
  medium            app.call_medium,
  counterparty_id   uuid,
  counterparty_name text,
  ring_expires_at   timestamptz
)
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
begin
  perform app.expire_stale_calls();

  return query
  select c.id, c.connection_id, c.conversation_id, c.medium,
         c.initiator_id, p.display_name, c.ring_expires_at
    from app.calls c
    join app.profiles p on p.user_id = c.initiator_id
   where c.recipient_id = p_actor
     and c.state = 'ringing'
     -- RE-READ, NOT TRUSTED. A call placed before a block must not ring after it, and the
     -- row cannot know that happened. Stored is not current (rule 78).
     and (select e.permitted from app.call_eligibility(p_actor, c.connection_id) e)
   order by c.created_at desc
   limit 1;
end;
$fn$;

revoke all on function app.incoming_call(uuid) from public, anon, authenticated;

comment on function app.incoming_call is
  'The call currently ringing for this user, if any. Re-evaluates eligibility on every poll
   rather than trusting the row: a block placed while the phone was ringing must stop it
   ringing. One call at most — a second incoming call during a call is not an MVP
   behaviour, and silently ringing twice would be worse than not ringing.';

-- ---------------------------------------------------------------- accept
create or replace function app.accept_call(
  p_actor   uuid,
  p_call_id uuid
)
returns table (
  call_id   uuid,
  room_name text,
  medium    app.call_medium,
  e2ee_key  text,
  state     app.call_state
)
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_call app.calls;
  v_elig record;
begin
  perform app.expire_stale_calls();

  select * into v_call from app.calls where id = p_call_id for update;

  if v_call.id is null
     or (v_call.initiator_id <> p_actor and v_call.recipient_id <> p_actor) then
    raise exception 'no such call' using errcode = 'no_data_found';
  end if;

  -- ONLY THE RECIPIENT ANSWERS. An initiator accepting their own call would mark it
  -- connected with nobody on the other end, and the screens would both say so.
  if v_call.recipient_id <> p_actor then
    raise exception 'only the recipient may accept' using errcode = 'insufficient_privilege';
  end if;

  -- IDEMPOTENT. A second accept — a retried request, a second tap — returns the same room
  -- rather than failing, because the first one already succeeded.
  if v_call.state = 'connected' then
    return query select v_call.id, v_call.room_name, v_call.medium,
                        v_call.e2ee_key, v_call.state;
    return;
  end if;

  if v_call.state = 'ended' then
    raise exception 'call is over' using errcode = 'invalid_parameter_value';
  end if;

  -- RE-CHECKED AT ACCEPT. This is the check that earns its place: the gap between placing
  -- a call and answering it is exactly where a block, a connection ending or a loss of
  -- eligibility lands (rule 78).
  select * into v_elig from app.call_eligibility(p_actor, v_call.connection_id);
  if not v_elig.permitted then
    -- THIS RETURNS, IT DOES NOT RAISE, and the difference is not stylistic. An earlier
    -- version ended the call and then raised `insufficient_privilege`; the raise aborted
    -- the transaction and took the update with it, leaving the call RINGING on a pair that
    -- was no longer allowed to talk. The suite caught it (§E), and it is the kind of defect
    -- that looks safe — a refusal was returned — while leaving the state wrong.
    --
    -- Returning is also the more honest contract: "this call is over" is a state, not an
    -- error, and the recipient's screen needs the state either way. The endpoint maps an
    -- `ended` result to its own refusal, with no room and no key to leak on the way out.
    update app.calls
       set state = 'ended', ended_at = now(), end_reason = 'unavailable', e2ee_key = null
     where id = v_call.id
    returning * into v_call;

    return query select v_call.id, null::text, v_call.medium, null::text, v_call.state;
    return;
  end if;

  update app.calls
     set state = 'connected', connected_at = now()
   where id = v_call.id
  returning * into v_call;

  return query select v_call.id, v_call.room_name, v_call.medium,
                      v_call.e2ee_key, v_call.state;
end;
$fn$;

revoke all on function app.accept_call(uuid, uuid) from public, anon, authenticated;

comment on function app.accept_call is
  'The recipient answers. Re-checks eligibility AT ACCEPT and, if the pair is no longer
   callable, ENDS the call as `unavailable` and RETURNS that state with no room and no key
   — it does not raise, because a raise would roll back the very update that ended the
   call and leave it ringing. The window between ring and answer is precisely where a block
   lands. Idempotent on an already-connected call. An initiator accepting their own call is
   refused.';

-- ---------------------------------------------------------------- decline and end
create or replace function app.end_call(
  p_actor   uuid,
  p_call_id uuid,
  p_decline boolean default false
)
returns table (call_id uuid, state app.call_state, end_reason app.call_end_reason)
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_call   app.calls;
  v_reason app.call_end_reason;
begin
  select * into v_call from app.calls where id = p_call_id for update;

  if v_call.id is null
     or (v_call.initiator_id <> p_actor and v_call.recipient_id <> p_actor) then
    raise exception 'no such call' using errcode = 'no_data_found';
  end if;

  -- IDEMPOTENT, AND IT MATTERS MORE HERE THAN ANYWHERE. "End call" is the control somebody
  -- taps twice when the network is slow, and it is the control a reconnecting client fires
  -- on teardown. A second end returns the first one's outcome.
  if v_call.state = 'ended' then
    return query select v_call.id, v_call.state, v_call.end_reason;
    return;
  end if;

  -- The reason is DERIVED FROM THE STATE AND THE ACTOR, never taken from the caller. A
  -- client that could name the reason could record "declined" against a call it placed
  -- itself, or "completed" against one it never answered.
  if v_call.state = 'ringing' then
    if v_call.recipient_id = p_actor then
      v_reason := 'declined';
    else
      v_reason := 'cancelled';
    end if;
  else
    v_reason := 'completed';
  end if;

  -- `p_decline` is accepted and deliberately ignored for anything but intent: the state
  -- machine already knows that a recipient ending a ringing call declined it. It stays in
  -- the signature because the endpoints are separate surfaces and a future reason that
  -- genuinely cannot be derived would need it.
  if p_decline and v_call.state = 'ringing' and v_call.recipient_id = p_actor then
    v_reason := 'declined';
  end if;

  update app.calls
     set state = 'ended', ended_at = now(), end_reason = v_reason,
         ended_by = p_actor, e2ee_key = null
   where id = v_call.id
  returning * into v_call;

  return query select v_call.id, v_call.state, v_call.end_reason;
end;
$fn$;

revoke all on function app.end_call(uuid, uuid, boolean) from public, anon, authenticated;

comment on function app.end_call is
  'Either participant ends a call. The reason is DERIVED — declined when the recipient ends
   a ringing call, cancelled when the initiator does, completed from connected — and is
   never taken from the request, so a client cannot write a history it did not live.
   Idempotent: a second end returns the first outcome, which is what a double tap and a
   reconnect teardown both need.';

-- ---------------------------------------------------------------- the join grant
-- THE LAST GATE BEFORE A TOKEN IS SIGNED.
--
-- The edge layer signs a provider JWT only for what this function returns. It returns a
-- room name and an identity; it does not return a credential, because the signing secret
-- is not in this database and must not be.
create or replace function app.call_join_grant(
  p_actor   uuid,
  p_call_id uuid
)
returns table (
  room_name    text,
  identity     text,
  medium       app.call_medium,
  e2ee_key     text,
  can_publish  boolean,
  ttl_seconds  integer
)
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_call app.calls;
  v_elig record;
begin
  perform app.expire_stale_calls();

  select * into v_call from app.calls where id = p_call_id;

  if v_call.id is null
     or (v_call.initiator_id <> p_actor and v_call.recipient_id <> p_actor) then
    raise exception 'no such call' using errcode = 'no_data_found';
  end if;

  -- AN ENDED CALL IS NOT JOINABLE, and this is the property that makes a token useless the
  -- moment the call is over. A token outlives its call by its TTL; the room it names is
  -- empty and no further token can be issued for it.
  if v_call.state = 'ended' then
    raise exception 'call is over' using errcode = 'invalid_parameter_value';
  end if;

  -- The recipient gets a grant only once they have ACCEPTED. A token handed out with the
  -- ring would let a client join the media room without answering — the caller would hear
  -- a connection that the state machine still calls ringing.
  if v_call.recipient_id = p_actor and v_call.state <> 'connected' then
    raise exception 'accept first' using errcode = 'invalid_parameter_value';
  end if;

  -- RE-READ ON EVERY GRANT, including every reconnect. A token refreshed after a block
  -- would be a token minted for a pair that is no longer allowed to talk.
  select * into v_elig from app.call_eligibility(p_actor, v_call.connection_id);
  if not v_elig.permitted then
    raise exception 'call not permitted' using errcode = 'insufficient_privilege';
  end if;

  return query select
    v_call.room_name,
    -- The participant identity is the user id. Opaque, and necessary: the two clients must
    -- be able to tell each other's tracks apart. A display name here would hand the
    -- provider a name it has no reason to hold.
    p_actor::text,
    v_call.medium,
    v_call.e2ee_key,
    true,
    -- SHORT. Long enough to survive a reconnect inside one call, short enough that a
    -- leaked token is not a standing invitation. A client that is still in the call past
    -- this asks again, and asking again re-runs every check above.
    300;
end;
$fn$;

revoke all on function app.call_join_grant(uuid, uuid) from public, anon, authenticated;

comment on function app.call_join_grant is
  'The decision a provider token is signed FROM. Returns the room and the participant
   identity for a live call the caller is in, after re-reading eligibility — so a token is
   never minted for a pair that stopped being callable, including on a reconnect. Refuses
   an ended call, and refuses a recipient who has not accepted. It returns NO CREDENTIAL:
   the signing secret lives in the edge layer, not in this database.';

-- ---------------------------------------------------------------- the notification
create or replace function app.notify_incoming_call(p_call_id uuid)
returns void
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare v_call app.calls;
begin
  -- SWALLOWED, like every other producer in 0050. A call must be placed whether or not
  -- anybody can be told about it; the reverse — failing to connect two people because a
  -- queue row would not insert — is the failure that actually hurts.
  begin
    select * into v_call from app.calls where id = p_call_id;
    if v_call.id is null then return; end if;

    if not app.notification_permitted(
             v_call.recipient_id, v_call.initiator_id,
             v_call.conversation_id, v_call.connection_id) then
      return;
    end if;

    -- QUIET HOURS SUPPRESS A CALL; THEY DO NOT DEFER ONE.
    --
    -- Every other class is scheduled through app.next_delivery_time, which holds a
    -- notification until the window closes. For a call that is a lie: a ring lasts 45
    -- seconds, so a notification released at 07:00 announces a call that stopped existing
    -- before breakfast, and tapping it would open nothing. If the window is open the
    -- recipient is not to be disturbed, and the honest implementation of that is silence —
    -- the call is still visible in the conversation afterwards.
    --
    -- This is also why the insert is written out here rather than going through
    -- app.enqueue_notification: that function resolves the delivery time itself, and
    -- adding a "do not defer" parameter to a function four other paths depend on would put
    -- the risk in the shared code rather than in the one case that differs.
    if app.next_delivery_time(v_call.recipient_id) > now() then
      return;
    end if;

    insert into app.notifications
      (recipient_id, class, actor_id, conversation_id, connection_id, call_id,
       dedupe_key, deliver_after)
    values
      (v_call.recipient_id, 'call.incoming', v_call.initiator_id,
       v_call.conversation_id, v_call.connection_id, v_call.id,
       -- The call id. One notification per call however many times this runs.
       'call:' || v_call.id::text, now())
    on conflict (recipient_id, dedupe_key) do nothing;
  exception when others then
    return;
  end;
end;
$fn$;

revoke all on function app.notify_incoming_call(uuid) from public, anon, authenticated;

comment on function app.notify_incoming_call is
  'Enqueues the `call.incoming` intent for a ringing call. Suppressed — NOT deferred —
   during the recipient''s quiet hours, because a 45-second ring announced hours later is a
   notification for an event that no longer exists. Swallows its own errors: a call is
   placed whether or not anybody can be told about it.';

commit;
