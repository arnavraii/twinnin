-- 0074_trusted_contact_confirmation.sql — M9-D. A trusted contact AGREES before they can
-- ever be told anything (product owner, 2026-11-18).
--
-- "Require one-time confirmation before that person becomes eligible for automatic
-- missed-check-in alerts. Until confirmed, the user may configure them but escalation must
-- fail closed. Confirmation must clearly describe what TWINNIN may send; do not interpret an
-- address/phone number supplied by the user as the contact's consent."
--
-- So a contact named in a check-in becomes a `pending` trusted contact. The first message
-- they can receive is a REQUEST that says exactly what Twinnin may send and holds a one-time
-- link; only their own answer moves them to `confirmed`. An alert is claimed ONLY for a
-- confirmed contact — an unconfirmed one is never told, and the person is shown that. A
-- decline or a later withdrawal deletes their details at once.
--
-- The request goes through the same gated channel as the alert (`contact_notify.ts`): in
-- production no provider is approved, so no request is sent, nobody can confirm, and nothing
-- escalates. Fail-closed is the default, not a special case.
--
-- Forward-only (rule 53): 0071 is applied, so its functions are REPLACED here, not edited.

begin;

create type app.contact_confirmation_state as enum
  ('pending', 'confirmed', 'declined', 'expired', 'revoked');

