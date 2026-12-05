-- 330_date_safety.sql — M9-C. Date notifications, the safety check-in, and private feedback.
--
-- WHAT THIS SUITE DEFENDS:
--
--   A. DATE NOTIFICATIONS go to the right person, in THEIR OWN timezone with THEIR OWN quiet
--      hours, and a cancelled plan reminds nobody.
--   B. A CHECK-IN IS PRIVATE, BOUNDED AND FAIL-CLOSED: only a confirmed date, only a future
--      time inside the date's window, a bounded grace and a daily limit; the reminder goes
--      to its owner alone; the other participant cannot see that it exists.
--   C. THE ESCALATION (D-M9-03 Option B): nothing before the grace runs out; an alert after
--      it; NOT DELIVERED IS NOT NOTIFIED; one tap before or after; a follow-up when the
--      contact was told; the contact's details deleted when the purpose ends; a block does
--      not cancel the person's safety net.
--   D. WHAT A CONTACT CAN BE TOLD has no way to carry the other participant: no column and
--      no template placeholder.
--   E. HOW DID IT GO? is open only after the date, final once given, and private.
--
-- FDD 5.12 / 5.13 / 5.14 / A7; D-M9-03 Option B; rules 6, 29, 43, 50.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  -- A NULL RESULT IS A FAILURE. `where not ok` does not count NULL, so a check whose
  -- operands were missing would print FAIL and still let the suite pass (found here, M9-C).
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

do $$
declare
  v_a uuid; v_b uuid; v_c uuid; v_conv uuid; v_conn uuid; v_ver uuid; v_plan uuid;
  v_venue uuid; v_opt uuid; v_when timestamptz;
begin
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at,
                               published_by)
  values ('CA-ON', 930, now() - interval '1 day', now() - interval '1 day', 'ds-test')
  returning id into v_ver;

  v_a := gen_random_uuid(); v_b := gen_random_uuid(); v_c := gen_random_uuid();
  insert into auth.users (id) values (v_a), (v_b), (v_c);
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state,
                         age_eligible_at, age_eligibility_policy_id,
                         age_eligibility_policy_version, declared_birth_date, timezone)
  values (v_a, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, 930, '1996-01-01', 'America/Toronto'),
         (v_b, 'CA-ON', 'fr-CA', 'eligible', now(), v_ver, 930, '1995-05-05', 'America/Vancouver'),
         (v_c, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, 930, '1994-04-04', 'America/Toronto');

  insert into app.conversations (scope) values ('persistent') returning id into v_conv;
  insert into app.conversation_participants (conversation_id, user_id)
  values (v_conv, v_a), (v_conv, v_b);
  insert into app.connections (user_a, user_b, conversation_id)
  values (least(v_a, v_b), greatest(v_a, v_b), v_conv)
  returning id into v_conn;


  select plan_id into v_plan from app.create_date_plan(v_a, v_conv);
  select id into v_venue from app.venues where name = 'Dark Horse Espresso';

  -- THE DATE: 22:00 UTC, three days out — 17:00 in Toronto, 14:00 in Vancouver.
  v_when := (current_date + 3)::timestamp at time zone 'UTC' + interval '22 hours';

  -- B'S QUIET HOURS, in B's OWN zone, placed around the moment B's reminder would land —
  -- computed through the zone rather than from an assumed UTC offset. (The first draft
  -- assumed Pacific Standard Time; this database's tz data has Vancouver at UTC-7 in
  -- November 2026, and the test, not the scheduler, was wrong.)
  perform app.set_notification_preferences(v_b, null,
    ((v_when - interval '2 hours') at time zone 'America/Vancouver' - interval '1 hour')::time,
    ((v_when - interval '2 hours') at time zone 'America/Vancouver' + interval '1 hour')::time);
  select option_id into v_opt
    from app.add_date_option(v_a, v_plan, v_venue, 'coffee', v_when);

  create temporary table ids(a uuid, b uuid, c uuid, conv uuid, conn uuid, plan uuid,
                             opt uuid, at timestamptz) on commit drop;
  insert into ids values (v_a, v_b, v_c, v_conv, v_conn, v_plan, v_opt, v_when);
