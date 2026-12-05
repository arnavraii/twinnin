-- 0102 — CR-058 (approved in direction 2026-11-24, M11-G decision 3): evidence-based `closed_beta` jurisdiction gates,
-- DISTINCT from public gates. DEV FOUNDATIONS ONLY: no gate is passed, no approver appointed, no state moved.
--
-- Measured first (M11-G G-E2): policy.set_release_state required ten valid gates for `public` and NOTHING for
-- `closed_beta` — a jurisdiction could be opened to real invited people with no evidence at all.
--
-- THE SHAPE:
--   * DISTINCT. Beta passes live in their own register, policy.beta_gate_status, with the SAME integrity as public
--     passes: the same write guard (policy.gate_write_guard: only through the record function, an appointed and
--     unrevoked approver authorized for that gate), evidence, a validity date, and the same staleness rule. A beta pass
--     never counts toward public, and a public pass never stands in for a beta one.
--   * WHAT A STATE REQUIRES IS POLICY DATA: policy.release_state_required_gates (release_state, gate_number,
--     evidence_scope). set_release_state checks it live; no state's requirements are compiled in.
--   * SEED, CONSERVATIVE: `public` needs all ten in the public register (exactly as before); `closed_beta` needs ALL
--     TEN in the beta register. Engineering removes no requirement. A narrower beta set is a recorded product-owner and
--     counsel decision, as a migration — and legal review, age assurance, privacy assessment, retention and safety
--     resources are never removable (decision 3; asserted by suite 510).
--   * NARROWING is never blocked by gates: `suspended` (CR-055) needs none.
begin;

-- ---------------------------------------------------------------- 1. the beta register (same integrity)
create table policy.beta_gate_status (
  jurisdiction_code text not null references policy.jurisdictions(code),
  gate_number       smallint not null references policy.release_gates(gate_number),
  passed_at         timestamptz,
  approver          text,
  approver_id       uuid references policy.named_approvers(id),
  evidence_ref      text,
  valid_until       timestamptz,
  decision_ref      text,
  primary key (jurisdiction_code, gate_number),
  constraint beta_gate_pass_is_complete check (
    passed_at is null or (approver_id is not null and coalesce(trim(evidence_ref), '') <> ''
                          and valid_until is not null and valid_until > passed_at
                          and coalesce(trim(decision_ref), '') <> ''))
);
comment on table policy.beta_gate_status is
  'CR-058. Closed-beta gate passes, one row per jurisdiction x gate, DISTINCT from policy.jurisdiction_gate_status
   (public). Written only through policy.record_beta_gate_pass; same guard, evidence, validity and staleness.';
alter table policy.beta_gate_status enable row level security;
revoke all on policy.beta_gate_status from public, anon, authenticated;

create trigger beta_gate_status_write_guard before insert or update on policy.beta_gate_status
  for each row execute function policy.gate_write_guard();

insert into policy.beta_gate_status (jurisdiction_code, gate_number)
select j.code, g.gate_number from policy.jurisdictions j cross join policy.release_gates g;

-- ---------------------------------------------------------------- 2. one validity rule for both registers
create or replace function policy.pass_state(
  p_jurisdiction text, p_passed_at timestamptz, p_valid_until timestamptz, p_approver_id uuid
) returns text
language sql stable security definer set search_path = policy, pg_temp
as $$
  select case
    when p_passed_at is null then 'not_passed'
    when p_valid_until <= now() then 'stale'
    when exists (select 1 from policy.named_approvers a where a.id = p_approver_id and a.revoked_at is not null) then 'stale'
    when exists (select 1 from policy.versions v where v.jurisdiction_code = p_jurisdiction
                    and v.published_at > p_passed_at) then 'stale'
    else 'passed' end
$$;
revoke all on function policy.pass_state(text, timestamptz, timestamptz, uuid) from public, anon, authenticated;

-- The public gate_state, same signature and same meaning, now through the shared rule.
create or replace function policy.gate_state(p_jurisdiction text, p_gate smallint)
returns text
language sql stable security definer set search_path = policy, pg_temp
as $$
  select policy.pass_state(g.jurisdiction_code, g.passed_at, g.valid_until, g.approver_id)
    from policy.jurisdiction_gate_status g
   where g.jurisdiction_code = p_jurisdiction and g.gate_number = p_gate
$$;

create or replace function policy.beta_gate_state(p_jurisdiction text, p_gate smallint)
returns text
language sql stable security definer set search_path = policy, pg_temp
as $$
  select policy.pass_state(g.jurisdiction_code, g.passed_at, g.valid_until, g.approver_id)
    from policy.beta_gate_status g
   where g.jurisdiction_code = p_jurisdiction and g.gate_number = p_gate
