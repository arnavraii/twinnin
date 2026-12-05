-- 0112_game_now_notification_class.sql — M11-H, product owner decisions 2026-11-26.
--
-- FDD 5.14: "player found" for Game Now. A new notification class is a migration, never a parameter (0049), and
-- a value added to an enum cannot be used in the transaction that adds it, so the class is added here on its
-- own and used from 0113.
--
-- WHAT IT MAY SAY: that someone is ready to play. NEVER who, never which game, never what anybody decided
-- (rule 29, PL-06). The template carries no {name} (0113), and the payload carries the class only (0049).

begin;

alter type app.notification_class add value if not exists 'game_now.found';

commit;