end $$;

-- ====================================================================== A. notifications
do $$
declare v record; v_a_rem timestamptz; v_b_rem timestamptz; v_n integer;
begin
  select * into v from ids;

  -- A PROPOSAL tells the other person, and only them.
  perform chk('A1 a proposal notifies the other participant',
              exists (select 1 from app.notifications where recipient_id = v.b
                         and class = 'date.proposed' and actor_id = v.a));
  perform chk('A2 and not the proposer',
              not exists (select 1 from app.notifications where recipient_id = v.a
                             and class = 'date.proposed'));

  -- CONFIRMATION, from the server: both told, and both reminded.
  perform app.vote_date_option(v.a, v.opt);
  perform app.vote_date_option(v.b, v.opt);
  select count(*) into v_n from app.notifications
   where class = 'date.confirmed' and dedupe_key = 'date.confirmed:' || v.plan;
  perform chk('A3 confirmation notifies BOTH participants', v_n = 2, v_n::text);
  perform chk('A4 each is told with the OTHER person as the actor',
              exists (select 1 from app.notifications where class = 'date.confirmed'
                         and recipient_id = v.a and actor_id = v.b)
              and exists (select 1 from app.notifications where class = 'date.confirmed'
                             and recipient_id = v.b and actor_id = v.a));

  select deliver_after into v_a_rem from app.notifications
   where recipient_id = v.a and dedupe_key = 'date.reminder:' || v.plan;
  select deliver_after into v_b_rem from app.notifications
   where recipient_id = v.b and dedupe_key = 'date.reminder:' || v.plan;
  -- EACH IN THEIR OWN ZONE AND QUIET HOURS. A has none, so two hours before; B's window
  -- covers that moment, so B's is held to the window's end, one hour later.
  perform chk('A5 A''s reminder is two hours before the date',
              v_a_rem = v.at - interval '2 hours', v_a_rem::text);
  perform chk('A6 B''s reminder is HELD by B''s own quiet hours, to the window''s end',
              v_b_rem = v_a_rem + interval '1 hour',
              v_b_rem::text || ' vs ' || v_a_rem::text);
end $$;