$$;
revoke all on function policy.beta_gate_state(text, smallint) from public, anon, authenticated;

create or replace function policy.record_beta_gate_pass(
  p_jurisdiction text, p_gate smallint, p_approver uuid, p_evidence_ref text, p_valid_until timestamptz,
  p_decision_ref text
) returns void
language plpgsql security definer set search_path = policy, app, audit, pg_temp
as $$
begin
  if coalesce(trim(p_evidence_ref), '') = '' then
    raise exception 'gate_evidence_required' using errcode = 'invalid_parameter_value';
  end if;
  if p_valid_until is null or p_valid_until <= now() then
    raise exception 'gate_validity_required' using errcode = 'invalid_parameter_value';
  end if;
  if coalesce(trim(p_decision_ref), '') = '' then
    raise exception 'gate_decision_required' using errcode = 'invalid_parameter_value';
  end if;
  perform set_config('twinnin.gate_write', 'on', true);
  update policy.beta_gate_status
     set passed_at = now(), approver_id = p_approver, evidence_ref = p_evidence_ref,
         valid_until = p_valid_until, decision_ref = p_decision_ref
   where jurisdiction_code = p_jurisdiction and gate_number = p_gate;
  perform set_config('twinnin.gate_write', 'off', true);
  if not found then raise exception 'gate_unknown' using errcode = 'no_data_found'; end if;
  perform app.audit_write('release_gate.passed', 'jurisdiction', p_jurisdiction, 'operator', null, null,
                          jsonb_build_object('scope', 'closed_beta', 'gate', p_gate, 'approver_id', p_approver,
                                             'evidence_ref', p_evidence_ref, 'valid_until', p_valid_until,
                                             'decision_ref', p_decision_ref),
                          'closed-beta release gate recorded by a named approver');
end $$;
revoke all on function policy.record_beta_gate_pass(text, smallint, uuid, text, timestamptz, text)
  from public, anon, authenticated;

create or replace function policy.revoke_beta_gate_pass(p_jurisdiction text, p_gate smallint, p_reason text)
returns void
language plpgsql security definer set search_path = policy, app, audit, pg_temp
as $$
begin
  if coalesce(trim(p_reason), '') = '' then
    raise exception 'gate_revocation_reason_required' using errcode = 'invalid_parameter_value';
  end if;
  update policy.beta_gate_status
     set passed_at = null, approver_id = null, approver = null, evidence_ref = null, valid_until = null, decision_ref = null
   where jurisdiction_code = p_jurisdiction and gate_number = p_gate;
  perform app.audit_write('release_gate.revoked', 'jurisdiction', p_jurisdiction, 'operator', null, null,
                          jsonb_build_object('scope', 'closed_beta', 'gate', p_gate), p_reason);
end $$;
revoke all on function policy.revoke_beta_gate_pass(text, smallint, text) from public, anon, authenticated;

-- ---------------------------------------------------------------- 3. what each state requires (data)
create table policy.release_state_required_gates (
  release_state  app.release_state not null,
  gate_number    smallint not null references policy.release_gates(gate_number),
  -- Which register satisfies it. A beta requirement is met only by a beta pass, a public one only by a public pass.
  evidence_scope text not null check (evidence_scope in ('public', 'closed_beta')),
  decision_ref   text not null check (btrim(decision_ref) <> ''),
  primary key (release_state, gate_number)
);
comment on table policy.release_state_required_gates is
  'CR-058. Which VALID gates a jurisdiction needs before entering a release state, and which register satisfies each.
   A state with no rows needs none (dev, internal, suspended). Changed only by migration with a recorded decision.';
alter table policy.release_state_required_gates enable row level security;
revoke all on policy.release_state_required_gates from public, anon, authenticated;

insert into policy.release_state_required_gates (release_state, gate_number, evidence_scope, decision_ref)
select 'public'::app.release_state, g.gate_number, 'public', 'M0 7.3 / 0095: public requires all ten VALID gates (unchanged)'
  from policy.release_gates g
union all
select 'closed_beta'::app.release_state, g.gate_number, 'closed_beta',
       'CR-058 seed (2026-11-24): all ten, in the beta register — engineering removes no requirement; a narrower set '
       || 'is a recorded product-owner and counsel decision'
  from policy.release_gates g;

create or replace function policy.required_gate_status(p_jurisdiction text, p_state app.release_state)
returns table (required integer, valid integer)
language sql stable security definer set search_path = policy, pg_temp
as $$
  select count(*)::int,
         count(*) filter (where case r.evidence_scope
                                  when 'public' then policy.gate_state(p_jurisdiction, r.gate_number)
                                  else policy.beta_gate_state(p_jurisdiction, r.gate_number) end = 'passed')::int
    from policy.release_state_required_gates r
   where r.release_state = p_state
