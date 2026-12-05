-- 0049 — M8-C: notifications.
--
-- Three things in this file are structural rather than procedural, and each exists
-- because the corresponding mistake is the one that actually gets made.
--
-- 1. **THERE IS NO COLUMN THAT COULD HOLD A MESSAGE BODY.** `app.notifications` carries a
--    class and opaque references, and the visible text is built at dispatch from a
--    reviewed template plus a display name. A payload cannot leak a message, an answer, a
--    chemistry value or a report narrative, because there is nowhere to put one. A rule
--    that says "do not include intimate content" is a rule somebody has to remember; a
--    schema with no field for it is not.
--
-- 2. **THE CLASS IS AN ENUM WITH ONLY THE AUTHORIZED VALUES.** There is no
--    `safety.blocked`, no `keep_talking.declined`, no streak and no engagement class, so
--    none can be enqueued. "Never notify a user that they were blocked, or who declined
--    Keep Talking, or about private safety actions" is then a property of the type system
--    rather than of a code review.
--
-- 3. **DELIVERY TIME IS RESOLVED IN THE RECIPIENT'S TIMEZONE, FROM A STORED VALUE**
--    (TDD B8: "Timezone is stored per user, not inferred at send time"). The sender's
--    timezone is never read on this path — there is no parameter that carries one.
--
-- NOTIFICATION FAILURE MUST NOT FAIL THE UNDERLYING TRANSACTION. `app.notify_*` wraps its
-- own work and swallows its own errors: a message is sent, or a connection is made,
-- whether or not anybody can be told about it. The reverse — losing a message because a
-- notification row would not insert — is the failure that actually hurts someone.

begin;

-- ---------------------------------------------------------------- the user's timezone
-- On `app.users` rather than in the notification table, because a timezone is a property
-- of a person and not of a feature: date reminders, calendar entries and safety check-ins
-- resolve in it too (FDD A7). Nullable, because it is not known until a device reports it
-- and a guess would be worse than an absence.
alter table app.users add column timezone text;

comment on column app.users.timezone is
  'IANA timezone, reported by the user''s device and STORED (TDD B8). Never inferred at
   send time, and never taken from the sender when scheduling for a recipient. Null means
   not yet known — scheduling then delivers immediately rather than guessing a zone and
   holding a notification in somebody else''s night.';

-- VALIDATED AGAINST THE DATABASE'S OWN ZONE TABLE, not a regex: "America/Toronto" and
-- "Not/AZone" are indistinguishable by shape, and an unknown zone makes every quiet-hours
-- calculation for that user raise at delivery time instead of at the moment somebody set
-- it.
--
-- A trigger rather than a CHECK constraint, because a check cannot contain a subquery and
-- `pg_timezone_names` is a function, not a constant. The domain setter validates too; this
-- is the layer that holds whatever the setter forgets.
create or replace function app.assert_timezone_known()
returns trigger
language plpgsql
as $$
begin
  if new.timezone is not null
     and not exists (select 1 from pg_timezone_names z where z.name = new.timezone) then
    raise exception 'unknown timezone: %', new.timezone
      using errcode = 'invalid_parameter_value';
  end if;
  return new;
end;
$$;

create trigger users_timezone_known
  before insert or update of timezone on app.users
  for each row execute function app.assert_timezone_known();

-- ---------------------------------------------------------------- quiet hours
create table app.notification_preferences (
  user_id      uuid primary key references app.users(id) on delete cascade,

  -- Local wall-clock times in the user's own zone. A quiet window is a pair or neither:
  -- one half of it is not a window, and treating a null end as midnight would silently
  -- invent a policy.
  quiet_start  time,
  quiet_end    time,

  push_enabled boolean not null default true,
  updated_at   timestamptz not null default now(),

  constraint quiet_hours_are_a_pair
    check ((quiet_start is null) = (quiet_end is null)),
  -- A zero-length window would suppress nothing while looking like it suppressed
  -- everything, which is the worst of both.
  constraint quiet_hours_not_empty
    check (quiet_start is null or quiet_start <> quiet_end)
);

comment on table app.notification_preferences is
  'PERSONAL DATA (a sleep schedule is one). Purpose: delivering notifications at a time
   the recipient chose. Retention class: deleted with the account (on delete cascade).
   The window is LOCAL WALL-CLOCK TIME in app.users.timezone, so it follows the user
   across a DST change and across travel without being rewritten.';

alter table app.notification_preferences enable row level security;

-- ---------------------------------------------------------------- devices
create type app.device_platform as enum ('android', 'ios');

create table app.device_tokens (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references app.users(id) on delete cascade,

  -- The provider's registration token. A credential-shaped value: it addresses a device
  -- and must never be logged (rule 50 denies the `token` family by name already).
  token        text not null,
  platform     app.device_platform not null,

  created_at   timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  revoked_at   timestamptz,
  revoke_reason text,

  constraint device_tokens_revoke_has_reason
    check ((revoked_at is null) = (revoke_reason is null)),
  constraint device_tokens_token_not_empty
    check (char_length(btrim(token)) > 0)
);

