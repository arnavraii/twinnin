-- 0048 — the product owner's decision on blocked history (2026-11-14).
--
-- M8-B served a blocked pair's history to NEITHER side. That was conservative rather than
-- approved, and the decision has now been taken the other way:
--
--     "A blocker may continue to access historical conversation content for
--      safety/evidence purposes. ... Do not delete history merely because a block
--      occurred."
--
-- WHY THIS IS SYMMETRIC, when the instruction names only the blocker.
--
-- Serving the history to the blocker alone would make the read path itself a disclosure.
-- Before a block both participants can read; afterwards, if one of them suddenly cannot,
-- that user has learned something specific about which of the two acted — on a control
-- whose whole design is that it is never announced (rule 78, TDD E2).
--
-- So BOTH participants keep read access to what was already said, and NEITHER can send.
-- The blocked user observes exactly what they would observe if the connection had ended
-- for any other reason, which is the property that matters. Nothing new is disclosed to
-- them either: these are messages they have already seen.
--
-- UNCHANGED, and re-asserted by the suites: no sending, no new messages, no call
-- eligibility, no interaction resurrection, no notification to anyone that a history was
-- read, and nothing deleted. Retention stays `policy.retention`'s business (rule 52).

begin;

-- ---------------------------------------------------------------- history after a block
create or replace function app.list_messages(
  p_actor           uuid,
  p_conversation_id uuid,
  p_before_seq      bigint default null,
  p_after_seq       bigint default null,
  p_limit           integer default 50
)
returns table (
  message_id uuid,
  seq        bigint,
  sender_id  uuid,
  body       text,
  created_at timestamptz
)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_limit integer := least(greatest(coalesce(p_limit, 50), 1), 100);
begin
  -- Reading is authorized by PARTICIPATION, and by nothing else.
  if not app.is_participant(p_conversation_id, p_actor) then
    raise exception 'not a participant' using errcode = 'no_data_found';
  end if;

  -- An account that is not eligible is INERT (rules 14, 63).
  if not app.is_interactive(p_actor) then
    raise exception 'not a participant' using errcode = 'no_data_found';
  end if;

  -- NO BLOCK CHECK. 0047 refused here; the product owner decided otherwise, and the
  -- reasoning is in this migration's header. Reading is not interacting: sending,
  -- calling and every path that could resurrect the relationship stay refused in
  -- app.conversation_send_eligibility, which is untouched.
  --
  -- Nothing records or announces a read, by construction: there is no read receipt and
  -- no `last_read_at` anywhere in this schema, so "did they look at it" has no answer to
  -- leak.

  return query
  select m.id, m.seq, m.sender_id, m.body, m.created_at
    from app.messages m
   where m.conversation_id = p_conversation_id
     and (p_before_seq is null or m.seq < p_before_seq)
     and (p_after_seq  is null or m.seq > p_after_seq)
   order by case when p_after_seq is null then m.seq end desc nulls last,
            case when p_after_seq is not null then m.seq end asc nulls last
   limit v_limit;
end;
$fn$;

revoke all on function app.list_messages(uuid, uuid, bigint, bigint, integer)
  from public, anon, authenticated;

comment on function app.list_messages is
  'Cursor-paginated history, authorized by participation and live age eligibility.
   A blocked pair''s history IS served, to BOTH participants (product owner, 2026-11-14):
   reading is not interacting, and refusing one side alone would make the read path a
   disclosure of who blocked whom. Sending, calling and resurrection stay refused in
   app.conversation_send_eligibility. No read is recorded or announced — there is no read
   receipt in this schema, so "did they look" has no answer to leak.';

-- ---------------------------------------------------------------- the archive
-- A route to that history, which otherwise does not exist: a block ends the connection,
-- so the conversation leaves `app.list_connections` and the client holds no id for it.
--
-- A SEPARATE list, never a flag on the live one. An ended relationship appearing among
-- current connections is the "interaction resurrection" the decision forbids, and a
-- reader scanning a single list should not have to check a boolean to know which
-- relationships still exist (CN-03's distinction, applied one step further).
create or replace function app.list_archived_conversations(
  p_user uuid
)
returns table (
  conversation_id  uuid,
  counterparty_id  uuid,
  display_name     text,
  origin_game_type app.game_type,
  ended_at         timestamptz,
  message_count    integer
)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
begin
  if not app.is_interactive(p_user) then
    return;
  end if;

  return query
  select c.conversation_id,
         other.id,
         p.display_name,
         s.game_type,
         c.ended_at,
         (select count(*)::integer from app.messages m
           where m.conversation_id = c.conversation_id)
    from app.connections c
    join app.users other
      on other.id = case when c.user_a = p_user then c.user_b else c.user_a end
    join app.profiles p on p.user_id = other.id
    left join app.game_sessions s on s.id = c.origin_session_id
   where (c.user_a = p_user or c.user_b = p_user)
     and c.ended_at is not null
     and c.conversation_id is not null
     and other.deleted_at is null
     -- Only where something was actually said. An archive entry for a connection that
     -- never carried a message is a record of nothing, and listing it would put a name
     -- in front of someone for no reason.
     and exists (select 1 from app.messages m
                  where m.conversation_id = c.conversation_id)
   order by c.ended_at desc;
end;
$fn$;

revoke all on function app.list_archived_conversations(uuid)
  from public, anon, authenticated;

comment on function app.list_archived_conversations is
  'Ended connections whose conversation carried messages — the route to the history a
   blocker may still read (product owner, 2026-11-14). A SEPARATE list from
   app.list_connections: an ended relationship among current ones is the interaction
   resurrection the decision forbids. It carries NO end reason, so the archive cannot tell
   a block from any other ending, and the same rows are served to both participants.';

commit;
