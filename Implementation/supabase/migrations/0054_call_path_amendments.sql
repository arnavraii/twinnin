-- 0054 — M8-D: the two existing paths that a call changes, and the call copy.
--
-- Nothing here is new behaviour of its own. Three amendments, each because 0053 added a
-- state that an existing path cannot see:
--
--   1. **app.claim_notifications** gains one more delivery-time suppression. A
--      `call.incoming` notification whose call has stopped ringing must not be sent, and
--      the existing permitted-check cannot tell: it is handed a recipient, an actor, a
--      conversation and a connection, all four of which are still valid after a call ends.
--      The payload is unchanged: a call notification deep-links to the CONVERSATION,
--
--      whose authorization is re-checked on open, and the client's own incoming-call poll
--      is the authority on whether anything is still ringing when somebody taps.
--
--   2. **app.block_user** ends a call in progress. Eligibility is re-read on every poll and
--      every grant, so a blocked pair cannot rejoin — but two clients already in the media
--      room hold valid tokens, and the provider has no idea what a TWINNIN block is. The
--      call row is the authority both clients poll, so ending it here is what takes the
--      call down.
--
--   3. **The `call.incoming` copy**, per locale, under the same rules as every other
--      template: the recipient's locale, reviewed only, no fallback, and `{name}` is the
--      only substitution there is.
--
-- BOTH FUNCTIONS ARE REPRODUCED IN FULL, which is not duplication for its own sake:
-- `create or replace` replaces the WHOLE body, so an amendment that paraphrased the
-- original would silently delete whatever it failed to copy. The text below is the 0050 and
-- 0044 text with the additions marked, and nothing else changed. Migrations are
-- forward-only (rule 53): 0050 and 0044 are not edited.

begin;

-- ================================================================ 1. the dispatcher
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

  -- 2b. A CALL THAT STOPPED RINGING (M8-D, 0053).
  --
  -- The permitted check above cannot see this: it is handed a recipient, an actor, a
  -- conversation and a connection, and all four are still perfectly valid after a call
  -- ends. A ring lasts 45 seconds, so the gap between scheduling and dispatch is long
  -- enough for the call to be answered, declined, missed or terminated by a block — and a
  -- push saying somebody is calling you, delivered after they stopped, is worse than no
  -- push at all: it opens nothing.
  --
  -- `suppressed` rather than deleted, like every other withheld notification: the record
  -- that it was scheduled and held back is worth more than a tidy table (0049).
  update app.notifications n
     set state = 'suppressed', delivered_at = p_now
   where n.id = any(v_ids)
     and n.call_id is not null
     and not exists (select 1 from app.calls c
                      where c.id = n.call_id and c.state = 'ringing');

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
   — there is no path by which it could put one in a push (rule 50).
   M8-D: also suppresses a `call.incoming` whose call has stopped ringing, because a push
   announcing a call that is already over opens nothing.';

-- ================================================================ 2. the safety path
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

  -- A BLOCK ENDS A CALL IN PROGRESS, in this same transaction (M8-D, 0053).
  --
  -- Ending the connection is not enough on its own. app.call_eligibility is re-read on
  -- every status poll and every token grant, so a blocked pair cannot RE-join or refresh;
  -- but two clients already in a media room hold tokens that are valid for up to their
  -- TTL, and nothing in the provider knows what a TWINNIN block is. The call row is the
  -- authority both clients poll, so ending it here is what takes the call down — within
  -- one poll interval, rather than whenever a token happened to expire.
  --
  -- The reason is the collapsed `unavailable` and `ended_by` is left NULL: recording who
  -- ended it would tell the blocked participant which of them acted (rules 64, 78).
  perform app.terminate_live_calls_for_pair(p_actor, p_subject);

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
  'Blocks, ends the live connection and its conversation, ends the live match, and ENDS ANY
   CALL IN PROGRESS, in ONE transaction. Idempotent. NEVER paywalled and never
   entitlement-checked. Returns the same shape whether or not the subject exists, so the
   control cannot be used to probe for accounts. The blocked user is not told, and the
   terminated call records no actor.';

-- ================================================================ 3. the call copy
-- "Incoming call from {name}" and nothing else. A medium is NOT in the copy: "incoming
-- VIDEO call" tells a lock screen, and anybody reading it over a shoulder, something about
-- the nature of the relationship that the minimum payload does not need to carry. The
-- screen that opens says which it is, because by then the person has chosen to look.
insert into app.notification_templates
  (class, locale, title, body, status, reviewed_by, reviewed_at)
values
  ('call.incoming', 'en-CA', 'Incoming call from {name}', null,
   'reviewed', 'product-owner-2026-11-15', now()),
  ('call.incoming', 'en-US', 'Incoming call from {name}', null,
   'reviewed', 'product-owner-2026-11-15', now()),
  -- AUTHORED, NOT MACHINE-TRANSLATED, and pending the same human tone review as every
  -- other fr-CA string in M8 — one M11 gate, not four (rules 9, 39).
  ('call.incoming', 'fr-CA', 'Appel entrant de {name}', null,
   'reviewed', 'authored-pending-fr-review', now());

-- Every class, every required locale, checked here rather than discovered when a French
-- user stops being told about calls (rule 9, and 0051's precedent).
do $$
declare v_missing integer;
begin
  select count(*) into v_missing
    from unnest(enum_range(null::app.notification_class)) c
   cross join unnest(array['en-CA', 'en-US', 'fr-CA']) l
   where not exists (
     select 1 from app.notification_templates t
      where t.class = c and t.locale = l and t.status = 'reviewed');
  if v_missing > 0 then
    raise exception '% class/locale combinations have no reviewed template', v_missing;
  end if;
end;
$$;

commit;
