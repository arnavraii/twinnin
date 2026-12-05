-- 0103 — CR-057 follow-up. 0101 created the trigger function app.beta_invitation_guard() and left PostgreSQL's
-- default EXECUTE grant to PUBLIC on it. Found by the security probe's grant ratchet (9d), which fails on ANY new
-- function executable by `authenticated`. A trigger function cannot do anything when called directly, so this was not
-- exploitable — but the ratchet is the rule, and a forward migration is the fix (rule 53: 0101 is applied and is not
-- edited). Suite 500 F4 now covers the guard too.
begin;
revoke all on function app.beta_invitation_guard() from public, anon, authenticated;
commit;
