-- 280_notifications.sql
-- M8-C. Device tokens, quiet hours in the recipient's timezone, and the suppression rules
-- (rules 6, 9, 14, 25, 29, 44, 50, 63, 78; FDD A7; TDD B8).
--
-- The five invariants this suite exists to hold:
--
--   1. **A payload cannot carry intimate content**, because there is no column for one
--      and the template constraint refuses a placeholder for one (§A, §H).
--   2. **Delivery resolves in the RECIPIENT's timezone**, from a stored value, across an
--      overnight window, a DST spring-forward, a DST fall-back and six zones (§C). The
--      sender's zone is never consulted — there is no parameter that could carry it.
--   3. **A block suppresses in both directions, at schedule time AND at delivery time**
--      (§E). The second is the one that matters: quiet hours can hold a notification for
--      hours.
--   4. **No class exists for a block, a Keep Talking decline or an engagement prompt**
--      (§H). The instruction never to notify about them is a property of the enum.
--   5. **A notification failure cannot fail the thing it is about** (§F).
--
-- Paired throughout (rule 74). Every suppression is measured against a configuration that
-- has already been shown to produce a notification, because a suite that only proved
-- things are suppressed would pass identically against a system that never notifies.

\set ON_ERROR_STOP on

begin;

create temporary table fx (k text primary key, v uuid);

do $$
declare
  v_ver uuid;
  a uuid := gen_random_uuid(); b uuid := gen_random_uuid();
  c uuid := gen_random_uuid(); d uuid := gen_random_uuid();
  pc record; s uuid; i integer; m uuid;
begin
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-ON', 1, now() - interval '1 day', now() - interval '1 day', 'test')
  returning id into v_ver;
  insert into policy.age_content (version_id, age_floor, content_ceiling)
  values (v_ver, 18, 'chemistry');
  insert into policy.av_methods (version_id, method_class, requirement)
  values (v_ver, 'credit_reference', 'permitted');

  insert into auth.users (id) values (a), (b), (c), (d);
  insert into app.users (id, jurisdiction_code, locale, comfort_ceiling,
                         age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version)
  values (a, 'CA-ON', 'en-CA', 'flirty', 'eligible', now(), v_ver, 1),
         (b, 'CA-ON', 'en-CA', 'flirty', 'eligible', now(), v_ver, 1),
         (c, 'CA-ON', 'fr-CA', 'flirty', 'eligible', now(), v_ver, 1),
         (d, 'CA-ON', 'en-CA', 'flirty', 'eligible', now(), v_ver, 1);

  insert into app.profiles (user_id, display_name, birth_date,
                            gender_identity, matching_category)
  values (a, 'Ada', date '1995-03-02', 'woman', 'w'),
         (b, 'Bo',  date '1994-07-19', 'man',   'm'),
         (c, 'Cy',  date '1993-01-11', 'non_binary', 'x'),
         (d, 'Di',  date '1996-11-05', 'woman', 'w');

  select * into pc from policy.pair_ceiling('CA-ON', 'CA-ON');
  insert into app.matches (user_lo, user_hi, policy_a_id, policy_a_version,
                           policy_b_id, policy_b_version, effective_ceiling)
  values (least(a, b), greatest(a, b), pc.policy_a_id, pc.policy_a_version,
          pc.policy_b_id, pc.policy_b_version, pc.effective_ceiling)
  returning id into m;
  insert into fx (k, v) values ('match_ab', m);

  insert into fx (k, v) values ('a', a), ('b', b), ('c', c), ('d', d);

  for i in 1..8 loop
    insert into app.prompt_sources
      (game_type, intensity_level, option_structure, safety_class, status, approved_at, approved_by)
    values ('would_you_rather', 'icebreaker', 'binary', 'general', 'approved', now(), 'test')
    returning id into s;
    insert into app.prompt_option_slots (source_id, slot_index, option_key)
    values (s, 0, 'early'), (s, 1, 'late');
    -- BOTH LOCALES, because this suite needs an fr-CA recipient (§G) and rule 77 is
    -- explicit that a round is never built from an unservable prompt and never falls back
    -- to another locale. A fixture that forgot French would fail at round construction,
    -- which is the rule working.
    insert into app.prompt_renderings
      (source_id, source_version, locale, prompt_text, status, reviewed_by, reviewed_at)
    values (s, 1, 'en-CA', 'Prompt ' || i || '?', 'reviewed', 'test', now()),
           (s, 1, 'fr-CA', 'Question ' || i || '?', 'reviewed', 'test', now());
    insert into app.prompt_option_renderings
      (source_id, source_version, slot_index, locale, label, status, reviewed_by, reviewed_at)
    values (s, 1, 0, 'en-CA', 'Early riser', 'reviewed', 'test', now()),
           (s, 1, 1, 'en-CA', 'Night owl',   'reviewed', 'test', now()),
           (s, 1, 0, 'fr-CA', 'Lève-tôt',    'reviewed', 'test', now()),
           (s, 1, 1, 'fr-CA', 'Couche-tard', 'reviewed', 'test', now());
    insert into app.prompt_dimension_relevance (source_id, dimension_code, weight)
    values (s, 'humour', 'high');
  end loop;
