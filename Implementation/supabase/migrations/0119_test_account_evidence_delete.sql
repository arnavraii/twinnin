-- 0119 — CR-062 follow-up (product owner decision 2026-11-27: "Remove test records too").
--
-- Measured on DEV: 1,170 of 1,366 synthetic accounts hold app.age_eligibility_evidence rows, which are append-only, so
-- app.delete_test_account could not remove them (the cascade from auth.users was refused).
--
-- The append-only DELETE guard on app.age_eligibility_evidence is replaced by app.age_evidence_reject_delete(), which
-- refuses every DELETE (same message as before) EXCEPT when:
--   * the row's user is a SYNTHETIC account (every login identifier reserved for fiction: .invalid / 555-01xx), AND
--   * this transaction is app.delete_test_account deleting THAT user (a transaction-local marker set by it).
-- Every other DELETE is refused with the same message as before. UPDATE stays refused unconditionally (unchanged).
-- A real person's evidence can never pass the synthetic test, so this changes nothing for real accounts; the
-- deletion records how many evidence rows went with it, in the ledger, in the same transaction (rule 44).
begin;

create or replace function app.age_evidence_reject_delete() returns trigger
language plpgsql security definer set search_path = app, pg_temp as $$
begin
  if coalesce(current_setting('twinnin.test_account_delete', true), '') = old.user_id::text
     and app.is_synthetic_account(old.user_id) then
    return old;
  end if;
  raise exception 'append-only: % is not permitted on %.%', tg_op, tg_table_schema, tg_table_name
    using errcode = 'restrict_violation';
end $$;
revoke all on function app.age_evidence_reject_delete() from public, anon, authenticated;

drop trigger age_evidence_no_delete on app.age_eligibility_evidence;
create trigger age_evidence_no_delete before delete on app.age_eligibility_evidence
  for each row execute function app.age_evidence_reject_delete();
comment on trigger age_evidence_no_delete on app.age_eligibility_evidence is
  'Append-only, with ONE exception (CR-062, 2026-11-27): app.delete_test_account removing a SYNTHETIC account.';

create or replace function app.delete_test_account(p_operator uuid, p_user uuid, p_reason text)
returns void
language plpgsql volatile security definer set search_path = app, pg_temp
as $fn$
declare v_reason text; v_evidence bigint;
begin
  perform app.require_operator_permission(p_operator, 'users.delete');
  v_reason := app.users_require_reason(p_reason);
  if not exists (select 1 from auth.users where id = p_user) then
    raise exception 'unknown user' using errcode = 'no_data_found';
  end if;
  if not app.is_synthetic_account(p_user) then
    raise exception 'not_a_test_account' using errcode = 'insufficient_privilege';
  end if;
  select count(*) into v_evidence from app.age_eligibility_evidence where user_id = p_user;
  perform app.audit_write(
    p_event_type => 'users.test_account_deleted', p_subject_type => 'user', p_subject_id => p_user::text,
    p_actor_type => 'operator', p_actor_id => p_operator,
    p_after => jsonb_build_object('age_evidence_rows_removed', v_evidence), p_reason => v_reason);
  -- The evidence goes FIRST, while the Auth row still exists: the guard re-checks that the account is synthetic,
  -- and that check reads the Auth row, which the cascade below would already have removed.
  perform set_config('twinnin.test_account_delete', p_user::text, true);
  delete from app.age_eligibility_evidence where user_id = p_user;
  perform set_config('twinnin.test_account_delete', '', true);
  delete from auth.users where id = p_user;
end;
$fn$;
revoke all on function app.delete_test_account(uuid, uuid, text) from public, anon, authenticated;

commit;
