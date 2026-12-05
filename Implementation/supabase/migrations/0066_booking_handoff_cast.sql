-- 0066_booking_handoff_cast.sql
-- M9-B. Corrects `app.start_booking_handoff`: the CASE arms needed an explicit enum cast.
--
-- 0064's upsert wrote `then 'confirmed' else 'handoff_started'`, which PostgreSQL types as
-- `text` and then refuses against an `app.booking_state` column. It applied cleanly — the
-- function body is not type-checked until it runs — and failed the first time the suite
-- called it.
--
-- CORRECTED FORWARD rather than by editing 0064 (rule 53). 0064 is already applied to the
-- DEV database; editing it would leave the file describing something the database never
-- ran, which is how a migration history stops being evidence of anything.

begin;

create or replace function app.start_booking_handoff(
  p_actor     uuid,
  p_plan_id   uuid,
  p_option_id uuid
)
returns table (state app.booking_state, booking_id uuid)
language plpgsql
volatile
security definer
set search_path = app, pg_temp
as $fn$
declare
  v_plan app.date_plans;
  v_opt  app.date_plan_options;
  v_elig record;
  v_id   uuid;
begin
  select * into v_plan from app.date_plans where id = p_plan_id for update;
  if v_plan.id is null then
    raise exception 'unknown date plan' using errcode = 'no_data_found';
  end if;

  select * into v_elig from app.date_plan_eligibility(p_actor, v_plan.conversation_id);
  if not v_elig.permitted then
    raise exception 'refused: %', v_elig.reason using errcode = 'insufficient_privilege';
  end if;

  select * into v_opt from app.date_plan_options
   where id = p_option_id and plan_id = p_plan_id;
  if v_opt.id is null then
    raise exception 'unknown option' using errcode = 'no_data_found';
  end if;

  -- A HANDOFF IS NOT A BOOKING. This is the only state a client can cause, and there is no
  -- parameter here that names a state: the caller is telling us they are leaving, not that
  -- they succeeded.
  insert into app.date_bookings (plan_id, option_id, state, started_at, provider)
  values (p_plan_id, p_option_id, 'handoff_started', now(), 'deep_link')
  on conflict (plan_id) do update
     set state = case
                   -- A CONFIRMED BOOKING IS NOT UNDONE BY SOMEBODY TAPPING AGAIN.
                   when app.date_bookings.state = 'confirmed'
                     then 'confirmed'::app.booking_state
                   else 'handoff_started'::app.booking_state
                 end,
         option_id = excluded.option_id,
         started_at = coalesce(app.date_bookings.started_at, now()),
         updated_at = now()
  returning id into v_id;

  return query select b.state, b.id from app.date_bookings b where b.id = v_id;
end;
$fn$;

revoke all on function app.start_booking_handoff(uuid, uuid, uuid)
  from public, anon, authenticated;

commit;
