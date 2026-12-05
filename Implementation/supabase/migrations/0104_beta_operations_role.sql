-- 0104 — M11-G decision 2 (2026-11-24): a least-privilege Beta Operations role. Its own migration for 0052's reason:
-- PostgreSQL permits `alter type ... add value` inside a transaction, but the new value cannot be USED until that
-- transaction commits, and 0105 grants permissions to it.
begin;
alter type app.operator_role add value if not exists 'beta_operations';
commit;
