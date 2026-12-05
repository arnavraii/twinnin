-- 0109_intensity_escalation.sql — functional completion (2026-11-25). FDD 5.9, M1 PL-23/PL-24, TDD E2.
--
-- FOUND IN THE AUDIT: a session's `intensity_level` never leaves Icebreaker. There is no request, no response and
-- no path that raises it, so FDD §9 criterion 4 ("mutual consent correctly gates intensity") was untestable.
--
-- THE MODEL, from the approved documents only:
--   * M1 §5.2: "level complete -> escalation offered -> PL-23 request / PL-24 response [PRIVATE]; both accept -> next
--     level at the new intensity; either declines -> continue at current level, NO penalty, NO attribution, no
--     chemistry impact".
--   * M4 exit §4: "The escalation has no pending state... a decline is indistinguishable from a level never offered."
--   * TDD E2: "Escalation responses are constant in shape and indistinguishable in timing between declined, not yet
--     answered and never offered."
--   * Rule 15: comfort is a ceiling; reachable_ceiling = min(both comforts, both jurisdiction ceilings).
--
-- So: each participant answers ONE private question — "go up one level?" — for the session's CURRENT level. The
-- answer is final. The level rises only when BOTH said yes, and only to a level still within the reachable ceiling,
-- RE-COMPUTED at that moment (stored is not current, rule 78). Nothing waits for the other person: the answer
-- returns the same constant `recorded` whether it raised the level or not, and the next round simply arrives at
-- whichever level the server holds. A decline is never re-asked at the same level in the same session.
--
-- WHAT "LEVEL COMPLETE" MEANS was never specified (sessions run until the catalogue is exhausted). It is therefore
-- PROVISIONAL POLICY DATA, `policy.escalation_settings.rounds_per_level`, with a review-due marker (rule 36's pattern),
-- and is listed for the product owner. Never compiled into a function.
--
-- PRIVACY. The decision is personal data, readable only as one's own row (RLS, defence in depth; rule 73 keeps the
-- schema off the Data API anyway). It never reaches an operational log (rule 50), and the audit row records only
-- that the LEVEL ROSE — a mutual, visible fact — never an individual decision.

begin;

-- ---------------------------------------------------------------- provisional configuration
create table policy.escalation_settings (
  id               boolean primary key default true check (id),
  rounds_per_level smallint not null check (rounds_per_level between 1 and 50),
  provisional      boolean  not null,
  review_due       date     not null,
  decision_ref     text     not null
);
comment on table policy.escalation_settings is
  'How many completed rounds make a "level complete" (M1 §5.2) before escalation is offered. PROVISIONAL: the
   approved documents do not fix it. One row. Read by app.escalation_state(); never compiled in.';
insert into policy.escalation_settings (rounds_per_level, provisional, review_due, decision_ref)
values (3, true, date '2027-01-31', 'M11H functional completion 2026-11-25 — provisional, for product-owner review');

insert into privacy.table_inventory (table_name, personal, subject, data_category, purpose, disposition) values
  ('policy.escalation_settings', false, 'none', null, 'when escalation is offered in a session', 'not_applicable');

-- ---------------------------------------------------------------- where the current level started
alter table app.game_sessions
  add column level_since_round integer not null default 0 check (level_since_round >= 0);
comment on column app.game_sessions.level_since_round is
  'How many rounds were complete when the current intensity level began. Escalation is offered once
   rounds_per_level more have completed (0109).';

-- ---------------------------------------------------------------- the private decision
create table app.escalation_decisions (
  session_id uuid not null references app.game_sessions (id) on delete cascade,
  user_id    uuid not null references app.users (id) on delete cascade,
  from_level app.intensity_level not null,
  raise      boolean not null,
  decided_at timestamptz not null default now(),
  primary key (session_id, user_id, from_level)
);
comment on table app.escalation_decisions is
  'PL-23/24. A PRIVATE consent decision, final once recorded. A participant may read their own row and never the
   other''s. Never logged (rule 50); the audit ledger records only that a level rose, never who decided what.';

alter table app.escalation_decisions enable row level security;
create policy escalation_select_own on app.escalation_decisions
  for select to authenticated
  using (user_id = app.current_user_id());
revoke all on app.escalation_decisions from anon, authenticated;

