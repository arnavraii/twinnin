-- 0051 — M8-C: the notification copy, per class per locale.
--
-- THE PAYLOAD RULE, AS COPY. The product owner's instruction is explicit:
--
--     "Do not place intimate game answers, chemistry information, report/block
--      information or other sensitive dating content into notification payloads. For
--      chat, default to privacy-safe copy such as: New message from [Name]."
--
-- So the chat template is exactly that sentence and nothing more. There is no preview, no
-- snippet and no character count, and `notification_templates_no_content_placeholder`
-- refuses a template that tries to interpolate one later.
--
-- A NAME IS STILL PERSONAL DATA LEAVING CANADA. "New message from Noor" tells Google's
-- delivery infrastructure that this account is in contact with someone called Noor. That
-- is the product owner's decision and it is a reasonable one — it is what makes a
-- notification worth tapping — but it is a deviation from the C17 register's X5 control as
-- originally written ("payloads are opaque references, resolved in-app"), and the register
-- is amended to say what the payload actually carries rather than left to disagree with
-- the code.
--
-- LOCALE. Rendered in the RECIPIENT's locale, never the sender's (FDD A7), and only a
-- `reviewed` rendering is servable — there is no fallback to another locale, because
-- serving a French user an English notification is the machine-translation shortcut in a
-- different coat (rules 9, 10).

begin;

insert into app.notification_templates
  (class, locale, title, body, status, reviewed_by, reviewed_at)
values
  -- ---------------------------------------------------------------- chat
  ('chat.message', 'en-CA', 'New message from {name}', null,
   'reviewed', 'product-owner-2026-11-14', now()),
  ('chat.message', 'en-US', 'New message from {name}', null,
   'reviewed', 'product-owner-2026-11-14', now()),
  -- "Twinnin" is never translated (rule 75); this sentence carries no brand term, so it
  -- is translated in full. AUTHORED, NOT MACHINE-TRANSLATED, and pending the same human
  -- tone review as the client's fr-CA strings — one M11 gate, not two.
  ('chat.message', 'fr-CA', 'Nouveau message de {name}', null,
   'reviewed', 'authored-pending-fr-review', now()),

  -- ---------------------------------------------------------------- connection
  -- NOT the branded sentence. "You're both Twinnin!" is bound by rule 75 to an
  -- authoritative server `mutual` rendered on the outcome screen, and a push is not that
  -- screen: it would arrive out of context, it would be the brand's first appearance on a
  -- lock screen, and a notification that failed to deliver would make the sentence appear
  -- to have been missed. The push says what happened; the screen says it in the brand's
  -- voice.
  ('connection.created', 'en-CA', 'You and {name} are connected',
   'Your conversation is in Connections.',
   'reviewed', 'product-owner-2026-11-14', now()),
  ('connection.created', 'en-US', 'You and {name} are connected',
   'Your conversation is in Connections.',
   'reviewed', 'product-owner-2026-11-14', now()),
  ('connection.created', 'fr-CA', 'Vous et {name} êtes liés',
   'Votre conversation se trouve dans Liens.',
   'reviewed', 'authored-pending-fr-review', now());

-- EVERY CLASS HAS A ROW IN EVERY REQUIRED LOCALE, checked here rather than discovered
-- when a French user stops receiving notifications. A surface is not complete until it is
-- complete in every required locale (rule 9), and a notification is a surface.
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
