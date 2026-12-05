-- 0113_in_call_games_and_reactions.sql — M11-H, product owner decisions 2026-11-26.
--
-- 1. THE FOUR TIMINGS ARE APPROVED (decision 2). They stay policy rows, never compiled in; only their status moves
--    from provisional to approved, with the decision recorded beside them.
--
-- 2. IN-CALL GAMES (decision 5). The five existing games, played inside an active call. Nothing new about how a
--    game is played: an in-call game is an ordinary invitation -> session through the SAME domain functions
--    (invite_to_game, respond_to_game_invitation), with the call recorded beside it so the call surface can find
--    the game and both participants stay on the same server-held session. Consequences, all deliberate:
--      * every rule of a game still holds — Icebreaker start (rule 15), both ready, round construction re-checks,
--        answer lock, reveal only on both answers;
--      * the CALL IS UNTOUCHED: nothing here reads or writes the media key, the room, the token grant or the call's
--        state. Ending a game cannot end a call, and a call ending leaves the game resumable (turn-based, server-held);
--      * the invitation still needs a live match and both people interactive and unrestricted — a call is not a
--        second route around the play gate.
--
-- 3. REACTIONS (decision 3). Four fixed TEXT reactions — never emoji (rule 29), never free text before a mutual Keep
--    Talking. A reaction exists only for a REVEALED round (both answered), so it can never hint at an answer before
--    the reveal. One per person per round; changing it replaces it. No counts, no totals (rule 25).
--
-- 4. GAME NOW "PLAYER FOUND" PUSH (FDD 5.14). Content-free: the template names nobody and no game. It is withdrawn
--    at DELIVERY if the card is no longer open for that person (decided, started, closed or past its window), so a
--    push can never arrive after the moment it describes, and its absence or presence says nothing about the other
--    person's decision — it is sent to both at pairing time, before anybody has decided anything (rule 29).

begin;

-- ---------------------------------------------------------------- 1. approved timings
update policy.escalation_settings
   set provisional = false,
       decision_ref = 'Product owner M11-H decision 2026-11-26: approved (escalation after 3 completed rounds)';
update policy.game_now_settings
   set provisional = false,
       decision_ref = 'Product owner M11-H decision 2026-11-26: approved (search 10 min, card 45 s, cooldown 24 h)';

-- ---------------------------------------------------------------- 2. in-call games
alter table app.game_invitations
  add column call_id uuid null references app.calls (id) on delete set null;
alter table app.game_sessions
  add column call_id uuid null references app.calls (id) on delete set null;
comment on column app.game_invitations.call_id is
  'The call this invitation was sent from, if any (in-call games). Opaque; set only by app.invite_in_call.';
comment on column app.game_sessions.call_id is
  'The call this session started in, if any. A pointer for the call surface — the session never depends on the
   call staying up, and the call never depends on the session.';

-- The session inherits the invitation's call at acceptance. A trigger rather than a fourth copy of
-- respond_to_game_invitation: the acceptance path stays exactly the one every other game uses.
create or replace function app.game_session_inherits_call()
returns trigger
language plpgsql
security definer
set search_path = app, pg_temp
as $fn$
begin
  if new.status = 'accepted' and new.call_id is not null and new.session_id is not null then
    update app.game_sessions set call_id = new.call_id where id = new.session_id and call_id is null;
  end if;
  return new;
end;
$fn$;
revoke all on function app.game_session_inherits_call() from public, anon, authenticated;

create trigger game_invitations_session_inherits_call
  after update of status on app.game_invitations
  for each row execute function app.game_session_inherits_call();

-- The pair of a call the actor is CONNECTED on, or nothing. One shape for "not yours", "not connected" and "does not
-- exist" (TDD E2 disclosure parity).
create or replace function app.connected_call_pair(p_actor uuid, p_call uuid)
returns table (user_lo uuid, user_hi uuid)
language sql
stable
security definer
set search_path = app, pg_temp
as $fn$
  select least(c.initiator_id, c.recipient_id), greatest(c.initiator_id, c.recipient_id)
    from app.calls c
   where c.id = p_call
     and c.state = 'connected'
     and p_actor in (c.initiator_id, c.recipient_id);