create or replace function app.escalation_decision_final()
returns trigger language plpgsql as $fn$
begin
  raise exception 'an escalation decision is final once recorded' using errcode = 'check_violation';
end;
$fn$;
revoke all on function app.escalation_decision_final() from public, anon, authenticated;
create trigger escalation_decisions_final before update on app.escalation_decisions
  for each row execute function app.escalation_decision_final();

insert into privacy.table_inventory (table_name, personal, subject, data_category, purpose, on_user_delete, disposition)
values ('app.escalation_decisions', true, 'shared', 'match_and_game',
        'a participant''s private decision to raise a game session''s intensity (FDD 5.9)', 'cascade', 'pending_policy');
insert into privacy.export_rules (table_name, mode, own_filter, columns, reason) values
  ('app.escalation_decisions', 'own_rows', 't.user_id = $1', array['session_id', 'from_level', 'raise', 'decided_at'],
   'their own decision ONLY — never the other participant''s (FDD 5.9, M1 P2)');

insert into audit.sensitive_event_types (event_type, rationale) values
  ('game.intensity_raised', 'A session''s intensity rose after both participants consented')
on conflict (event_type) do nothing;

-- ---------------------------------------------------------------- helpers
create or replace function app.next_intensity(p_level app.intensity_level)
returns app.intensity_level
language sql immutable
set search_path = app, pg_temp
as $fn$
  select l from unnest(enum_range(null::app.intensity_level)) with ordinality as e(l, n)
   where n = (select n + 1 from unnest(enum_range(null::app.intensity_level)) with ordinality as f(l, n)
               where f.l = p_level);
$fn$;
revoke all on function app.next_intensity(app.intensity_level) from public, anon, authenticated;

-- The same computation round construction makes (0099 step 4): min(pair ceiling, both comforts), read NOW.
create or replace function app.session_reachable_now(p_session app.game_sessions)
returns table (reachable app.intensity_level, policy_a_id uuid, policy_a_version integer,
               policy_b_id uuid, policy_b_version integer)
language plpgsql stable
security definer
set search_path = app, policy, pg_temp
as $fn$
declare v_pc record;
begin
  select * into v_pc from policy.pair_ceiling(
    (select jurisdiction_code from app.users where id = p_session.user_lo),
    (select jurisdiction_code from app.users where id = p_session.user_hi));
  return query select least(
           v_pc.effective_ceiling,
           (select comfort_ceiling from app.users where id = p_session.user_lo),
           (select comfort_ceiling from app.users where id = p_session.user_hi)),
         v_pc.policy_a_id, v_pc.policy_a_version, v_pc.policy_b_id, v_pc.policy_b_version;
end;
$fn$;
revoke all on function app.session_reachable_now(app.game_sessions) from public, anon, authenticated;

create or replace function app.session_completed_rounds(p_session app.game_sessions)
returns integer
language sql stable
security definer
set search_path = app, pg_temp
as $fn$
  select count(*)::integer from app.game_rounds r
   where r.session_id = p_session.id
     and exists (select 1 from app.game_answers a where a.session_id = r.session_id
                   and a.round_index = r.round_index and a.user_id = p_session.user_lo)
     and exists (select 1 from app.game_answers a where a.session_id = r.session_id
                   and a.round_index = r.round_index and a.user_id = p_session.user_hi);
$fn$;
revoke all on function app.session_completed_rounds(app.game_sessions) from public, anon, authenticated;

-- ---------------------------------------------------------------- the caller's own offer
-- Answers ONLY about the caller: whether THEY are being asked, from which level to which. It never depends on the
-- other participant's decision, so it cannot disclose it.
create or replace function app.escalation_state(p_session_id uuid, p_user_id uuid)
returns table (offered boolean, from_level app.intensity_level, to_level app.intensity_level)
language plpgsql stable
security definer
set search_path = app, policy, pg_temp
as $fn$
declare
  v_s   app.game_sessions;
  v_set policy.escalation_settings;
  v_next app.intensity_level;
  v_reach app.intensity_level;
