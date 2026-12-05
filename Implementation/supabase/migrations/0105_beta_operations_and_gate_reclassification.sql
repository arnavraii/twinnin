-- 0105 — M11-G decisions 2 and 8 (2026-11-24).
--
-- DECISION 2: the Beta Operations role issues and revokes closed-beta invitations, and NOTHING ELSE. It is granted to
-- NO operator here (no app.operators row is created or changed). Least privilege is ENFORCED, not just seeded:
--   * `beta_invitations.issue` / `.revoke` may be held ONLY by beta_operations;
--   * beta_operations may hold ONLY those two permissions;
-- both refused by trigger, so a later edit cannot quietly widen either side.
--
-- DECISION 8: policy.jurisdiction_gate_status holds the approver's NAME (policy.gate_write_guard copies it in), so it
-- is operator personal data — reclassified here to match policy.beta_gate_status (0102), with an `excluded` export rule.
-- Suite 420 now fails on any table that references policy.named_approvers and is not classified as personal.
begin;

-- ---------------------------------------------------------------- decision 2
create or replace function policy.beta_operations_least_privilege() returns trigger
language plpgsql as $$
begin
  if new.permission like 'beta_invitations.%' and new.role::text <> 'beta_operations' then
    raise exception 'beta_invitations permissions are held only by beta_operations (M11-G decision 2)'
      using errcode = 'insufficient_privilege';
  end if;
  if new.role::text = 'beta_operations' and new.permission not in ('beta_invitations.issue', 'beta_invitations.revoke') then
    raise exception 'beta_operations holds only beta_invitations.issue and beta_invitations.revoke (M11-G decision 2)'
      using errcode = 'insufficient_privilege';
  end if;
  return new;
end $$;
revoke all on function policy.beta_operations_least_privilege() from public, anon, authenticated;
create trigger operator_permissions_beta_operations before insert or update on policy.operator_permissions
  for each row execute function policy.beta_operations_least_privilege();

insert into policy.operator_permissions (role, permission) values
  ('beta_operations', 'beta_invitations.issue'),
  ('beta_operations', 'beta_invitations.revoke');

comment on trigger operator_permissions_beta_operations on policy.operator_permissions is
  'M11-G decision 2. Invitation permissions only for beta_operations; beta_operations only invitation permissions.
   The role is held by nobody until an operator is assigned to it by a recorded decision.';

-- ---------------------------------------------------------------- decision 8
update privacy.table_inventory
   set personal = true, subject = 'operator', data_category = 'operator_reference',
       purpose = 'public release-gate passes, naming the appointed approver who recorded each (M11-G decision 8)',
       disposition = 'pending_policy'
 where table_name = 'policy.jurisdiction_gate_status';

insert into privacy.export_rules (table_name, mode, own_filter, columns, reason) values
  ('policy.jurisdiction_gate_status', 'excluded', null, null, 'staff approvals, not a consumer''s data');

commit;
