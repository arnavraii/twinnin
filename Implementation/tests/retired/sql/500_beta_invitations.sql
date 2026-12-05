-- 500_beta_invitations.sql — CR-057 (M11-G decision 2, 2026-11-24): invite-only access to a closed beta, enforced on
-- the server.
--
--   A. WHEN is policy data: closed_beta requires an invitation, the other states do not; the jurisdiction lever only
--      tightens; an unknown jurisdiction has no answer.
--   B. ISSUE: no role holds the permission; with it (granted in this rolled-back transaction only) a token is returned
--      ONCE and only its SHA-256 is stored; the audit row carries neither; bad input is refused.
--   C. PROVISIONING in an invite-only jurisdiction: no, garbage, wrong-jurisdiction, expired, revoked and used tokens
--      are ONE refusal and create no account; a valid token creates the account and binds the invitation to it; a
--      retry is idempotent and spends nothing; a used token is refused for another account (replay); the old
--      provisioning path cannot bypass it; where no invitation is required, nothing is spent.
--   D. REVOKE: permission, reason, refused once redeemed, idempotent, audited.
--   E. INTEGRITY: issued fields immutable; redemption and revocation final; deletion leaves the token spent; one
--      invitation per account.
--   F. CLASSIFICATION and GRANTS.
--
-- Rules 6, 7, 44, 52, 53, 58; CR-057.

\set ON_ERROR_STOP on
begin;

create temporary table t(name text, ok boolean, detail text) on commit drop;
create or replace function pg_temp.chk(p_name text, p_ok boolean, p_detail text default '')
returns void language sql as $$
  insert into t values (p_name, coalesce(p_ok, false), p_detail)
$$;

-- Provision through the invited entry point; return '' on success or 'SQLSTATE:message' on refusal.
create or replace function pg_temp.try_provision(p_user uuid, p_j text, p_token text)
returns text language plpgsql as $$
begin
  perform * from app.provision_user_invited(p_user, p_j, 'en-CA', null, p_token);
  return '';
exception when others then
  return sqlstate || ':' || sqlerrm;
end $$;

do $$
declare
  v_op uuid; v_op2 uuid; v_err text; v_tok text; v_id uuid; v_tok_qc text; v_tok_rev text; v_id_rev uuid;
  v_u1 uuid := gen_random_uuid(); v_u2 uuid := gen_random_uuid(); v_u3 uuid := gen_random_uuid();
  v_u4 uuid := gen_random_uuid(); v_u5 uuid := gen_random_uuid(); v_u6 uuid := gen_random_uuid();
  v_refusal text; v_r record; v_hash text; v_n integer; v_exp_tok text;
