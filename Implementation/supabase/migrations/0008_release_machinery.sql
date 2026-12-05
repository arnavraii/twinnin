-- 0008_release_machinery.sql
-- Release-state machinery. Promoting a jurisdiction is a POLICY DATA CHANGE with a named
-- approver, never a deployment (rule 7, M0 7.2, 7.3).

begin;

create table policy.release_gates (
  gate_number smallint primary key,
  code        text not null unique,
  description text not null,
  constraint release_gates_range check (gate_number between 1 and 10)
);

insert into policy.release_gates (gate_number, code, description) values
  (1,  'legal_review',        'Jurisdictional legal review complete'),
  (2,  'av_method',           'A permitted age-assurance method is available, incl. a non-biometric path'),
  (3,  'privacy_assessment',  'Privacy assessment / PIA complete for this jurisdiction'),
  (4,  'retention_policy',    'Retention and deletion periods established and configured'),
  (5,  'locale_complete',     'Every required locale complete and reviewed'),
  (6,  'content_ceiling',     'Content ceiling configured and enforced'),
  (7,  'safety_resources',    'Jurisdiction-specific safety resources in place'),
  (8,  'support_readiness',   'Support coverage and escalation path in place'),
  (9,  'compliance_testing',  'Per-jurisdiction compliance matrix tested'),
  (10, 'operational_signoff', 'Operational readiness signed off by a named approver');

create table policy.jurisdiction_gate_status (
  jurisdiction_code text not null references policy.jurisdictions(code),
  gate_number       smallint not null references policy.release_gates(gate_number),
  passed_at         timestamptz,
  approver          text,
  evidence_ref      text,
  primary key (jurisdiction_code, gate_number),
  constraint gate_passed_has_approver
    check (passed_at is null or approver is not null)
);

comment on table policy.jurisdiction_gate_status is
  'No jurisdiction reaches public without all ten gates AND a named approver on each.';

-- Keep the denormalised count on jurisdiction_release honest.
create or replace function policy.sync_gates_passed()
returns trigger
language plpgsql
security definer
set search_path = policy, pg_temp
as $$
declare
  v_code text := coalesce(new.jurisdiction_code, old.jurisdiction_code);
begin
  update policy.jurisdiction_release r
     set gates_passed = (
           select count(*) from policy.jurisdiction_gate_status g
            where g.jurisdiction_code = v_code and g.passed_at is not null
         )
   where r.jurisdiction_code = v_code;
  return null;
end;
$$;

create trigger gate_status_sync
  after insert or update or delete on policy.jurisdiction_gate_status
  for each row execute function policy.sync_gates_passed();

-- ---------------------------------------------------------------- domain function
-- State change + audit in one function body (rule 44). A named approver is mandatory.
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
  v_gates smallint;
begin
  if coalesce(p_approver, '') = '' then
    raise exception 'a release-state change requires a named approver (M0 7.3)'
      using errcode = 'restrict_violation';
  end if;

  select state, gates_passed into v_old, v_gates
    from policy.jurisdiction_release
   where jurisdiction_code = p_jurisdiction
   for update;

  if v_old is null then
    raise exception 'unknown jurisdiction %', p_jurisdiction using errcode = 'no_data_found';
  end if;
  if v_old = p_state then
    return v_old;
  end if;

  if p_state = 'public' and v_gates < 10 then
    raise exception
      'jurisdiction % has passed %/10 readiness gates; public requires all ten',
      p_jurisdiction, v_gates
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
    p_after        => jsonb_build_object('state', p_state, 'approver', p_approver),
    p_reason       => coalesce(p_reason, 'release-state change')
  );

  return p_state;
end;
$$;

revoke all on function policy.set_release_state from public, anon, authenticated;

comment on function policy.set_release_state is
  'Moving a jurisdiction BACKWARD is a supported operation, not an incident: it suspends
   registration and discovery while preserving accounts, data-rights flows and support
   access (FDD A1).';

-- ---------------------------------------------------------------- registry seed
-- Jurisdiction identifiers only. Policy VALUES are seeded per environment, because the
-- US state AV matrix and retention periods await counsel's findings.
insert into policy.jurisdictions (code, country, subdivision, display_name_en, display_name_fr) values
  ('CA-AB','CA','AB','Alberta','Alberta'),
  ('CA-BC','CA','BC','British Columbia','Colombie-Britannique'),
  ('CA-MB','CA','MB','Manitoba','Manitoba'),
  ('CA-NB','CA','NB','New Brunswick','Nouveau-Brunswick'),
  ('CA-NL','CA','NL','Newfoundland and Labrador','Terre-Neuve-et-Labrador'),
  ('CA-NS','CA','NS','Nova Scotia','Nouvelle-Écosse'),
  ('CA-NT','CA','NT','Northwest Territories','Territoires du Nord-Ouest'),
  ('CA-NU','CA','NU','Nunavut','Nunavut'),
  ('CA-ON','CA','ON','Ontario','Ontario'),
  ('CA-PE','CA','PE','Prince Edward Island','Île-du-Prince-Édouard'),
  ('CA-QC','CA','QC','Quebec','Québec'),
  ('CA-SK','CA','SK','Saskatchewan','Saskatchewan'),
  ('CA-YT','CA','YT','Yukon','Yukon');

insert into policy.jurisdictions (code, country, subdivision, display_name_en, display_name_fr)
select 'US-' || s.c, 'US', s.c, s.n, s.n
  from (values
    ('AL','Alabama'),('AK','Alaska'),('AZ','Arizona'),('AR','Arkansas'),('CA','California'),
    ('CO','Colorado'),('CT','Connecticut'),('DE','Delaware'),('DC','District of Columbia'),
    ('FL','Florida'),('GA','Georgia'),('HI','Hawaii'),('ID','Idaho'),('IL','Illinois'),
    ('IN','Indiana'),('IA','Iowa'),('KS','Kansas'),('KY','Kentucky'),('LA','Louisiana'),
    ('ME','Maine'),('MD','Maryland'),('MA','Massachusetts'),('MI','Michigan'),
    ('MN','Minnesota'),('MS','Mississippi'),('MO','Missouri'),('MT','Montana'),
    ('NE','Nebraska'),('NV','Nevada'),('NH','New Hampshire'),('NJ','New Jersey'),
    ('NM','New Mexico'),('NY','New York'),('NC','North Carolina'),('ND','North Dakota'),
    ('OH','Ohio'),('OK','Oklahoma'),('OR','Oregon'),('PA','Pennsylvania'),
    ('RI','Rhode Island'),('SC','South Carolina'),('SD','South Dakota'),('TN','Tennessee'),
    ('TX','Texas'),('UT','Utah'),('VT','Vermont'),('VA','Virginia'),('WA','Washington'),
    ('WV','West Virginia'),('WI','Wisconsin'),('WY','Wyoming')
  ) as s(c, n);

-- Every jurisdiction starts in dev. Nothing is publicly available by default.
insert into policy.jurisdiction_release (jurisdiction_code, state)
select code, 'dev' from policy.jurisdictions;

-- All ten gates exist, unpassed, for every jurisdiction.
insert into policy.jurisdiction_gate_status (jurisdiction_code, gate_number)
select j.code, g.gate_number
  from policy.jurisdictions j cross join policy.release_gates g;

commit;
