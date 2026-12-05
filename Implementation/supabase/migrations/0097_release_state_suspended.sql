-- 0097 — CR-055 (approved 2026-11-20): the `suspended` release state.
--
-- Its own migration because a new enum value cannot be USED in the transaction that adds it (adding it inside one is
-- fine on PostgreSQL 12+). What `suspended`
-- PERMITS is policy data (0098, policy.release_state_capabilities) — never a conditional on the state's name (rule 7).
begin;

alter type app.release_state add value if not exists 'suspended';

commit;
