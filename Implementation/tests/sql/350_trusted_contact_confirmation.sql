-- 350_trusted_contact_confirmation.sql — M9-D. A trusted contact agrees before anything
-- reaches them (product owner, 2026-11-18).
--
-- WHAT THIS SUITE DEFENDS:
--
--   A. NAMING IS NOT CONSENT: scheduling a check-in creates a PENDING contact, and an alert is
--      never claimed for one — the check-in stays due, marked `contact_unconfirmed`, and the
--      owner can see that. Fail-closed.
--   B. THE REQUEST says what Twinnin may send, carries a ONE-TIME link, and is the only thing
--      a pending contact can receive; its token is held only as a hash; an unsent request's
--      token is withdrawn.
--   C. THE CONTACT'S OWN ANSWER: agreeing makes the same check-in alertable; a decline or a
--      later withdrawal deletes their details everywhere at once, is audited, and stops
--      everything; a wrong or expired link is "not found".
--   D. LIMITS AND EXPIRY: a confirmed contact is reused, not asked again; new requests are
--      limited per day; an unanswered request expires and its details go.
--
-- D-M9-03 Option B as amended; rules 6, 44, 50.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

do $$
declare
  v_ver uuid; v_a uuid; v_b uuid; v_conv uuid; v_plan uuid; v_venue uuid; v_opt uuid;
  v_when timestamptz; r record;
begin
  insert into policy.versions (jurisdiction_code, version, effective_from, published_at, published_by)
  values ('CA-ON', 950, now() - interval '1 day', now() - interval '1 day', 'tc-test')
  returning id into v_ver;
  v_a := gen_random_uuid(); v_b := gen_random_uuid();
  insert into auth.users (id) values (v_a), (v_b);
  insert into app.users (id, jurisdiction_code, locale, age_eligibility_state, age_eligible_at,
                         age_eligibility_policy_id, age_eligibility_policy_version,
                         declared_birth_date, timezone)
  values (v_a, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, 950, '1996-01-01', 'America/Toronto'),
         (v_b, 'CA-ON', 'en-CA', 'eligible', now(), v_ver, 950, '1995-05-05', 'America/Toronto');
  insert into app.conversations (scope) values ('persistent') returning id into v_conv;
  insert into app.conversation_participants (conversation_id, user_id) values (v_conv, v_a), (v_conv, v_b);
  insert into app.connections (user_a, user_b, conversation_id)
  values (least(v_a, v_b), greatest(v_a, v_b), v_conv);
  select plan_id into v_plan from app.create_date_plan(v_a, v_conv);
  select id into v_venue from app.venues where name = 'Dark Horse Espresso';
  v_when := now() + interval '2 days';
  select option_id into v_opt from app.add_date_option(v_a, v_plan, v_venue, 'coffee', v_when);
  perform app.vote_date_option(v_a, v_opt);
  perform app.vote_date_option(v_b, v_opt);

  select * into r from app.schedule_checkin(v_a, v_plan, v_when + interval '3 hours', 30, 'Ada',
    'Sam', 'sms', '+14165550123', 'en-CA', true, false);

  create temporary table ids(a uuid, b uuid, plan uuid, at timestamptz, checkin uuid) on commit drop;
  insert into ids values (v_a, v_b, v_plan, v_when, r.checkin_id);
end $$;

-- ====================================================================== A. naming is not consent
do $$
declare v record; v_tc uuid; v_n integer; v_due timestamptz;
begin
  select * into v from ids;
  select trusted_contact_id into v_tc from app.date_checkins where id = v.checkin;
  perform chk('A1 naming a contact creates a PENDING contact, not a confirmed one',
              (select state::text from app.trusted_contacts where id = v_tc) = 'pending');
  perform chk('A2 the owner sees that, through their own view',
              (select contact_state from app.my_checkin(v.a, v.plan)) = 'pending');

  select due_at + make_interval(mins => grace_minutes) into v_due from app.date_checkins where id = v.checkin;
  select count(*) into v_n from app.claim_checkin_work(v_due + interval '1 minute') where kind = 'alert';
  perform chk('A3 FAIL-CLOSED: after the grace, NO alert is claimed for an unconfirmed contact', v_n = 0, v_n::text);
  perform chk('A4 the check-in stays due, never notified',
              exists (select 1 from app.date_checkins where id = v.checkin and state = 'due' and notified_at is null));
  perform chk('A5 and it is marked contact_unconfirmed',
              (select last_error_code from app.date_checkins where id = v.checkin) = 'contact_unconfirmed');
  -- Put the check-in back for section C: unclaimed, scheduled, unmarked.
  update app.date_checkins set state = 'scheduled', last_error_code = null where id = v.checkin;
end $$;