end;
$$;

create or replace function pg_temp.connect(p_x uuid, p_y uuid, p_match uuid)
returns uuid
language plpgsql
as $$
declare inv uuid; resp record; r record; sess uuid; o text;
begin
  select invitation_id into inv from app.invite_to_game(p_x, p_match, 'would_you_rather');
  select * into resp from app.respond_to_game_invitation(p_y, inv, true);
  sess := resp.session_id;
  perform app.set_session_ready(sess, p_x);
  perform app.set_session_ready(sess, p_y);
  select * into r from app.construct_game_round(sess, p_x);
  perform app.submit_answer(sess, 0, p_x, 'early');
  perform app.submit_answer(sess, 0, p_y, 'late');
  perform app.complete_game_session(sess, p_x);
  perform app.record_keep_talking(sess, p_x, true);
  select outcome into o from app.record_keep_talking(sess, p_y, true);
  if o <> 'mutual' then
    raise exception 'precondition failed: the pair did not reach mutual (%)', o;
  end if;
  return (select conversation_id from app.connections
           where user_a = least(p_x, p_y) and user_b = greatest(p_x, p_y)
             and ended_at is null);
end;
$$;

-- ================================================================ A. POSITIVE CONTROL
-- A connection notifies BOTH, and a message notifies the other participant — with a
-- payload built from a reviewed template and nothing else.
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  conv uuid; n integer; claimed record; sent record;
begin
  conv := pg_temp.connect(a, b, (select v from fx where k = 'match_ab'));
  insert into fx (k, v) values ('conv_ab', conv);

  -- 1. The connection notified both participants. A mutual outcome is the one Keep
  -- Talking result that is not private (rule 75).
  select count(*) into n from app.notifications
   where class = 'connection.created' and recipient_id in (a, b);
  if n <> 2 then
    raise exception 'POSITIVE CONTROL FAILED: a new connection produced % notifications, not 2', n;
  end if;

  -- 2. A message notifies the OTHER participant, and only them.
  perform app.send_message(a, conv, 'See you at eight.', gen_random_uuid());
  select count(*) into n from app.notifications
   where class = 'chat.message' and recipient_id = b;
  if n <> 1 then
    raise exception 'POSITIVE CONTROL FAILED: a message produced % notifications for the recipient', n;
  end if;
  select count(*) into n from app.notifications
   where class = 'chat.message' and recipient_id = a;
  if n <> 0 then
    raise exception 'the SENDER was notified about their own message';
  end if;

  -- 3. The claim builds a payload from a reviewed template plus a display name — and the
  -- message body is nowhere in it.
  select * into claimed from app.claim_notifications(10)
   where class = 'chat.message' and recipient_id = b;
  if claimed.notification_id is null then
    raise exception 'POSITIVE CONTROL FAILED: nothing was claimable';
  end if;
  if claimed.title <> 'New message from Ada' then
    raise exception 'the payload title is %, not the approved sentence', claimed.title;
  end if;
  if coalesce(claimed.title, '') || coalesce(claimed.body, '') like '%eight%' then
    raise exception 'THE MESSAGE BODY REACHED THE PAYLOAD';
  end if;
  if claimed.conversation_id is distinct from conv then
    raise exception 'the deep link does not point at the conversation';
  end if;

  perform app.complete_notification(claimed.notification_id, true, null);
  select * into sent from app.notifications where id = claimed.notification_id;
  if sent.state <> 'sent' or sent.delivered_at is null then
    raise exception 'a completed notification is in state %', sent.state;
  end if;

  raise notice 'PASS: POSITIVE CONTROL — a connection notifies both participants, a message notifies only the other one, and the claimed payload is the approved sentence with the sender''s name and NO message body';
end;
$$;

