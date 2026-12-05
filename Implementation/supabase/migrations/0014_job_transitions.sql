-- 0014_job_transitions.sql
-- Permit the scheduled expiry job to release a stranded pending attempt.
--
-- Found by tests/sql/090: app.expire_assurance_attempts() runs as actor type 'job', but
-- the pending -> unverified edge introduced in 0010 permitted only 'service' and 'user'.
-- The job therefore failed, which means a user whose attempt expired would have been
-- stranded in 'pending' indefinitely — unable to retry and unable to use the product.
--
-- The TEST was right and the implementation was wrong, so this is fixed forward rather
-- than by relaxing the test. The 0010 omission was a real oversight: 'job' was enumerated
-- as an actor type in 0001 and then not considered when the edges were written.
--
-- Scope is deliberately narrow. A job may release an attempt and revoke on policy
-- grounds; a job may never VERIFY anyone, because nothing unattended should be able to
-- grant access.

begin;

update app.verification_transitions
   set actor_types = array['service','user','job']::audit.actor_type[],
       rationale = 'Attempt abandoned, inconclusive or expired. Returns to the start so
                    the user may retry. The scheduled expiry job may also cause it, to
                    release a user stranded by a provider that never responded'
 where from_state = 'pending' and to_state = 'unverified';

-- Same reasoning for a policy-driven revocation: consent withdrawal and retention jobs
-- run unattended and must be able to revoke. Revocation reduces access, so an unattended
-- actor causing it is safe in a way that granting access would not be.
update app.verification_transitions
   set actor_types = array['service','operator','job']::audit.actor_type[],
       rationale = 'Verification revoked — consent withdrawal where policy requires it, an
                    operator action, or an unattended policy-driven job. Re-verification
                    is required. A job may revoke but may never verify'
 where from_state = 'verified' and to_state = 'unverified';

-- Assert the invariant this migration must not break: no edge INTO 'verified' may be
-- caused by a job. If a later change adds one, this fails at migration time.
do $$
begin
  if exists (
    select 1 from app.verification_transitions
     where to_state = 'verified' and 'job' = any (actor_types)
  ) then
    raise exception
      'a job may never cause a transition into verified: nothing unattended grants access';
  end if;
end;
$$;

commit;