-- ====================================================================== B. the request
do $$
declare v record; q record; v_tc uuid; v_hash text;
begin
  select * into v from ids;
  select trusted_contact_id into v_tc from app.date_checkins where id = v.checkin;
  select * into q from app.claim_contact_requests(now()) where contact_id = v_tc;
  perform chk('B1 the request is claimable, with a one-time token', length(q.token) = 64, coalesce(q.token, 'none'));
  select token_hash into v_hash from app.trusted_contacts where id = v_tc;
  perform chk('B2 only the token''s HASH is held', v_hash is not null and v_hash <> q.token);

  perform app.record_contact_request_delivery(v_tc, false, 'none', null, 'no_provider');
  perform chk('B3 NOT SENT: the token is withdrawn, so no link exists that nobody received',
              (select token_hash from app.trusted_contacts where id = v_tc) is null
              and (select request_sent_at from app.trusted_contacts where id = v_tc) is null);

  perform chk('B4 the request says what may be sent, and what never will',
              (select text from app.checkin_message_templates where kind = 'confirm_request' and locale = 'en-CA')
                ~ 'never says who they are with' and
              (select text from app.checkin_message_templates where kind = 'confirm_request' and locale = 'en-CA')
                ~ 'never contacts police');
  perform chk('B5 {link} is allowed in the request and nowhere else',
              not exists (select 1 from app.checkin_message_templates
                           where kind <> 'confirm_request' and text ~ '\{link\}')
              and not exists (select 1 from app.checkin_message_templates
                               where kind = 'confirm_request' and text !~ '\{link\}'));
  perform chk('B6 every shipping locale has the request and the page',
              (select count(*) from app.checkin_message_templates
                where kind in ('confirm_request', 'confirm_page')) = 6);

  -- Now it goes out; the token is kept for C.
  select * into q from app.claim_contact_requests(now()) where contact_id = v_tc;
  perform app.record_contact_request_delivery(v_tc, true, 'dev_outbox', 'ref-1', null);
  create temporary table tok(token text) on commit drop;
  insert into tok values (q.token);
end $$;

-- ====================================================================== C. the contact's answer
do $$
declare v record; v_tok text; v_tc uuid; v_err text; v_due timestamptz; v_n integer; p record;
begin
  select * into v from ids;
  select token into v_tok from tok;
  select trusted_contact_id into v_tc from app.date_checkins where id = v.checkin;

  select * into p from app.contact_confirmation_view(v_tok);
  perform chk('C1 the page shows the description in the contact''s language, with the person''s chosen name',
              p.state = 'pending' and p.description ~ '^Ada would like you' and p.locale = 'en-CA');
  perform chk('C2 and nothing about the address or the date',
              p.description !~ '4165550123' and p.description !~ 'Dark Horse');

  begin
    perform app.contact_confirmation_view('not-a-token');
    v_err := 'none';
  exception when no_data_found then v_err := 'not found';
  end;
  perform chk('C3 a wrong link is "not found"', v_err = 'not found', v_err);

  perform chk('C4 agreeing confirms', app.decide_contact_confirmation(v_tok, true) = 'confirmed');
  perform chk('C5 the decision is audited (rule 44)',
              exists (select 1 from audit.events where event_type = 'trusted_contact.confirmed'
                         and subject_id = v_tc::text));
  perform chk('C6 agreeing again changes nothing', app.decide_contact_confirmation(v_tok, true) = 'confirmed');

  select due_at + make_interval(mins => grace_minutes) into v_due from app.date_checkins where id = v.checkin;
  select count(*) into v_n from app.claim_checkin_work(v_due + interval '1 minute') where kind = 'alert';
  perform chk('C7 PAIRED POSITIVE CONTROL — once agreed, the same check-in IS alertable', v_n = 1, v_n::text);
  update app.date_checkins set claimed_at = null where id = v.checkin;

  -- WITHDRAWAL, from the same page.
  perform chk('C8 withdrawing revokes', app.decide_contact_confirmation(v_tok, false) = 'revoked');
  perform chk('C9 and deletes the contact''s details at once — the contact row',
              exists (select 1 from app.trusted_contacts where id = v_tc and address is null
                         and contact_name is null and token_hash is null and address_purged_at is not null));
  perform chk('C10 and every live check-in copy',
              exists (select 1 from app.date_checkins where id = v.checkin and contact_address is null
                         and contact_purged_at is not null));
  perform chk('C11 the withdrawal is audited',
              exists (select 1 from audit.events where event_type = 'trusted_contact.revoked'
                         and subject_id = v_tc::text));
  select count(*) into v_n from app.claim_checkin_work(v_due + interval '10 minutes') where kind = 'alert';
  perform chk('C12 and nothing can be sent any more', v_n = 0, v_n::text);
  begin
    perform app.contact_confirmation_view(v_tok);
    v_err := 'none';
  exception when no_data_found then v_err := 'not found';
  end;
  perform chk('C13 the old link is dead', v_err = 'not found', v_err);
  perform chk('C14 the owner sees "revoked"', (select contact_state from app.my_checkin(v.a, v.plan)) = 'revoked');