$$;
revoke all on function policy.required_gate_status(text, app.release_state) from public, anon, authenticated;

-- ---------------------------------------------------------------- 4. set_release_state reads the requirements
-- 0098's body with ONE change: the `public`-only ten-gate check becomes the data-driven requirement for ANY target
-- state. The error keeps 0095's wording ("VALID readiness gates") so existing assertions keep their meaning.
create or replace function policy.set_release_state(
  p_jurisdiction text,
  p_state        app.release_state,
  p_approver     text,
  p_reason       text default null,
  p_actor_id     uuid default null
)
returns app.release_state
language plpgsql
security definer
set search_path = policy, app, audit, pg_temp
as $$
declare
  v_old      app.release_state;
  v_valid    integer;
  v_required integer;
  v_met      integer;
  v_old_ok   boolean;
  v_new_ok   boolean;
  v_effects  jsonb := null;
begin
  if coalesce(p_approver, '') = '' then
    raise exception 'a release-state change requires a named approver (M0 7.3)'
      using errcode = 'restrict_violation';
  end if;
  select state into v_old from policy.jurisdiction_release where jurisdiction_code = p_jurisdiction for update;
  if v_old is null then
    raise exception 'unknown jurisdiction %', p_jurisdiction using errcode = 'no_data_found';
  end if;
  if v_old = p_state then
    return v_old;
  end if;
  v_valid := policy.valid_gate_count(p_jurisdiction);
  select s.required, s.valid into v_required, v_met from policy.required_gate_status(p_jurisdiction, p_state) s;
  if v_met < v_required then
    raise exception
      'jurisdiction % has %/% VALID readiness gates for %; % requires all of them (missing, stale or unauthorized gates do not count)',
      p_jurisdiction, v_met, v_required, p_state, p_state
      using errcode = 'restrict_violation';
  end if;
  -- CR-055. Whether interaction is permitted before and after is policy data (rule 7); an unlisted state permits none.
  v_old_ok := coalesce((select interaction_permitted from policy.release_state_capabilities where release_state = v_old), false);
  v_new_ok := coalesce((select interaction_permitted from policy.release_state_capabilities where release_state = p_state), false);
  if not v_old_ok and v_new_ok and coalesce(btrim(p_reason), '') = '' then
    raise exception 'reopening a closed jurisdiction requires a stated reason (the legal reopening it rests on)'
      using errcode = 'restrict_violation';
  end if;
  update policy.jurisdiction_release
     set state = p_state, approver = p_approver, changed_at = now()
   where jurisdiction_code = p_jurisdiction;
  if v_old_ok and not v_new_ok then
    v_effects := app.suspend_jurisdiction_interactions(p_jurisdiction);
  end if;
  perform app.audit_write(
    p_event_type   => 'release_state.changed',
    p_subject_type => 'jurisdiction',
    p_subject_id   => p_jurisdiction,
    p_actor_type   => 'operator',
    p_actor_id     => p_actor_id,
    p_before       => jsonb_build_object('state', v_old),
    p_after        => jsonb_build_object('state', p_state, 'approver', p_approver, 'valid_gates', v_valid,
                                         'required_gates', v_required, 'required_met', v_met)
                      || case when v_effects is null then '{}'::jsonb else jsonb_build_object('suspension_effects', v_effects) end,
    p_reason       => coalesce(p_reason, 'release-state change')
  );
  return p_state;
end;
$$;
revoke all on function policy.set_release_state from public, anon, authenticated;

-- ---------------------------------------------------------------- 5. inventory
-- The guard copies the approver's NAME into each pass, so this register holds an operator's personal data, classified
-- as policy.named_approvers is. (The public register, policy.jurisdiction_gate_status, does the same and is classified
-- `not personal` by 0090 — recorded in the M11-G checkpoint as a finding, not silently changed here.)
insert into privacy.table_inventory (table_name, personal, subject, data_category, purpose, disposition) values
  ('policy.beta_gate_status', true, 'operator', 'operator_reference',
   'closed-beta gate passes, naming the appointed approver who recorded each', 'pending_policy'),
  ('policy.release_state_required_gates', false, 'none', null, 'which gates each release state requires', 'not_applicable');
insert into privacy.export_rules (table_name, mode, own_filter, columns, reason) values
  ('policy.beta_gate_status', 'excluded', null, null, 'staff approvals, not a consumer''s data');

commit;