-- ====================================================================== B. scheduling a check-in
do $$
declare v record; r record; v_err text; v_due timestamptz;
begin
  select * into v from ids;
  v_due := v.at + interval '3 hours';

  -- FAIL CLOSED on every bound.
  begin
    perform app.schedule_checkin(v.a, v.plan, now() - interval '1 minute', 30, 'Ada',
      'Sam', 'sms', '+14165550123', 'en-CA');
    v_err := 'accepted';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('B1 a time in the past is refused', v_err = 'due_in_past', v_err);

  begin
    perform app.schedule_checkin(v.a, v.plan, v.at + interval '3 days', 30, 'Ada',
      'Sam', 'sms', '+14165550123', 'en-CA');
    v_err := 'accepted';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('B2 a time outside the date''s window is refused', v_err = 'due_outside_window', v_err);

  begin
    perform app.schedule_checkin(v.a, v.plan, v_due, 5, 'Ada',
      'Sam', 'sms', '+14165550123', 'en-CA');
    v_err := 'accepted';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('B3 a grace shorter than the minimum is refused', v_err = 'grace_out_of_range', v_err);

  begin
    perform app.schedule_checkin(v.a, v.plan, v_due, 30, 'Ada',
      'Sam', 'sms', '416-555-0123', 'en-CA');
    v_err := 'accepted';
  exception when check_violation then v_err := 'refused';
  end;
  perform chk('B4 a malformed phone number is refused', v_err = 'refused', v_err);

  begin
    perform app.schedule_checkin(v.c, v.plan, v_due, 30, 'Cy',
      'Sam', 'sms', '+14165550123', 'en-CA');
    v_err := 'accepted';
  exception when insufficient_privilege then v_err := 'refused';
  end;
  perform chk('B5 a stranger cannot set a check-in on the plan', v_err = 'refused', v_err);

  -- THE POSITIVE CONTROL: a valid check-in, with only the time shared.
  select * into r from app.schedule_checkin(v.a, v.plan, v_due, 30, 'Ada',
    'Sam', 'sms', '+14165550123', 'en-CA', true, false);
  perform chk('B6 a valid check-in is scheduled', r.checkin_id is not null);
  perform chk('B7 the alert time is due + grace', r.alert_at = v_due + interval '30 minutes');
  perform chk('B8 the reminder is scheduled for its owner at the due time',
              r.reminder_at = v_due, coalesce(r.reminder_at::text, 'null'));

  perform chk('B9 the reminder goes to its OWNER only, with no actor and no connection',
              exists (select 1 from app.notifications where dedupe_key = 'checkin.due:' || r.checkin_id
                         and recipient_id = v.a and actor_id is null and connection_id is null)
              and not exists (select 1 from app.notifications
                               where dedupe_key = 'checkin.due:' || r.checkin_id and recipient_id = v.b));

  -- PRIVATE: the other participant learns nothing, not even that it exists.
  perform chk('B10 the other participant cannot see a check-in exists',
              not exists (select 1 from app.my_checkin(v.b, v.plan)));
  perform chk('B11 its owner can, with the address MASKED',
              exists (select 1 from app.my_checkin(v.a, v.plan)
                       where contact_hint = '•••23' and contact_hint not like '%4165550%'));

  begin
    perform app.schedule_checkin(v.a, v.plan, v_due, 30, 'Ada',
      'Sam', 'sms', '+14165550123', 'en-CA');
    v_err := 'accepted';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('B12 one live check-in per person per plan', v_err = 'checkin_exists', v_err);

  begin
    perform app.resolve_checkin(v.b, r.checkin_id);
    v_err := 'accepted';
  exception when no_data_found then v_err := 'not found';
  end;
  perform chk('B13 the other participant cannot resolve it — it is "not found"', v_err = 'not found');

  create temporary table ck(id uuid, due timestamptz) on commit drop;
  insert into ck values (r.checkin_id, v_due);
end $$;

-- A cancellation before the time: no alert, ever, and the reminder withdrawn.
do $$
declare v record; r record; v_n integer; v_state text;
begin
  select * into v from ids;
  -- THE OTHER PARTICIPANT'S own check-in on the same plan — each is entitled to one, and
  -- neither can see the other's.
  select * into r from app.schedule_checkin(v.b, v.plan, v.at + interval '4 hours', 15, 'Bo',
    'Lee', 'email', 'lee@example.invalid', 'fr-CA');
  perform app.resolve_checkin(v.b, r.checkin_id, true);
  select state::text into v_state from app.date_checkins where id = r.checkin_id;
  perform chk('C15 cancelling before the time cancels it', v_state = 'cancelled', v_state);
  perform chk('C16 and withdraws the reminder',
              (select state::text from app.notifications
                where dedupe_key = 'checkin.due:' || r.checkin_id) = 'suppressed');
  -- NOBODY IS EVER ALERTED: a cancelled check-in is outside the claim's condition. Asserted
  -- on the row, not by running a claim here — a claim at a future instant would take the
  -- OTHER check-in in this plan with it and poison section C's timeline.
  perform chk('C17 and nobody is ever alerted',
              exists (select 1 from app.date_checkins where id = r.checkin_id
                         and state = 'cancelled' and notified_at is null));
end $$;

-- ====================================================================== C. the escalation
do $$
declare v record; k record; w record; v_n integer; v_state app.checkin_state; r record;
        v_row app.date_checkins; v_tok text;
