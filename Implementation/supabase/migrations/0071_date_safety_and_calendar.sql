-- 0071 — M9-C: date notifications, the safety check-in, and private post-date feedback.
--
-- Spec: FDD 5.12 / 5.13 / 5.14 / A7; M1 DT-14, DT-16, DT-17, DT-18; D-M9-03 Option B as
-- decided in `Milestones/MILESTONE-TRACKER.md`; the M9 decomposition in
-- `Milestones/M9/M9-Decision-Options.md`. Calendar export (DT-14) and trusted-contact
-- sharing (DT-16) need no server state: the person's own device hands approved details to
-- their own calendar or messaging app, and nothing is stored or sent by Twinnin.
--
-- THE SAFETY CHECK-IN, OPTION B. due -> reminder (push, to the person who set it) ->
-- user-set grace (default 30 min) -> the person's chosen trusted contact is told, in
-- neutral words, that they have not checked in. Opt-in, per plan, never paywalled. No
-- automatic police or emergency contact. No location. Minimum approved details, and NEVER
-- the counterparty's identity or profile — there is no column that could carry either.
-- A false alarm is one tap, before or after the contact is told; after, the contact is
-- told that the person has checked in.
--
-- PRIVATE TO THE PERSON WHO SET IT. The other participant cannot see that a check-in
-- exists: no projection they can reach mentions it, and the push goes to its owner only.
--
-- A CHECK-IN SURVIVES A BLOCK AND A CANCELLED PLAN. A date that went badly is exactly when
-- one person blocks the other; cancelling the person's own safety net as a side effect of
-- that would weaken it at the moment it matters. Only its owner resolves it.
--
-- THE TRUSTED CONTACT IS NOT A TWINNIN USER. Their name and address are personal data of
-- someone who never signed up, held for ONE purpose and deleted when that purpose ends —
-- when the check-in is resolved and any "they have checked in" follow-up has gone, or a
-- bounded time after an alert nobody resolved. That is purpose limitation, not a retention
-- period, and it is shorter than any retention period could be (rule 52).

begin;