end $$;

-- ====================================================================== D. reuse, limits, expiry
do $$
declare v record; v_plan2 uuid; v_conv uuid; v_opt uuid; v_venue uuid; r record; v_tc uuid;
        v_err text; v_n integer; q record;
begin
  select * into v from ids;
  -- A DECLINE, on a fresh request.
  update app.date_checkins set state = 'cancelled', cancelled_at = now() where id = v.checkin;
  select conversation_id into v_conv from app.date_plans where id = v.plan;
  -- A second confirmed plan for the same pair is not possible on one conversation; reuse the
  -- plan's single check-in slot by cancelling, which the schedule allows.
  select * into r from app.schedule_checkin(v.a, v.plan, v.at + interval '4 hours', 30, 'Ada',
    'Lee', 'email', 'lee@example.invalid', 'en-CA');
  select trusted_contact_id into v_tc from app.date_checkins where id = r.checkin_id;
  select * into q from app.claim_contact_requests(now()) where contact_id = v_tc;
  perform app.record_contact_request_delivery(v_tc, true, 'dev_outbox', 'ref-2', null);
  perform chk('D1 declining a request declines', app.decide_contact_confirmation(q.token, false) = 'declined');
  perform chk('D2 and deletes the details',
              exists (select 1 from app.trusted_contacts where id = v_tc and address is null));

  -- REUSE: a confirmed contact is not asked again.
  update app.date_checkins set state = 'cancelled', cancelled_at = now() where id = r.checkin_id;
  insert into app.trusted_contacts (owner_id, contact_name, channel, address, locale, sender_name,
                                    state, expires_at)
  values (v.a, 'Kim', 'sms', '+14165550199', 'en-CA', 'Ada', 'confirmed', now() + interval '7 days')
  returning id into v_tc;
  select * into r from app.schedule_checkin(v.a, v.plan, v.at + interval '4 hours', 30, 'Ada',
    'Kim', 'sms', '+14165550199', 'en-CA');
  perform chk('D3 a confirmed contact is REUSED, not asked again',
              (select trusted_contact_id from app.date_checkins where id = r.checkin_id) = v_tc);

  -- EXPIRY: an unanswered request goes, with its details.
  insert into app.trusted_contacts (owner_id, contact_name, channel, address, locale, sender_name, expires_at)
  values (v.a, 'Old', 'sms', '+14165550188', 'en-CA', 'Ada', now() - interval '1 minute')
  returning id into v_tc;
  perform app.purge_checkin_contacts(now());
  perform chk('D4 an unanswered request EXPIRES and its details are deleted',
              exists (select 1 from app.trusted_contacts where id = v_tc and state = 'expired' and address is null));

  -- THE DAILY LIMIT on new contacts (3 by policy): Sam, Lee and Old were asked today, and Kim
  -- was inserted directly, so a fifth new address is refused.
  update app.date_checkins set state = 'cancelled', cancelled_at = now() where id = r.checkin_id;
  -- ISOLATE THE RULE UNDER TEST: lift the check-in limit (rolled back with the suite), so the
  -- only rule that can refuse is the contact-request limit. The first draft accepted either
  -- code and passed on the wrong one.
  update app.date_schedule_settings set minutes = 100 where key = 'checkin_daily_limit';
  begin
    perform app.schedule_checkin(v.a, v.plan, v.at + interval '4 hours', 30, 'Ada',
      'New', 'sms', '+14165550177', 'en-CA');
    v_err := 'none';
  exception when invalid_parameter_value then v_err := sqlerrm;
  end;
  perform chk('D5 new contacts are limited per day — a request is a message to a stranger',
              v_err = 'contact_request_limit', v_err);
  select count(*) into v_n from app.trusted_contacts where owner_id = v.a and address = '+14165550177';
  perform chk('D6 and nothing was created for the refused one', v_n = 0, v_n::text);
end $$;

-- ------------------------------------------------------------------ report
select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '350_trusted_contact_confirmation: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '350_trusted_contact_confirmation FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: naming is not consent — a pending contact is never alerted; the check-in stays due and says why';
  raise notice 'PASS: the request — says what may be sent, one-time link held as a hash, withdrawn if unsent';
  raise notice 'PASS: the contact''s answer — agreeing enables, declining or withdrawing deletes everywhere at once, audited';
  raise notice 'PASS: reuse, limits, expiry';
end $$;

rollback;