begin
  select * into v from ids;
  select * into k from ck;

  -- BEFORE THE GRACE RUNS OUT: nothing to send.
  select count(*) into v_n from app.claim_checkin_work(k.due + interval '29 minutes');
  perform chk('C1 nothing is sent before the grace runs out', v_n = 0, v_n::text);
  select state into v_state from app.date_checkins where id = k.id;
  perform chk('C2 but the check-in is now due', v_state = 'due', v_state::text);

  -- A BLOCK DOES NOT CANCEL THE SAFETY NET.
  perform app.block_user(v.b, v.a);

  -- AMENDED AT M9-D, 2026-11-18 (rule 58 — the REQUIREMENT changed, the test did not
  -- weaken). A contact must now AGREE before any alert can reach them (0074; product owner).
  -- This section is about what an alert carries and when, so the contact agrees here through
  -- their one-time link, exactly as they would; 350_trusted_contact_confirmation proves that
  -- WITHOUT agreement nothing is ever claimed.
  select q.token into v_tok from app.claim_contact_requests(k.due) q
   where q.contact_id = (select trusted_contact_id from app.date_checkins where id = k.id);
  perform app.record_contact_request_delivery(
    (select trusted_contact_id from app.date_checkins where id = k.id), true, 'dev_outbox',
    'ref', null, k.due);
  perform app.decide_contact_confirmation(v_tok, true);

  -- AFTER IT: one alert, with nothing about the other person in it.
  select * into w from app.claim_checkin_work(k.due + interval '31 minutes');
  perform chk('C3 the alert is claimed after the grace (and after a block)',
              w.checkin_id = k.id and w.kind = 'alert', coalesce(w.kind, 'none'));
  perform chk('C4 it carries the time the person chose to share', w.date_at = v.at);
  perform chk('C5 and NOT the venue, which they did not', w.venue_name is null and w.venue_source is null);

  -- NOT DELIVERED IS NOT NOTIFIED.
  perform app.record_checkin_delivery(k.id, 'alert', false, 'dev_outbox', null, 'provider_down',
                                      k.due + interval '31 minutes');
  select * into v_row from app.date_checkins where id = k.id;
  perform chk('C6 a failed delivery leaves the check-in DUE, never notified',
              v_row.state = 'due' and v_row.notified_at is null and v_row.attempts = 1);

  select * into w from app.claim_checkin_work(k.due + interval '32 minutes');
  perform chk('C7 and it is claimed again', w.checkin_id = k.id);
  perform app.record_checkin_delivery(k.id, 'alert', true, 'dev_outbox', 'ref-1', null,
                                      k.due + interval '32 minutes');
  select * into v_row from app.date_checkins where id = k.id;
  perform chk('C8 a delivered alert makes it NOTIFIED', v_row.state = 'notified');

  -- ONE TAP AFTER THE ALERT: the contact is owed a follow-up.
  select * into r from app.resolve_checkin(v.a, k.id);
  perform chk('C9 checking in after the alert resolves it', r.state = 'acknowledged');
  perform chk('C10 and the contact will be told', r.contact_will_be_told);

  select * into w from app.claim_checkin_work(k.due + interval '40 minutes');
  perform chk('C11 the follow-up is claimed', w.checkin_id = k.id and w.kind = 'resolution',
              coalesce(w.kind, 'none'));
  -- The contact's details stay until the follow-up has gone.
  perform app.purge_checkin_contacts(k.due + interval '40 minutes');
  perform chk('C12 the contact is NOT purged while a follow-up is owed',
              (select contact_address from app.date_checkins where id = k.id) is not null);
  perform app.record_checkin_delivery(k.id, 'resolution', true, 'dev_outbox', 'ref-2', null,
                                      k.due + interval '40 minutes');
  perform app.purge_checkin_contacts(k.due + interval '41 minutes');
  select * into v_row from app.date_checkins where id = k.id;
  perform chk('C13 after it, the contact''s details are DELETED',
              v_row.contact_name is null and v_row.contact_address is null
              and v_row.contact_channel is null and v_row.contact_purged_at is not null);
  select count(*) into v_n from app.claim_checkin_work(k.due + interval '2 days');
  perform chk('C14 and nothing further is ever sent', v_n = 0, v_n::text);
end $$;