-- ONE LIVE OWNER PER TOKEN. A device that signs out and signs in as someone else
-- re-registers the same provider token; without this the previous owner keeps a live row
-- and the next notification for them lands on a stranger's lock screen. Partial, because
-- revoked rows are kept as a record and would otherwise collide.
create unique index device_tokens_one_live_owner
  on app.device_tokens (token) where revoked_at is null;

create index device_tokens_user_live_idx
  on app.device_tokens (user_id) where revoked_at is null;

comment on table app.device_tokens is
  'PERSONAL DATA, and credential-shaped: a push token addresses one person''s device.
   Purpose: delivering authorized notifications. Retention class: revoked on logout,
   rotation or provider rejection, and deleted with the account. NEVER logged — rule 50
   denies the `token` family by name, and the dispatcher logs a device COUNT, never a
   token.';

alter table app.device_tokens enable row level security;

-- ---------------------------------------------------------------- the queue
-- ONLY THE AUTHORIZED CLASSES EXIST. Adding `safety.blocked` or `keep_talking.declined`
-- would take a migration and a review, which is the point: the instruction not to notify
-- about them is enforced by the type rather than remembered by a reader.
create type app.notification_class as enum (
  -- A new message in a persistent conversation.
  'chat.message',
  -- A mutual Keep Talking produced a connection. Sent to BOTH participants, because a
  -- mutual outcome is the one Keep Talking result that is not private (rule 75).
  'connection.created'
);

comment on type app.notification_class is
  'The complete set. There is deliberately no class for a block, a report, a Keep Talking
   DECLINE or an engagement/streak prompt: the first three are private decisions whose
   disclosure the product forbids (rules 25, 29, 78), and the last is the gamification
   rule 25 excludes. A new class is a migration, not a parameter.';

create type app.notification_state as enum (
  'pending',    -- scheduled, not yet attempted
  'sent',       -- handed to the provider
  'failed',     -- the provider refused, or no device could be addressed
  'suppressed'  -- still true at schedule time, no longer true at delivery time
);

