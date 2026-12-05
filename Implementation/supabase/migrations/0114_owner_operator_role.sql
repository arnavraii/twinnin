-- 0114_owner_operator_role.sql — CR-060 (approved 2026-11-26): single-operator mode, part 1.
--
-- The `owner` operator role. Its own migration for 0052's / 0104's reason: PostgreSQL permits `alter type ... add
-- value` inside a transaction, but the new value cannot be USED until that transaction commits, and 0115 grants
-- permissions to it.
begin;
alter type app.operator_role add value if not exists 'owner';
commit;