-- ====================================================================== D. what can be said
do $$
declare v_refused boolean;
begin
  perform chk('D1 a check-in has NO column that could name the other participant',
              not exists (select 1 from information_schema.columns
                           where table_schema = 'app' and table_name = 'date_checkins'
                             and column_name ~* '(counterparty|other|partner|match|actor|display_name|photo|profile)'));
  perform chk('D2 nor any location column',
              not exists (select 1 from information_schema.columns
                           where table_schema = 'app' and table_name = 'date_checkins'
                             and column_name ~* '(^|_)(lat|lon|lng|latitude|longitude|geo|coord|cell|location)(_|$)'));
  perform chk('D3 the claim returns nothing about the other participant',
              not exists (select 1 from information_schema.routines r
                           join information_schema.parameters p on p.specific_name = r.specific_name
                          where r.routine_schema = 'app' and r.routine_name = 'claim_checkin_work'
                            and p.parameter_mode = 'OUT'
                            and p.parameter_name ~* '(counterparty|other|partner|display_name|photo)'));
  begin
    insert into app.checkin_message_templates (kind, locale, text)
    values ('alert', 'en-CA', 'You were with {counterparty}.');
    v_refused := false;
  exception when others then v_refused := true;
  end;
  perform chk('D4 a template naming the other participant is refused', v_refused);
  perform chk('D5 the approved neutral wording is the alert, verbatim',
              exists (select 1 from app.checkin_message_templates where kind = 'alert'
                         and locale = 'en-CA'
                         and text = '{sender} asked Twinnin to check in after a planned date and hasn''t checked in yet.'));
  -- AMENDED AT M9-D: six kinds now (0074 adds the confirmation request and page) × 3.
  perform chk('D6 every message kind exists in every shipping locale',
              (select count(*) from app.checkin_message_templates) = 18
              and (select count(distinct kind) from app.checkin_message_templates) = 6);
end $$;

-- ====================================================================== E. how did it go?
do $$
declare v record; v_err text; v_ok boolean; v_intent app.second_date_intent;
begin
  select * into v from ids;

  select eligible into v_ok from app.date_feedback_for(v.a, v.plan);
  perform chk('E1 feedback is not open before the date', not v_ok);
  begin
    perform app.record_date_feedback(v.a, v.plan, 'again');
    v_err := 'accepted';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('E2 and is refused', v_err = 'feedback_not_open', v_err);

  -- THE DATE HAS HAPPENED.
  update app.date_plan_options set proposed_at = now() - interval '1 day' where id = v.opt;
  perform chk('E3 it opens after the date', (select eligible from app.date_feedback_for(v.a, v.plan)));
  perform app.record_date_feedback(v.a, v.plan, 'again');
  v_intent := app.record_date_feedback(v.a, v.plan, 'not_again');
  perform chk('E4 the first answer is final', v_intent = 'again', v_intent::text);
  perform chk('E5 the other participant cannot read it',
              (select intent from app.date_feedback_for(v.b, v.plan)) is null);
  perform chk('E6 no notification class exists for feedback',
              not exists (select 1 from unnest(enum_range(null::app.notification_class)) c
                           where c::text ~* '(feedback|intent)'));
  begin
    perform app.date_feedback_for(v.c, v.plan);
    v_err := 'accepted';
  exception when no_data_found then v_err := 'not found';
  end;
  perform chk('E7 a stranger gets "not found"', v_err = 'not found');
end $$;

-- ====================================================================== F. cancellation
do $$
declare v record; v_plan uuid; v_opt uuid; v_conv uuid; v_when timestamptz; v_d uuid; v_e uuid;
        v_ver uuid;
