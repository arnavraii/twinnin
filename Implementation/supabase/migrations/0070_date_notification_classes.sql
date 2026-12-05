-- 0070 — M9-C: the date notification classes, and nothing else.
--
-- A migration of its own for 0052's reason: PostgreSQL permits `alter type ... add value`
-- inside a transaction but not USING the value in that same transaction, and 0071 needs
-- these as literals for templates and producers.
--
-- FDD 5.14 lists "date proposal/change/confirmation, booking status, reminder, safety
-- check-in". These are those classes, minus one, deliberately:
--
--   * `date.proposed`  — a new option on a shared plan (a proposal, or a change to one);
--   * `date.confirmed` — the server confirmed the plan (never inferred from two votes);
--   * `date.cancelled` — the other participant cancelled;
--   * `date.reminder`  — the date is coming up, in the recipient's own timezone;
--   * `checkin.due`    — the person's OWN safety check-in is due. Private: it is sent to
--                        the person who set it and to nobody else.
--
-- NO BOOKING-STATUS CLASS. With no booking partner, the only booking event is the person's
-- own handoff to a venue site — something they just did. A push telling them so would be
-- noise, and one implying a reservation would be the claim M9-B forbids. The class arrives
-- with a real booking provider, not before.
--
-- STILL NO CLASS for a block, a report, a Keep Talking decline, post-date feedback or a
-- trusted-contact alert: the first four are private, and the last goes to someone who is
-- not a Twinnin user and has no device here.

begin;

alter type app.notification_class add value if not exists 'date.proposed';
alter type app.notification_class add value if not exists 'date.confirmed';
alter type app.notification_class add value if not exists 'date.cancelled';
alter type app.notification_class add value if not exists 'date.reminder';
alter type app.notification_class add value if not exists 'checkin.due';

commit;