-- ---------------------------------------------------------------- settings
-- PROVISIONAL CONFIGURATION, with a review marker (rule 36's discipline): none of these
-- values comes from a statute or an approved document beyond D-M9-03's "default 30
-- minutes", and none is compiled into code.
create table app.date_schedule_settings (
  key         text primary key,
  minutes     integer not null check (minutes >= 0),
  provisional boolean not null default true,
  review_due  date,
  note        text not null
);

insert into app.date_schedule_settings (key, minutes, review_due, note) values
  ('reminder_lead',            120, '2027-03-01', 'Date reminder this long before the date, in the recipient''s timezone, quiet hours honoured'),
  ('checkin_grace_default',     30, '2027-03-01', 'D-M9-03: default grace between the check-in reminder and the trusted-contact alert'),
  ('checkin_grace_min',         15, '2027-03-01', 'Shortest grace a person may choose'),
  ('checkin_grace_max',        180, '2027-03-01', 'Longest grace a person may choose'),
  ('checkin_window_after_date', 1440, '2027-03-01', 'A check-in is due no later than this long after the date starts'),
  ('checkin_daily_limit',        3, '2027-03-01', 'Check-ins one person may schedule in 24 hours — the third-party harassment mitigation in D-M9-03'),
  ('checkin_contact_hold',    4320, '2027-03-01', 'An alert nobody resolved: the contact''s details are deleted this long after it was sent');

alter table app.date_schedule_settings enable row level security;
revoke all on app.date_schedule_settings from public, anon, authenticated;

create or replace function app.schedule_minutes(p_key text)
returns integer
language sql
stable
security definer
set search_path = app, pg_temp
as $fn$ select minutes from app.date_schedule_settings where key = p_key $fn$;

revoke all on function app.schedule_minutes(text) from public, anon, authenticated;

-- ---------------------------------------------------------------- notification copy
insert into app.notification_templates
  (class, locale, title, body, status, reviewed_by, reviewed_at)
values
  ('date.proposed',  'en-CA', '{name} suggested a date', 'Open the plan to vote.',
   'reviewed', 'm9c-authored-pending-review', now()),
  ('date.proposed',  'en-US', '{name} suggested a date', 'Open the plan to vote.',
   'reviewed', 'm9c-authored-pending-review', now()),
  ('date.proposed',  'fr-CA', '{name} propose un rendez-vous', 'Ouvrez le plan pour voter.',
   'reviewed', 'authored-pending-fr-review', now()),
  ('date.confirmed', 'en-CA', 'Your date with {name} is confirmed', 'You both agreed on the plan.',
   'reviewed', 'm9c-authored-pending-review', now()),
  ('date.confirmed', 'en-US', 'Your date with {name} is confirmed', 'You both agreed on the plan.',
   'reviewed', 'm9c-authored-pending-review', now()),
  ('date.confirmed', 'fr-CA', 'Votre rendez-vous avec {name} est confirmé', 'Vous avez tous deux accepté le plan.',
   'reviewed', 'authored-pending-fr-review', now()),
  ('date.cancelled', 'en-CA', '{name} cancelled the date plan', null,
   'reviewed', 'm9c-authored-pending-review', now()),
  ('date.cancelled', 'en-US', '{name} cancelled the date plan', null,
   'reviewed', 'm9c-authored-pending-review', now()),
  ('date.cancelled', 'fr-CA', '{name} a annulé le plan de rendez-vous', null,
   'reviewed', 'authored-pending-fr-review', now()),
  ('date.reminder',  'en-CA', 'Your date with {name} is coming up', null,
   'reviewed', 'm9c-authored-pending-review', now()),
  ('date.reminder',  'en-US', 'Your date with {name} is coming up', null,
   'reviewed', 'm9c-authored-pending-review', now()),
  ('date.reminder',  'fr-CA', 'Votre rendez-vous avec {name} approche', null,
   'reviewed', 'authored-pending-fr-review', now()),
  -- A LOCK SCREEN IS PUBLIC. The check-in push names no date, no person and no place.
  ('checkin.due',    'en-CA', 'Time to check in', 'Tap to let Twinnin know you''re OK.',
   'reviewed', 'm9c-authored-pending-review', now()),
  ('checkin.due',    'en-US', 'Time to check in', 'Tap to let Twinnin know you''re OK.',
   'reviewed', 'm9c-authored-pending-review', now()),
  ('checkin.due',    'fr-CA', 'C''est l''heure de confirmer', 'Touchez pour indiquer à Twinnin que tout va bien.',
   'reviewed', 'authored-pending-fr-review', now());

-- ---------------------------------------------------------------- who cancelled
alter table app.date_plans add column cancelled_by uuid references app.users(id);

create or replace function app.cancel_date_plan(
  p_actor   uuid,
  p_plan_id uuid
)
returns boolean
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_plan app.date_plans;
  v_elig record;
begin
  select * into v_plan from app.date_plans where id = p_plan_id for update;
  if v_plan.id is null then
    raise exception 'unknown date plan' using errcode = 'no_data_found';
  end if;

  select * into v_elig from app.date_plan_eligibility(p_actor, v_plan.conversation_id);
  if not v_elig.permitted then
    raise exception 'refused: %', v_elig.reason using errcode = 'insufficient_privilege';
  end if;

  if v_plan.cancelled_at is not null then
    return true;
  end if;

  -- EITHER PARTICIPANT MAY CANCEL (M9-A). `cancelled_by` exists so the OTHER person is the
  -- one told — the canceller does not need a push about their own action.
  update app.date_plans set cancelled_at = now(), cancelled_by = p_actor where id = p_plan_id;
  return true;
end;
$fn$;

revoke all on function app.cancel_date_plan(uuid, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- the producers
-- Triggers rather than edits to the M9-A functions, so the frozen confirmation and
-- proposal logic is not re-opened. Each swallows its own failure: a plan confirms whether
-- or not anybody can be told about it (0049's rule).
create or replace function app.notify_date_option() returns trigger
language plpgsql security definer set search_path = app, pg_temp as $fn$
declare v_plan app.date_plans; v_other uuid;
begin
  begin
    select * into v_plan from app.date_plans where id = new.plan_id;
    select p.user_id into v_other from app.conversation_participants p
     where p.conversation_id = v_plan.conversation_id and p.user_id <> new.proposed_by
     limit 1;
    if v_other is not null then
      perform app.enqueue_notification(v_other, 'date.proposed',
        'date.proposed:' || new.id, new.proposed_by, null, v_plan.connection_id);
    end if;
  exception when others then null;
  end;
  return null;
end;
$fn$;

create trigger date_plan_options_notify
  after insert on app.date_plan_options
  for each row execute function app.notify_date_option();

create or replace function app.notify_date_plan_change() returns trigger
language plpgsql security definer set search_path = app, pg_temp as $fn$
declare r record; v_when timestamptz;
begin
  begin
    -- CONFIRMED: both told, each with the OTHER person's name; and each person's reminder
    -- scheduled in THEIR OWN timezone with THEIR OWN quiet hours (FDD A7).
    if old.confirmed_at is null and new.confirmed_at is not null then
      select o.proposed_at into v_when from app.date_plan_options o
       where o.id = new.selected_option_id;
      for r in
        select p.user_id,
               (select q.user_id from app.conversation_participants q
                 where q.conversation_id = new.conversation_id and q.user_id <> p.user_id
                 limit 1) as other
          from app.conversation_participants p
         where p.conversation_id = new.conversation_id
      loop
        perform app.enqueue_notification(r.user_id, 'date.confirmed',
          'date.confirmed:' || new.id, r.other, null, new.connection_id);
        if v_when is not null
           and v_when - make_interval(mins => app.schedule_minutes('reminder_lead')) > now() then
          perform app.enqueue_notification(r.user_id, 'date.reminder',
            'date.reminder:' || new.id, r.other, null, new.connection_id,
            v_when - make_interval(mins => app.schedule_minutes('reminder_lead')));
        end if;
      end loop;
    end if;

    -- CANCELLED: the other person is told; nobody is reminded of a date that is off.
    if old.cancelled_at is null and new.cancelled_at is not null then
      update app.notifications set state = 'suppressed', delivered_at = now()
       where dedupe_key = 'date.reminder:' || new.id and state = 'pending';
      if new.cancelled_by is not null then
        for r in
          select p.user_id from app.conversation_participants p
           where p.conversation_id = new.conversation_id and p.user_id <> new.cancelled_by
        loop
          perform app.enqueue_notification(r.user_id, 'date.cancelled',
            'date.cancelled:' || new.id, new.cancelled_by, null, new.connection_id);
        end loop;
      end if;
    end if;
  exception when others then null;
  end;
  return null;
end;
$fn$;

create trigger date_plans_notify
  after update of confirmed_at, cancelled_at on app.date_plans
  for each row execute function app.notify_date_plan_change();

-- ---------------------------------------------------------------- the check-in
create type app.checkin_state as enum ('scheduled', 'due', 'notified', 'acknowledged', 'cancelled');
create type app.contact_channel as enum ('sms', 'email');

create table app.date_checkins (
  id                 uuid primary key default gen_random_uuid(),
  plan_id            uuid not null references app.date_plans(id) on delete cascade,
  user_id            uuid not null references app.users(id) on delete cascade,

  due_at             timestamptz not null,
  grace_minutes      smallint not null,
  state              app.checkin_state not null default 'scheduled',

  -- HOW THE CONTACT KNOWS THE PERSON — typed by them, not taken from their profile, so
  -- the profile name never reaches a third party unless the person chose to write it.
  sender_name        text not null,
  -- THE TRUSTED CONTACT. A non-user's personal data, held for this purpose only and nulled
  -- by `purge_checkin_contacts` when the purpose ends.
  contact_name       text,
  contact_channel    app.contact_channel,
  contact_address    text,
  -- The language the contact is written to in. One of the shipping locales (rule 9).
  contact_locale     text not null,

  -- WHAT THE CONTACT MAY BE TOLD, beyond "has not checked in". Off unless chosen.
  share_time         boolean not null default false,
  share_venue        boolean not null default false,

  created_at         timestamptz not null default now(),
  notified_at        timestamptz,
  acknowledged_at    timestamptz,
  cancelled_at       timestamptz,
  resolution_sent_at timestamptz,
  contact_purged_at  timestamptz,

  -- Delivery bookkeeping: opaque, never the message.
  claimed_at         timestamptz,
  attempts           integer not null default 0,
  delivery_provider  text,
  delivery_ref       text,
  last_error_code    text,

  constraint checkin_grace_positive check (grace_minutes > 0),
  constraint checkin_sender_name_len check (char_length(btrim(sender_name)) between 1 and 40),
  constraint checkin_contact_name_len
    check (contact_name is null or char_length(btrim(contact_name)) between 1 and 60),
  constraint checkin_locale check (contact_locale in ('en-CA', 'en-US', 'fr-CA')),
  -- THE CONTACT IS WHOLE OR ABSENT: all three, or (after purge) none.
  constraint checkin_contact_whole
    check (
      (contact_purged_at is null and contact_name is not null
        and contact_channel is not null and contact_address is not null)
      or (contact_purged_at is not null and contact_name is null
        and contact_channel is null and contact_address is null)
    ),
  constraint checkin_contact_address_shape
    check (
      contact_address is null
      or (contact_channel = 'email' and contact_address ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$'
          and char_length(contact_address) <= 254)
      or (contact_channel = 'sms' and contact_address ~ '^\+[1-9][0-9]{7,14}$')
    ),
  -- A RESOLUTION FOLLOW-UP only exists for an alert that was sent.
  constraint checkin_resolution_needs_alert
    check (resolution_sent_at is null or notified_at is not null)
);

comment on table app.date_checkins is
  'PERSONAL DATA OF TWO PEOPLE: the person who set the check-in, and their trusted contact,
   who is NOT a Twinnin user. Purpose: telling one chosen person, in neutral words, that a
   check-in after a planned date was missed (D-M9-03 Option B). Retention: the contact''s
   details are deleted when the purpose ends (purge_checkin_contacts); the row is deleted
   with the plan or the account. PRIVATE to its owner: no projection the other participant
   can reach mentions it. No location and no counterparty identity — there is no column
   for either.';

-- ONE LIVE CHECK-IN per person per plan.
create unique index date_checkins_one_live
  on app.date_checkins (plan_id, user_id)
  where state in ('scheduled', 'due', 'notified');

create index date_checkins_work
  on app.date_checkins (due_at) where state in ('scheduled', 'due');

alter table app.date_checkins enable row level security;
revoke all on app.date_checkins from public, anon, authenticated;

-- What a contact is told. `{sender}`, `{when}` and `{venue}` are the only placeholders,
-- and `{when}` / `{venue}` appear only in the detail templates a person opted into.
create table app.checkin_message_templates (
  kind    text not null,
  locale  text not null,
  text    text not null,
  primary key (kind, locale),
  constraint checkin_template_kind check (kind in ('alert', 'alert_when', 'alert_venue', 'resolution')),
  constraint checkin_template_locale check (locale in ('en-CA', 'en-US', 'fr-CA')),
  -- NOTHING ABOUT THE OTHER PERSON CAN BE INTERPOLATED.
  constraint checkin_template_placeholders
    check (text !~ '\{(?!sender\}|when\}|venue\})[a-z_]+\}')
);

insert into app.checkin_message_templates (kind, locale, text) values
  -- THE APPROVED WORDING (D-M9-03), verbatim. Neutral: it says a check-in was missed and
  -- does not imply that anything happened.
  ('alert', 'en-CA', '{sender} asked Twinnin to check in after a planned date and hasn''t checked in yet.'),
  ('alert', 'en-US', '{sender} asked Twinnin to check in after a planned date and hasn''t checked in yet.'),
  ('alert', 'fr-CA', '{sender} a demandé à Twinnin de confirmer après un rendez-vous prévu et ne l''a pas encore fait.'),
  ('alert_when', 'en-CA', 'The date was planned for {when}.'),
  ('alert_when', 'en-US', 'The date was planned for {when}.'),
  ('alert_when', 'fr-CA', 'Le rendez-vous était prévu le {when}.'),
  ('alert_venue', 'en-CA', 'The place: {venue}.'),
  ('alert_venue', 'en-US', 'The place: {venue}.'),
  ('alert_venue', 'fr-CA', 'L''endroit : {venue}.'),
  ('resolution', 'en-CA', '{sender} has checked in with Twinnin. No action is needed.'),
  ('resolution', 'en-US', '{sender} has checked in with Twinnin. No action is needed.'),
  ('resolution', 'fr-CA', '{sender} a confirmé auprès de Twinnin. Aucune action n''est requise.');

alter table app.checkin_message_templates enable row level security;
revoke all on app.checkin_message_templates from public, anon, authenticated;

create or replace function app.checkin_message_parts(p_locale text)
returns table (kind text, text text)
language sql
stable
security definer
set search_path = app, pg_temp
as $fn$
  select t.kind, t.text from app.checkin_message_templates t where t.locale = p_locale
$fn$;

revoke all on function app.checkin_message_parts(text) from public, anon, authenticated;

-- ---------------------------------------------------------------- scheduling
create or replace function app.schedule_checkin(
  p_actor           uuid,
  p_plan_id         uuid,
  p_due_at          timestamptz,
  p_grace_minutes   integer,
  p_sender_name     text,
  p_contact_name    text,
  p_contact_channel app.contact_channel,
  p_contact_address text,
  p_contact_locale  text,
  p_share_time      boolean default false,
  p_share_venue     boolean default false
)
returns table (checkin_id uuid, due_at timestamptz, alert_at timestamptz, reminder_at timestamptz)
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_plan  app.date_plans;
  v_elig  record;
  v_when  timestamptz;
  v_count integer;
  v_id    uuid;
  v_note  uuid;
  v_rem   timestamptz;
begin
  select * into v_plan from app.date_plans where id = p_plan_id;
  if v_plan.id is null then
    raise exception 'unknown date plan' using errcode = 'no_data_found';
  end if;
  select * into v_elig from app.date_plan_eligibility(p_actor, v_plan.conversation_id);
  if not v_elig.permitted then
    raise exception 'refused: %', v_elig.reason using errcode = 'insufficient_privilege';
  end if;

  -- A CONFIRMED date only: a check-in is about a date that is happening.
  if v_plan.confirmed_at is null or v_plan.cancelled_at is not null then
    raise exception 'plan_not_confirmed' using errcode = 'invalid_parameter_value';
  end if;
  select o.proposed_at into v_when from app.date_plan_options o where o.id = v_plan.selected_option_id;

  if p_due_at is null or p_due_at <= now() then
    raise exception 'due_in_past' using errcode = 'invalid_parameter_value';
  end if;
  if v_when is not null and (p_due_at < v_when
     or p_due_at > v_when + make_interval(mins => app.schedule_minutes('checkin_window_after_date'))) then
    raise exception 'due_outside_window' using errcode = 'invalid_parameter_value';
  end if;
  if p_grace_minutes is null
     or p_grace_minutes < app.schedule_minutes('checkin_grace_min')
     or p_grace_minutes > app.schedule_minutes('checkin_grace_max') then
    raise exception 'grace_out_of_range' using errcode = 'invalid_parameter_value';
  end if;

  -- THE HARASSMENT MITIGATION (D-M9-03): a bounded number per person per day.
  select count(*) into v_count from app.date_checkins c
   where c.user_id = p_actor and c.created_at > now() - interval '24 hours';
  if v_count >= app.schedule_minutes('checkin_daily_limit') then
    raise exception 'checkin_limit' using errcode = 'invalid_parameter_value';
  end if;

  if exists (select 1 from app.date_checkins c
              where c.plan_id = p_plan_id and c.user_id = p_actor
                and c.state in ('scheduled', 'due', 'notified')) then
    raise exception 'checkin_exists' using errcode = 'invalid_parameter_value';
  end if;

  insert into app.date_checkins
    (plan_id, user_id, due_at, grace_minutes, sender_name, contact_name, contact_channel,
     contact_address, contact_locale, share_time, share_venue)
  values
    (p_plan_id, p_actor, p_due_at, p_grace_minutes, btrim(p_sender_name), btrim(p_contact_name),
     p_contact_channel, btrim(p_contact_address), p_contact_locale,
     coalesce(p_share_time, false), coalesce(p_share_venue, false))
  returning id into v_id;

  -- THE REMINDER, to its owner only, in their timezone with their quiet hours (FDD A7).
  -- No actor and no connection: a block or a closed connection must not silence a
  -- person's own safety reminder.
  v_note := app.enqueue_notification(p_actor, 'checkin.due', 'checkin.due:' || v_id,
                                     null, null, null, p_due_at);
  select n.deliver_after into v_rem from app.notifications n where n.id = v_note;

  return query select v_id, p_due_at,
                      p_due_at + make_interval(mins => p_grace_minutes),
                      v_rem;
end;
$fn$;

revoke all on function app.schedule_checkin(uuid, uuid, timestamptz, integer, text, text,
  app.contact_channel, text, text, boolean, boolean) from public, anon, authenticated;

-- ---------------------------------------------------------------- resolving
-- ONE TAP, BEFORE OR AFTER THE CONTACT IS TOLD. `p_cancel` distinguishes "I no longer want
-- this" from "I'm OK" before an alert; after one, both mean the contact must be told the
-- person has checked in.
create or replace function app.resolve_checkin(
  p_actor      uuid,
  p_checkin_id uuid,
  p_cancel     boolean default false
)
returns table (state app.checkin_state, contact_will_be_told boolean)
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare v_c app.date_checkins;
begin
  select * into v_c from app.date_checkins c where c.id = p_checkin_id for update;
  -- NOT YOURS IS NOT FOUND: a check-in's existence is private to its owner.
  if v_c.id is null or v_c.user_id <> p_actor then
    raise exception 'unknown check-in' using errcode = 'no_data_found';
  end if;

  if v_c.state in ('acknowledged', 'cancelled') then
    return query select v_c.state, (v_c.notified_at is not null and v_c.resolution_sent_at is null);
    return;
  end if;

  update app.notifications n set state = 'suppressed', delivered_at = now()
   where n.dedupe_key = 'checkin.due:' || v_c.id and n.state = 'pending';

  if v_c.notified_at is null and p_cancel then
    update app.date_checkins c set state = 'cancelled', cancelled_at = now() where c.id = v_c.id;
    return query select 'cancelled'::app.checkin_state, false;
  else
    update app.date_checkins c set state = 'acknowledged', acknowledged_at = now() where c.id = v_c.id;
    return query select 'acknowledged'::app.checkin_state, v_c.notified_at is not null;
  end if;
end;
$fn$;

revoke all on function app.resolve_checkin(uuid, uuid, boolean) from public, anon, authenticated;

-- ---------------------------------------------------------------- the owner's read
create or replace function app.my_checkin(p_actor uuid, p_plan_id uuid)
returns table (
  checkin_id uuid, state app.checkin_state, due_at timestamptz, grace_minutes smallint,
  alert_at timestamptz, reminder_at timestamptz, contact_name text,
  contact_channel app.contact_channel, contact_hint text, contact_locale text,
  share_time boolean, share_venue boolean, notified_at timestamptz,
  resolution_pending boolean, resolution_sent_at timestamptz
)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare v_plan app.date_plans; v_elig record;
begin
  select * into v_plan from app.date_plans where id = p_plan_id;
  if v_plan.id is null then
    raise exception 'unknown date plan' using errcode = 'no_data_found';
  end if;
  -- A participant of the plan — and the rows are filtered to the CALLER's own below, so
  -- the other participant learns nothing, not even that a check-in exists.
  if not exists (select 1 from app.conversation_participants p
                  where p.conversation_id = v_plan.conversation_id and p.user_id = p_actor) then
    raise exception 'refused' using errcode = 'insufficient_privilege';
  end if;

  return query
  select c.id, c.state, c.due_at, c.grace_minutes,
         c.due_at + make_interval(mins => c.grace_minutes),
         (select n.deliver_after from app.notifications n
           where n.recipient_id = c.user_id and n.dedupe_key = 'checkin.due:' || c.id),
         c.contact_name, c.contact_channel,
         -- THE ADDRESS IS NEVER RETURNED WHOLE — enough to recognise, not to copy.
         case when c.contact_address is null then null
              when c.contact_channel = 'sms' then '•••' || right(c.contact_address, 2)
              else left(c.contact_address, 1) || '•••@' || split_part(c.contact_address, '@', 2)
         end,
         c.contact_locale, c.share_time, c.share_venue, c.notified_at,
         c.state = 'acknowledged' and c.notified_at is not null and c.resolution_sent_at is null,
         c.resolution_sent_at
    from app.date_checkins c
   where c.plan_id = p_plan_id and c.user_id = p_actor
   order by c.created_at desc
   limit 1;
end;
$fn$;

revoke all on function app.my_checkin(uuid, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- the job
-- Claims check-ins whose grace has run out (`alert`) and resolved alerts whose contact has
-- not yet been told (`resolution`). Returns what the worker needs to write and send ONE
-- message, and nothing about the other participant: there is no column to return.
create or replace function app.claim_checkin_work(
  p_now   timestamptz default now(),
  p_limit integer default 50
)
returns table (
  checkin_id uuid, kind text, contact_channel app.contact_channel, contact_address text,
  contact_name text, sender_name text, contact_locale text, sender_timezone text,
  share_time boolean, share_venue boolean, date_at timestamptz,
  venue_source text, venue_provider_ref text, venue_name text, venue_address text
)
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare v_ids uuid[];
begin
  -- scheduled -> due, at the time the person chose.
  update app.date_checkins c set state = 'due'
   where c.state = 'scheduled' and c.due_at <= p_now;

  with work as (
    select c.id from app.date_checkins c
     where (
             (c.state = 'due' and c.due_at + make_interval(mins => c.grace_minutes) <= p_now)
          or (c.state = 'acknowledged' and c.notified_at is not null and c.resolution_sent_at is null)
           )
       and c.contact_purged_at is null
       -- A claim is held for five minutes; a worker that died releases it by timing out.
       and (c.claimed_at is null or c.claimed_at < p_now - interval '5 minutes')
     order by c.due_at
     for update skip locked
     limit least(greatest(coalesce(p_limit, 50), 1), 200)
  ), claimed as (
    update app.date_checkins c set claimed_at = p_now
      from work where c.id = work.id
    returning c.id
  )
  select array_agg(claimed.id) into v_ids from claimed;

  return query
  select c.id,
         case when c.state = 'due' then 'alert' else 'resolution' end,
         c.contact_channel, c.contact_address, c.contact_name, c.sender_name,
         c.contact_locale, u.timezone, c.share_time, c.share_venue,
         case when c.share_time then o.proposed_at end,
         case when c.share_venue then coalesce(v.source, 'dev_fixture') end,
         case when c.share_venue then v.provider_ref end,
         case when c.share_venue then v.name end,
         case when c.share_venue then v.address_line end
    from app.date_checkins c
    join app.users u on u.id = c.user_id
    join app.date_plans p on p.id = c.plan_id
    left join app.date_plan_options o on o.id = p.selected_option_id
    left join app.venues v on v.id = o.venue_id
   where c.id = any(coalesce(v_ids, '{}'));
end;
$fn$;

revoke all on function app.claim_checkin_work(timestamptz, integer) from public, anon, authenticated;

create or replace function app.record_checkin_delivery(
  p_checkin_id uuid,
  p_kind       text,
  p_delivered  boolean,
  p_provider   text,
  p_ref        text,
  p_error_code text,
  p_now        timestamptz default now()
)
returns void
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
begin
  if not p_delivered then
    -- NOT DELIVERED IS NOT NOTIFIED. The claim is released and the row retried; nothing
    -- here may pretend a contact was told.
    update app.date_checkins
       set claimed_at = null, attempts = attempts + 1, last_error_code = p_error_code
     where id = p_checkin_id;
    return;
  end if;
  if p_kind = 'alert' then
    -- ONLY a still-due check-in becomes notified: one acknowledged mid-send stays resolved.
    update app.date_checkins
       set state = 'notified', notified_at = p_now, claimed_at = null,
           delivery_provider = p_provider, delivery_ref = p_ref, last_error_code = null
     where id = p_checkin_id and state = 'due';
  else
    update app.date_checkins
       set resolution_sent_at = p_now, claimed_at = null,
           delivery_provider = p_provider, delivery_ref = p_ref, last_error_code = null
     where id = p_checkin_id;
  end if;
end;
$fn$;

revoke all on function app.record_checkin_delivery(uuid, text, boolean, text, text, text, timestamptz)
  from public, anon, authenticated;

-- PURPOSE LIMITATION. The contact's details go when there is nothing left to tell them.
create or replace function app.purge_checkin_contacts(p_now timestamptz default now())
returns integer
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare v_n integer;
begin
  update app.date_checkins c
     set contact_name = null, contact_channel = null, contact_address = null,
         contact_purged_at = p_now
   where c.contact_purged_at is null
     and (
       -- resolved, with nothing owed to the contact
       (c.state in ('acknowledged', 'cancelled')
         and (c.notified_at is null or c.resolution_sent_at is not null))
       -- an alert nobody resolved, after a bounded hold
       or (c.state = 'notified'
         and c.notified_at < p_now - make_interval(mins => app.schedule_minutes('checkin_contact_hold')))
     );
  get diagnostics v_n = row_count;
  return v_n;
end;
$fn$;

revoke all on function app.purge_checkin_contacts(timestamptz) from public, anon, authenticated;

-- ---------------------------------------------------------------- DT-18: how did it go?
create type app.second_date_intent as enum ('again', 'not_again', 'unsure');

create table app.date_feedback (
  plan_id    uuid not null references app.date_plans(id) on delete cascade,
  user_id    uuid not null references app.users(id) on delete cascade,
  intent     app.second_date_intent not null,
  created_at timestamptz not null default now(),
  primary key (plan_id, user_id)
);

comment on table app.date_feedback is
  'PERSONAL DATA, and a PRIVATE decision: whether someone wants a second date. Purpose: the
   second-date-intent measure (FDD 8) and nothing else. NEVER shown to the other
   participant, never notified, never logged (rule 50 denies the decision family).
   Retention: deleted with the plan or the account.';

alter table app.date_feedback enable row level security;
revoke all on app.date_feedback from public, anon, authenticated;

create or replace function app.date_feedback_for(p_actor uuid, p_plan_id uuid)
returns table (eligible boolean, intent app.second_date_intent)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare v_plan app.date_plans; v_when timestamptz;
begin
  select * into v_plan from app.date_plans where id = p_plan_id;
  if v_plan.id is null or not exists (
       select 1 from app.conversation_participants p
        where p.conversation_id = v_plan.conversation_id and p.user_id = p_actor) then
    raise exception 'unknown date plan' using errcode = 'no_data_found';
  end if;
  select o.proposed_at into v_when from app.date_plan_options o where o.id = v_plan.selected_option_id;
  return query
  select (v_plan.confirmed_at is not null and v_plan.cancelled_at is null
          and v_when is not null and v_when <= now()),
         (select f.intent from app.date_feedback f
           where f.plan_id = p_plan_id and f.user_id = p_actor);
end;
$fn$;

revoke all on function app.date_feedback_for(uuid, uuid) from public, anon, authenticated;

create or replace function app.record_date_feedback(
  p_actor   uuid,
  p_plan_id uuid,
  p_intent  app.second_date_intent
)
returns app.second_date_intent
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare v_ok boolean; v_existing app.second_date_intent;
begin
  select eligible, intent into v_ok, v_existing from app.date_feedback_for(p_actor, p_plan_id);
  if not v_ok then
    raise exception 'feedback_not_open' using errcode = 'invalid_parameter_value';
  end if;
  -- FINAL ONCE GIVEN, like other private decisions: the first answer is the measure.
  if v_existing is not null then
    return v_existing;
  end if;
  insert into app.date_feedback (plan_id, user_id, intent) values (p_plan_id, p_actor, p_intent);
  return p_intent;
end;
$fn$;

revoke all on function app.record_date_feedback(uuid, uuid, app.second_date_intent)
  from public, anon, authenticated;

commit;