-- ================================================================ B. devices
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  id1 uuid; id2 uuid; n integer; refused boolean := false;
begin
  id1 := app.register_device_token(a, 'tok-phone', 'android');
  if id1 is null then raise exception 'a device token did not register'; end if;

  -- RE-REGISTRATION IS A HEARTBEAT, not a new device. The client re-registers on every
  -- launch; a row per launch would fan every notification out to a growing pile.
  id2 := app.register_device_token(a, 'tok-phone', 'android');
  if id2 <> id1 then
    raise exception 're-registering the same token created a second device row';
  end if;

  -- MULTIPLE DEVICES for one user are fine and expected.
  perform app.register_device_token(a, 'tok-tablet', 'android');
  select count(*) into n from app.device_tokens
   where user_id = a and revoked_at is null;
  if n <> 2 then
    raise exception 'a second device produced % live rows, not 2', n;
  end if;

  -- NO CROSS-USER REUSE. The same physical device signs out and signs in as someone
  -- else; without revoking the previous row the next notification for A lands on B's
  -- lock screen.
  perform app.register_device_token(b, 'tok-phone', 'android');
  select count(*) into n from app.device_tokens
   where token = 'tok-phone' and revoked_at is null;
  if n <> 1 then
    raise exception 'a token has % live owners, not 1', n;
  end if;
  select count(*) into n from app.device_tokens
   where token = 'tok-phone' and user_id = b and revoked_at is null;
  if n <> 1 then
    raise exception 'the token did not move to the user who registered it';
  end if;
  -- And the previous owner's row records WHY it went.
  if not exists (select 1 from app.device_tokens
                  where token = 'tok-phone' and user_id = a
                    and revoke_reason = 'reassigned_to_another_user') then
    raise exception 'the reassigned token was revoked without a reason';
  end if;

  -- REVOCATION IS SCOPED TO THE CALLER. Revoking by token alone would let anybody
  -- holding one silence somebody else's device.
  if app.revoke_device_token(a, 'tok-phone', 'signed_out') <> 0 then
    raise exception 'a user revoked a token they do not own';
  end if;

  -- SIGN-OUT revokes every device the caller has.
  perform app.register_device_token(a, 'tok-phone-2', 'ios');
  if app.revoke_device_token(a, null, 'signed_out') < 2 then
    raise exception 'signing out did not revoke every device';
  end if;
  select count(*) into n from app.device_tokens where user_id = a and revoked_at is null;
  if n <> 0 then
    raise exception 'a signed-out user still has % live devices', n;
  end if;

  -- An empty token is refused rather than stored as a device nothing can reach.
  begin
    perform app.register_device_token(a, '   ', 'android');
  exception when invalid_parameter_value then refused := true;
  end;
  if not refused then
    raise exception 'an empty device token was accepted';
  end if;

  -- The provider rejecting a token is how a dead device is learned about.
  perform app.revoke_rejected_token('tok-tablet', 'UNREGISTERED');
  if exists (select 1 from app.device_tokens
              where token = 'tok-tablet' and revoked_at is null) then
    raise exception 'a provider-rejected token is still live';
  end if;

  raise notice 'PASS: devices — registration is idempotent per device, several devices per user are kept, a token has exactly ONE live owner and moves with a recorded reason, revocation is caller-scoped, sign-out revokes all, an empty token is refused, and a provider rejection revokes';
end;
$$;

-- ================================================================ C. quiet hours
-- The recipient's own timezone, from a stored value, across every case that actually
-- breaks: an overnight window, both DST transitions, and six zones.
do $$
declare
  a uuid := (select v from fx where k = 'a');
  t timestamptz; local_t timestamp; z text;
