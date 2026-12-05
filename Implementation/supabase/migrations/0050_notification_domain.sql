-- 0050 — M8-C: the notification domain layer, and the producers that feed it.
--
-- The shape: enqueue inside the producing transaction, dispatch outside it.
--
--   send_message / create_connection_for_pair
--        -> app.notify_* (SWALLOWS ITS OWN ERRORS)
--             -> app.enqueue_notification  -> a `pending` row with a deliver_after
--   worker -> app.claim_notifications      -> re-checks suppression at DELIVERY time
--          -> provider
--          -> app.complete_notification
--
-- WHY ENQUEUE IS IN-TRANSACTION AND DISPATCH IS NOT. A row written in the same
-- transaction as the message cannot disagree with it: there is no "the message was sent
-- but nothing was queued" state, and no second write path to go wrong. Delivery, which
-- depends on a provider outside Canada and outside our control, must not be able to hold
-- that transaction open or roll it back — so it happens later, from a queue.
--
-- WHY `notify_*` SWALLOWS ERRORS. The product owner's instruction: "Notification failure
-- must not fail the underlying chat/connection transaction." The failure that hurts
-- someone is losing a message, not losing a push. So the enqueue runs inside a block that
-- cannot propagate, and a refusal leaves the message intact and un-notified.
--
-- SUPPRESSION IS CHECKED TWICE, and the second time is the one that matters: a connection
-- can close, a user can be blocked and an account can lose eligibility between scheduling
-- and delivery — which is a real window, because quiet hours can hold a notification for
-- hours.

begin;

-- ---------------------------------------------------------------- devices
create or replace function app.register_device_token(
  p_user     uuid,
  p_token    text,
  p_platform app.device_platform
)
returns uuid
language plpgsql
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_token text := btrim(coalesce(p_token, ''));
  v_id    uuid;
begin
  if char_length(v_token) = 0 then
    raise exception 'a device token is required'
      using errcode = 'invalid_parameter_value';
  end if;

  -- OWNERSHIP IS THE AUTHENTICATED CALLER'S, and a token can have exactly one live owner.
  -- A device that signed out and signed in as somebody else presents the same provider
  -- token; without revoking the previous row, the next notification for the previous user
  -- lands on this person's lock screen. That is the cross-user reuse the gate names, and
  -- it is handled here rather than hoped against.
  update app.device_tokens
     set revoked_at = now(), revoke_reason = 'reassigned_to_another_user'
   where token = v_token
     and revoked_at is null
     and user_id <> p_user;

  -- Re-registration by the same user is a HEARTBEAT, not a new device. The provider
  -- re-issues a token periodically and the client re-registers on every launch; inserting
  -- each time would fan every notification out to a growing pile of dead rows.
  update app.device_tokens
     set last_seen_at = now(), platform = p_platform
   where token = v_token and user_id = p_user and revoked_at is null
  returning id into v_id;

  if v_id is not null then
    return v_id;
  end if;

  insert into app.device_tokens (user_id, token, platform)
  values (p_user, v_token, p_platform)
  returning id into v_id;

  return v_id;
end;
$fn$;

revoke all on function app.register_device_token(uuid, text, app.device_platform)
  from public, anon, authenticated;

comment on function app.register_device_token is
  'Registers or refreshes the caller''s device token. A token has exactly ONE live owner:
   re-registering under a different user revokes the previous row, so a signed-out
   device never receives the previous user''s notifications. Re-registration by the same
   user is a heartbeat, not a new device.';

create or replace function app.revoke_device_token(
  p_user   uuid,
  p_token  text,
  p_reason text default 'signed_out'
)
returns integer
language plpgsql
security definer
set search_path = app, pg_temp
as $fn$
declare v_n integer;
begin
  -- SCOPED TO THE CALLER. Revoking by token alone would let anybody holding a token
  -- silence somebody else's device.
  update app.device_tokens
     set revoked_at = now(), revoke_reason = coalesce(nullif(btrim(p_reason), ''), 'signed_out')
   where user_id = p_user
     and revoked_at is null
     and (p_token is null or token = btrim(p_token));
  get diagnostics v_n = row_count;
  return v_n;
end;
$fn$;

revoke all on function app.revoke_device_token(uuid, text, text)
  from public, anon, authenticated;