$fn$;
revoke all on function app.connected_call_pair(uuid, uuid) from public, anon, authenticated;

-- What the call surface shows: whether a game can be offered, the pending invitation (and whose it is), and the
-- active session. `available` collapses every refusal into one false (rule 64: a counterparty's eligibility or
-- restriction is never a readable property).
create or replace function app.call_game_state(p_actor uuid, p_call uuid)
returns table (available boolean, invitation_id uuid, invitation_game app.game_type, invited_by_me boolean,
               session_id uuid, session_game app.game_type)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
#variable_conflict use_column
declare v_lo uuid; v_hi uuid; v_other uuid; v_ok boolean; v_inv app.game_invitations; v_s app.game_sessions;
begin
  select p.user_lo, p.user_hi into v_lo, v_hi from app.connected_call_pair(p_actor, p_call) p;
  if v_lo is null then
    return query select false, null::uuid, null::app.game_type, null::boolean, null::uuid, null::app.game_type;
    return;
  end if;
  v_other := case when v_lo = p_actor then v_hi else v_lo end;

  v_ok := app.is_interactive(p_actor) and app.is_interactive(v_other)
          and not app.restricted_for(p_actor, 'play.participate')
          and not app.restricted_for(v_other, 'play.participate')
          and exists (select 1 from app.matches m
                       where m.user_lo = v_lo and m.user_hi = v_hi and m.ended_at is null);

  select * into v_s from app.game_sessions s
   where s.user_lo = v_lo and s.user_hi = v_hi and s.status = 'active'
   order by s.created_at desc limit 1;

  select i.* into v_inv from app.game_invitations i
    join app.matches m on m.id = i.match_id
   where m.user_lo = v_lo and m.user_hi = v_hi and i.status = 'pending'
   order by i.created_at desc limit 1;

  return query select v_ok,
                      case when v_ok then v_inv.id end,
                      case when v_ok then v_inv.game_type end,
                      case when v_ok and v_inv.id is not null then v_inv.inviter_id = p_actor end,
                      case when v_ok then v_s.id end,
                      case when v_ok then v_s.game_type end;
end;
$fn$;
revoke all on function app.call_game_state(uuid, uuid) from public, anon, authenticated;

-- Invite the person you are on a call with. The SAME invite_to_game path, which re-checks the match, both people's
-- eligibility and restriction, and refuses a second active session for the pair. Idempotent while an invitation
-- from this pair is still pending: two taps, or both people tapping at once, give one invitation, never two.
create or replace function app.invite_in_call(p_actor uuid, p_call uuid, p_game app.game_type)
returns uuid
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare v_lo uuid; v_hi uuid; v_match uuid; v_id uuid;
begin
  select p.user_lo, p.user_hi into v_lo, v_hi from app.connected_call_pair(p_actor, p_call) p;
  if v_lo is null then
    raise exception 'no such live call' using errcode = 'no_data_found';
  end if;

  select m.id into v_match from app.matches m
   where m.user_lo = v_lo and m.user_hi = v_hi and m.ended_at is null
   for update;
  if v_match is null then
    raise exception 'this match cannot start a game' using errcode = 'insufficient_privilege';
  end if;

  select i.id into v_id from app.game_invitations i
   where i.match_id = v_match and i.status = 'pending'
   order by i.created_at desc limit 1;
  if v_id is not null then
    return v_id;
  end if;

  select t.invitation_id into v_id from app.invite_to_game(p_actor, v_match, p_game) t;
  update app.game_invitations set call_id = p_call where id = v_id;
  return v_id;
end;
$fn$;
revoke all on function app.invite_in_call(uuid, uuid, app.game_type) from public, anon, authenticated;