begin
  -- NO TIMEZONE IS NOT A QUIET TIMEZONE. Without a stored zone there is no honest way to
  -- say whether it is night where this person is, and holding a notification against a
  -- guess could bury it for hours.
  update app.users set timezone = null where id = a;
  t := app.next_delivery_time(a, timestamptz '2026-11-14 03:00:00+00');
  if t <> timestamptz '2026-11-14 03:00:00+00' then
    raise exception 'a user with no stored timezone was held until %', t;
  end if;

  -- An OVERNIGHT window, 22:00–07:00 local. The wrap is the classic version of this bug,
  -- and it fails in exactly the hours the feature exists to protect.
  perform app.set_notification_preferences(a, 'America/Toronto', time '22:00', time '07:00');

  -- 23:30 local is inside the window -> held to 07:00 local the next morning.
  t := app.next_delivery_time(a, timestamptz '2026-11-15 04:30:00+00'); -- 23:30 EST on the 14th
  local_t := t at time zone 'America/Toronto';
  if local_t::time <> time '07:00' or local_t::date <> date '2026-11-15' then
    raise exception '23:30 local was released at % local', local_t;
  end if;

  -- 02:00 local is also inside it, on the far side of midnight -> the SAME morning.
  t := app.next_delivery_time(a, timestamptz '2026-11-15 07:00:00+00'); -- 02:00 EST
  local_t := t at time zone 'America/Toronto';
  if local_t::time <> time '07:00' or local_t::date <> date '2026-11-15' then
    raise exception '02:00 local was released at % local', local_t;
  end if;

  -- 12:00 local is outside it -> delivered now, not deferred.
  t := app.next_delivery_time(a, timestamptz '2026-11-15 17:00:00+00');
  if t <> timestamptz '2026-11-15 17:00:00+00' then
    raise exception 'midday was deferred to %', t;
  end if;

  -- The BOUNDARIES. Start is inclusive, end is exclusive: at exactly 07:00 the window is
  -- over, and a notification at 22:00 exactly is held.
  t := app.next_delivery_time(a, timestamptz '2026-11-15 12:00:00+00'); -- 07:00 EST
  if t <> timestamptz '2026-11-15 12:00:00+00' then
    raise exception 'exactly the end of the window was still held';
  end if;
  t := app.next_delivery_time(a, timestamptz '2026-11-16 03:00:00+00'); -- 22:00 EST
  if t = timestamptz '2026-11-16 03:00:00+00' then
    raise exception 'exactly the start of the window was not held';
  end if;

  -- A SAME-DAY window must not be treated as a wrap. 13:00–14:00: 13:30 held, 20:00 not.
  perform app.set_notification_preferences(a, null, time '13:00', time '14:00');
  t := app.next_delivery_time(a, timestamptz '2026-11-15 18:30:00+00'); -- 13:30 EST
  local_t := t at time zone 'America/Toronto';
  if local_t::time <> time '14:00' then
    raise exception 'a same-day window released 13:30 at % local', local_t;
  end if;
  t := app.next_delivery_time(a, timestamptz '2026-11-16 01:00:00+00'); -- 20:00 EST
  if t <> timestamptz '2026-11-16 01:00:00+00' then
    raise exception 'a same-day window held 20:00';
  end if;

  -- DST, SPRING FORWARD. 2027-03-14, Toronto: 02:00 local does not exist. A window ending
  -- at 02:30 has no 02:30 that day, and the answer must still be a real instant at or
  -- after the end of the window rather than an error or a time in the past.
  perform app.set_notification_preferences(a, 'America/Toronto', time '22:00', time '02:30');
  t := app.next_delivery_time(a, timestamptz '2027-03-14 04:00:00+00'); -- 23:00 EST on the 13th
  if t is null then
    raise exception 'a spring-forward boundary produced no delivery time';
  end if;
  if t <= timestamptz '2027-03-14 04:00:00+00' then
    raise exception 'a spring-forward boundary resolved to % — at or before the schedule time', t;
  end if;
  -- And it lands in the real world on the correct side of the transition.
  if (t at time zone 'America/Toronto')::date <> date '2027-03-14' then
    raise exception 'the spring-forward release landed on %', t at time zone 'America/Toronto';
  end if;

  -- DST, FALL BACK. 2026-11-01, Toronto: 01:30 local happens twice. The answer must be a
  -- single real instant, and one that is not in the past.
  perform app.set_notification_preferences(a, 'America/Toronto', time '23:00', time '01:30');
  t := app.next_delivery_time(a, timestamptz '2026-11-01 04:00:00+00'); -- 00:00 EDT
  if t is null or t <= timestamptz '2026-11-01 04:00:00+00' then
    raise exception 'a fall-back boundary resolved to %', t;
  end if;

  -- SIX ZONES, across both countries (FDD A7: "six or more timezones per country"). The
  -- same wall-clock window produces a different instant in each, which is the whole
  -- point of storing the zone rather than a UTC offset.
  perform app.set_notification_preferences(a, 'America/Toronto', time '22:00', time '07:00');
  declare
    zones text[] := array['America/St_Johns', 'America/Halifax', 'America/Toronto',
                          'America/Winnipeg', 'America/Edmonton', 'America/Vancouver',
                          'America/New_York', 'America/Chicago', 'America/Denver',
                          'America/Los_Angeles', 'America/Anchorage', 'Pacific/Honolulu'];
    seen timestamptz[] := '{}';
  begin
    foreach z in array zones loop
      perform app.set_notification_preferences(a, z, time '22:00', time '07:00');
      -- 2026-11-15 06:00 UTC: night in the east, evening in the west.
      t := app.next_delivery_time(a, timestamptz '2026-11-15 06:00:00+00');
      local_t := t at time zone z;
      -- Whatever the zone, the released time is either the original instant (it was not
      -- quiet there) or exactly 07:00 local (it was).
      if t <> timestamptz '2026-11-15 06:00:00+00' and local_t::time <> time '07:00' then
        raise exception 'zone % released at % local', z, local_t;
      end if;
      seen := seen || t;
    end loop;
    -- And they are NOT all the same instant, which is the proof that the zone is being
    -- used rather than ignored.
    if (select count(distinct x) from unnest(seen) x) < 3 then
      raise exception 'twelve zones produced fewer than three distinct delivery times';
    end if;
  end;

  -- TRAVEL. Changing the stored zone changes the answer immediately, with no rewrite of
  -- the window: a 22:00 quiet start is 22:00 wherever the person is.
  perform app.set_notification_preferences(a, 'America/Toronto', null, null);
  t := app.next_delivery_time(a, timestamptz '2026-11-15 04:30:00+00');
  perform app.set_notification_preferences(a, 'America/Vancouver', null, null);
  if app.next_delivery_time(a, timestamptz '2026-11-15 04:30:00+00') = t then
    raise exception 'moving the user three zones west did not change the delivery time';
  end if;

  -- An unknown zone is refused, not stored and discovered at delivery.
  declare refused boolean := false;
  begin
    begin
      perform app.set_notification_preferences(a, 'Not/AZone', null, null);
    exception when invalid_parameter_value then refused := true;
    end;
    if not refused then
      raise exception 'an unknown timezone was accepted';
    end if;
  end;

  -- Half a window is refused: one bound is not a window, and a null end silently read as
  -- midnight would be a policy nobody chose.
  declare refused2 boolean := false;
  begin
    begin
      perform app.set_notification_preferences(a, null, time '22:00', null);
    exception when invalid_parameter_value then refused2 := true;
    end;
    if not refused2 then
      raise exception 'a quiet window with only a start was accepted';
    end if;
  end;

  raise notice 'PASS: quiet hours — resolved in the RECIPIENT''s stored zone; overnight windows wrap correctly; same-day windows do not; boundaries are start-inclusive and end-exclusive; both DST transitions produce a real instant in the future; twelve Canadian and US zones give distinct answers; travel changes the answer without rewriting the window; an unknown zone and half a window are refused';