comment on function app.revoke_device_token is
  'Revokes one of the caller''s device tokens, or ALL of them when p_token is null — the
   sign-out case. Scoped to the caller: revoking by token alone would let anyone holding a
   token silence someone else''s device. Returns how many rows were revoked, so a caller
   can tell "nothing to do" from "it worked".';

-- ---------------------------------------------------------------- preferences
create or replace function app.set_notification_preferences(
  p_user        uuid,
  p_timezone    text    default null,
  p_quiet_start time    default null,
  p_quiet_end   time    default null,
  p_push_enabled boolean default null
)
returns table (timezone text, quiet_start time, quiet_end time, push_enabled boolean)
language plpgsql
security definer
set search_path = app, pg_temp
as $fn$
begin
  if p_timezone is not null then
    -- Validated HERE as well as by the trigger, so the caller gets a 400 naming the
    -- parameter rather than a constraint violation classified after the fact.
    if not exists (select 1 from pg_timezone_names z where z.name = p_timezone) then
      raise exception 'unknown timezone'
        using errcode = 'invalid_parameter_value';
    end if;
    update app.users set timezone = p_timezone where id = p_user;
  end if;

  -- A quiet window is a PAIR or neither. Setting one half would be a policy nobody chose,
  -- and the table constraint refuses it anyway — this names it.
  if (p_quiet_start is null) <> (p_quiet_end is null) then
    raise exception 'a quiet window needs both a start and an end'
      using errcode = 'invalid_parameter_value';
  end if;

  insert into app.notification_preferences as n
    (user_id, quiet_start, quiet_end, push_enabled)
  values (p_user, p_quiet_start, p_quiet_end, coalesce(p_push_enabled, true))
  on conflict (user_id) do update
     set quiet_start  = case when p_quiet_start is null and p_quiet_end is null
                             then n.quiet_start else p_quiet_start end,
         quiet_end    = case when p_quiet_start is null and p_quiet_end is null
                             then n.quiet_end else p_quiet_end end,
         push_enabled = coalesce(p_push_enabled, n.push_enabled),
         updated_at   = now();

  return query
  select u.timezone, n.quiet_start, n.quiet_end, n.push_enabled
    from app.users u
    left join app.notification_preferences n on n.user_id = u.id
   where u.id = p_user;
end;
$fn$;

revoke all on function app.set_notification_preferences(uuid, text, time, time, boolean)
  from public, anon, authenticated;

comment on function app.set_notification_preferences is
  'Sets the caller''s timezone and quiet window. Every parameter is optional and a null
   LEAVES THE STORED VALUE ALONE rather than clearing it — a client that sends only a
   timezone on launch must not wipe a quiet window the person set. Clearing the window is
   a separate call with an explicit pair.';

-- A dedicated clear, because `null means leave alone` above cannot also mean `remove`.
create or replace function app.clear_quiet_hours(p_user uuid)
returns void
language sql
security definer
set search_path = app, pg_temp
as $$
  update app.notification_preferences
     set quiet_start = null, quiet_end = null, updated_at = now()
   where user_id = p_user;
$$;

