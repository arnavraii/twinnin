-- 0082 — CR-048: the `support.reply` notification class, and nothing else.
--
-- A migration of its own for 0052/0070's reason: an enum value cannot be USED in the
-- transaction that adds it, and 0083 needs it for templates and the producer.
--
-- APPROVED NARROWLY (product owner, 2026-11-18): a CONTENT-FREE notice that Twinnin support
-- replied. No case text, no category, no escalation status, no operator; authorization is
-- re-checked when the person opens Help. Still no class for an internal note, an escalation,
-- a resolution, a block, a report or a moderation outcome.

begin;

alter type app.notification_class add value if not exists 'support.reply';

commit;
