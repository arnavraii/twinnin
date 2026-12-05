-- 0100 — CR-056 (approved 2026-11-20, narrow): the five SECURITY DEFINER helpers stop answering about other people
-- to the client roles.
--
-- Measured first (M11-F §11.4): `authenticated` could EXECUTE app.is_interactive, app.is_participant,
-- app.has_live_biometric_consent, policy.resolve and policy.pair_ceiling, and each answered about ANY person in SQL.
-- Only RLS needs two of them as `authenticated` — is_participant (6 policies) and is_interactive (1) — and always for
-- app.current_user_id(). So:
--   1. two CALLER-BOUND wrappers, which take no user argument and can only ask about the caller;
--   2. those 7 policy expressions switch to the wrappers (ALTER POLICY — same meaning, nothing dropped);
--   3. EXECUTE on all five originals is revoked from public, anon and authenticated.
-- The server connection (Edge Functions, domain functions) keeps calling the originals; it is not a client role.
-- Rule 76 is unchanged: a caller with arbitrary SQL can still set the identity GUC; RLS is defence in depth.
begin;

create or replace function app.rls_caller_is_participant(p_conversation_id uuid)
returns boolean
language sql
stable
security definer
set search_path = app, pg_temp
as $$
  select app.current_user_id() is not null
     and app.is_participant(p_conversation_id, app.current_user_id())
$$;

create or replace function app.rls_caller_is_interactive()
returns boolean
language sql
stable
security definer
set search_path = app, pg_temp
as $$
  select app.current_user_id() is not null
     and app.is_interactive(app.current_user_id())
$$;

comment on function app.rls_caller_is_participant(uuid) is
  'CR-056. RLS helper bound to the caller: is the CURRENT user a participant in this conversation? Takes no user
   argument, so it cannot answer about anyone else.';
comment on function app.rls_caller_is_interactive() is
  'CR-056. RLS helper bound to the caller: is the CURRENT user interactive? Takes no argument.';

revoke all on function app.rls_caller_is_participant(uuid) from public, anon;
revoke all on function app.rls_caller_is_interactive() from public, anon;
grant execute on function app.rls_caller_is_participant(uuid) to authenticated;
grant execute on function app.rls_caller_is_interactive() to authenticated;

-- The seven policy expressions, meaning unchanged: every one already asked about app.current_user_id().
alter policy participants_select_own_conversations on app.conversation_participants
  using (app.rls_caller_is_participant(conversation_id));
alter policy conversations_select_participant on app.conversations
  using (app.rls_caller_is_participant(id));
alter policy date_plans_select_participant on app.date_plans
  using (app.rls_caller_is_participant(conversation_id));
alter policy date_plan_options_select_participant on app.date_plan_options
  using (exists (select 1 from app.date_plans p
                  where p.id = date_plan_options.plan_id
                    and app.rls_caller_is_participant(p.conversation_id)));
alter policy votes_select_participant on app.date_plan_option_votes
  using (exists (select 1 from app.date_plan_options o join app.date_plans p on p.id = o.plan_id
                  where o.id = date_plan_option_votes.option_id
                    and app.rls_caller_is_participant(p.conversation_id)));
alter policy votes_insert_own on app.date_plan_option_votes
  with check (user_id = app.current_user_id()
              and app.rls_caller_is_interactive()
              and exists (select 1 from app.date_plan_options o join app.date_plans p on p.id = o.plan_id
                           where o.id = date_plan_option_votes.option_id
                             and p.confirmed_at is null and p.cancelled_at is null
                             and app.rls_caller_is_participant(p.conversation_id)));

-- The originals: no client role may call them any more.
revoke all on function app.is_interactive(uuid) from public, anon, authenticated;
revoke all on function app.is_participant(uuid, uuid) from public, anon, authenticated;
revoke all on function app.has_live_biometric_consent(uuid, policy.av_method_class) from public, anon, authenticated;
revoke all on function policy.resolve(text, timestamptz) from public, anon, authenticated;
revoke all on function policy.pair_ceiling(text, text, app.intensity_level, timestamptz) from public, anon, authenticated;

commit;