revoke all on function app.clear_quiet_hours(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- suppression
-- The single authority on whether a notification may exist, evaluated at schedule time
-- AND again at delivery. Same discipline as app.conversation_send_eligibility: two
-- implementations of this rule would drift, and the direction they drift is a push that
-- arrives after a block.
create or replace function app.notification_permitted(
  p_recipient      uuid,
  p_actor          uuid,
  p_conversation_id uuid,
  p_connection_id   uuid
)
returns boolean
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare v_ended timestamptz; v_scope app.conversation_scope; v_closed timestamptz;
begin
  -- Rules 14 and 63: an account that is not age eligible is inert, and that includes
  -- being notified.
  if not app.is_interactive(p_recipient) then return false; end if;

  -- Push turned off is a decision, not a preference to weigh.
  if exists (select 1 from app.notification_preferences n
              where n.user_id = p_recipient and not n.push_enabled) then
    return false;
  end if;

  if p_actor is not null then
    if p_actor = p_recipient then return false; end if;
    -- A BLOCK SUPPRESSES IN BOTH DIRECTIONS, like everything else about a blocked pair.
    if app.pair_blocked(p_recipient, p_actor) then return false; end if;
    if not app.is_interactive(p_actor) then return false; end if;
  end if;

  if p_connection_id is not null then
    select c.ended_at into v_ended from app.connections c where c.id = p_connection_id;
    if v_ended is not null then return false; end if;
  end if;

  if p_conversation_id is not null then
    select c.scope, c.closed_at into v_scope, v_closed
      from app.conversations c where c.id = p_conversation_id;
    -- A closed conversation cannot receive a message, so a notification pointing at one
    -- would deep-link to a surface that refuses the caller.
    if v_closed is not null then return false; end if;
    if v_scope is distinct from 'persistent' then return false; end if;
    -- And the recipient must still be in it.
    if not app.is_participant(p_conversation_id, p_recipient) then return false; end if;
  end if;

  return true;
end;
$fn$;

revoke all on function app.notification_permitted(uuid, uuid, uuid, uuid)
  from public, anon, authenticated;

comment on function app.notification_permitted is
  'Whether a notification may exist for this recipient: eligible, push enabled, not
   blocked either way, the connection live, the conversation persistent and open, and the
   recipient still a participant. Evaluated at schedule time AND AGAIN at delivery, because
   quiet hours can hold a notification for hours and any of these can change in between.';

-- ---------------------------------------------------------------- enqueue
create or replace function app.enqueue_notification(
  p_recipient       uuid,
  p_class           app.notification_class,
  p_dedupe_key      text,
  p_actor           uuid default null,
  p_conversation_id uuid default null,
  p_connection_id   uuid default null,
  p_at              timestamptz default now()
)
returns uuid
language plpgsql
security definer
set search_path = app, pg_temp
as $fn$
declare v_id uuid;
begin
  if not app.notification_permitted(p_recipient, p_actor, p_conversation_id, p_connection_id) then
    return null;
  end if;

  insert into app.notifications
    (recipient_id, class, actor_id, conversation_id, connection_id,
     dedupe_key, deliver_after)
  values
    (p_recipient, p_class, p_actor, p_conversation_id, p_connection_id,
     p_dedupe_key,
     -- THE RECIPIENT'S zone, from the stored value. There is no parameter on this
     -- function that could carry the sender's (TDD B8).
     app.next_delivery_time(p_recipient, p_at))
  -- IDEMPOTENT. A retried send that was itself idempotent must not produce a second
  -- notification, and the key is the message id, so it cannot.
  on conflict (recipient_id, dedupe_key) do nothing
  returning id into v_id;

  return v_id;
end;
$fn$;

revoke all on function app.enqueue_notification(
  uuid, app.notification_class, text, uuid, uuid, uuid, timestamptz)
  from public, anon, authenticated;

-- ---------------------------------------------------------------- the producers
-- Each wraps the enqueue so that a notification failure CANNOT fail the transaction that
-- produced the thing being notified about.
create or replace function app.notify_new_message(p_message_id uuid)
returns void
language plpgsql
security definer
set search_path = app, pg_temp
as $fn$
declare m app.messages; v_other uuid;
begin
  begin
    select * into m from app.messages where id = p_message_id;
    if m.id is null then return; end if;

    select p.user_id into v_other
      from app.conversation_participants p
     where p.conversation_id = m.conversation_id and p.user_id <> m.sender_id
     limit 1;
    if v_other is null then return; end if;

    perform app.enqueue_notification(
      p_recipient       => v_other,
      p_class           => 'chat.message',
      -- The MESSAGE ID is the key, so an idempotent resend of the same message produces
      -- the same notification row rather than a second one.
      p_dedupe_key      => 'chat.message:' || p_message_id::text,
      p_actor           => m.sender_id,
      p_conversation_id => m.conversation_id,
      p_connection_id   => (select c.id from app.connections c
                             where c.conversation_id = m.conversation_id
                               and c.ended_at is null),
      p_at              => m.created_at);
  exception when others then
    -- DELIBERATELY SWALLOWED, and deliberately silent. The message stands whether or not
    -- anybody could be told about it; the reverse would lose what somebody wrote because
    -- a queue row would not insert. Nothing is logged here because this runs inside the
    -- message transaction and there is no field it could log that rule 50 permits beyond
    -- ids the dispatcher already records.
    return;
  end;
end;
$fn$;

revoke all on function app.notify_new_message(uuid) from public, anon, authenticated;

create or replace function app.notify_connection_created(p_connection_id uuid)
returns void
language plpgsql
security definer
set search_path = app, pg_temp
as $fn$
declare c app.connections;
begin
  begin
    select * into c from app.connections where id = p_connection_id;
    if c.id is null then return; end if;

    -- BOTH participants. A mutual outcome is the one Keep Talking result that is not
    -- private — rule 75 binds "You're both Twinnin!" to exactly this state — so telling
    -- both of them discloses nothing that the result itself does not.
    perform app.enqueue_notification(
      p_recipient => c.user_a, p_class => 'connection.created',
      p_dedupe_key => 'connection.created:' || c.id::text,
      p_actor => c.user_b, p_conversation_id => c.conversation_id,
      p_connection_id => c.id);
    perform app.enqueue_notification(
      p_recipient => c.user_b, p_class => 'connection.created',
      p_dedupe_key => 'connection.created:' || c.id::text,
      p_actor => c.user_a, p_conversation_id => c.conversation_id,
      p_connection_id => c.id);
  exception when others then
    return;
  end;
end;
$fn$;

revoke all on function app.notify_connection_created(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- dispatch
-- Claims due notifications and returns everything the worker needs to build a payload.
--
-- The payload text is resolved HERE, from a reviewed template in the RECIPIENT's locale
-- plus the actor's display name. The worker receives a finished title and body and has no
-- access to a message, so there is no path by which it could put one in a push.
create or replace function app.claim_notifications(
  p_limit integer default 50,
  p_now   timestamptz default now()
)
returns table (
  notification_id uuid,
  recipient_id    uuid,
  class           app.notification_class,
  conversation_id uuid,
  connection_id   uuid,
  locale          text,
  title           text,
  body            text,
  device_tokens   text[],
  platforms       text[]
)
language plpgsql
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_limit integer := least(greatest(coalesce(p_limit, 50), 1), 200);
  v_ids   uuid[];
begin
  -- THREE STATEMENTS, NOT ONE QUERY WITH THREE CTEs.
  --
  -- The first version claimed and then suppressed in a single statement using two
  -- data-modifying CTEs over the same rows. PostgreSQL does not support updating the same
  -- row twice in one statement: the second update silently affected NOTHING, and a
  -- notification for a blocked pair was handed to the dispatcher. It failed silently and
  -- in the safe-looking direction, which is why the suite asserts the outcome rather than
  -- the shape of the query.

  -- 1. CLAIM. `skip locked` so two workers never take the same row.
  with due as (
    select n.id
      from app.notifications n
     where n.state = 'pending'
       and n.deliver_after <= p_now
     order by n.deliver_after
     for update skip locked
     limit v_limit
  )
  update app.notifications n
     set claimed_at = p_now, attempts = n.attempts + 1
    from due
   where n.id = due.id;

  select array_agg(n.id) into v_ids
    from app.notifications n
   where n.claimed_at = p_now and n.state = 'pending';

  if v_ids is null then
    return;
  end if;

  -- 2. RE-CHECK AT DELIVERY TIME, which is the check that matters. Quiet hours can hold a
  -- notification for hours, and in that window a connection can close, a block can happen
  -- and an account can lose eligibility. A row that is no longer permitted is marked
  -- `suppressed` rather than sent, and rather than deleted — the record that it was
  -- scheduled and withheld is worth more than a tidy table.
  update app.notifications n
     set state = 'suppressed', delivered_at = p_now
   where n.id = any(v_ids)
     and not app.notification_permitted(
           n.recipient_id, n.actor_id, n.conversation_id, n.connection_id);

  -- 3. BUILD THE PAYLOAD for what survived.
  return query
  select c.id,
         c.recipient_id,
         c.class,
         c.conversation_id,
         c.connection_id,
         u.locale,
         -- The ONLY substitution: the actor's display name. A missing template yields a
         -- null title, which the worker treats as undeliverable rather than sending a
         -- sentence with a hole in it.
         case when t.title is null then null
              else replace(t.title, '{name}', coalesce(p.display_name, '')) end,
         case when t.body is null then null
              else replace(t.body, '{name}', coalesce(p.display_name, '')) end,
         coalesce(array_agg(d.token) filter (where d.token is not null), '{}'),
         coalesce(array_agg(d.platform::text) filter (where d.token is not null), '{}')
    from app.notifications c
    join app.users u on u.id = c.recipient_id
    left join app.users actor on actor.id = c.actor_id
    left join app.profiles p on p.user_id = actor.id
    -- The RECIPIENT's locale, never the sender's (FDD A7), and only a REVIEWED rendering.
    -- No fallback to another locale: serving a French user an English notification is the
    -- machine-translation shortcut in a different coat (rules 9, 10).
    left join app.notification_templates t
           on t.class = c.class and t.locale = u.locale and t.status = 'reviewed'
    left join app.device_tokens d
           on d.user_id = c.recipient_id and d.revoked_at is null
   where c.id = any(v_ids)
     and c.state = 'pending'
   group by c.id, c.recipient_id, c.class, c.conversation_id, c.connection_id,
            u.locale, t.title, t.body, p.display_name;
end;
$fn$;

revoke all on function app.claim_notifications(integer, timestamptz)
  from public, anon, authenticated;

comment on function app.claim_notifications is
  'Claims due notifications for a worker, re-checking suppression at DELIVERY time and
   resolving the payload text from a REVIEWED template in the recipient''s locale.
   `for update skip locked` so two workers never claim the same row. The worker receives a
   finished title and body and has no access to a message, an answer or a chemistry value
   — there is no path by which it could put one in a push (rule 50).';

create or replace function app.complete_notification(
  p_id         uuid,
  p_ok         boolean,
  p_error_code text default null
)
returns void
language plpgsql
security definer
set search_path = app, pg_temp
as $fn$
begin
  update app.notifications
     -- Cast explicitly: a CASE over string literals is `text`, and assigning text to an
     -- enum column is refused rather than coerced.
     set state = (case when p_ok then 'sent' else 'failed' end)::app.notification_state,
         delivered_at = now(),
         -- A CODE, never a provider message: a provider payload can echo back a device
         -- token or a request body (0011's lesson, applied here).
         last_error_code = case when p_ok then null
                                else left(coalesce(p_error_code, 'unknown'), 64) end
   where id = p_id;
end;
$fn$;

revoke all on function app.complete_notification(uuid, boolean, text)
  from public, anon, authenticated;

-- Provider rejection of a token is the signal that a device is gone. Revoking it here
-- rather than leaving it is what keeps the fan-out from growing a tail of dead devices.
create or replace function app.revoke_rejected_token(p_token text, p_reason text)
returns void
language sql
security definer
set search_path = app, pg_temp
as $$
  update app.device_tokens
     set revoked_at = now(),
         revoke_reason = left(coalesce(nullif(btrim(p_reason), ''), 'provider_rejected'), 64)
   where token = p_token and revoked_at is null;
$$;

revoke all on function app.revoke_rejected_token(text, text) from public, anon, authenticated;

-- ---------------------------------------------------------------- wire the producers in
-- 0047's body, UNCHANGED except for the notify call after the insert.
--
-- Reproduced rather than rewritten, for the same reason as the function below it: a
-- `create or replace` replaces the WHOLE body, and a tidier retyping is how the
-- whitespace helper, the dedupe branch or the concurrent-insert handler quietly changes.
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

  -- M8-C. In the same transaction as the message, and UNABLE TO FAIL IT:
  -- `notify_new_message` swallows its own errors. The failure that hurts somebody is
  -- losing what they wrote, not losing a push.
  --
  -- Not reached on the idempotent-retry branch above, and it would not matter if it
  -- were: the enqueue is keyed on the message id, so a retry is a no-op rather than a
  -- second notification.
  perform app.notify_new_message(v_row.id);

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

-- 0044's body, UNCHANGED except for the notify call at the end.
--
-- Reproduced rather than rewritten on purpose: it carries the block guard, the
-- reconnect-after-ending path and the exact audit payload, and a tidier rewrite would
-- have quietly dropped the reconnect case. A `create or replace` replaces the whole body,
-- so the whole body has to be right.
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

  -- M8-C. Both participants, in the same transaction, and UNABLE TO FAIL IT:
  -- `notify_connection_created` swallows its own errors, because a connection must stand
  -- whether or not anybody could be told about it.
  --
  -- Both of them, because a mutual outcome is the one Keep Talking result that is not
  -- private — rule 75 binds "You're both Twinnin!" to exactly this state, so telling both
  -- discloses nothing the result itself does not.
  perform app.notify_connection_created(v_connection_id);

  return v_connection_id;
end;
$fn$;

revoke all on function app.create_connection_for_pair(uuid) from public, anon, authenticated;

commit;
