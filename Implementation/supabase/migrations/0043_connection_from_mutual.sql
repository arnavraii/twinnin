-- 0043 — M8-A. A mutual Keep Talking creates the connection and its persistent conversation.
--
-- Rule 78 ended at the decision: "a mutual outcome creates NOTHING; connections and
-- persistent conversations are M8". This is that M8 step, and nothing more.
--
-- Three things this migration is careful about:
--
--   * **A temporary conversation is NEVER mutated into a persistent one** (rule 16, FDD B3).
--     Scope is immutable and a trigger enforces it; a connection inserts a NEW row. A
--     game's own temporary conversation, if one exists, is left exactly as it is.
--   * **The decision's privacy survives** (rule 78, M1 PL-30). `record_keep_talking` still
--     returns one of two values and still returns `closed` for four different realities.
--     Creating a connection happens on the `mutual` branch only, inside the same
--     transaction, and adds no field, no timestamp and no counterparty information to what
--     the caller sees. The function's shape does not change.
--   * **Idempotence**, because a second caller reaching `mutual` must not produce a second
--     connection or a second conversation. The pair is looked up under a row lock.
--
-- The carried level is the ORIGINATING SESSION'S level (FDD C3, rule 32) — chat preserves
-- the game it came from and the intensity it was played at. This is the one place rule 15
-- permits a level to carry forward, because it is an established connection.

begin;

-- ---------------------------------------------------------------- provenance
-- Which session's mutual decision created this connection. Nullable, because a connection
-- created by any future path would have a different provenance and this column must not
-- become a lie by being made mandatory now.
alter table app.connections
  add column if not exists origin_session_id uuid
    references app.game_sessions(id) on delete set null;

alter table app.connections
  add column if not exists end_reason text;

comment on column app.connections.origin_session_id is
  'The game session whose mutual Keep Talking created this connection (M8-A). Provenance,
   not authority: the connection stands on its own row.';
comment on column app.connections.end_reason is
  'Why a connection ended. Set with ended_at and never alone.';

alter table app.connections
  add constraint connections_end_has_reason
  check (ended_at is null or end_reason is not null);

-- ---------------------------------------------------------------- the creation path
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

  -- `app.conversations` refuses a spicy carried level, and spicy is unauthored and
  -- unservable at launch (M0 D-c), so a spicy session cannot legitimately exist. If one
  -- ever does, this FAILS EXPLICITLY rather than quietly downgrading the level: silently
  -- changing what two people agreed to play at is exactly the kind of accommodation
  -- rule 61 forbids.
  v_level := v_session.intensity_level;
  if v_level = 'spicy' then
    raise exception 'a spicy session cannot carry its level into a conversation'
      using errcode = 'restrict_violation';
  end if;

  -- The pair row under lock, so two callers reaching `mutual` at once produce one
  -- connection rather than two.
  select * into v_connection
    from app.connections
   where user_a = v_session.user_lo and user_b = v_session.user_hi
     for update;

  if v_connection.id is not null and v_connection.ended_at is null then
    return v_connection.id;     -- already connected; idempotent
  end if;

  -- A NEW persistent conversation. Never a mutated temporary one (rule 16).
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
    -- A pair that connected, ended, and connected again. The row is reopened because
    -- `app.connections` holds one row per pair, and a NEW conversation is attached: the
    -- previous one is closed rather than reused, so nothing that was said inside an ended
    -- connection reappears inside a new one.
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

comment on function app.create_connection_for_pair is
  'Creates the connection and a NEW persistent conversation for a session''s pair, or
   returns the live connection unchanged. Called only on an authoritative mutual Keep
   Talking. Never mutates a temporary conversation (rule 16).';

-- ---------------------------------------------------------------- the decision
-- 0027's body, with ONE addition on the `mutual` branch. The text is copied mechanically
-- rather than retyped (the same discipline as 0041), so the privacy properties cannot
-- drift while nobody is looking: one return, two values, no counterparty field, no
-- timestamp, no `pending`.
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
  v_session  app.game_sessions;
  v_other    uuid;
  v_existing boolean;
  v_mutual   boolean;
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

  -- M8-A. The one addition to 0027's body: an authoritative mutual outcome now creates
  -- the connection and its persistent conversation, in THIS transaction. If that write
  -- fails, the decision does not stand either — a user told "mutual" by a transaction
  -- that then produced no connection would have no way to reach the other person.
  if v_mutual then
    perform app.create_connection_for_pair(p_session_id);
  end if;

  -- ONE return, TWO possible values, and `closed` covers four different realities: they
  -- declined, both declined, I declined, or they have not decided yet. They are
  -- deliberately indistinguishable. A `pending` value would make the wait observable, and
  -- the length of a wait on a private consent decision IS the answer (rule 29) — which is
  -- also why nothing here returns a counterparty field or a timestamp.
  return query select case when v_mutual then 'mutual' else 'closed' end;
end;
$fn$;

revoke all on function app.record_keep_talking(uuid, uuid, boolean)
  from public, anon, authenticated;

comment on function app.record_keep_talking is
  'Returns `mutual` only on an AUTHORITATIVE both-said-yes, and `closed` for every other
   state — the other declined, both declined, or the other has not decided. Those four are
   one value on purpose: PL-30 is non-attributing, and a `pending` state would make the
   wait observable, which on a private consent decision is the answer itself (rule 29).

   M8-A: a mutual outcome now creates the connection and a NEW persistent conversation in
   the same transaction (rule 16). The RETURN SHAPE IS UNCHANGED — no connection id, no
   counterparty field, no timestamp — because what the caller may learn about the other
   participant is exactly what it was.

   Rule 75 binds the copy to THIS result: "You''re both Twinnin!" may render only on
   `mutual` from this function, never inferred client-side from two local states that look
   positive; and "You''ve been buzzed off." must NEVER render on `closed`.

   A decision is final once recorded.';

commit;
