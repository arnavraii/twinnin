-- 0106 — R-1 (M11-G decision 4, 2026-11-24): calls can be switched OFF, server-authoritatively.
--
-- Measured first: there was no switch. With no calling provider configured, calls-start threw ProviderNotConfigured
-- (a 5xx) and the client still offered the call action. The initial closed beta runs with calls OFF.
--
-- THE SHAPE: availability is POLICY DATA — one row per feature, changed only through
-- policy.set_feature_availability (named approver, stated reason, audited in the same transaction). An unknown
-- feature is UNAVAILABLE (fail closed). The Edge layer refuses calls-start / calls-accept / calls-token with
-- 403 `calls_unavailable` (never a 5xx), and connections-list tells the client, which hides the action on the
-- server's word. Ending a call is NEVER refused, so switching calls off can never trap anyone in one.
--
-- DEV keeps calls AVAILABLE (the seed below); the beta project sets it OFF at creation, by recorded decision.
begin;

create table policy.feature_availability (
  feature      text primary key check (feature ~ '^[a-z_]+$'),
  available    boolean not null,
  approver     text not null check (btrim(approver) <> ''),
  reason       text not null check (btrim(reason) <> ''),
  changed_at   timestamptz not null default now()
);
comment on table policy.feature_availability is
  'R-1. Whether a feature is offered at all in this environment. Policy data; changed only through
   policy.set_feature_availability. An absent row means unavailable.';
alter table policy.feature_availability enable row level security;
revoke all on policy.feature_availability from public, anon, authenticated;

insert into policy.feature_availability (feature, available, approver, reason) values
  ('calls', true, 'migration 0106', 'DEV seed: calls available on DEV. The closed-beta project sets calls OFF at creation (M11-G decision 4).');

create or replace function app.feature_available(p_feature text)
returns boolean
language sql stable security definer set search_path = policy, pg_temp
as $$
  select coalesce((select f.available from policy.feature_availability f where f.feature = p_feature), false)
$$;
revoke all on function app.feature_available(text) from public, anon, authenticated;

create or replace function policy.set_feature_availability(
  p_feature text, p_available boolean, p_approver text, p_reason text
) returns void
language plpgsql security definer set search_path = policy, app, audit, pg_temp
as $$
declare v_old boolean;
begin
  if btrim(coalesce(p_approver, '')) = '' then
    raise exception 'feature_change_requires_approver' using errcode = '22023';
  end if;
  if btrim(coalesce(p_reason, '')) = '' then
    raise exception 'feature_change_requires_reason' using errcode = '22023';
  end if;
  if p_available is null then
    raise exception 'feature_availability_required' using errcode = '22023';
  end if;
  select available into v_old from policy.feature_availability where feature = p_feature for update;
  if not found then
    raise exception 'feature_unknown' using errcode = 'P0002';
  end if;
  update policy.feature_availability
     set available = p_available, approver = p_approver, reason = p_reason, changed_at = now()
   where feature = p_feature;
  perform app.audit_write('feature.availability_changed', 'feature', p_feature, 'operator', null,
                          jsonb_build_object('available', v_old),
                          jsonb_build_object('available', p_available, 'approver', p_approver), p_reason);
end $$;
revoke all on function policy.set_feature_availability(text, boolean, text, text) from public, anon, authenticated;

insert into audit.sensitive_event_types (event_type, rationale) values
  ('feature.availability_changed', 'Turns a whole feature on or off for everyone (R-1)');

insert into privacy.table_inventory (table_name, personal, subject, data_category, purpose, disposition) values
  ('policy.feature_availability', false, 'none', null, 'whether a feature is offered in this environment',
   'not_applicable');

commit;
