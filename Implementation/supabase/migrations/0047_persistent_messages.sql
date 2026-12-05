-- 0047 — M8-B: persistent messaging.
--
-- The authoritative chain is unchanged (rule 42, rule 73):
--
--     Flutter -> authenticated domain API -> domain functions -> PostgreSQL
--
-- There is NO client write path to a message. `app` is not on the Data API, these
-- functions are not executable by `authenticated`, and RLS on the table has no policy —
-- so the only way a row arrives is through `app.send_message` on a server-side
-- connection. That matters more here than almost anywhere else: a message is the most
-- private content in the product, and a client that could insert one could also insert
-- one AS someone else.
--
-- WHAT IS DELIBERATELY NOT HERE
--
-- * **No read receipts and no typing indicator.** TDD's "update delivery/read metadata
--   separately" permits them; the M8-B scope does not ask for them, and each is a
--   disclosure about a person's attention that needs its own product decision. The
--   schema does not pre-empt one: adding a receipts table later is a new table, not a
--   change to this one.
-- * **No audit row per message.** Rule 44 names the audited classes — verification,
--   consent, biometric notices, policy, release state, deletion, entitlement — and a
--   message is not one of them. Auditing sends would build a second, append-only record
--   of who talked to whom and when, which is the thing the audit ledger is supposed to
--   make safe, not the thing it is for.
-- * **No deletion semantics.** The product owner's instruction is explicit: historical
--   conversation handling follows the approved privacy/retention model and nothing is
--   invented. `messages` is an existing `policy.retention` category; the period is
--   policy data and a null period means the job refuses to run (rule 52). Nothing here
--   deletes, edits, redacts or unsends a message, because none of that is decided.

begin;

-- ---------------------------------------------------------------- whitespace
-- One definition of "whitespace", used by the table constraint AND the send function.
-- `btrim(x)` with a single argument strips SPACES ONLY — a body of tabs and newlines is
-- not empty to it. Two separate literals would eventually disagree, and the way they
-- would disagree is a message the function accepted and the constraint rejected.
create or replace function app.message_whitespace()
returns text
language sql
immutable
as $$ select E' 	

 ' $$;

comment on function app.message_whitespace is
  'The whitespace characters a message body is trimmed of, including a non-breaking
   space. Shared by messages_body_not_empty and app.send_message so that "empty" means
   one thing.';

-- ---------------------------------------------------------------- messages
create table app.messages (
  id              uuid primary key default gen_random_uuid(),

  -- ORDERING IS A SEQUENCE, NEVER A CLOCK. Two messages can share a `created_at` to the
  -- microsecond, and ordering by a timestamp then depends on the id tiebreak — which is
  -- random. `seq` is also the pagination cursor, so a cursor cannot straddle a tie and
  -- cannot be affected by a clock adjustment.
  seq             bigint generated always as identity,

  conversation_id uuid not null references app.conversations(id) on delete cascade,

  -- The sender is ALWAYS the authenticated caller, resolved server-side. There is no
  -- parameter anywhere in this migration that lets a caller name a different sender.
  sender_id       uuid not null references app.users(id) on delete cascade,

  body            text not null,
  created_at      timestamptz not null default now(),

  -- Idempotence (TDD: write once). The client mints this before the first attempt and
  -- reuses it for every retry of the SAME message, so a send that timed out after the
  -- row was written does not become a second message.
  client_token    uuid not null,

  -- WHITESPACE IS NAMED EXPLICITLY. `btrim(body)` with one argument strips SPACES
  -- ONLY, so a body of tabs and newlines passed as non-empty and would have rendered
  -- as a blank bubble. Found by tests/sql/270 §G against the first implementation.
  constraint messages_body_not_empty
    check (char_length(btrim(body, app.message_whitespace())) > 0),
  constraint messages_body_len
    check (char_length(body) <= 4000)
);

create unique index messages_seq_key on app.messages (seq);

-- The pagination index. Descending, because history is read newest-first and the first
-- page is the one that must never need a sort.
create index messages_conversation_seq_idx
  on app.messages (conversation_id, seq desc);

-- Idempotence is enforced by the DATABASE, not by a read-then-write in the function. A
-- concurrent double-tap racing two transactions is exactly the case a check-first
-- implementation loses.
create unique index messages_idempotency_key
  on app.messages (conversation_id, sender_id, client_token);

comment on table app.messages is
  'PERSONAL DATA, and the most private content in the product. Purpose: the persistent
   conversation between two connected users (FDD B3 / C3). Retention class: `messages` in
   policy.retention — the period is POLICY DATA, per jurisdiction, never hardcoded, and a
   null period means the retention job refuses to run rather than assume one (rule 52).
   NEVER logged, in whole or in part (rule 50).';

