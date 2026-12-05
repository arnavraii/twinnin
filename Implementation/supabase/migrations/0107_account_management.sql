-- 0107_account_management.sql — functional completion (2026-11-25, M11H-Functional-Gap-Inventory §1).
--
-- Four approved requirements that had no server path:
--
--   * UNMATCH (FDD 5.4, 5.13; M1 CN-13/14, T7). "Unmatch terminates the persistent connection and
--     applies safety/privacy rules to future discovery." It ends exactly what a block ends — the
--     connection, its conversation, the match, any live call — and also withdraws pending game
--     invitations and abandons unfinished sessions for the pair, because a game with someone you
--     have unmatched is an interaction path T7 says is lost. It records NO block: unmatching is
--     not a safety report, and the other person is not told why. Discovery already excludes the
--     pair (both decisions persist in app.discovery_decisions), so nothing new is needed there.
--     Returns the same shape whether or not a pairing existed, so it cannot probe for accounts.
--
--   * BLOCKED ACCOUNTS (M1 SF-05): the blocker's own list, and UNBLOCK. Unblocking removes only
--     the block row. It restores NOTHING that the block ended — no match, no connection, no
--     conversation — and it is audited in the same transaction (rule 44).
--
--   * LANGUAGE (M1 AC-07, FDD A2): switching without reinstall or logout. The server's copy of
--     the locale matters — prompt parity (rule 10) and notification copy read it — so the switch
--     is a server write, validated by the existing users_locale_supported constraint.
--
--   * REGION STATUS (M1 AC-10): the person's own jurisdiction and its release state, read-only.
--
-- Every function is SECURITY DEFINER, reached only from the domain layer (rule 73), and revoked
-- from every client role.

begin;

-- ---------------------------------------------------------------- audit event types
-- Unmatch ends a relationship and unblock lifts a safety control: both are state changes a
-- person may later dispute, so both are durable ledger rows, never log lines (rule 44).
insert into audit.sensitive_event_types (event_type, rationale) values
  ('connection.unmatched', 'A user ended a match or connection'),
  ('safety.block_removed', 'A user removed a block they had placed')
on conflict (event_type) do nothing;

-- ---------------------------------------------------------------- unmatch
create or replace function app.unmatch(p_actor uuid, p_subject uuid)
returns table (connection_ended boolean, match_ended boolean)
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_lo    uuid := least(p_actor, p_subject);
  v_hi    uuid := greatest(p_actor, p_subject);
  v_conn  app.connections;
  v_conn_ended boolean := false;
  v_match integer := 0;
begin
  if p_actor = p_subject then
    raise exception 'a user may not unmatch themselves' using errcode = 'check_violation';
  end if;

  select * into v_conn
    from app.connections
   where user_a = v_lo and user_b = v_hi and ended_at is null
     for update;

  if v_conn.id is not null then
    update app.connections set ended_at = now(), end_reason = 'unmatched' where id = v_conn.id;
    update app.conversations set closed_at = now()
     where id = v_conn.conversation_id and closed_at is null;
    v_conn_ended := true;
  end if;

  update app.matches set ended_at = now(), end_reason = 'unmatched'
   where user_lo = v_lo and user_hi = v_hi and ended_at is null;
  get diagnostics v_match = row_count;

  -- Nothing to end: the same answer as success, so the call cannot test whether a pairing exists.
  if not v_conn_ended and v_match = 0 then
    return query select false, false;
    return;
  end if;

  perform app.terminate_live_calls_for_pair(p_actor, p_subject);

  -- Unfinished games are ABANDONED, never completed, so no Keep Talking decision follows (rule 78).
  update app.game_sessions set status = 'abandoned'
   where user_lo = v_lo and user_hi = v_hi and status = 'active';
  update app.game_invitations set status = 'withdrawn', responded_at = now()
   where status = 'pending'
     and ((inviter_id = p_actor and invitee_id = p_subject)
       or (inviter_id = p_subject and invitee_id = p_actor));

  perform app.audit_write(
    p_event_type   => 'connection.unmatched',
    p_subject_type => 'user',
    p_subject_id   => p_subject::text,
    p_actor_type   => 'user',
    p_actor_id     => p_actor,
    p_after        => jsonb_build_object('connection_ended', v_conn_ended, 'match_ended', v_match > 0));

  return query select v_conn_ended, v_match > 0;