-- ---------------------------------------------------------------- 3. reactions
create type app.round_reaction as enum ('surprised', 'see_your_point', 'keep_going', 'was_fun');
comment on type app.round_reaction is
  'The four approved text reactions (product owner, 2026-11-26): "That surprised me", "I see your point", "Let''s keep
   going", "That was fun". Keys, never text — the client renders them in each reader''s language. No emoji (rule 29),
   and none of them is negative (rules 24, 36).';

create table app.round_reactions (
  session_id  uuid not null,
  round_index integer not null,
  user_id     uuid not null references app.users (id) on delete cascade,
  reaction    app.round_reaction not null,
  reacted_at  timestamptz not null default now(),
  primary key (session_id, round_index, user_id),
  foreign key (session_id, round_index) references app.game_rounds (session_id, round_index) on delete cascade
);
comment on table app.round_reactions is
  'PL-22. One fixed reaction per person per REVEALED round. Personal data (shared with the other participant). It never
   reaches an operational log (rule 50: log.ts denies the field family).';

alter table app.round_reactions enable row level security;
create policy round_reactions_select_own on app.round_reactions for select to authenticated
  using (user_id = app.current_user_id());

insert into privacy.table_inventory (table_name, personal, subject, data_category, purpose, on_user_delete, disposition)
values ('app.round_reactions', true, 'shared', 'match_and_game',
        'a participant''s fixed reaction to a revealed game round (PL-22)', 'cascade', 'pending_policy');
insert into privacy.export_rules (table_name, mode, own_filter, columns, reason) values
  ('app.round_reactions', 'own_rows', 't.user_id = $1', array['session_id', 'round_index', 'reaction', 'reacted_at'],
   'their own reactions ONLY — never the other participant''s');

-- Records (or replaces) the caller's reaction. Refused unless the round is REVEALED — both participants answered —
-- so a reaction can never be sent, or seen, before the reveal. Re-checks the play gate on both sides now.
create or replace function app.react_to_round(p_actor uuid, p_session uuid, p_round integer,
                                              p_reaction app.round_reaction)
returns text
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare v_s app.game_sessions; v_other uuid;
begin
  select * into v_s from app.game_sessions s
   where s.id = p_session and p_actor in (s.user_lo, s.user_hi);
  if v_s.id is null then
    raise exception 'no such game session' using errcode = 'no_data_found';
  end if;
  v_other := case when v_s.user_lo = p_actor then v_s.user_hi else v_s.user_lo end;

  if not app.is_interactive(p_actor) or not app.is_interactive(v_other)
     or app.restricted_for(p_actor, 'play.participate') or app.restricted_for(v_other, 'play.participate')
     or app.pair_blocked(p_actor, v_other) then
    raise exception 'session not permitted' using errcode = 'insufficient_privilege';
  end if;

  if (select count(*) from app.game_answers a
       where a.session_id = p_session and a.round_index = p_round) < 2 then
    raise exception 'round not revealed' using errcode = 'invalid_parameter_value';
  end if;

  insert into app.round_reactions (session_id, round_index, user_id, reaction)
  values (p_session, p_round, p_actor, p_reaction)
  on conflict (session_id, round_index, user_id)
  do update set reaction = excluded.reaction, reacted_at = now();
  return 'recorded';
end;
$fn$;
revoke all on function app.react_to_round(uuid, uuid, integer, app.round_reaction) from public, anon, authenticated;

-- Both reactions to one round. The other person's is returned only for a revealed round (which is the only kind that
-- can hold one) — the check is repeated rather than assumed.
create or replace function app.round_reactions_for(p_actor uuid, p_session uuid, p_round integer)
returns table (mine app.round_reaction, theirs app.round_reaction)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare v_s app.game_sessions; v_other uuid; v_revealed boolean;
begin
  select * into v_s from app.game_sessions s
   where s.id = p_session and p_actor in (s.user_lo, s.user_hi);
  if v_s.id is null then
    raise exception 'no such game session' using errcode = 'no_data_found';
  end if;
  v_other := case when v_s.user_lo = p_actor then v_s.user_hi else v_s.user_lo end;
  v_revealed := (select count(*) from app.game_answers a
                  where a.session_id = p_session and a.round_index = p_round) >= 2;
  return query
  select (select r.reaction from app.round_reactions r
           where r.session_id = p_session and r.round_index = p_round and r.user_id = p_actor),
         case when v_revealed and not app.pair_blocked(p_actor, v_other) then
           (select r.reaction from app.round_reactions r
             where r.session_id = p_session and r.round_index = p_round and r.user_id = v_other)
         end;