comment on column app.messages.seq is
  'Monotonic order and the pagination cursor. Ordering is never derived from created_at:
   a timestamp tie would make order depend on a random uuid.';
comment on column app.messages.sender_id is
  'Always the authenticated caller. No function in this schema accepts a sender from a
   request body (rule 6).';
comment on column app.messages.body is
  'Message text. Never logged, never placed in an audit row, never included in an error
   message, never returned to anyone but the two participants (rule 50).';
comment on column app.messages.client_token is
  'Idempotency key, minted by the client per message and reused on retry. Enforced by
   messages_idempotency_key, not by a read-then-write.';

-- Defence in depth, and nothing more (rule 42). No policy, so no row is selectable by a
-- client even if the schema were ever exposed; the domain layer is the only reader.
alter table app.messages enable row level security;

-- ---------------------------------------------------------------- send eligibility
-- One function answers "may this person send into this conversation, and if not why",
-- and BOTH the send path and the header read use it. Two implementations of this rule
-- would drift, and the direction they would drift is a composer the client leaves
-- enabled after the server has stopped accepting.
--
-- The rule (rules 14, 16, 42, 63, 78):
--
--     a PERSISTENT, OPEN conversation  +  the caller is a participant
--   + an ACTIVE CONNECTION             +  BOTH participants interaction-eligible
--   + the pair is NOT blocked
--
-- Re-checked LIVE on every call. Stored is not current (rule 78): eligibility can be
-- removed between two messages, and a conversation that was sendable a minute ago is not
-- evidence that it is now.
create or replace function app.conversation_send_eligibility(
  p_actor           uuid,
  p_conversation_id uuid
)
returns table (permitted boolean, reason text, counterparty_id uuid, connection_id uuid)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_conv  app.conversations;
  v_other uuid;
  v_conn  app.connections;