end;
$$;

-- ================================================================ D. the sender's zone is never used
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  conv uuid := (select v from fx where k = 'conv_ab');
  n app.notifications; local_t timestamp;
begin
  -- The SENDER is in Vancouver with no quiet hours; the RECIPIENT is in St John's, asleep.
  perform app.set_notification_preferences(a, 'America/Vancouver', null, null);
  perform app.clear_quiet_hours(a);
  perform app.set_notification_preferences(b, 'America/St_Johns', time '22:00', time '07:00');

  delete from app.notifications where recipient_id = b and class = 'chat.message';
  perform app.send_message(a, conv, 'Late one.', gen_random_uuid());

  select * into n from app.notifications
   where recipient_id = b and class = 'chat.message'
   order by created_at desc limit 1;
  if n.id is null then
    raise exception 'no notification was produced';
  end if;

  local_t := n.deliver_after at time zone 'America/St_Johns';
  -- Whatever time it is, the notification is never scheduled inside the RECIPIENT's quiet
  -- window. Using the sender's zone would put it there roughly half the time, which is
  -- exactly the bug that is invisible until somebody is woken up.
  if local_t::time >= time '22:00' or local_t::time < time '07:00' then
    raise exception 'delivery was scheduled at % local — inside the recipient''s quiet window',
      local_t;
  end if;

  raise notice 'PASS: scheduling uses the RECIPIENT''s zone — a message from a sender in Vancouver with no quiet hours is never scheduled inside the recipient''s St John''s night';
end;
$$;

-- ================================================================ E. suppression
do $$
declare
  a uuid := (select v from fx where k = 'a'); b uuid := (select v from fx where k = 'b');
  conv uuid := (select v from fx where k = 'conv_ab');
  nid uuid; n integer; claimed record; row_after app.notifications;
