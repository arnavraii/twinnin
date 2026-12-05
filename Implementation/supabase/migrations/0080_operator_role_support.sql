-- 0080_operator_role_support.sql — M10-D. A fourth operator role: `support_agent`.
--
-- Support is not moderation and not product work (least privilege): an agent answers a
-- person's own request about their own account. Permissions are granted in 0081 — a new enum
-- value cannot be USED in the transaction that adds it, and every migration is one transaction.

begin;

alter type app.operator_role add value if not exists 'support_agent';

commit;