create table app.trusted_contacts (
  id                uuid primary key default gen_random_uuid(),
  owner_id          uuid not null references app.users(id) on delete cascade,

  -- THE CONTACT: a NON-USER's details, purged the moment they decline, withdraw or let the
  -- request expire.
  contact_name      text,
  channel           app.contact_channel,
  address           text,
  -- The language the contact is written to in.
  locale            text not null,
  -- How the contact knows the person — typed by them for the check-in that named the contact.
  sender_name       text not null,

  state             app.contact_confirmation_state not null default 'pending',
  -- ONE-TIME LINK: only its sha256 is held; the token itself exists in one message.
  -- Hex text, not bytea: the application database holds no binary blobs (030, FDD E5).
  token_hash        text,
  requested_at      timestamptz not null default now(),
  expires_at        timestamptz not null,
  request_sent_at   timestamptz,
  decided_at        timestamptz,
  address_purged_at timestamptz,

  -- Delivery bookkeeping for the request: opaque, never the message.
  claimed_at        timestamptz,
  attempts          integer not null default 0,
  delivery_provider text,
  delivery_ref      text,
  last_error_code   text,

  constraint trusted_contact_locale check (locale in ('en-CA', 'en-US', 'fr-CA')),
  constraint trusted_contact_whole
    check (
      (address_purged_at is null and contact_name is not null and channel is not null
        and address is not null)
      or (address_purged_at is not null and contact_name is null and channel is null
        and address is null and token_hash is null)
    ),
  constraint trusted_contact_address_shape
    check (
      address is null
      or (channel = 'email' and address ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' and char_length(address) <= 254)
      or (channel = 'sms' and address ~ '^\+[1-9][0-9]{7,14}$')
    ),
  -- Only a live contact holds details: a decision against them removes them.
  constraint trusted_contact_purged_when_closed
    check (state in ('pending', 'confirmed') or address_purged_at is not null)
);

comment on table app.trusted_contacts is
  'PERSONAL DATA OF A NON-USER, named by a Twinnin user as their trusted contact. Purpose:
   asking that person once whether they agree to receive missed-check-in messages, and —
   only if they agree — reaching them (D-M9-03 B, M9-D). Retention: details deleted on
   decline, withdrawal or request expiry (contact_request_ttl); a confirmed contact is kept
   until withdrawn or the owner''s account is deleted. Owner-only; never visible to a date
   counterparty. Supplying an address is NOT consent: only the contact''s own answer is.';

-- ONE LIVE ROW per person, channel and address: re-naming a confirmed contact reuses the
-- confirmation instead of asking again.
create unique index trusted_contacts_one_live
  on app.trusted_contacts (owner_id, channel, lower(address))
  where state in ('pending', 'confirmed');
create unique index trusted_contacts_token on app.trusted_contacts (token_hash)
  where token_hash is not null;

alter table app.trusted_contacts enable row level security;
revoke all on app.trusted_contacts from public, anon, authenticated;

alter table app.date_checkins
  add column trusted_contact_id uuid references app.trusted_contacts(id) on delete set null;

insert into app.date_schedule_settings (key, minutes, review_due, note) values
  ('contact_request_ttl',         10080, '2027-03-01',
   'A request a contact has not answered expires, and their details are deleted, after this long'),
  ('contact_request_daily_limit',     3, '2027-03-01',
   'New contacts one person may ask in 24 hours — a request is a message to a third party');

-- ---------------------------------------------------------------- the words
-- The request and the page say the SAME thing: what Twinnin may send, and what it never
-- will. `{link}` is allowed in the request alone. fr-CA is an authored draft pending human
-- review (rule 9), like every M9-C contact template.
alter table app.checkin_message_templates drop constraint checkin_template_kind;
alter table app.checkin_message_templates add constraint checkin_template_kind
  check (kind in ('alert', 'alert_when', 'alert_venue', 'resolution',
                  'confirm_request', 'confirm_page'));
alter table app.checkin_message_templates drop constraint checkin_template_placeholders;
alter table app.checkin_message_templates add constraint checkin_template_placeholders
  check (text !~ '\{(?!sender\}|when\}|venue\}|link\})[a-z_]+\}'
         and (kind = 'confirm_request' or text !~ '\{link\}'));

insert into app.checkin_message_templates (kind, locale, text) values
  ('confirm_request', 'en-CA', '{sender} would like you as their trusted contact for dates arranged on Twinnin. If they set a safety check-in and don''t check in on time, Twinnin would send you one short message saying they haven''t checked in yet, and another when they do. It never says who they are with. It includes the date''s time or place only if they choose. Twinnin never contacts police or emergency services. To agree: {link} If you don''t agree, Twinnin will not message you about them again.'),
  ('confirm_request', 'en-US', '{sender} would like you as their trusted contact for dates arranged on Twinnin. If they set a safety check-in and don''t check in on time, Twinnin would send you one short message saying they haven''t checked in yet, and another when they do. It never says who they are with. It includes the date''s time or place only if they choose. Twinnin never contacts police or emergency services. To agree: {link} If you don''t agree, Twinnin will not message you about them again.'),
  ('confirm_request', 'fr-CA', '{sender} aimerait que vous soyez sa personne de confiance pour les rendez-vous organisés sur Twinnin. Si cette personne programme une confirmation de sécurité et ne confirme pas à temps, Twinnin vous enverrait un court message indiquant qu''elle n''a pas encore confirmé, puis un autre lorsqu''elle l''aura fait. Le message n''indique jamais avec qui elle est. Il inclut l''heure ou le lieu du rendez-vous seulement si elle le choisit. Twinnin ne communique jamais avec la police ni avec les services d''urgence. Pour accepter : {link} Si vous n''acceptez pas, Twinnin ne vous écrira plus à son sujet.'),
  ('confirm_page', 'en-CA', '{sender} would like you as their trusted contact for dates arranged on Twinnin. If you agree: when they set a safety check-in and don''t check in on time, Twinnin sends you one short message saying they haven''t checked in yet, and another when they do. It never says who they are with. It includes the date''s time or place only if they choose. Twinnin never contacts police or emergency services. You can withdraw at any time from this page, and your details are then deleted.'),
  ('confirm_page', 'en-US', '{sender} would like you as their trusted contact for dates arranged on Twinnin. If you agree: when they set a safety check-in and don''t check in on time, Twinnin sends you one short message saying they haven''t checked in yet, and another when they do. It never says who they are with. It includes the date''s time or place only if they choose. Twinnin never contacts police or emergency services. You can withdraw at any time from this page, and your details are then deleted.'),
  ('confirm_page', 'fr-CA', '{sender} aimerait que vous soyez sa personne de confiance pour les rendez-vous organisés sur Twinnin. Si vous acceptez : lorsque cette personne programme une confirmation de sécurité et ne confirme pas à temps, Twinnin vous envoie un court message indiquant qu''elle n''a pas encore confirmé, puis un autre lorsqu''elle l''aura fait. Le message n''indique jamais avec qui elle est. Il inclut l''heure ou le lieu du rendez-vous seulement si elle le choisit. Twinnin ne communique jamais avec la police ni avec les services d''urgence. Vous pouvez retirer votre accord en tout temps à partir de cette page; vos coordonnées sont alors supprimées.');

-- ---------------------------------------------------------------- scheduling (replaces 0071)
-- Unchanged rules, plus: the named contact is LINKED to a trusted-contact row — an existing
-- live one for the same address, or a new `pending` one, within a daily request limit.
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
  v_tc    uuid;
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

  -- THE CONTACT: reuse a live confirmation, or ask — within a limit, because every new
  -- contact is a message to somebody who never signed up for anything.
  select t.id into v_tc from app.trusted_contacts t
   where t.owner_id = p_actor and t.channel = p_contact_channel
     and lower(t.address) = lower(btrim(p_contact_address))
     and t.state in ('pending', 'confirmed');
  if v_tc is null then
    select count(*) into v_count from app.trusted_contacts t
     where t.owner_id = p_actor and t.requested_at > now() - interval '24 hours';
    if v_count >= app.schedule_minutes('contact_request_daily_limit') then
      raise exception 'contact_request_limit' using errcode = 'invalid_parameter_value';
    end if;
  end if;

  insert into app.date_checkins
    (plan_id, user_id, due_at, grace_minutes, sender_name, contact_name, contact_channel,
     contact_address, contact_locale, share_time, share_venue)
  values
    (p_plan_id, p_actor, p_due_at, p_grace_minutes, btrim(p_sender_name), btrim(p_contact_name),
     p_contact_channel, btrim(p_contact_address), p_contact_locale,
     coalesce(p_share_time, false), coalesce(p_share_venue, false))
  returning id into v_id;

  if v_tc is null then
    insert into app.trusted_contacts
      (owner_id, contact_name, channel, address, locale, sender_name, expires_at)
    values
      (p_actor, btrim(p_contact_name), p_contact_channel, btrim(p_contact_address),
       p_contact_locale, btrim(p_sender_name),
       now() + make_interval(mins => app.schedule_minutes('contact_request_ttl')))
    returning id into v_tc;
  end if;
  update app.date_checkins c set trusted_contact_id = v_tc where c.id = v_id;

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

-- ---------------------------------------------------------------- the owner's view (replaces 0071)
-- Adds `contact_state`, so the person sees whether their contact can be told at all.
drop function app.my_checkin(uuid, uuid);
create function app.my_checkin(p_actor uuid, p_plan_id uuid)
returns table (
  checkin_id uuid, state app.checkin_state, due_at timestamptz, grace_minutes smallint,
  alert_at timestamptz, reminder_at timestamptz, contact_name text,
  contact_channel app.contact_channel, contact_hint text, contact_locale text,
  share_time boolean, share_venue boolean, notified_at timestamptz,
  resolution_pending boolean, resolution_sent_at timestamptz, contact_state text
)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare v_plan app.date_plans;
begin
  select * into v_plan from app.date_plans where id = p_plan_id;
  if v_plan.id is null then
    raise exception 'unknown date plan' using errcode = 'no_data_found';
  end if;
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
         case when c.contact_address is null then null
              when c.contact_channel = 'sms' then '•••' || right(c.contact_address, 2)
              else left(c.contact_address, 1) || '•••@' || split_part(c.contact_address, '@', 2)
         end,
         c.contact_locale, c.share_time, c.share_venue, c.notified_at,
         c.state = 'acknowledged' and c.notified_at is not null and c.resolution_sent_at is null,
         c.resolution_sent_at,
         t.state::text
    from app.date_checkins c
    left join app.trusted_contacts t on t.id = c.trusted_contact_id
   where c.plan_id = p_plan_id and c.user_id = p_actor
   order by c.created_at desc
   limit 1;
end;
$fn$;

revoke all on function app.my_checkin(uuid, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- the job (replaces 0071)
-- AN ALERT IS CLAIMED ONLY FOR A CONFIRMED CONTACT. One whose grace has run out with an
-- unconfirmed contact is marked `contact_unconfirmed` and stays `due` — never notified.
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
  update app.date_checkins c set state = 'due'
   where c.state = 'scheduled' and c.due_at <= p_now;

  update app.date_checkins c set last_error_code = 'contact_unconfirmed'
   where c.state = 'due'
     and c.due_at + make_interval(mins => c.grace_minutes) <= p_now
     and c.last_error_code is distinct from 'contact_unconfirmed'
     and not exists (select 1 from app.trusted_contacts t
                      where t.id = c.trusted_contact_id and t.state = 'confirmed');

  with work as (
    select c.id from app.date_checkins c
     where (
             (c.state = 'due' and c.due_at + make_interval(mins => c.grace_minutes) <= p_now
              and exists (select 1 from app.trusted_contacts t
                           where t.id = c.trusted_contact_id and t.state = 'confirmed'))
          or (c.state = 'acknowledged' and c.notified_at is not null and c.resolution_sent_at is null)
           )
       and c.contact_purged_at is null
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

-- ---------------------------------------------------------------- requests
-- Claims pending contacts whose request has not gone out, and mints the ONE-TIME token for
-- the message — returned once, held only as a hash.
create or replace function app.claim_contact_requests(
  p_now   timestamptz default now(),
  p_limit integer default 50
)
returns table (
  contact_id uuid, channel app.contact_channel, address text, contact_name text,
  sender_name text, locale text, token text
)
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare r record; v_token text;
begin
  for r in
    select t.id from app.trusted_contacts t
     where t.state = 'pending' and t.request_sent_at is null and t.address is not null
       and t.expires_at > p_now
       and (t.claimed_at is null or t.claimed_at < p_now - interval '5 minutes')
     order by t.requested_at
     for update skip locked
     limit least(greatest(coalesce(p_limit, 50), 1), 200)
  loop
    -- pg_catalog only (the 0053 reasoning): two v4 UUIDs through sha256, hex.
    v_token := encode(sha256(convert_to(gen_random_uuid()::text || gen_random_uuid()::text, 'utf8')), 'hex');
    update app.trusted_contacts t
       set claimed_at = p_now, token_hash = encode(sha256(convert_to(v_token, 'utf8')), 'hex')
     where t.id = r.id;
    return query select t.id, t.channel, t.address, t.contact_name, t.sender_name, t.locale, v_token
                   from app.trusted_contacts t where t.id = r.id;
  end loop;
end;
$fn$;

revoke all on function app.claim_contact_requests(timestamptz, integer) from public, anon, authenticated;

create or replace function app.record_contact_request_delivery(
  p_contact_id uuid,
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
    -- NOT SENT: the token never reached anyone, so it is withdrawn and the claim released.
    update app.trusted_contacts
       set claimed_at = null, attempts = attempts + 1, last_error_code = p_error_code,
           token_hash = null
     where id = p_contact_id;
    return;
  end if;
  update app.trusted_contacts
     set request_sent_at = p_now, claimed_at = null, delivery_provider = p_provider,
         delivery_ref = p_ref, last_error_code = null
   where id = p_contact_id and state = 'pending';
end;
$fn$;

revoke all on function app.record_contact_request_delivery(uuid, boolean, text, text, text, timestamptz)
  from public, anon, authenticated;

-- ---------------------------------------------------------------- the contact's own answer
-- Reached only with the one-time token. Returns the description in the contact's language
-- and the person's chosen name — never the address, never anything about the date.
create or replace function app.contact_confirmation_view(p_token text)
returns table (state text, locale text, sender_name text, description text)
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare t app.trusted_contacts;
begin
  select * into t from app.trusted_contacts c
   where c.token_hash = encode(sha256(convert_to(coalesce(p_token, ''), 'utf8')), 'hex')
     and c.state in ('pending', 'confirmed')
     and (c.state = 'confirmed' or c.expires_at > now());
  if t.id is null then
    raise exception 'unknown or expired link' using errcode = 'no_data_found';
  end if;
  return query
  select t.state::text, t.locale, t.sender_name,
         replace(m.text, '{sender}', t.sender_name)
    from app.checkin_message_templates m
   where m.kind = 'confirm_page' and m.locale = t.locale;
end;
$fn$;

revoke all on function app.contact_confirmation_view(text) from public, anon, authenticated;

-- AGREE, DECLINE, or — once agreed — WITHDRAW. A decline or withdrawal deletes the contact's
-- details everywhere they are held, at once, and is audited in the same transaction
-- (rule 44): it is a consent decision, by somebody who is not a user.
create or replace function app.decide_contact_confirmation(p_token text, p_accept boolean)
returns text
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare t app.trusted_contacts; v_new app.contact_confirmation_state;
begin
  select * into t from app.trusted_contacts c
   where c.token_hash = encode(sha256(convert_to(coalesce(p_token, ''), 'utf8')), 'hex')
     and c.state in ('pending', 'confirmed')
     and (c.state = 'confirmed' or c.expires_at > now())
   for update;
  if t.id is null then
    raise exception 'unknown or expired link' using errcode = 'no_data_found';
  end if;
  if p_accept is null then
    raise exception 'decision_required' using errcode = 'invalid_parameter_value';
  end if;

  v_new := case
             when p_accept and t.state = 'pending' then 'confirmed'
             when p_accept then t.state                      -- already agreed: idempotent
             when t.state = 'pending' then 'declined'
             else 'revoked'
           end;
  if v_new = t.state then
    return v_new::text;
  end if;

  if v_new = 'confirmed' then
    update app.trusted_contacts set state = 'confirmed', decided_at = now() where id = t.id;
  else
    update app.trusted_contacts
       set state = v_new, decided_at = now(), contact_name = null, channel = null,
           address = null, token_hash = null, address_purged_at = now()
     where id = t.id;
    -- And every copy in a check-in that has not finished: nothing is kept to reach them.
    update app.date_checkins c
       set contact_name = null, contact_channel = null, contact_address = null,
           contact_purged_at = now()
     where c.trusted_contact_id = t.id and c.contact_purged_at is null;
  end if;

  perform app.audit_write(
    p_event_type   => 'trusted_contact.' || v_new::text,
    p_subject_type => 'trusted_contact',
    p_subject_id   => t.id::text,
    p_actor_type   => 'service',
    p_before       => jsonb_build_object('state', t.state),
    p_after        => jsonb_build_object('state', v_new));
  return v_new::text;
end;
$fn$;

revoke all on function app.decide_contact_confirmation(text, boolean) from public, anon, authenticated;

-- ---------------------------------------------------------------- purpose limitation (replaces 0071)
-- 0071's rules, plus: an unanswered request EXPIRES and its details go; and a check-in whose
-- contact never agreed lets go of its copy after the same hold an alert would have had.
create or replace function app.purge_checkin_contacts(p_now timestamptz default now())
returns integer
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare v_n integer;
begin
  update app.trusted_contacts t
     set state = 'expired', contact_name = null, channel = null, address = null,
         token_hash = null, address_purged_at = p_now
   where t.state = 'pending' and t.expires_at <= p_now;

  update app.date_checkins c
     set contact_name = null, contact_channel = null, contact_address = null,
         contact_purged_at = p_now
   where c.contact_purged_at is null
     and (
       (c.state in ('acknowledged', 'cancelled')
         and (c.notified_at is null or c.resolution_sent_at is not null))
       or (c.state = 'notified'
         and c.notified_at < p_now - make_interval(mins => app.schedule_minutes('checkin_contact_hold')))
       or (c.state = 'due'
         and c.due_at + make_interval(mins => c.grace_minutes)
             + make_interval(mins => app.schedule_minutes('checkin_contact_hold')) < p_now
         and not exists (select 1 from app.trusted_contacts t
                          where t.id = c.trusted_contact_id and t.state = 'confirmed'))
     );
  get diagnostics v_n = row_count;
  return v_n;
end;
$fn$;

revoke all on function app.purge_checkin_contacts(timestamptz) from public, anon, authenticated;

commit;
