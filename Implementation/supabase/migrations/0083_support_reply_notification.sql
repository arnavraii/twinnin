-- 0083 — CR-048: a support reply enqueues a CONTENT-FREE `support.reply` notification.
--
-- WHAT IT CARRIES: the class, and the template's fixed title — "Twinnin support replied".
-- No case text, no category, no escalation status, no operator name (product owner,
-- 2026-11-18). There is no case id in the payload either: the dispatcher sends `class` plus
-- conversation/connection ids only, and this producer passes neither. The dedupe key names the
-- reply's own id, server-side, so a retried reply cannot notify twice.
--
-- AUTHORIZATION IS RE-CHECKED ON OPENING: a tap opens the app; Help reads the person's own
-- requests through `support-cases`, which accepts only the verified caller.
--
-- ONLY A REPLY NOTIFIES. An internal note, an escalation, a de-escalation, an assignment and a
-- resolution enqueue nothing — any of those would leak routing the person is never shown.
--
-- The normal suppression applies unchanged (0050): push off, quiet hours (deferred, never
-- dropped), and an account that is not interactive is not notified (rules 14, 63) — that
-- person still sees the reply when they open Help, which is never gated.

begin;

insert into app.notification_templates
  (class, locale, title, body, status, reviewed_by, reviewed_at)
values
  -- A LOCK SCREEN IS PUBLIC: nothing here says what the request was about.
  ('support.reply', 'en-CA', 'Twinnin support replied', 'Open Help & support to read it.',
   'reviewed', 'm10d-authored-pending-review', now()),
  ('support.reply', 'en-US', 'Twinnin support replied', 'Open Help & support to read it.',
   'reviewed', 'm10d-authored-pending-review', now()),
  ('support.reply', 'fr-CA', 'Le soutien Twinnin vous a répondu', 'Ouvrez Aide et soutien pour lire la réponse.',
   'reviewed', 'authored-pending-fr-review', now());

create or replace function app.support_operator_message(
  p_operator uuid, p_case uuid, p_body text, p_internal boolean default false, p_wait boolean default false
)
returns void
language plpgsql
volatile
security definer
set search_path = app, policy, pg_temp
as $fn$
declare c app.support_cases; s policy.support_settings; v_msg uuid;
begin
  c := app.support_require_case(p_operator, p_case, 'support.handle');
  select * into s from policy.support_settings;
  if coalesce(char_length(btrim(p_body)), 0) = 0 or char_length(p_body) > s.max_body_chars then
    raise exception 'body_invalid' using errcode = 'invalid_parameter_value';
  end if;
  if c.status = 'resolved' and not p_internal then
    raise exception 'case_resolved' using errcode = 'invalid_parameter_value';
  end if;
  insert into app.support_messages (case_id, author_type, operator_id, internal, body)
  values (c.id, 'operator', p_operator, coalesce(p_internal, false), p_body)
  returning id into v_msg;
  update app.support_cases
     set updated_at = now(),
         first_response_at = case when not coalesce(p_internal, false)
                                  then coalesce(first_response_at, now()) else first_response_at end,
         assigned_operator = coalesce(assigned_operator, p_operator)
   where id = c.id;
  if p_wait and not p_internal and c.status = 'open' then
    perform app.support_move(c.id, 'waiting_on_user', 'handler');
  end if;

  -- CR-048. A REPLY ONLY — never a note. No actor, conversation or connection: the payload
  -- carries the class and nothing else.
  if not coalesce(p_internal, false) then
    perform app.enqueue_notification(c.user_id, 'support.reply', 'support.reply:' || v_msg);
  end if;

  perform app.audit_write(
    p_event_type   => case when p_internal then 'support.note_added' else 'support.replied' end,
    p_subject_type => 'support_case', p_subject_id => c.id::text,
    p_actor_type   => 'operator', p_actor_id => p_operator);
end;
$fn$;

revoke all on function app.support_operator_message(uuid, uuid, text, boolean, boolean)
  from public, anon, authenticated;

commit;