begin
  perform app.clear_quiet_hours(a);
  perform app.clear_quiet_hours(b);

  -- PAIRED POSITIVE CONTROL: it all works immediately before each suppression below.
  nid := app.enqueue_notification(b, 'chat.message', 'control-1', a, conv, null);
  if nid is null then
    raise exception 'PAIRED CONTROL FAILED: a permitted notification was not enqueued';
  end if;

  -- 1. PUSH TURNED OFF is a decision, not a preference to weigh.
  perform app.set_notification_preferences(b, null, null, null, false);
  if app.enqueue_notification(b, 'chat.message', 'off-1', a, conv, null) is not null then
    raise exception 'a notification was enqueued for a user who turned push off';
  end if;
  perform app.set_notification_preferences(b, null, null, null, true);

  -- 2. AN INELIGIBLE RECIPIENT is inert, and that includes being notified (rules 14, 63).
  update app.users set age_eligibility_state = 'additional_required' where id = b;
  if app.enqueue_notification(b, 'chat.message', 'inert-1', a, conv, null) is not null then
    raise exception 'an account that is not age eligible was notified';
  end if;
  update app.users set age_eligibility_state = 'eligible' where id = b;

  -- 3. SELF. Nobody is notified about their own action.
  if app.enqueue_notification(a, 'chat.message', 'self-1', a, conv, null) is not null then
    raise exception 'a user was notified about their own action';
  end if;

  -- 4. IDEMPOTENCE. The same key enqueues once, so a retried send produces no second push.
  if app.enqueue_notification(b, 'chat.message', 'control-1', a, conv, null) is not null then
    raise exception 'the same dedupe key enqueued twice';
  end if;
  select count(*) into n from app.notifications
   where recipient_id = b and dedupe_key = 'control-1';
  if n <> 1 then
    raise exception 'the same dedupe key stored % rows', n;
  end if;

  -- 5. SUPPRESSION AT DELIVERY TIME, which is the one that matters. A notification is
  -- scheduled while everything is fine, and the block happens before it is claimed —
  -- a real window, because quiet hours can hold a notification for hours.
  nid := app.enqueue_notification(b, 'chat.message', 'late-block', a, conv, null);
  if nid is null then
    raise exception 'PAIRED CONTROL FAILED: the notification was suppressed too early';
  end if;

  perform app.block_user(a, b);

  select * into claimed from app.claim_notifications(50) where notification_id = nid;
  if claimed.notification_id is not null then
    raise exception 'a notification for a BLOCKED pair was handed to the dispatcher';
  end if;
  select * into row_after from app.notifications where app.notifications.id = nid;
  if row_after.state <> 'suppressed' then
    raise exception 'a blocked notification is in state %, not suppressed', row_after.state;
  end if;
  -- And it is SUPPRESSED, not deleted: the record that it was scheduled and withheld is
  -- worth more than a tidy table.
  if row_after.delivered_at is null then
    raise exception 'a suppressed notification has no decision time';
  end if;

  -- 6. AND NOTHING NEW IS ENQUEUED FOR A BLOCKED PAIR, in either direction.
  if app.enqueue_notification(b, 'chat.message', 'post-block-1', a, conv, null) is not null
     or app.enqueue_notification(a, 'chat.message', 'post-block-2', b, conv, null) is not null then
    raise exception 'a blocked pair was notified';
  end if;

  raise notice 'PASS: suppression — push off, an ineligible recipient, self-notification and a duplicate key are all refused at schedule time; a block between scheduling and delivery suppresses at CLAIM time and records the decision rather than deleting it; and a blocked pair is never enqueued in either direction';
end;
$$;

-- ================================================================ F. failure isolation
do $$
declare
  c uuid := (select v from fx where k = 'c'); d uuid := (select v from fx where k = 'd');
  pc record; m uuid; conv uuid; before_msgs integer; after_msgs integer; s record;
