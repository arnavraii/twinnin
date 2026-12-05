-- 0094 — M11-B, D-6 (product owner, 2026-11-20): export delivery is its OWN permission.
--
-- `data_rights.request_export` and `data_rights.issue_export_link` are SEPARATE, so requesting an export never
-- carries the authority to deliver it. Both — like `data_rights.request_deletion` (D-5) — may only ever be granted
-- to `safety_lead`, enforced here; NONE is granted.
--
-- Issuing a link now RE-CHECKS, at the moment of issue: the operator is active and holds `issue_export_link`;
-- the export's identity verification still exists and belongs to the export's own case and person (ownership);
-- that case is still a data_rights case of the same person; the export is ready and unexpired. One link, once.
begin;

create or replace function policy.data_rights_permission_designation() returns trigger
language plpgsql as $$
begin
  if new.permission in ('data_rights.request_deletion', 'data_rights.request_export', 'data_rights.issue_export_link')
     and new.role::text <> 'safety_lead' then
    raise exception '% may only be granted to safety_lead (D-5 / D-6)', new.permission
      using errcode = 'check_violation';
  end if;
  return new;
end $$;

create or replace function privacy.issue_export_link(p_operator uuid, p_request uuid)
returns table (object_path text, link_ttl_seconds integer)
language plpgsql security definer set search_path = privacy, app, audit, pg_temp
as $$
declare v_req privacy.export_requests; v_ttl interval;
begin
  if not (select enabled from privacy.execution_switches where name = 'export_delivery') then
    raise exception 'export_delivery_disabled' using errcode = 'insufficient_privilege';
  end if;
  -- Requester authorization: delivery is its own permission (D-6), checked on every call.
  perform app.require_operator_permission(p_operator, 'data_rights.issue_export_link');
  select link_ttl into v_ttl from privacy.export_settings;
  if v_ttl is null then
    raise exception 'export_link_ttl_undefined' using errcode = 'insufficient_privilege';
  end if;
  select * into v_req from privacy.export_requests where id = p_request for update;
  if v_req.id is null then raise exception 'export_unknown' using errcode = 'no_data_found'; end if;
  -- Identity verification and ownership, re-checked now — not trusted from when the request was made.
  if v_req.requested_via = 'operator_verified' and not exists (
       select 1 from privacy.identity_verifications v
         join app.support_cases c on c.id = v.case_id
        where v.id = v_req.verification_id and v.case_id = v_req.case_id and v.user_id = v_req.user_id
          and c.user_id = v_req.user_id and c.category = 'data_rights') then
    raise exception 'export_ownership_unverified' using errcode = 'insufficient_privilege';
  end if;
  if v_req.state = 'delivered' then raise exception 'export_already_delivered' using errcode = 'invalid_parameter_value'; end if;
  if v_req.state <> 'ready' then raise exception 'export_not_ready' using errcode = 'invalid_parameter_value'; end if;
  if v_req.expires_at <= now() then
    raise exception 'export_expired' using errcode = 'invalid_parameter_value';
  end if;
  update privacy.export_requests set state = 'delivered', delivered_at = now() where id = p_request;
  perform app.audit_write('user.data_exported', 'user', v_req.user_id::text, 'operator', p_operator, null,
                          jsonb_build_object('request_id', p_request), 'verified data-rights export delivered');
  return query select v_req.object_path, extract(epoch from v_ttl)::integer;
end $$;
revoke all on function privacy.issue_export_link(uuid, uuid) from public, anon, authenticated;

commit;
