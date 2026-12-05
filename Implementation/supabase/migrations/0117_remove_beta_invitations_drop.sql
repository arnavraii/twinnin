-- 0117 — CR-061 (approved by the product owner 2026-11-27). PART 2 of 2: DROP. Destructive, so alone in its own
-- migration and registered in DESTRUCTIVE-APPROVALS.md (rule 53).
--
-- Runs only after 0116 (provisioning no longer reads an invitation) and after account-provision and
-- jurisdiction-resolve were redeployed without any call to the objects below, and admin-invitations was deleted.
-- DEV held ZERO invitation rows when this was written (measured 2026-11-27); every row would be synthetic anyway.
--
-- KEPT: audit.events rows and the beta_invitation.* entries in audit.sensitive_event_types (the ledger is
-- append-only, rule 44); the inert `beta_operations` enum value (0116's trigger lets it hold nothing).
begin;

drop function if exists app.provision_user_invited(uuid, text, text, uuid, text);
drop function if exists app.issue_beta_invitation(uuid, text, timestamptz, text);
drop function if exists app.revoke_beta_invitation(uuid, uuid, text);
drop function if exists policy.invitation_required(text);

delete from privacy.export_rules    where table_name = 'app.beta_invitations';
delete from privacy.table_inventory where table_name = 'app.beta_invitations';
drop table app.beta_invitations;
drop function if exists app.beta_invitation_guard();

alter table policy.release_state_capabilities drop column invitation_required;
alter table policy.jurisdiction_release drop column invitation_only;

commit;
