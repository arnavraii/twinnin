-- 0052 — M8-D: one new notification class, and nothing else.
--
-- WHY THIS IS A MIGRATION OF ITS OWN. PostgreSQL permits `alter type ... add value`
-- inside a transaction, but the new value CANNOT BE USED in that same transaction — an
-- insert naming `'call.incoming'` in the block that created it fails. 0053 needs the value
-- as a literal for the templates and for the producer, so the value arrives first, alone.
--
-- WHAT THIS CLASS IS, AND WHAT IT IS NOT. It is "somebody is calling you, now". It carries
-- the caller's display name and nothing else — the same minimum the product owner approved
-- for chat. It is NOT a missed-call notification, NOT a declined-call notification and NOT
-- a call-ended notification:
--
--   * A DECLINE IS NOT NOTIFIED. The initiator learns the call stopped ringing, which is
--     unavoidable, but nobody is pushed a sentence about having been refused.
--   * A MISSED CALL IS NOT NOTIFIED either, at MVP. It would be a second push for the same
--     event with no action attached, and "you missed a call from X" delivered during the
--     recipient's quiet hours is exactly the 3 a.m. buzz quiet hours exist to prevent.
--     Missed calls are visible in the conversation, which is where the person already is.
--   * There is still NO class for a block, a report or a Keep Talking decline (rule 78).
--
-- A call notification is also the first class for which a DEFERRED delivery would be a
-- lie: a ring lasts under a minute, so a notification held until 07:00 announces a call
-- that stopped existing before breakfast. 0053 handles that — during quiet hours a call
-- notification is not scheduled at all, rather than scheduled late.

begin;

alter type app.notification_class add value if not exists 'call.incoming';

commit;
