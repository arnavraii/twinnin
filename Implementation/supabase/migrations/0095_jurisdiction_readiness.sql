-- 0095 — M11-C engineering: readiness report (C-E1), gate integrity (C-E2), verification workflows (C-E3).
-- Approved 2026-11-20. Ontario first, Québec second — CANDIDATES, not approved jurisdictions.
--
-- NOTHING IS PASSED OR VERIFIED HERE. `policy.named_approvers` is EMPTY: no one can record a gate pass, verify a
-- crisis resource or verify a drinking age until a real, named person is appointed by a recorded decision.
--
-- C-E2 closes four ways a gate could be wrong:
--   MISSING  — a pass needs a named approver, evidence and a validity date (constraint).
--   FORGED   — a pass can be written ONLY through policy.record_gate_pass; a direct write is refused (trigger).
--   UNAUTHORIZED — the approver must be appointed, unrevoked, and authorized for THAT gate.
--   STALE    — a pass counts only while unexpired, its approver unrevoked, and no newer policy version has been
--              published for the jurisdiction since it was given. `public` now requires ten VALID gates, computed
--              live, not a stored count.
-- Legal values are kept apart from fixtures: every policy version carries a PROVENANCE; existing ones are
-- `dev_fixture`, and `authoritative` requires an authority reference.
begin;

-- ---------------------------------------------------------------- provenance: fixtures vs legal values
alter table policy.versions add column provenance text not null default 'dev_fixture'
  check (provenance in ('dev_fixture', 'authoritative'));
alter table policy.versions add column authority_ref text;
alter table policy.versions add constraint versions_authoritative_has_ref
  check (provenance <> 'authoritative' or coalesce(authority_ref, '') <> '');

-- ---------------------------------------------------------------- named approvers (EMPTY)
create table policy.named_approvers (
  id             uuid primary key default gen_random_uuid(),
  name           text not null check (trim(name) <> ''),
  responsibility text not null
    check (responsibility in ('release_gate', 'safety_resource_verification', 'drinking_age_verification')),
  gate_numbers   smallint[],
  appointed_by   text not null,
  decision_ref   text not null,
  appointed_at   timestamptz not null default now(),
  revoked_at     timestamptz,
  constraint gate_approver_names_gates
    check ((responsibility = 'release_gate') = (gate_numbers is not null and cardinality(gate_numbers) > 0))
);
alter table policy.named_approvers enable row level security;
revoke all on policy.named_approvers from public, anon, authenticated;

-- ---------------------------------------------------------------- gate integrity
alter table policy.jurisdiction_gate_status add column approver_id uuid references policy.named_approvers(id);
alter table policy.jurisdiction_gate_status add column valid_until timestamptz;
alter table policy.jurisdiction_gate_status add column decision_ref text;
alter table policy.jurisdiction_gate_status add constraint gate_pass_is_complete check (
  passed_at is null or (approver_id is not null and coalesce(trim(evidence_ref), '') <> ''
                        and valid_until is not null and valid_until > passed_at));

create or replace function policy.gate_write_guard() returns trigger
language plpgsql as $$
declare a policy.named_approvers;
begin
  if new.passed_at is null then return new; end if;
  if coalesce(current_setting('twinnin.gate_write', true), '') <> 'on' then
    raise exception 'gate passes are recorded only through policy.record_gate_pass' using errcode = 'insufficient_privilege';
  end if;
  select * into a from policy.named_approvers where id = new.approver_id;
  if a.id is null or a.responsibility <> 'release_gate' or a.revoked_at is not null
     or not (new.gate_number = any (a.gate_numbers)) then
    raise exception 'gate_approver_not_authorized' using errcode = 'insufficient_privilege';
  end if;
  new.approver := a.name;
  return new;
end $$;
create trigger gate_status_write_guard before insert or update on policy.jurisdiction_gate_status
  for each row execute function policy.gate_write_guard();