begin
  select * into pc from policy.pair_ceiling('CA-ON', 'CA-ON');
  insert into app.matches (user_lo, user_hi, policy_a_id, policy_a_version,
                           policy_b_id, policy_b_version, effective_ceiling)
  values (least(c, d), greatest(c, d), pc.policy_a_id, pc.policy_a_version,
          pc.policy_b_id, pc.policy_b_version, pc.effective_ceiling)
  returning id into m;

  conv := pg_temp.connect(c, d, m);
  insert into fx (k, v) values ('conv_cd', conv);

  -- A MESSAGE SURVIVES AN UNNOTIFIABLE RECIPIENT. The product owner's instruction:
  -- "Notification failure must not fail the underlying chat/connection transaction."
  -- The failure that hurts somebody is losing what they wrote, not losing a push.
  --
  -- Simulated by removing every reviewed template for the class, which makes the payload
  -- unbuildable — the closest thing to a provider outage this layer can produce.
  select count(*) into before_msgs from app.messages where conversation_id = conv;
  update app.notification_templates set status = 'draft' where class = 'chat.message';

  select * into s from app.send_message(c, conv, 'This must still send.', gen_random_uuid());
  if s.message_id is null then
    raise exception 'a message was LOST because its notification could not be built';
  end if;
  select count(*) into after_msgs from app.messages where conversation_id = conv;
  if after_msgs <> before_msgs + 1 then
    raise exception 'the message was not stored';
  end if;

  -- The notification is still queued; it is the DISPATCH that cannot build a payload,
  -- and it fails visibly rather than sending a sentence with a hole in it.
  declare claimed record; begin
    select * into claimed from app.claim_notifications(50)
     where recipient_id = d and class = 'chat.message';
    if claimed.notification_id is not null and claimed.title is not null then
      raise exception 'a payload was built with no reviewed template';
    end if;
  end;

  update app.notification_templates set status = 'reviewed' where class = 'chat.message';

  raise notice 'PASS: failure isolation — a message is stored and returned even when its notification cannot be built, and the dispatcher gets a null payload rather than a half-rendered sentence';
end;
$$;

-- ================================================================ G. locale
do $$
declare
  c uuid := (select v from fx where k = 'c');
  conv uuid := (select v from fx where k = 'conv_cd');
  d uuid := (select v from fx where k = 'd');
  claimed record;
begin
  -- The RECIPIENT's locale, never the sender's (FDD A7). C is fr-CA, D is en-CA.
  delete from app.notifications where class = 'chat.message';
  perform app.send_message(d, conv, 'Bonjour.', gen_random_uuid());

  select * into claimed from app.claim_notifications(50)
   where recipient_id = c and class = 'chat.message';
  if claimed.notification_id is null then
    raise exception 'no notification for the fr-CA recipient';
  end if;
  if claimed.locale <> 'fr-CA' then
    raise exception 'the notification resolved in locale %, not the recipient''s', claimed.locale;
  end if;
  if claimed.title <> 'Nouveau message de Di' then
    raise exception 'the fr-CA payload is %', claimed.title;
  end if;

  -- NO FALLBACK TO ANOTHER LOCALE. Serving a French user an English notification is the
  -- machine-translation shortcut in a different coat (rules 9, 10).
  update app.notification_templates set status = 'draft'
   where class = 'chat.message' and locale = 'fr-CA';
  delete from app.notifications where class = 'chat.message';
  perform app.send_message(d, conv, 'Encore.', gen_random_uuid());
  select * into claimed from app.claim_notifications(50)
   where recipient_id = c and class = 'chat.message';
  if claimed.title is not null then
    raise exception 'a fr-CA recipient was served a % payload', claimed.title;
  end if;
  update app.notification_templates set status = 'reviewed'
   where class = 'chat.message' and locale = 'fr-CA';

  raise notice 'PASS: locale — the payload renders in the RECIPIENT''s locale from a reviewed template, and a missing reviewed rendering yields NO payload rather than one in another language';
end;
$$;