begin
  select * into v_s from app.game_sessions where id = p_session_id;
  if v_s.id is null or p_user_id not in (v_s.user_lo, v_s.user_hi) then
    raise exception 'no such session' using errcode = 'no_data_found';
  end if;
  select * into v_set from policy.escalation_settings;
  v_next := app.next_intensity(v_s.intensity_level);
  select r.reachable into v_reach from app.session_reachable_now(v_s) r;

  if v_s.status = 'active'
     and v_set.rounds_per_level is not null
     and v_next is not null
     and v_next <= v_reach
     and app.session_completed_rounds(v_s) - v_s.level_since_round >= v_set.rounds_per_level
     and not exists (select 1 from app.escalation_decisions d
                      where d.session_id = v_s.id and d.user_id = p_user_id and d.from_level = v_s.intensity_level)
  then
    return query select true, v_s.intensity_level, v_next;
  else
    return query select false, v_s.intensity_level, null::app.intensity_level;
  end if;
end;
$fn$;
revoke all on function app.escalation_state(uuid, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- the decision
create or replace function app.record_escalation(
  p_session_id uuid, p_user_id uuid, p_from_level app.intensity_level, p_raise boolean)
returns text
language plpgsql volatile
security definer
set search_path = app, policy, pg_temp
as $fn$
declare
  v_s     app.game_sessions;
  v_state record;
  v_prior boolean;
  v_reach record;
  v_next  app.intensity_level;
begin
  -- Serialised per session, like round construction (0099), so two simultaneous yeses raise exactly once.
  select * into v_s from app.game_sessions where id = p_session_id for update;
  if v_s.id is null or p_user_id not in (v_s.user_lo, v_s.user_hi) then
    raise exception 'no such session' using errcode = 'no_data_found';
  end if;
  if not app.is_interactive(p_user_id) then
    raise exception 'participant is not age eligible' using errcode = 'insufficient_privilege';
  end if;

  select raise into v_prior from app.escalation_decisions
   where session_id = v_s.id and user_id = p_user_id and from_level = p_from_level;
  if found then
    -- The same answer again is idempotent; a different one is refused (final once recorded).
    if v_prior = p_raise then return 'recorded'; end if;
    raise exception 'an escalation decision is final once recorded' using errcode = 'check_violation';
  end if;

  select * into v_state from app.escalation_state(v_s.id, p_user_id);
  if not v_state.offered or v_state.from_level <> p_from_level then
    raise exception 'escalation is not offered from this level' using errcode = 'invalid_parameter_value';
  end if;

  insert into app.escalation_decisions (session_id, user_id, from_level, raise)
  values (v_s.id, p_user_id, p_from_level, p_raise);

  -- BOTH yes, and the next level still within the ceiling read NOW: raise. Otherwise nothing changes, and the
  -- caller is told the same constant either way.
  if p_raise and exists (select 1 from app.escalation_decisions d
                          where d.session_id = v_s.id and d.from_level = p_from_level and d.raise
                            and d.user_id = case when p_user_id = v_s.user_lo then v_s.user_hi else v_s.user_lo end)
  then
    v_next := app.next_intensity(p_from_level);
    select * into v_reach from app.session_reachable_now(v_s);
    if v_next is not null and v_next <= v_reach.reachable then
      update app.game_sessions
         set intensity_level = v_next,
             reachable_ceiling = v_reach.reachable,
             level_since_round = app.session_completed_rounds(v_s)
       where id = v_s.id;
      perform app.audit_write(
        p_event_type     => 'game.intensity_raised',
        p_subject_type   => 'game_session',
        p_subject_id     => v_s.id::text,
        p_actor_type     => 'service',
        p_actor_id       => null,
        p_before         => jsonb_build_object('intensity_level', p_from_level),
        p_after          => jsonb_build_object('intensity_level', v_next, 'reachable', v_reach.reachable,
                              'policy_a_id', v_reach.policy_a_id, 'policy_a_version', v_reach.policy_a_version,
                              'policy_b_id', v_reach.policy_b_id, 'policy_b_version', v_reach.policy_b_version));
    end if;
  end if;

  return 'recorded';
end;
$fn$;
revoke all on function app.record_escalation(uuid, uuid, app.intensity_level, boolean) from public, anon, authenticated;
comment on function app.record_escalation is
  'PL-23/24. Records the caller''s PRIVATE, final decision to go up one level. Returns the constant ''recorded''
   whether or not the level rose (TDD E2). The level rises only on two yeses and only within the reachable ceiling
   re-computed now (rule 15). Audits the raise, never an individual decision.';

commit;
