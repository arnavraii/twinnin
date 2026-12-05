-- 0084 — M11-A (CR-047): enum values the enforcement migration (0085) uses, and nothing else.
--
-- A migration of its own for 0052/0070's reason: an enum value cannot be USED in the
-- transaction that adds it.
--
--   * support category `appeal` — CR-047 decision 1: an in-app appeal is a support case,
--     reviewed by a safety lead who did not apply the restriction (enforced in 0085);
--   * two resolutions an appeal can end with.

begin;

alter type app.support_category add value if not exists 'appeal';
alter type app.support_resolution add value if not exists 'restriction_upheld';
alter type app.support_resolution add value if not exists 'restriction_lifted';

commit;
