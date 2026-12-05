-- 0046 — M8-D's eligibility boundary, designed now and provider-independent.
--
-- The product owner's M8 decision (CR-045) split calling into a sub-gate: no provider is
-- selected, no provider SDK is added, and no media code is written until that gate is
-- passed. What IS decided now is the boundary, because the shape of the answer must not
-- depend on which vendor is eventually chosen.
--
-- The rule (rule 16, rule 6, rule 63): a call requires
--
--     an ACTIVE CONNECTION  +  a PERSISTENT CONVERSATION  +  BOTH users interaction-eligible
--
-- all three, decided SERVER-SIDE, every time it is asked. Not cached on a connection row,
-- not asserted by a client, not inferred from the presence of a chat screen.
--
-- NOTHING HERE MINTS A TOKEN, names a provider, or returns a room, a URL or a credential.
-- A function that answered "yes, and here is how to join" would be provider-specific by
-- construction, and would also be the thing that has to be revoked if the sub-gate picks
-- a different vendor. This answers a question; joining a call is a separate path that
-- does not exist yet.

begin;

create or replace function app.call_eligibility(
  p_user          uuid,
  p_connection_id uuid
)
returns table (permitted boolean, reason text)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_conn  app.connections;
  v_other uuid;
  v_scope app.conversation_scope;
  v_closed timestamptz;
begin
  select * into v_conn from app.connections where id = p_connection_id;

  -- A connection the caller is not part of is reported exactly like one that does not
  -- exist. Which connections exist is not something a caller may probe (TDD E2
  -- disclosure parity).
  if v_conn.id is null
     or (v_conn.user_a <> p_user and v_conn.user_b <> p_user) then
    return query select false, 'no_connection';
    return;
  end if;

  if v_conn.ended_at is not null then
    return query select false, 'connection_ended';
    return;
  end if;

  v_other := case when v_conn.user_a = p_user then v_conn.user_b else v_conn.user_a end;

  -- Rule 16: calls check for a persistent conversation AND an active connection. Both,
  -- not either: a temporary conversation never becomes a call surface, however it was
  -- reached.
  select c.scope, c.closed_at into v_scope, v_closed
    from app.conversations c where c.id = v_conn.conversation_id;

  if v_scope is distinct from 'persistent' or v_closed is not null then
    return query select false, 'no_persistent_conversation';
    return;
  end if;

  -- Rule 63, BOTH directions. An account that is not age eligible is inert: it may not be
  -- called and may not call. Read live, never from anything stored on the connection —
  -- stored is not current (rule 78).
  if not app.is_interactive(p_user) then
    return query select false, 'caller_not_interactive';
    return;
  end if;

  if not app.is_interactive(v_other) then
    -- The counterparty's own state is NOT disclosed. One reason covers "they cannot be
    -- called", whatever the cause, for the same reason `closed` covers four realities in
    -- `record_keep_talking` (rule 78).
    return query select false, 'unavailable';
    return;
  end if;

  if app.pair_blocked(p_user, v_other) then
    -- Also `unavailable`. A caller who blocked, and a caller who was blocked, see the
    -- same word; the second must not learn which.
    return query select false, 'unavailable';
    return;
  end if;

  return query select true, null::text;
end;
$fn$;

revoke all on function app.call_eligibility(uuid, uuid) from public, anon, authenticated;

comment on function app.call_eligibility is
  'M8-D boundary, provider-independent and deliberately inert. Answers whether a call
   between the caller and their counterparty on a connection is PERMITTED: active
   connection + persistent conversation + both interaction-eligible (rules 6, 16, 63).

   It mints nothing, names no provider and returns no join credential — the provider
   sub-gate (CR-045) must be passed before any media path exists. Every negative reason
   that could identify the counterparty''s state collapses to `unavailable`.';

commit;