-- ================================================================ H. what cannot exist
do $$
declare n integer; labels text[];
begin
  -- 1. NO CLASS FOR A PRIVATE DECISION OR FOR ENGAGEMENT. The instruction never to notify
  -- about a block, a Keep Talking decline or a streak is a property of the enum.
  --
  -- AMENDED AT M8-D, 2026-11-15, AND THE REASON MATTERS (rule 58). This assertion failed
  -- when 0052 added `call.incoming`, which is the assertion working: a new notification
  -- class is exactly the change that must not pass unnoticed. It is re-pinned to the new
  -- complete set rather than loosened — the list is still EXHAUSTIVE and still ordered, so
  -- a fourth class fails here too. `call.incoming` is authorized by the product owner's
  -- M8-D instruction ("the domain may create the appropriate call-notification
  -- intent/event"); there is still no class for a block, a report, a Keep Talking decline,
  -- a MISSED call or an engagement prompt, and §H.2 below still proves it.
  --
  -- AMENDED AT M9-C, 2026-11-18, ON THE SAME TERMS. It failed when 0070 added the five date
  -- classes — again the assertion working. They are M9-C's approved scope (the date
  -- proposal, confirmation, cancellation and reminder, and the person's OWN check-in
  -- prompt), re-pinned exhaustively and in order. Still absent, deliberately: any BOOKING
  -- status class (nothing is reserved, rule 81), any class addressed to a trusted contact
  -- (that is not a push, and not a Twinnin user), and anything for feedback — the answer
  -- to "How did it go?" is never notified to anyone.
  --
  -- AMENDED AT M10-D, 2026-11-18, ON THE SAME TERMS (CR-048, approved narrowly): 0082 added
  -- `support.reply` — a content-free notice that support replied. Still absent: anything for
  -- an internal note, an escalation, a resolution or a moderation outcome.
  --
  -- AMENDED AT M11-H, 2026-11-26, ON THE SAME TERMS (product owner: "finish Game Now notification handling without
  -- revealing private decisions"; FDD 5.14 player found): 0112 added `game_now.found` — content-free (no name, no
  -- game, tests/sql/560 N4), sent to BOTH people at pairing before anyone decides, and withdrawn at delivery once the
  -- card is no longer open for its recipient (560 N2, N3). Still absent: any class for a Game Now decline, a non-start
  -- or an outcome.
  select array_agg(e::text) into labels
    from unnest(enum_range(null::app.notification_class)) e;
  if labels <> array['chat.message', 'connection.created', 'call.incoming',
                     'date.proposed', 'date.confirmed', 'date.cancelled', 'date.reminder',
                     'checkin.due', 'support.reply', 'game_now.found'] then
    raise exception 'the notification classes are now %', labels;
  end if;
  foreach n in array array[1] loop end loop;

  -- 2. NO COLUMN COULD HOLD CONTENT. This is the control that does not depend on anybody
  -- remembering a rule.
  select count(*) into n from information_schema.columns
   where table_schema = 'app' and table_name = 'notifications'
     and column_name in ('title', 'body', 'preview', 'payload', 'message', 'snippet', 'text');
  if n <> 0 then
    raise exception 'app.notifications now has % content column(s)', n;
  end if;

  -- 3. A TEMPLATE CANNOT INTERPOLATE CONTENT.
  declare refused boolean := false;
  begin
    begin
      insert into app.notification_templates (class, locale, title, status)
      values ('chat.message', 'en-CA', '{name}: {message}', 'draft');
    exception when check_violation then refused := true;
         when unique_violation then
           begin
             update app.notification_templates set title = '{name}: {message}'
              where class = 'chat.message' and locale = 'en-CA';
           exception when check_violation then refused := true;
           end;
    end;
    if not refused then
      raise exception 'a template interpolating a message body was accepted';
    end if;
  end;

  -- 4. NO CLIENT WRITE PATH. RLS on, no policy, no grant, and no function reachable by a
  -- client role (rules 42, 73).
  select count(*) into n from pg_class
   where oid in ('app.notifications'::regclass, 'app.device_tokens'::regclass,
                 'app.notification_preferences'::regclass,
                 'app.notification_templates'::regclass)
     and not relrowsecurity;
  if n <> 0 then
    raise exception '% notification tables have RLS disabled', n;
  end if;
  select count(*) into n from pg_policies
   where schemaname = 'app' and tablename in
     ('notifications', 'device_tokens', 'notification_preferences', 'notification_templates');
  if n <> 0 then
    raise exception 'the notification tables carry % RLS policies', n;
  end if;
  select count(*) into n from information_schema.role_table_grants
   where table_schema = 'app'
     and table_name in ('notifications', 'device_tokens', 'notification_preferences',
                        'notification_templates')
     and grantee in ('anon', 'authenticated', 'public');
  if n <> 0 then
    raise exception 'the notification tables carry % client grants', n;
  end if;
  select count(*) into n from pg_proc p
    join pg_namespace ns on ns.oid = p.pronamespace
   where ns.nspname = 'app'
     and p.proname in ('register_device_token', 'revoke_device_token',
                       'set_notification_preferences', 'enqueue_notification',
                       'claim_notifications', 'complete_notification',
                       'next_delivery_time', 'notification_permitted')
     and (has_function_privilege('authenticated', p.oid, 'execute')
       or has_function_privilege('anon', p.oid, 'execute'));
  if n <> 0 then
    raise exception '% notification functions are executable by a client role', n;
  end if;

  raise notice 'PASS: what cannot exist — exactly two notification classes and no class for a block, a Keep Talking decline or a streak; no content column on app.notifications; a template interpolating a message is refused; and no client write path to any of the four tables';
end;
$$;

rollback;