create or replace function policy.record_gate_pass(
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
  update policy.jurisdiction_gate_status
     set passed_at = now(), approver_id = p_approver, evidence_ref = p_evidence_ref,
         valid_until = p_valid_until, decision_ref = p_decision_ref
   where jurisdiction_code = p_jurisdiction and gate_number = p_gate;
  perform set_config('twinnin.gate_write', 'off', true);
  if not found then raise exception 'gate_unknown' using errcode = 'no_data_found'; end if;
  perform app.audit_write('release_gate.passed', 'jurisdiction', p_jurisdiction, 'operator', null, null,
                          jsonb_build_object('gate', p_gate, 'approver_id', p_approver, 'evidence_ref', p_evidence_ref,
                                             'valid_until', p_valid_until, 'decision_ref', p_decision_ref),
                          'release gate recorded by a named approver');
end $$;

create or replace function policy.revoke_gate_pass(p_jurisdiction text, p_gate smallint, p_reason text)
returns void
language plpgsql security definer set search_path = policy, app, audit, pg_temp
as $$
begin
  if coalesce(trim(p_reason), '') = '' then
    raise exception 'gate_revocation_reason_required' using errcode = 'invalid_parameter_value';
  end if;
  update policy.jurisdiction_gate_status
     set passed_at = null, approver_id = null, approver = null, evidence_ref = null, valid_until = null, decision_ref = null
   where jurisdiction_code = p_jurisdiction and gate_number = p_gate;
  perform app.audit_write('release_gate.revoked', 'jurisdiction', p_jurisdiction, 'operator', null, null,
                          jsonb_build_object('gate', p_gate), p_reason);
end $$;

-- A pass is VALID only now: unexpired, approver unrevoked, and no newer policy version since it was given.
create or replace function policy.gate_state(p_jurisdiction text, p_gate smallint)
returns text
language sql stable security definer set search_path = policy, pg_temp
as $$
  select case
    when g.passed_at is null then 'not_passed'
    when g.valid_until <= now() then 'stale'
    when exists (select 1 from policy.named_approvers a where a.id = g.approver_id and a.revoked_at is not null) then 'stale'
    when exists (select 1 from policy.versions v where v.jurisdiction_code = g.jurisdiction_code
                    and v.published_at > g.passed_at) then 'stale'
    else 'passed' end
  from policy.jurisdiction_gate_status g
  where g.jurisdiction_code = p_jurisdiction and g.gate_number = p_gate
$$;

create or replace function policy.valid_gate_count(p_jurisdiction text)
returns integer
language sql stable security definer set search_path = policy, pg_temp
as $$
  select count(*)::int from policy.release_gates r where policy.gate_state(p_jurisdiction, r.gate_number) = 'passed'
$$;

-- `public` now requires ten VALID gates, computed live (it used to read a stored count).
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
  v_old   app.release_state;
  v_valid integer;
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
  if p_state = 'public' and v_valid < 10 then
    raise exception
      'jurisdiction % has %/10 VALID readiness gates; public requires all ten (missing, stale or unauthorized gates do not count)',
      p_jurisdiction, v_valid
      using errcode = 'restrict_violation';
  end if;
  update policy.jurisdiction_release
     set state = p_state, approver = p_approver, changed_at = now()
   where jurisdiction_code = p_jurisdiction;
  perform app.audit_write(
    p_event_type   => 'release_state.changed',
    p_subject_type => 'jurisdiction',
    p_subject_id   => p_jurisdiction,
    p_actor_type   => 'operator',
    p_actor_id     => p_actor_id,
    p_before       => jsonb_build_object('state', v_old),
    p_after        => jsonb_build_object('state', p_state, 'approver', p_approver, 'valid_gates', v_valid),
    p_reason       => coalesce(p_reason, 'release-state change')
  );
  return p_state;
end;
$$;

-- ---------------------------------------------------------------- C-E1: the readiness report
-- Open items per gate, as DATA (rule 7): a null jurisdiction applies to every jurisdiction. These name our own
-- recorded open decisions; they are not legal requirements invented here.
create table policy.gate_dependency_notes (
  id                uuid primary key default gen_random_uuid(),
  jurisdiction_code text,
  gate_number       smallint not null references policy.release_gates(gate_number),
  note              text not null,
  source            text not null
);
alter table policy.gate_dependency_notes enable row level security;
revoke all on policy.gate_dependency_notes from public, anon, authenticated;
insert into policy.gate_dependency_notes (jurisdiction_code, gate_number, note, source) values
  (null, 1, 'Counsel''s jurisdictional legal review — not recorded', 'M11-C scope §4.2'),
  (null, 2, 'L1 non-biometric sufficiency opinion — not recorded', 'rule 70; M11-C §4.2'),
  (null, 3, 'Privacy assessment — not recorded', 'M11-B'),
  ('CA-QC', 3, 'Québec Law 25 privacy-impact assessment — not started', 'M0 C5; M11-B Q-1'),
  (null, 4, 'Retention decisions (C16) — with counsel', 'M11-B R-1 to R-28'),
  (null, 5, 'fr-CA approved as PRODUCT-OWNER EDITORIAL approval, not linguistic certification', 'M11-D'),
  ('CA-QC', 5, 'French-language obligations for Québec — to be confirmed by counsel', 'M11-C §4.6'),
  (null, 7, 'Crisis-resource verification by a qualified reviewer engaged through counsel — not appointed', 'M11-C decision 4'),
  (null, 7, 'Indigenous terminology and trusted-contact texts review', 'M11-D carry'),
  (null, 8, 'Support staffing, incl. French-capable support — unassigned', 'M11-D carry; roles'),
  (null, 9, 'Per-jurisdiction compliance matrix — runs once authoritative values exist', 'M11-C C-E4'),
  (null, 10, 'Named operational approver — unassigned', 'M11-C §4.8');

create or replace function policy.jurisdiction_readiness(p_jurisdiction text)
returns table (gate_number smallint, code text, state text, approver text, evidence_ref text,
               passed_at timestamptz, valid_until timestamptz, dependencies text[])
language plpgsql stable security definer set search_path = policy, app, pg_temp
as $$
declare
  v_country  text := split_part(p_jurisdiction, '-', 1);
  v_version  policy.versions;
  v_periods  integer;
  v_unverified integer;
  v_specific integer;
  v_fr_empty boolean;
  v_drink    text;
  r          record;
  v_dep      text[];
begin
  select v.* into v_version from policy.versions v
   where v.jurisdiction_code = p_jurisdiction and v.published_at is not null
     and v.effective_from <= now() and (v.effective_to is null or v.effective_to > now())
   order by v.version desc limit 1;
  select count(*) into v_periods from policy.retention rt
   where rt.version_id = v_version.id and rt.retention_period is not null;
  with cur as (select distinct on (s.resource_key) s.* from policy.safety_resources s
                order by s.resource_key, s.version desc)
  select count(*) filter (where c.status <> 'verified'),
         count(*) filter (where c.jurisdiction_code = p_jurisdiction),
         bool_or(c.jurisdiction_code = v_country and c.resource_type = 'crisis' and c.name_fr is null)
    into v_unverified, v_specific, v_fr_empty
    from cur c where c.state = 'active' and c.jurisdiction_code in (v_country, p_jurisdiction);
  select d.provenance::text into v_drink from policy.drinking_age d
   where d.jurisdiction_code = p_jurisdiction and d.valid_to is null;

  for r in select g.* from policy.release_gates g order by g.gate_number loop
    v_dep := array(select n.note from policy.gate_dependency_notes n
                    where n.gate_number = r.gate_number
                      and (n.jurisdiction_code is null or n.jurisdiction_code = p_jurisdiction) order by n.note);
    if r.gate_number in (1, 2, 6) then
      if v_version.id is null then
        v_dep := v_dep || format('No policy version in force for %s — no account can become eligible', p_jurisdiction);
      elsif v_version.provenance = 'dev_fixture' then
        v_dep := v_dep || format('The policy version in force for %s is a DEV FIXTURE — not legally verified', p_jurisdiction);
      end if;
    end if;
    if r.gate_number = 1 then
      if v_drink is null then
        v_dep := v_dep || 'No drinking-age row'::text;
      elsif v_drink <> 'verified' then
        v_dep := v_dep || format('Drinking age for %s is a DEV FIXTURE — not verified against an authoritative source', p_jurisdiction);
      end if;
    end if;
    if r.gate_number = 4 then
      v_dep := v_dep || format('%s of %s retention categories have an established period', coalesce(v_periods, 0),
                               (select count(*) from privacy.data_categories));
    end if;
    if r.gate_number = 7 then
      if v_unverified > 0 then
        v_dep := v_dep || format('%s applicable crisis resource(s) are cited_unverified', v_unverified);
      end if;
      if v_specific = 0 then
        v_dep := v_dep || format('No %s-specific crisis resource is recorded (none is invented)', p_jurisdiction);
      end if;
      if v_fr_empty then
        v_dep := v_dep || 'A national crisis line has no French name (9-8-8) — awaiting authoritative confirmation'::text;
      end if;
    end if;
    gate_number := r.gate_number;
    code := r.code;
    select g.approver, g.evidence_ref, g.passed_at, g.valid_until into approver, evidence_ref, passed_at, valid_until
      from policy.jurisdiction_gate_status g
     where g.jurisdiction_code = p_jurisdiction and g.gate_number = r.gate_number;
    state := coalesce(policy.gate_state(p_jurisdiction, r.gate_number), 'not_passed');
    dependencies := v_dep;
    return next;
  end loop;
end $$;

-- ---------------------------------------------------------------- C-E3: verification workflows
create or replace function policy.require_verifier(p_verifier uuid, p_responsibility text)
returns policy.named_approvers
language plpgsql stable security definer set search_path = policy, pg_temp
as $$
declare a policy.named_approvers;
begin
  select * into a from policy.named_approvers where id = p_verifier;
  if a.id is null or a.responsibility <> p_responsibility or a.revoked_at is not null then
    raise exception 'verifier_not_authorized' using errcode = 'insufficient_privilege';
  end if;
  return a;
end $$;

-- A crisis resource becomes verified only as a NEW VERSION (append-only), by a named, authorized reviewer, from an
-- https source checked no later than today, with an effective date and a review date supplied by the reviewer.
create or replace function policy.verify_safety_resource(
  p_resource_key text, p_verifier uuid, p_source_url text, p_source_checked_on date,
  p_effective_from date, p_review_due date, p_decision_ref text, p_name_fr text default null
) returns integer
language plpgsql security definer set search_path = policy, app, audit, pg_temp
as $$
declare a policy.named_approvers; c policy.safety_resources; v_new integer;
begin
  a := policy.require_verifier(p_verifier, 'safety_resource_verification');
  if coalesce(p_source_url, '') !~ '^https://' then
    raise exception 'verification_source_required' using errcode = 'invalid_parameter_value';
  end if;
  if p_source_checked_on is null or p_source_checked_on > current_date then
    raise exception 'verification_check_date_invalid' using errcode = 'invalid_parameter_value';
  end if;
  if p_effective_from is null or p_review_due is null or coalesce(trim(p_decision_ref), '') = '' then
    raise exception 'verification_incomplete' using errcode = 'invalid_parameter_value';
  end if;
  select * into c from policy.safety_resources where resource_key = p_resource_key order by version desc limit 1;
  if c.resource_key is null then raise exception 'resource_unknown' using errcode = 'no_data_found'; end if;
  v_new := c.version + 1;
  insert into policy.safety_resources
    (resource_key, version, jurisdiction_code, resource_type, name_en, name_fr, phone, sms, url, languages,
     source_url, source_checked_on, status, verified_by, verified_on, effective_from, review_due, state)
  values (c.resource_key, v_new, c.jurisdiction_code, c.resource_type, c.name_en, coalesce(p_name_fr, c.name_fr),
          c.phone, c.sms, c.url, c.languages, p_source_url, p_source_checked_on, 'verified', a.name, current_date,
          p_effective_from, p_review_due, c.state);
  perform app.audit_write('policy.row_changed', 'safety_resource', p_resource_key, 'operator', null,
                          jsonb_build_object('version', c.version, 'status', c.status),
                          jsonb_build_object('version', v_new, 'status', 'verified', 'verifier_id', p_verifier,
                                             'source_url', p_source_url, 'decision_ref', p_decision_ref),
                          'crisis resource verified by a named reviewer');
  return v_new;
end $$;

-- A drinking age becomes verified only as a NEW live row (the fixture row is closed, never edited), by a named,
-- authorized reviewer, with the statute's value, an authoritative source and an effective date.
create or replace function policy.verify_drinking_age(
  p_jurisdiction text, p_verifier uuid, p_minimum_age smallint, p_authoritative_source text,
  p_source_checked_at timestamptz, p_effective_date date, p_decision_ref text
) returns uuid
language plpgsql security definer set search_path = policy, app, audit, pg_temp
as $$
declare a policy.named_approvers; c policy.drinking_age; v_id uuid;
begin
  a := policy.require_verifier(p_verifier, 'drinking_age_verification');
  if coalesce(trim(p_authoritative_source), '') = '' or p_source_checked_at is null or p_source_checked_at > now()
     or p_effective_date is null or p_minimum_age is null or coalesce(trim(p_decision_ref), '') = '' then
    raise exception 'verification_incomplete' using errcode = 'invalid_parameter_value';
  end if;
  select * into c from policy.drinking_age where jurisdiction_code = p_jurisdiction and valid_to is null for update;
  if c.id is null then raise exception 'drinking_age_unknown' using errcode = 'no_data_found'; end if;
  update policy.drinking_age set valid_to = now() where id = c.id;
  insert into policy.drinking_age (jurisdiction_code, minimum_age, restriction, valid_from, effective_date, provenance,
                                   authoritative_source, source_checked_at, checked_by)
  values (p_jurisdiction, p_minimum_age, c.restriction, now(), p_effective_date, 'verified',
          p_authoritative_source, p_source_checked_at, a.name)
  returning id into v_id;
  perform app.audit_write('policy.row_changed', 'drinking_age', p_jurisdiction, 'operator', null,
                          jsonb_build_object('minimum_age', c.minimum_age, 'provenance', c.provenance),
                          jsonb_build_object('minimum_age', p_minimum_age, 'provenance', 'verified',
                                             'verifier_id', p_verifier, 'decision_ref', p_decision_ref),
                          'drinking age verified by a named reviewer');
  return v_id;
end $$;

revoke all on function policy.record_gate_pass(text, smallint, uuid, text, timestamptz, text) from public, anon, authenticated;
revoke all on function policy.revoke_gate_pass(text, smallint, text) from public, anon, authenticated;
revoke all on function policy.gate_state(text, smallint) from public, anon, authenticated;
revoke all on function policy.valid_gate_count(text) from public, anon, authenticated;
revoke all on function policy.jurisdiction_readiness(text) from public, anon, authenticated;
revoke all on function policy.require_verifier(uuid, text) from public, anon, authenticated;
revoke all on function policy.verify_safety_resource(text, uuid, text, date, date, date, text, text) from public, anon, authenticated;
revoke all on function policy.verify_drinking_age(text, uuid, smallint, text, timestamptz, date, text) from public, anon, authenticated;

insert into privacy.table_inventory (table_name, personal, subject, data_category, purpose, disposition) values
  ('policy.named_approvers', true, 'operator', 'operator_reference', 'named people appointed to approve gates or verify policy data', 'pending_policy'),
  ('policy.gate_dependency_notes', false, 'none', null, 'open items per release gate, as data', 'not_applicable');
insert into privacy.export_rules (table_name, mode, own_filter, columns, reason) values
  ('policy.named_approvers', 'excluded', null, null, 'staff appointments, not a consumer''s data');

commit;
