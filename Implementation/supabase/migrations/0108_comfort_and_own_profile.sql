-- 0108_comfort_and_own_profile.sql — functional completion (2026-11-25).
--
-- FOUND IN THE AUDIT: `app.users.comfort_ceiling` (0004) has a default of `icebreaker` and NO write path
-- anywhere — no function, no endpoint, no client control. Every account therefore has a comfort ceiling
-- of Icebreaker, and `reachable_ceiling = min(both comforts, both jurisdiction ceilings)` (rule 15) can
-- never exceed it. Escalation (FDD 5.9) could not work even once built.
--
-- This adds M1 AC-05 "Comfort & intensity" as a SETTING. It does not add an onboarding step: rule 19
-- forbids that without a change request. The default stays Icebreaker, which is the protective
-- reading of "comfort is a ceiling, never a starting level".
--
--   * app.set_comfort_ceiling: the person's OWN ceiling. Spicy is refused by the existing constraint
--     (users_comfort_excludes_spicy). Audited in the same transaction (rule 44) because it is a
--     consent input to every pairing the person is in. Lowering it takes effect at the next round
--     construction, which re-checks the ceiling every time (rule 78); raising it never raises a
--     session's level by itself, because escalation still needs both people.
--   * app.own_profile: the person's OWN editable fields, so AC-02 can prefill them. Never anyone else's.

begin;

insert into audit.sensitive_event_types (event_type, rationale) values
  ('consent.comfort_changed', 'A user changed their own comfort ceiling, an input to every pairing ceiling')
on conflict (event_type) do nothing;

create or replace function app.set_comfort_ceiling(p_user uuid, p_level app.intensity_level)
returns app.intensity_level
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare v_before app.intensity_level; v_after app.intensity_level;
begin
  select comfort_ceiling into v_before from app.users where id = p_user and deleted_at is null for update;
  if not found then
    raise exception 'no such user' using errcode = 'no_data_found';
  end if;
  -- users_comfort_excludes_spicy raises 23514 for spicy (FDD 5.9: explicit content is outside the MVP).
  update app.users set comfort_ceiling = p_level where id = p_user returning comfort_ceiling into v_after;
  if v_after is distinct from v_before then
    perform app.audit_write(
      p_event_type   => 'consent.comfort_changed',
      p_subject_type => 'user',
      p_subject_id   => p_user::text,
      p_actor_type   => 'user',
      p_actor_id     => p_user,
      p_before       => jsonb_build_object('comfort_ceiling', v_before),
      p_after        => jsonb_build_object('comfort_ceiling', v_after));
  end if;
  return v_after;
end;
$fn$;
revoke all on function app.set_comfort_ceiling(uuid, app.intensity_level) from public, anon, authenticated;
comment on function app.set_comfort_ceiling is
  'AC-05. The person''s OWN comfort ceiling. A ceiling, never a starting level (rule 15). Spicy refused.
   Audited. Takes effect at the next round construction; never raises a session level by itself.';

create or replace function app.own_profile(p_user uuid)
returns table (display_name text, bio text, gender_identity text, gender_self_describe text,
               comfort_ceiling app.intensity_level)
language sql
stable
security definer
set search_path = app, pg_temp
as $fn$
  select p.display_name, p.bio, p.gender_identity, p.gender_self_describe, u.comfort_ceiling
    from app.users u
    left join app.profiles p on p.user_id = u.id
   where u.id = p_user and u.deleted_at is null;
$fn$;
revoke all on function app.own_profile(uuid) from public, anon, authenticated;
comment on function app.own_profile is 'AC-02 / AC-05. The person''s OWN editable fields. Never anyone else''s.';

commit;