end;
$fn$;
revoke all on function app.round_reactions_for(uuid, uuid, integer) from public, anon, authenticated;

-- ---------------------------------------------------------------- 4. Game Now "player found"
insert into app.notification_templates (class, locale, title, body, status, reviewed_by, reviewed_at) values
  ('game_now.found', 'en-CA', 'Someone''s ready to play', 'Open Twinnin to decide.', 'reviewed',
   'm11h-authored-pending-review', now()),
  ('game_now.found', 'en-US', 'Someone''s ready to play', 'Open Twinnin to decide.', 'reviewed',
   'm11h-authored-pending-review', now()),
  ('game_now.found', 'fr-CA', 'Une personne est prête à jouer', 'Ouvrez Twinnin pour décider.', 'reviewed',
   'authored-pending-fr-review', now());

alter table app.notifications
  add column game_now_pairing_id uuid null references app.game_now_pairings (id) on delete cascade;
comment on column app.notifications.game_now_pairing_id is
  'The Game Now pairing a `game_now.found` notification is about. Lets delivery withdraw a push whose card is no
   longer open for its recipient. Opaque; never in the payload.';

-- Both people, at pairing time — before either has decided, so sending says nothing about a decision.
create or replace function app.game_now_notify_found()
returns trigger
language plpgsql
security definer
set search_path = app, pg_temp
as $fn$
declare v_id uuid; v_user uuid;
begin
  foreach v_user in array array[new.user_lo, new.user_hi] loop
    v_id := app.enqueue_notification(
      p_recipient  => v_user,
      p_class      => 'game_now.found',
      p_dedupe_key => 'game_now.found:' || new.id::text,
      p_actor      => case when v_user = new.user_lo then new.user_hi else new.user_lo end);
    if v_id is not null then
      update app.notifications set game_now_pairing_id = new.id where id = v_id;
    end if;
  end loop;
  return new;
end;
$fn$;
revoke all on function app.game_now_notify_found() from public, anon, authenticated;

create trigger game_now_pairings_notify_found
  after insert on app.game_now_pairings
  for each row execute function app.game_now_notify_found();

-- claim_notifications, re-created from 0054 with ONE more delivery-time suppression: a `game_now.found` whose card is
-- no longer open FOR ITS RECIPIENT (they decided, it started or closed, or its window passed).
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

  update app.notifications n
     set state = 'suppressed', delivered_at = p_now
   where n.id = any(v_ids)
     and not app.notification_permitted(
           n.recipient_id, n.actor_id, n.conversation_id, n.connection_id);

  update app.notifications n
     set state = 'suppressed', delivered_at = p_now
   where n.id = any(v_ids)
     and n.call_id is not null
     and not exists (select 1 from app.calls c
                      where c.id = n.call_id and c.state = 'ringing');

  update app.notifications n
     set state = 'suppressed', delivered_at = p_now
   where n.id = any(v_ids)
     and n.state = 'pending'
     and n.class = 'game_now.found'
     and not exists (select 1 from app.game_now_pairings g
                      where g.id = n.game_now_pairing_id
                        and g.state = 'open'
                        and g.decide_by > p_now
                        and case when g.user_lo = n.recipient_id then g.lo_accept is null
                                 else g.hi_accept is null end);

  return query
  select c.id,
         c.recipient_id,
         c.class,
         c.conversation_id,
         c.connection_id,
         u.locale,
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

commit;