begin
  select * into v_conv from app.conversations where id = p_conversation_id;

  -- A conversation that does not exist and one the caller is not in are the SAME answer.
  -- Which conversations exist is not something a caller may probe (TDD E2 disclosure
  -- parity), and the participant check is the authorization, not a convenience.
  if v_conv.id is null or not app.is_participant(p_conversation_id, p_actor) then
    return query select false, 'no_conversation', null::uuid, null::uuid;
    return;
  end if;

  -- Rule 16. A temporary conversation never becomes a chat surface, however it was
  -- reached — and it never mutates into one either (0007's trigger).
  if v_conv.scope <> 'persistent' then
    return query select false, 'not_persistent', null::uuid, null::uuid;
    return;
  end if;

  select p.user_id into v_other
    from app.conversation_participants p
   where p.conversation_id = p_conversation_id and p.user_id <> p_actor
   limit 1;

  if v_conv.closed_at is not null then
    return query select false, 'conversation_closed', v_other, null::uuid;
    return;
  end if;

  select * into v_conn
    from app.connections c
   where c.conversation_id = p_conversation_id
     and c.ended_at is null;

  if v_conn.id is null then
    return query select false, 'no_connection', v_other, null::uuid;
    return;
  end if;

  if not app.is_interactive(p_actor) then
    return query select false, 'sender_not_interactive', v_other, v_conn.id;
    return;
  end if;

  -- The counterparty's own state is NOT disclosed. One word covers "they cannot be
  -- messaged", whatever the cause — ineligible, deleted, or they blocked you — for the
  -- same reason `closed` covers four realities in `record_keep_talking` (rule 78) and
  -- `unavailable` covers them in `call_eligibility` (0046). A caller who learned which
  -- would learn that they were blocked, which is the one thing a block must not tell
  -- them.
  if v_other is null
     or not app.is_interactive(v_other)
     or app.pair_blocked(p_actor, v_other) then
    return query select false, 'unavailable', v_other, v_conn.id;
    return;
  end if;

  return query select true, null::text, v_other, v_conn.id;
end;
$fn$;

revoke all on function app.conversation_send_eligibility(uuid, uuid)
  from public, anon, authenticated;

comment on function app.conversation_send_eligibility is
  'The single authority on whether a message may be sent: persistent + open + participant
   + active connection + both interaction-eligible + not blocked (rules 14, 16, 63).
   Re-evaluated live on every send and every header read — stored is not current
   (rule 78). Every reason that could identify the counterparty state collapses to
   `unavailable`.';

-- ---------------------------------------------------------------- send
create or replace function app.send_message(
  p_actor           uuid,
  p_conversation_id uuid,
  p_body            text,
  p_client_token    uuid
)
returns table (message_id uuid, seq bigint, created_at timestamptz, deduped boolean)
language plpgsql
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_elig    record;
  -- The same explicit whitespace set as the constraint, from the same function, so the
  -- two can never disagree about what "empty" means.
  v_body    text := btrim(coalesce(p_body, ''), app.message_whitespace());
  v_existing app.messages;
  v_row     app.messages;
begin
  if p_client_token is null then
    raise exception 'a client token is required for idempotent send'
      using errcode = 'invalid_parameter_value';
  end if;

  select * into v_elig
    from app.conversation_send_eligibility(p_actor, p_conversation_id);

  if not v_elig.permitted then
    -- The REASON is raised, and it is one of the six vocabulary words above — never a
    -- message built from row values, which is how a body or a name reaches a response
    -- (the lesson of _shared/game.ts).
    raise exception 'send refused: %', v_elig.reason
      using errcode = 'insufficient_privilege';
  end if;

  if char_length(v_body) = 0 then
    raise exception 'message body is empty'
      using errcode = 'invalid_parameter_value';
  end if;

  -- REFUSED, never truncated. Silently cutting a message in half delivers something the
  -- sender did not write (rule 58's discipline applied to content).
  if char_length(v_body) > 4000 then
    raise exception 'message body exceeds the maximum length'
      using errcode = 'invalid_parameter_value';
  end if;

  -- The idempotent retry. Same token AND same body: the first send succeeded and its
  -- response was lost, so return what exists.
  select * into v_existing
    from app.messages m
   where m.conversation_id = p_conversation_id
     and m.sender_id = p_actor
     and m.client_token = p_client_token;

  if v_existing.id is not null then
    if v_existing.body = v_body then
      return query select v_existing.id, v_existing.seq, v_existing.created_at, true;
      return;
    end if;
    -- Same token, DIFFERENT body. Refused, not accepted as a second message and not
    -- treated as an edit: a token identifies one message, and the precedent is rule 78's
    -- answer lock — an identical retry is idempotent, a different one is a conflict.
    raise exception 'client token already used for a different message'
      using errcode = 'unique_violation';
  end if;

  insert into app.messages (conversation_id, sender_id, body, client_token)
  values (p_conversation_id, p_actor, v_body, p_client_token)
  returning * into v_row;

  return query select v_row.id, v_row.seq, v_row.created_at, false;
exception
  -- The concurrent double-tap: two transactions both passed the select above and the
  -- unique index caught the second. That is a successful idempotent retry, not an error.
  when unique_violation then
    select * into v_existing
      from app.messages m
     where m.conversation_id = p_conversation_id
       and m.sender_id = p_actor
       and m.client_token = p_client_token;
    if v_existing.id is not null and v_existing.body = v_body then
      return query select v_existing.id, v_existing.seq, v_existing.created_at, true;
      return;
    end if;
    raise;
end;
$fn$;

revoke all on function app.send_message(uuid, uuid, text, uuid)
  from public, anon, authenticated;

comment on function app.send_message is
  'The ONLY writer of app.messages. Sender is the authenticated caller, never a
   parameter. Idempotent on (conversation, sender, client_token): an identical retry
   returns the original with deduped = true, a DIFFERENT body on the same token is
   refused (the answer-lock precedent of rule 78). Over-length is refused, never
   truncated. Eligibility is re-read live on every call.';

-- ---------------------------------------------------------------- history
-- Cursor pagination (TDD). `p_before_seq` pages BACKWARD through history;
-- `p_after_seq` is the resume read — everything that arrived since the client last knew.
-- One function does both because they are the same query with a different bound, and
-- because a separate "new messages" function would be the one that forgot an
-- authorization check.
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
  -- Reading is authorized by PARTICIPATION, and by nothing else. Not by holding a
  -- connection id, not by having been a participant once — `is_participant` is the check
  -- and it is the same one the send path uses.
  if not app.is_participant(p_conversation_id, p_actor) then
    raise exception 'not a participant' using errcode = 'no_data_found';
  end if;

  -- An account that is not eligible is INERT (rules 14, 63): it cannot read a
  -- conversation any more than it can write one.
  if not app.is_interactive(p_actor) then
    raise exception 'not a participant' using errcode = 'no_data_found';
  end if;

  -- A BLOCKED pair's history is not served. The rows are RETAINED — nothing here
  -- deletes, and deletion is policy's business (rule 52) — but a conversation that can
  -- never continue is not a surface the client is handed back. This is deliberately not
  -- "deletion semantics", which the gate forbids inventing: the data is untouched.
  if exists (
    select 1 from app.conversation_participants p
     where p.conversation_id = p_conversation_id
       and p.user_id <> p_actor
       and app.pair_blocked(p_actor, p.user_id)
  ) then
    raise exception 'not a participant' using errcode = 'no_data_found';
  end if;

  return query
  select m.id, m.seq, m.sender_id, m.body, m.created_at
    from app.messages m
   where m.conversation_id = p_conversation_id
     and (p_before_seq is null or m.seq < p_before_seq)
     and (p_after_seq  is null or m.seq > p_after_seq)
   -- Backward paging takes the NEWEST below the cursor; a resume read takes the OLDEST
   -- above it. Taking the wrong end of a resume would silently drop the middle of a
   -- conversation whenever more than `limit` messages arrived while away.
   order by case when p_after_seq is null then m.seq end desc nulls last,
            case when p_after_seq is not null then m.seq end asc nulls last
   limit v_limit;
end;
$fn$;

revoke all on function app.list_messages(uuid, uuid, bigint, bigint, integer)
  from public, anon, authenticated;

comment on function app.list_messages is
  'Cursor-paginated history, authorized by participation and live age eligibility.
   p_before_seq pages backward (newest-first); p_after_seq is the resume read
   (oldest-first) so that a gap larger than the limit is filled from the correct end. A
   blocked pair history is NOT served; the rows are retained untouched, because deletion
   is policy data and no deletion semantics are invented here.';

-- ---------------------------------------------------------------- the header
-- Everything the conversation surface needs that is not a message: who it is, the
-- context line, and whether the composer may be enabled. The LAST of those is the point.
-- A client that decided for itself when to disable the composer would be deciding
-- eligibility (rule 6); this way the composer's state and the server's refusal come from
-- one answer.
create or replace function app.conversation_header(
  p_actor           uuid,
  p_conversation_id uuid
)
returns table (
  conversation_id  uuid,
  connection_id    uuid,
  counterparty_id  uuid,
  display_name     text,
  carried_level    app.intensity_level,
  origin_game_type app.game_type,
  scope            app.conversation_scope,
  closed           boolean,
  can_send         boolean,
  reason           text,
  latest_seq       bigint,
  -- The live match for this pair, for the restrained Play again action (rule 32,
  -- M3 2.10). It is the SERVER's pairing: a client that found "the match with the same
  -- counterparty" would be re-deriving a server relationship from two lists, and would
  -- be wrong the first time a match ended while a connection continued.
  match_id         uuid
)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_elig record;
  v_conv app.conversations;
begin
  select * into v_elig
    from app.conversation_send_eligibility(p_actor, p_conversation_id);

  -- `no_conversation` means "does not exist, or is not yours". Both get nothing: no row,
  -- so the endpoint answers 404 and the two are indistinguishable (TDD E2).
  if not v_elig.permitted and v_elig.reason = 'no_conversation' then
    return;
  end if;

  select * into v_conv from app.conversations where id = p_conversation_id;

  return query
  select v_conv.id,
         v_elig.connection_id,
         v_elig.counterparty_id,
         p.display_name,
         v_conv.carried_level,
         s.game_type,
         v_conv.scope,
         v_conv.closed_at is not null,
         v_elig.permitted,
         v_elig.reason,
         (select max(m.seq) from app.messages m where m.conversation_id = v_conv.id),
         -- Null is a REAL ANSWER and not an error: a match can end while a connection
         -- continues, and Play again is then unavailable rather than broken.
         (select mt.id from app.matches mt
           where mt.user_lo = least(p_actor, v_elig.counterparty_id)
             and mt.user_hi = greatest(p_actor, v_elig.counterparty_id)
             and mt.ended_at is null
           limit 1)
    from app.conversations c
    left join app.users other on other.id = v_elig.counterparty_id
    left join app.profiles p on p.user_id = other.id
    left join app.game_sessions s on s.id = v_conv.origin_session_id
   where c.id = p_conversation_id;
end;
$fn$;

revoke all on function app.conversation_header(uuid, uuid)
  from public, anon, authenticated;

comment on function app.conversation_header is
  'The conversation context, and the authoritative answer to whether the composer may be
   enabled. `can_send` + `reason` come from app.conversation_send_eligibility, so the
   composer state and the server refusal are the same decision rather than two that can
   disagree (rule 6). A conversation that does not exist and one that is not the caller
   both return no row. `match_id` is the live match for the restrained Play again action,
   null when none remains. Nothing about the counterparty beyond the shared display name
   and the collapsed `reason` is disclosed (TDD E2).

   Plan a date is deliberately NOT served here: the date-plan domain layer does not exist
   (0007 has the tables; no functions, no endpoints). A control that does nothing is worse
   than a surface that does not claim it, so the action is absent rather than dead.';

commit;