end;
$fn$;
revoke all on function app.unmatch(uuid, uuid) from public, anon, authenticated;
comment on function app.unmatch is
  'FDD 5.4 / M1 T7. Ends the connection, its conversation, the match, any live call, pending game
   invitations and unfinished sessions for the pair, in ONE transaction. Records no block and tells
   the other person nothing. Same shape whether or not a pairing existed. Irreversible: a later
   connection is a new one (0043 reopens with a NEW conversation).';

-- ---------------------------------------------------------------- blocked accounts
create or replace function app.list_blocks(p_actor uuid)
returns table (user_id uuid, display_name text, blocked_at timestamptz)
language sql
stable
security definer
set search_path = app, pg_temp
as $fn$
  select b.blocked_id, p.display_name, b.created_at
    from app.user_blocks b
    join app.users u on u.id = b.blocked_id and u.deleted_at is null
    left join app.profiles p on p.user_id = b.blocked_id
   where b.blocker_id = p_actor
   order by b.created_at desc;
$fn$;
revoke all on function app.list_blocks(uuid) from public, anon, authenticated;
comment on function app.list_blocks is
  'SF-05. The BLOCKER''s own list: whom they blocked and when. Never who blocked them.';

create or replace function app.unblock_user(p_actor uuid, p_subject uuid)
returns boolean
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare v_n integer;
begin
  delete from app.user_blocks where blocker_id = p_actor and blocked_id = p_subject;
  get diagnostics v_n = row_count;
  if v_n > 0 then
    perform app.audit_write(
      p_event_type   => 'safety.block_removed',
      p_subject_type => 'user',
      p_subject_id   => p_subject::text,
      p_actor_type   => 'user',
      p_actor_id     => p_actor,
      p_after        => jsonb_build_object('restored', 'nothing'));
  end if;
  return true;
end;
$fn$;
revoke all on function app.unblock_user(uuid, uuid) from public, anon, authenticated;
comment on function app.unblock_user is
  'SF-05. Removes the caller''s own block row and NOTHING else: no match, connection or conversation
   the block ended is restored. Same answer whether or not a block existed.';

-- ---------------------------------------------------------------- language
create or replace function app.set_user_locale(p_user uuid, p_locale text)
returns text
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare v_locale text;
begin
  -- users_locale_supported (0004) is the authority on which locales exist; this raises 23514.
  update app.users set locale = p_locale where id = p_user and deleted_at is null
  returning locale into v_locale;
  if v_locale is null then
    raise exception 'no such user' using errcode = 'no_data_found';
  end if;
  return v_locale;
end;
$fn$;
revoke all on function app.set_user_locale(uuid, text) from public, anon, authenticated;

-- ---------------------------------------------------------------- region status
create or replace function app.account_settings(p_user uuid)
returns table (locale text, jurisdiction_code text, jurisdiction_name_en text,
               jurisdiction_name_fr text, release_state app.release_state)
language sql
stable
security definer
set search_path = app, pg_temp
as $fn$
  select u.locale, u.jurisdiction_code, j.display_name_en, j.display_name_fr, r.state
    from app.users u
    join policy.jurisdictions j on j.code = u.jurisdiction_code
    left join policy.jurisdiction_release r on r.jurisdiction_code = u.jurisdiction_code
   where u.id = p_user and u.deleted_at is null;
$fn$;
revoke all on function app.account_settings(uuid) from public, anon, authenticated;
comment on function app.account_settings is
  'AC-07 / AC-10. The person''s OWN locale, jurisdiction and its release state. Nothing about anyone else.';

commit;