begin
  insert into auth.users (id) values (v_u1), (v_u2), (v_u3), (v_u4), (v_u5), (v_u6);

  -- ================================================================ A. when (policy data)
  perform pg_temp.chk('A1 closed_beta requires an invitation; dev, internal, public and suspended do not',
    (select bool_and(invitation_required = (release_state = 'closed_beta')) from policy.release_state_capabilities)
    and (select count(*) from policy.release_state_capabilities) >= 5);
  perform pg_temp.chk('A2 DEV today: CA-ON (dev, lever off) requires none; no jurisdiction is invite-only',
    policy.invitation_required('CA-ON') = false
    and not exists (select 1 from policy.jurisdiction_release where invitation_only));
  perform pg_temp.chk('A3 an unknown jurisdiction has no answer (provisioning refuses it as unknown)',
    policy.invitation_required('XX-ZZ') is null);
  update policy.jurisdiction_release set invitation_only = true where jurisdiction_code = 'CA-ON';
  perform pg_temp.chk('A4 the lever TIGHTENS: CA-ON with the lever on requires one',
    policy.invitation_required('CA-ON') = true);
  update policy.jurisdiction_release set invitation_only = false, state = 'closed_beta' where jurisdiction_code = 'CA-NS';
  perform pg_temp.chk('A5 the lever never LIFTS: closed_beta with the lever off still requires one',
    policy.invitation_required('CA-NS') = true);
  update policy.jurisdiction_release set state = 'dev' where jurisdiction_code = 'CA-NS';

  -- ================================================================ B. issue
  -- B1 CHANGED ON PURPOSE (rule 58), 2026-11-24. It first asserted that NO role held the invitation permissions,
  -- which was the state CR-057 shipped in. M11-G decision 2 then created the least-privilege beta_operations role and
  -- gave it exactly these two permissions, assigned to NOBODY. The property that matters is now: only that role holds
  -- them, and no operator holds that role — asserted here, and the role's least privilege is enforced by trigger (520).
  -- RULE 58 — changed again 2026-11-26: CR-060 (approved) is the recorded decision that gives the invitation
  -- permissions to the `owner` role, because the product owner is the only operator. The property is now: only
  -- beta_operations and owner hold them (every other role is still refused by trigger — 520 A3, 570 A6).
  perform pg_temp.chk('B1 only beta_operations and owner (CR-060) hold the invitation permissions; no operator holds beta_operations',
    (select array_agg(distinct role::text order by role::text) from policy.operator_permissions where permission like 'beta_invitations.%')
      = array['beta_operations', 'owner']
    and not exists (select 1 from app.operators where role::text = 'beta_operations'));
  insert into app.operators (auth_subject, issuer, display_name, role)
  values (gen_random_uuid(), 'test', 'Op500', 'safety_lead') returning id into v_op;
  insert into app.operators (auth_subject, issuer, display_name, role)
  values (gen_random_uuid(), 'test', 'Mod500', 'moderator') returning id into v_op2;
  begin perform * from app.issue_beta_invitation(v_op, 'CA-ON', now() + interval '7 days', 'TEST-500');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B2 without the permission, issuing is refused', v_err = 'operator_forbidden', coalesce(v_err, 'issued'));

  -- A synthetic beta_operations operator for this rolled-back transaction ONLY, so the functions can be exercised.
  -- CHANGED ON PURPOSE (rule 58), 2026-11-24: this used to GRANT the permissions to safety_lead for the test; decision 2
  -- forbids that (the trigger refuses it), so the test now uses the one role that may hold them. v_op is re-pointed so
  -- every later issue and revoke runs as that operator.
  insert into app.operators (auth_subject, issuer, display_name, role)
  values (gen_random_uuid(), 'test', 'BetaOps500', 'beta_operations') returning id into v_op;

  select i.invitation_id, i.token into v_id, v_tok
    from app.issue_beta_invitation(v_op, 'CA-ON', now() + interval '7 days', 'TEST-500') i;
  select token_hash into v_hash from app.beta_invitations where id = v_id;
  perform pg_temp.chk('B3 the token is returned once, 64 hex; only its SHA-256 is stored',
    v_tok ~ '^[0-9a-f]{64}$' and v_hash = encode(sha256(convert_to(v_tok, 'utf8')), 'hex') and v_hash <> v_tok
    and not exists (select 1 from app.beta_invitations where token_hash = v_tok));
  perform pg_temp.chk('B4 the issue is audited with neither the token nor its hash',
    exists (select 1 from audit.events where event_type = 'beta_invitation.issued' and subject_id = v_id::text)
    and not exists (select 1 from audit.events where subject_id = v_id::text
                     and (coalesce(after_state::text, '') like '%' || v_tok || '%' or coalesce(after_state::text, '') like '%' || v_hash || '%')));
  begin perform * from app.issue_beta_invitation(v_op, 'CA-ON', now() - interval '1 minute', 'TEST-500');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B5 an expiry in the past is refused', v_err = 'invitation_expiry_required', coalesce(v_err, 'issued'));
  begin perform * from app.issue_beta_invitation(v_op, 'CA-ON', now() + interval '1 day', '  ');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B6 an issue without a decision reference is refused', v_err = 'invitation_decision_required', coalesce(v_err, 'issued'));
  begin perform * from app.issue_beta_invitation(v_op, 'XX-ZZ', now() + interval '1 day', 'TEST-500');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B7 an unknown jurisdiction is refused', v_err = 'jurisdiction_unknown', coalesce(v_err, 'issued'));
  begin perform * from app.issue_beta_invitation(v_op2, 'CA-ON', now() + interval '1 day', 'TEST-500');
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('B8 a role without the permission (moderator) is refused even while another role holds it',
    v_err = 'operator_forbidden', coalesce(v_err, 'issued'));

  select i.token into v_tok_qc from app.issue_beta_invitation(v_op, 'CA-QC', now() + interval '7 days', 'TEST-500') i;
  select i.invitation_id, i.token into v_id_rev, v_tok_rev
    from app.issue_beta_invitation(v_op, 'CA-ON', now() + interval '7 days', 'TEST-500') i;
  perform app.revoke_beta_invitation(v_op, v_id_rev, 'TEST-500 revoked before use');
  -- An expired invitation, written directly (the issue function refuses a past expiry, by design).
  v_exp_tok := encode(sha256(convert_to(gen_random_uuid()::text, 'utf8')), 'hex');
  insert into app.beta_invitations (token_hash, jurisdiction_code, issued_by, issued_at, expires_at, decision_ref)
  values (encode(sha256(convert_to(v_exp_tok, 'utf8')), 'hex'), 'CA-ON', v_op, now() - interval '2 days',
          now() - interval '1 day', 'TEST-500 expired');

  -- ================================================================ C. provisioning, CA-ON invite-only (lever on)
  v_refusal := '28000:invitation_invalid';
  v_err := pg_temp.try_provision(v_u1, 'CA-ON', null);
  perform pg_temp.chk('C1 no token: refused, no account',
    v_err = v_refusal and not exists (select 1 from app.users where id = v_u1));
  v_err := pg_temp.try_provision(v_u1, 'CA-ON', 'not-a-token');
  perform pg_temp.chk('C2 a garbage token: the SAME refusal, no account',
    v_err = v_refusal and not exists (select 1 from app.users where id = v_u1));
  perform pg_temp.chk('C3 a token for another jurisdiction (CA-QC): the SAME refusal',
    pg_temp.try_provision(v_u1, 'CA-ON', v_tok_qc) = v_refusal);
  perform pg_temp.chk('C4 an expired token: the SAME refusal',
    pg_temp.try_provision(v_u1, 'CA-ON', v_exp_tok) = v_refusal);
  perform pg_temp.chk('C5 a revoked token: the SAME refusal',
    pg_temp.try_provision(v_u1, 'CA-ON', v_tok_rev) = v_refusal);
  perform pg_temp.chk('C6 refusals spent nothing: the valid invitation is still unredeemed',
    (select redeemed_at is null from app.beta_invitations where id = v_id));

  -- The call is made FIRST, into a variable: inside one expression PostgreSQL may evaluate an EXISTS subquery (an
  -- InitPlan) before the function call, and would then look for the account before it was created.
  v_err := pg_temp.try_provision(v_u1, 'CA-ON', v_tok);
  perform pg_temp.chk('C7 a valid token creates the account (positive control)',
    v_err = ''
    and exists (select 1 from app.users where id = v_u1 and jurisdiction_code = 'CA-ON' and age_eligibility_state = 'unknown'), v_err);
  perform pg_temp.chk('C8 ...and binds the invitation to that account, audited in the same transaction',
    (select redeemed_by = v_u1 and redeemed_at is not null from app.beta_invitations where id = v_id)
    and exists (select 1 from audit.events where event_type = 'beta_invitation.redeemed' and subject_id = v_id::text));
  perform pg_temp.chk('C9 the account got its preferences row (provision_user''s invariant kept)',
    exists (select 1 from app.profile_preferences where user_id = v_u1));
  perform pg_temp.chk('C10 retry with the same token is idempotent: created=false, nothing else spent',
    (select not created from app.provision_user_invited(v_u1, 'CA-ON', 'en-CA', null, v_tok))
    and (select count(*) from app.beta_invitations where redeemed_by = v_u1) = 1);
  perform pg_temp.chk('C11 retry with NO token reconciles the existing account (a redeemed account never needs it again)',
    (select not created from app.provision_user_invited(v_u1, 'CA-ON', 'en-CA', null, null)));
  v_err := pg_temp.try_provision(v_u2, 'CA-ON', v_tok);
  perform pg_temp.chk('C12 REPLAY: the used token for a different account is refused, no account',
    v_err = v_refusal and not exists (select 1 from app.users where id = v_u2));

  begin perform * from app.provision_user(v_u3, 'CA-ON', 'en-CA', null); v_err := null;
  exception when others then v_err := sqlstate || ':' || sqlerrm; end;
  perform pg_temp.chk('C13 BYPASS closed: the old provisioning path refuses a new account in an invite-only jurisdiction',
    v_err = v_refusal and not exists (select 1 from app.users where id = v_u3), coalesce(v_err, 'provisioned'));
  perform set_config('twinnin.invitation_redeemed_for', v_u4::text, true);
  begin perform * from app.provision_user(v_u3, 'CA-ON', 'en-CA', null); v_err := null;
  exception when others then v_err := sqlstate || ':' || sqlerrm; end;
  perform set_config('twinnin.invitation_redeemed_for', '', true);
  perform pg_temp.chk('C14 a redemption marker for ANOTHER user admits nobody',
    v_err = v_refusal, coalesce(v_err, 'provisioned'));

  -- Where no invitation is required, a supplied token is ignored and NOT spent.
  update policy.jurisdiction_release set invitation_only = false where jurisdiction_code = 'CA-ON';
  select i.invitation_id, i.token into v_id_rev, v_tok_rev
    from app.issue_beta_invitation(v_op, 'CA-ON', now() + interval '7 days', 'TEST-500') i;
  v_err := pg_temp.try_provision(v_u5, 'CA-ON', null);
  perform pg_temp.chk('C15 not invite-only: an account is created without a token (positive control)',
    v_err = '' and exists (select 1 from app.users where id = v_u5), v_err);
  perform pg_temp.chk('C16 not invite-only: a supplied token is NOT spent',
    pg_temp.try_provision(v_u6, 'CA-ON', v_tok_rev) = ''
    and (select redeemed_at is null from app.beta_invitations where id = v_id_rev));
  perform pg_temp.chk('C17 an unknown jurisdiction is still refused as unknown, before any invitation question',
    pg_temp.try_provision(v_u4, 'XX-ZZ', null) like '23503:jurisdiction_unknown%');
  update policy.jurisdiction_release set invitation_only = true where jurisdiction_code = 'CA-ON';

  -- ================================================================ D. revoke
  begin perform app.revoke_beta_invitation(v_op2, v_id_rev, 'x'); v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('D1 revoking without the permission is refused', v_err = 'operator_forbidden', coalesce(v_err, 'revoked'));
  begin perform app.revoke_beta_invitation(v_op, v_id_rev, ' '); v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('D2 a revocation needs a reason', v_err = 'invitation_revocation_reason_required', coalesce(v_err, 'revoked'));
  begin perform app.revoke_beta_invitation(v_op, v_id, 'too late'); v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('D3 a redeemed invitation cannot be revoked (it would mislead: the account exists)',
    v_err = 'invitation_already_redeemed', coalesce(v_err, 'revoked'));
  perform app.revoke_beta_invitation(v_op, v_id_rev, 'TEST-500 revoke');
  perform app.revoke_beta_invitation(v_op, v_id_rev, 'TEST-500 again');
  perform pg_temp.chk('D4 revocation is idempotent and audited once',
    (select count(*) from audit.events where event_type = 'beta_invitation.revoked' and subject_id = v_id_rev::text) = 1
    and (select revoked_reason = 'TEST-500 revoke' from app.beta_invitations where id = v_id_rev));

  -- ================================================================ E. integrity
  begin update app.beta_invitations set expires_at = now() + interval '1 year' where id = v_id_rev;
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('E1 issued fields are immutable (no extending an expiry)', v_err = 'beta_invitation_immutable', coalesce(v_err, 'changed'));
  begin update app.beta_invitations set revoked_at = null, revoked_by = null, revoked_reason = null where id = v_id_rev;
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('E2 a revocation is final', v_err = 'beta_invitation_revocation_final', coalesce(v_err, 'changed'));
  begin update app.beta_invitations set redeemed_at = null, redeemed_by = null where id = v_id;
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('E3 a redemption is final (no un-spending)', v_err = 'beta_invitation_redemption_final', coalesce(v_err, 'changed'));
  begin update app.beta_invitations set redeemed_by = v_u5 where id = v_id;
        v_err := null; exception when others then v_err := sqlerrm; end;
  perform pg_temp.chk('E4 a redemption cannot be moved to another account', v_err = 'beta_invitation_redemption_final', coalesce(v_err, 'changed'));
  perform pg_temp.chk('E5 account deletion sets redeemed_by NULL and keeps redeemed_at: the token stays spent',
    exists (select 1 from pg_constraint c where c.conrelid = 'app.beta_invitations'::regclass and c.contype = 'f'
             and c.confrelid = 'app.users'::regclass and c.confdeltype = 'n')
    and exists (select 1 from pg_constraint c where c.conrelid = 'app.beta_invitations'::regclass
                 and c.conname = 'invitation_redeemer_has_time'));
  -- Simulate exactly what the FK does, then prove the token is still refused for a new account.
  update app.beta_invitations set redeemed_by = null where id = v_id;
  perform pg_temp.chk('E6 ...and a spent token whose account is gone is still refused',
    pg_temp.try_provision(v_u2, 'CA-ON', v_tok) = v_refusal);
  perform pg_temp.chk('E7 one invitation per account (unique redeemed_by)',
    exists (select 1 from pg_indexes where schemaname = 'app' and tablename = 'beta_invitations' and indexdef like '%UNIQUE%(redeemed_by)%'));

  -- ================================================================ F. classification and grants
  perform pg_temp.chk('F1 inventory: personal, user, set_null on account deletion, pending_policy',
    exists (select 1 from privacy.table_inventory where table_name = 'app.beta_invitations' and personal
             and subject = 'user' and on_user_delete = 'set_null' and disposition = 'pending_policy'));
  perform pg_temp.chk('F2 export: the person''s own redemption only — never the operator, the token or its hash',
    exists (select 1 from privacy.export_rules where table_name = 'app.beta_invitations' and mode = 'own_rows'
             and own_filter = 't.redeemed_by = $1' and columns = array['jurisdiction_code', 'redeemed_at']));
  perform pg_temp.chk('F3 no client role can read or write the table',
    not has_table_privilege('authenticated', 'app.beta_invitations', 'select')
    and not has_table_privilege('anon', 'app.beta_invitations', 'select')
    and not has_table_privilege('authenticated', 'app.beta_invitations', 'insert'));
  perform pg_temp.chk('F4 no client role can execute issue, revoke, provision, the decision or the guard (0103)',
    not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                 where (n.nspname, p.proname) in (('app', 'issue_beta_invitation'), ('app', 'revoke_beta_invitation'),
                                                  ('app', 'provision_user_invited'), ('policy', 'invitation_required'),
                                                  ('app', 'beta_invitation_guard'))
                   and (has_function_privilege('authenticated', p.oid, 'execute')
                        or has_function_privilege('anon', p.oid, 'execute'))));
  perform pg_temp.chk('F5 the three invitation events are registered as sensitive',
    (select count(*) from audit.sensitive_event_types where event_type like 'beta_invitation.%') = 3);
end $$;

-- ------------------------------------------------------------------ report
-- Failures sort LAST, so the runner's last-lines excerpt shows them.
select name, case when ok then 'PASS' else 'FAIL' end as result, detail from t order by ok desc, name;

do $$
declare v_failed integer;
begin
  select count(*) into v_failed from t where not ok;
  raise notice '500_beta_invitations: % checks, % failures', (select count(*) from t), v_failed;
  if v_failed > 0 then
    raise exception '500_beta_invitations FAILED (% of %)', v_failed, (select count(*) from t);
  end if;
  raise notice 'PASS: invite-only is enforced at provisioning; single-use, expiring, account-bound, revocable, replay-proof';
end $$;

rollback;