create table app.notifications (
  id             uuid primary key default gen_random_uuid(),
  recipient_id   uuid not null references app.users(id) on delete cascade,
  class          app.notification_class not null,

  -- WHO IT IS ABOUT, so the dispatcher can resolve a display name. An id, never a name:
  -- a name copied in at schedule time would be stale by delivery, and would put personal
  -- data in a queue row that does not need it.
  actor_id       uuid references app.users(id) on delete cascade,

  -- WHERE IT POINTS. Opaque references, re-authorized when the deep link is opened.
  conversation_id uuid references app.conversations(id) on delete cascade,
  connection_id   uuid references app.connections(id) on delete cascade,

  -- Idempotence. The same (recipient, key) is enqueued once however many times the
  -- producing path runs — a retried send must not produce a second notification.
  dedupe_key     text not null,

  created_at     timestamptz not null default now(),
  -- Resolved in the RECIPIENT's timezone at schedule time (TDD B8).
  deliver_after  timestamptz not null,

  state          app.notification_state not null default 'pending',
  attempts       integer not null default 0,
  claimed_at     timestamptz,
  delivered_at   timestamptz,
  -- A CODE, never a provider message: a provider payload can echo back a token or a
  -- request body (the lesson of 0011's assurance errors).
  last_error_code text,

  constraint notifications_dedupe_not_empty
    check (char_length(btrim(dedupe_key)) > 0)
);

-- THERE IS NO `title`, `body`, `preview` OR `payload` COLUMN, and that is the control.
-- The visible text is built at dispatch from a reviewed template plus a display name, so
-- a message body, a game answer, a chemistry value or a report narrative has nowhere to
-- be stored even by accident (rule 50).

create unique index notifications_dedupe
  on app.notifications (recipient_id, dedupe_key);

create index notifications_due_idx
  on app.notifications (deliver_after) where state = 'pending';

comment on table app.notifications is
  'The delivery queue. PERSONAL DATA — that A was notified about B at a time is a record
   of a relationship. Purpose: delivering authorized notifications at a time the recipient
   chose. Retention class: deleted with either account (on delete cascade).
   IT HOLDS NO CONTENT. There is no title, body, preview or payload column: the visible
   text is built at dispatch from a reviewed template and a display name, so intimate
   content cannot reach a payload through this table (rule 50).';

alter table app.notifications enable row level security;

-- ---------------------------------------------------------------- templates
-- TDD: "All localizable content — prompts, UI strings, legal copy, NOTIFICATION TEMPLATES
-- — is stored as a locale-independent record plus one translation row per locale, with a
-- review status." The class is the locale-independent record; these are the renderings.
create table app.notification_templates (
  class       app.notification_class not null,
  -- The three shipping locales (rule 9). Not a foreign key to `policy.locales`, which is
  -- keyed by policy VERSION — a template is not versioned policy, and tying it to one
  -- would retire every template whenever a jurisdiction published a new policy row.
  locale      text not null,
  -- `{name}` is the only placeholder, and it is the COUNTERPARTY's display name. There is
  -- no `{message}` placeholder, and a template containing one is refused below.
  title       text not null,
  body        text,
  status      text not null default 'draft',
  reviewed_by text,
  reviewed_at timestamptz,
  primary key (class, locale),

  constraint notification_templates_locale_supported
    check (locale in ('en-CA', 'en-US', 'fr-CA')),
  constraint notification_templates_status
    check (status in ('draft', 'reviewed')),
  constraint notification_templates_reviewed_has_reviewer
    check (status <> 'reviewed' or (reviewed_by is not null and reviewed_at is not null)),

  -- THE CONTENT RULE, AS A CONSTRAINT. A template that interpolated a message, an answer,
  -- a prompt or a chemistry value would put intimate content in a push payload; the only
  -- substitution this system performs is `{name}`.
  constraint notification_templates_no_content_placeholder
    check (
      title !~ '\{(message|body|preview|answer|option|prompt|chemistry|score|reason|narrative)\}'
      and (body is null or body !~ '\{(message|body|preview|answer|option|prompt|chemistry|score|reason|narrative)\}')
    )
);

comment on table app.notification_templates is
  'Notification copy, per class per locale, with a review status (TDD). Rendered in the
   RECIPIENT''s locale, never the sender''s (FDD A7). The only placeholder is {name};
   notification_templates_no_content_placeholder refuses a template that would interpolate
   a message, an answer, a prompt or a chemistry value into a push payload.';

alter table app.notification_templates enable row level security;

-- ---------------------------------------------------------------- quiet-hours resolution
-- The delivery time for a notification scheduled now.
--
-- WALL CLOCK, IN THE RECIPIENT'S ZONE. The window is stored as local times, so it follows
-- the user through a DST change and through travel without anybody rewriting a row — a
-- 22:00 quiet start is 22:00 in March and 22:00 in July, which is what a person means by
-- it.
create or replace function app.next_delivery_time(
  p_user uuid,
  p_at   timestamptz default now()
)
returns timestamptz
language plpgsql
stable
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_tz      text;
  v_start   time;
  v_end     time;
  v_local   timestamp;
  v_time    time;
  v_quiet   boolean;
  v_target  timestamp;
begin
  select u.timezone into v_tz from app.users u where u.id = p_user;
  select n.quiet_start, n.quiet_end into v_start, v_end
    from app.notification_preferences n where n.user_id = p_user;

  -- NO ZONE IS NOT A QUIET ZONE. Without a stored timezone there is no honest way to say
  -- whether it is night where this person is, and holding a notification against a
  -- guessed zone could bury it for hours. Deliver now, and the absence stays visible.
  if v_tz is null or v_start is null then
    return p_at;
  end if;

  v_local := p_at at time zone v_tz;
  v_time  := v_local::time;

  -- An OVERNIGHT window wraps midnight: 22:00–07:00 is quiet when the local time is at or
  -- after the start OR before the end. A same-day window is the plain between. Getting
  -- this backwards is the classic version of this bug, and it fails in exactly the hours
  -- the feature exists to protect.
  v_quiet := case
    when v_start < v_end then v_time >= v_start and v_time < v_end
    else v_time >= v_start or v_time < v_end
  end;

  if not v_quiet then
    return p_at;
  end if;

  -- The next local wall-clock occurrence of the window's end.
  v_target := date_trunc('day', v_local) + v_end;
  if v_target <= v_local then
    v_target := v_target + interval '1 day';
  end if;

  -- Back to an absolute instant THROUGH THE ZONE, which is what makes DST correct: on the
  -- spring-forward day the local 02:30 does not exist and Postgres resolves it forward; on
  -- the autumn day the duplicated hour resolves to the first occurrence. Either way the
  -- answer is a real instant at or after the end of the quiet window, which is the
  -- promise.
  return v_target at time zone v_tz;
end;
$fn$;

revoke all on function app.next_delivery_time(uuid, timestamptz)
  from public, anon, authenticated;

comment on function app.next_delivery_time is
  'When a notification scheduled at p_at may be delivered, resolved in the RECIPIENT''s
   stored timezone (TDD B8). Handles overnight windows that cross midnight and DST
   transitions, because the window is local wall-clock time converted through the zone.
   A user with no stored timezone is delivered to IMMEDIATELY rather than held against a
   guess.';

commit;