begin
  select * into v from ids;
  -- A FRESH PAIR, because A and B are blocked now.
  select id into v_ver from policy.versions where version = 930 and jurisdiction_code = 'CA-ON';
  v_d := gen_random_uuid(); v_e := gen_random_uuid();
  insert into auth.users (id) values (v_d), (v_e);
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state,
                         age_eligible_at, age_eligibility_policy_id,
                         age_eligibility_policy_version, declared_birth_date, timezone)
  values (v_d, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, 930, '1993-01-01', 'America/Toronto'),
         (v_e, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, 930, '1992-01-01', 'America/Toronto');
  insert into app.conversations (scope) values ('persistent') returning id into v_conv;
  insert into app.conversation_participants (conversation_id, user_id) values (v_conv, v_d), (v_conv, v_e);
  insert into app.connections (user_a, user_b, conversation_id)
  values (least(v_d, v_e), greatest(v_d, v_e), v_conv);
  select plan_id into v_plan from app.create_date_plan(v_d, v_conv);
  v_when := now() + interval '5 days';
  select option_id into v_opt from app.add_date_option(v_d, v_plan,
    (select id from app.venues where name = 'Dark Horse Espresso'), 'coffee', v_when);
  perform app.vote_date_option(v_d, v_opt);
  perform app.vote_date_option(v_e, v_opt);
  perform chk('F1 the reminders are scheduled',
              (select count(*) from app.notifications
                where dedupe_key = 'date.reminder:' || v_plan and state = 'pending') = 2);

  perform app.cancel_date_plan(v_e, v_plan);
  perform chk('F2 cancelling withdraws BOTH reminders',
              (select count(*) from app.notifications
                where dedupe_key = 'date.reminder:' || v_plan and state = 'pending') = 0);
  perform chk('F3 the OTHER person is told it was cancelled',
              exists (select 1 from app.notifications where recipient_id = v_d
                         and class = 'date.cancelled' and actor_id = v_e));
  perform chk('F4 and the canceller is not',
              not exists (select 1 from app.notifications where recipient_id = v_e
                             and class = 'date.cancelled'));
end $$;

-- ------------------------------------------------------------------ G. one copy of policy (0072)
-- The form reads the SAME rows schedule_checkin enforces. Paired: the approved rows give the
-- approved choices, and a changed row changes them — which a compiled-in list could not.
do $$
declare r record;
begin
  select * into r from app.checkin_settings();
  perform chk('G1 the approved rows give 15/30/60/120, default 30, suggested +180',
              r.grace_choices = array[15,30,60,120] and r.grace_default = 30
              and r.due_default_after = 180 and r.window_after = 1440);
  update app.date_schedule_settings set minutes = 45 where key = 'checkin_grace_default';
  update app.date_schedule_settings set minutes = 20 where key = 'checkin_grace_min';
  update app.date_schedule_settings set minutes = 100 where key = 'checkin_grace_max';
  select * into r from app.checkin_settings();
  perform chk('G2 a changed row changes the form (20/45/90), nothing compiled in',
              r.grace_choices = array[20,45,90] and r.grace_default = 45);
  perform chk('G3 no client role can call the reader directly',
              not has_function_privilege('authenticated', 'app.checkin_settings()', 'execute')
              and not has_function_privilege('anon', 'app.checkin_settings()', 'execute'));
  update app.date_schedule_settings set minutes = 30 where key = 'checkin_grace_default';
  update app.date_schedule_settings set minutes = 15 where key = 'checkin_grace_min';
  update app.date_schedule_settings set minutes = 180 where key = 'checkin_grace_max';
end $$;

-- ------------------------------------------------------------------ report
select name, case when ok then 'PASS' else 'FAIL' end as result, detail
  from t order by name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '330_date_safety: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '330_date_safety FAILED (% of %)', v_failed, (select count(*) from t);
  end if;

  raise notice 'PASS: notifications — a proposal tells the other person only; confirmation tells both with the other as actor; each reminder lands two hours before in its recipient''s own zone and is held by THEIR quiet hours';
  raise notice 'PASS: scheduling — past, out-of-window, short grace, malformed address and stranger are refused; the reminder goes to its owner alone with no actor or connection; the other participant cannot see or resolve it; one live check-in per person per plan';
  raise notice 'PASS: escalation — nothing before the grace; an alert after it, even after a block; a failed delivery is not a notification; one tap after the alert resolves it and owes the contact a follow-up; the contact is purged only after it; a cancellation before the time alerts nobody and withdraws the reminder';
  raise notice 'PASS: what can be said — no column, claim field or template placeholder can carry the other participant or a location; the approved neutral wording is the alert, verbatim, in every locale';
  raise notice 'PASS: how did it go — closed before the date, open after, final once given, invisible to the other participant and to strangers, and never a notification';
  raise notice 'PASS: cancellation — both reminders withdrawn, the other person told, the canceller not';
  raise notice 'PASS: one copy of policy — the check-in form is built from the rows the server enforces';
end $$;

rollback;
