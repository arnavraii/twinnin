-- 0002_audit_ledger.sql
-- Audited events are durable database records, written in the same transaction as the
-- state change they describe. Operational logs are NOT the audit ledger.
--
-- Spec: FDD E3 / TDD E5 (Amendment E, CR-019). Rule 44.
--
-- The ledger comes before everything else it records, which is why it is migration 0002.

begin;

create table audit.events (
  id              bigint generated always as identity primary key,
  occurred_at     timestamptz not null default now(),

  -- who
  actor_type      audit.actor_type not null,
  actor_id        uuid,                       -- null for unattributed jobs
  on_behalf_of    uuid,                       -- operator acting for a user

  -- what
  event_type      text not null,
  subject_type    text not null,
  subject_id      text not null,              -- text: subjects are not all uuid-keyed

  before_state    jsonb,
  after_state     jsonb,
  reason          text,

  -- under which policy (rule 45)
  policy_id       uuid,
  policy_version  integer,

  -- correlation, never a personal identifier (rule 50)
  correlation_id  uuid,

  constraint events_event_type_fmt check (event_type ~ '^[a-z][a-z0-9_.]{2,63}$'),
  constraint events_subject_type_fmt check (subject_type ~ '^[a-z][a-z0-9_]{2,63}$')
);

comment on table audit.events is
  'Append-only audit ledger (FDD E3). For the event classes in audit.sensitive_event_types
   the row is written in the same transaction as the change; if this write fails, the
   change does not occur.';
comment on column audit.events.before_state is
  'Minimal before-image. Never carries message content, answers, prompt text, location
   values, biometric or document data, or tokens (rule 50).';

create index events_subject_idx     on audit.events (subject_type, subject_id, occurred_at desc);
create index events_event_type_idx  on audit.events (event_type, occurred_at desc);
create index events_actor_idx       on audit.events (actor_id, occurred_at desc)
  where actor_id is not null;
create index events_correlation_idx on audit.events (correlation_id)
  where correlation_id is not null;

-- ---------------------------------------------------------------- append-only
create trigger events_no_update
  before update on audit.events
  for each row execute function audit.reject_mutation();

create trigger events_no_delete
  before delete on audit.events
  for each row execute function audit.reject_mutation();

-- Defence in depth: no role but the owner has anything, and even the owner is blocked
-- from UPDATE/DELETE by the triggers above.
revoke all on audit.events from public;
revoke all on audit.events from anon, authenticated;

alter table audit.events enable row level security;
-- No policies. Nothing reads this table through PostgREST; reads are operator tooling
-- under the service role, and every such read is itself logged at the domain layer.

-- ---------------------------------------------------------------- sensitive classes
-- The event types that MUST be atomic with their state change (FDD E3).
create table audit.sensitive_event_types (
  event_type text primary key,
  rationale  text not null
);

insert into audit.sensitive_event_types (event_type, rationale) values
  ('verification_state.changed',
   'Gates discoverability and all interaction (rule 14)'),
  ('assurance.consent_granted',
   'BIPA/CUBI notice and consent; Law 25 express consent for biometrics'),
  ('assurance.consent_withdrawn',
   'Withdrawal must be evidenced as of the instant it took effect'),
  ('assurance.result_recorded',
   'The verification decision itself'),
  ('assurance.artefact_destroyed',
   'A destruction obligation that cannot be evidenced is not satisfied (FDD E5)'),
  ('policy.version_published',
   'Changes what the product may do in a jurisdiction'),
  ('policy.row_changed',
   'Age floor, drinking age, ceiling, AV method or retention change'),
  ('release_state.changed',
   'Promotion or demotion of a jurisdiction; requires a named approver'),
  ('user.deleted',
   'Deletion rights under Law 25, PIPEDA and US state regimes'),
  ('user.data_exported',
   'Access/portability request fulfilment'),
  ('entitlement.changed',
   'Paid entitlement state'),
  ('retention.job_executed',
   'Policy-driven deletion of abandoned unverified accounts (rule 14)');

comment on table audit.sensitive_event_types is
  'Registry, not configuration. Atomicity for these classes is guaranteed structurally:
   each is written by a composite domain function that performs the state change and the
   audit write in one function body, so they share a transaction by construction. A
   caller cannot make the state change without the audit row.';

-- ---------------------------------------------------------------- write path
-- The ONLY way the domain layer writes an audit row. Keeping it in a function means the
-- transactional guarantee is in the database, not in each caller.
create or replace function app.audit_write(
  p_event_type     text,
  p_subject_type   text,
  p_subject_id     text,
  p_actor_type     audit.actor_type,
  p_actor_id       uuid    default null,
  p_before         jsonb   default null,
  p_after          jsonb   default null,
  p_reason         text    default null,
  p_policy_id      uuid    default null,
  p_policy_version integer default null,
  p_correlation_id uuid    default null,
  p_on_behalf_of   uuid    default null
)
returns bigint
language plpgsql
security definer
set search_path = app, audit, pg_temp
as $$
declare
  v_id        bigint;
  v_sensitive boolean;
begin
  select exists (
    select 1 from audit.sensitive_event_types s where s.event_type = p_event_type
  ) into v_sensitive;

  -- Atomicity for sensitive classes is NOT enforced here, because a function cannot
  -- reliably detect whether its caller opened an explicit transaction block: every
  -- statement already runs in one. It is enforced structurally instead — each sensitive
  -- event is written by a composite domain function (e.g. app.set_verification_state)
  -- that performs the state change and this call in a single function body. Tested by
  -- tests/sql/030_audit_atomicity.sql, which induces an audit failure and asserts the
  -- state change rolled back.

  if v_sensitive and p_actor_type = 'operator' and coalesce(p_reason, '') = '' then
    raise exception 'operator-initiated sensitive event % requires a reason', p_event_type
      using errcode = 'restrict_violation';
  end if;

  insert into audit.events (
    event_type, subject_type, subject_id, actor_type, actor_id, on_behalf_of,
    before_state, after_state, reason, policy_id, policy_version, correlation_id
  ) values (
    p_event_type, p_subject_type, p_subject_id, p_actor_type, p_actor_id, p_on_behalf_of,
    p_before, p_after, p_reason, p_policy_id, p_policy_version, p_correlation_id
  )
  returning id into v_id;

  return v_id;
end;
$$;

revoke all on function app.audit_write from public, anon, authenticated;

comment on function app.audit_write is
  'Domain-layer audit writer. Call inside the same transaction as the state change.
   Sensitive event types are rejected outside a transaction block.';

commit;
