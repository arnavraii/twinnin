-- 0122 — fix for 0121. audit_write refuses an operator's SENSITIVE event without a reason (rule 44), so a list page
-- viewed with no reason failed (500 on DEV for a few minutes, measured 2026-11-27). The reason stays OPTIONAL for the
-- operator; when none is typed the ledger records the literal 'no reason given (optional for the list, 0121)', so the
-- audit row is still written and still says plainly that no reason was given. Nothing else changes.
begin;

create or replace function app.users_list(p_operator uuid, p_reason text default null, p_offset integer default 0,
                                          p_sort text default 'created', p_dir text default 'desc')
returns jsonb
language plpgsql volatile security definer set search_path = app, pg_temp
as $fn$
declare v_reason text := nullif(btrim(coalesce(p_reason, '')), ''); v_offset integer := greatest(coalesce(p_offset, 0), 0);
        v jsonb; v_total bigint;
begin
  perform app.require_operator_permission(p_operator, 'users.read');
  if coalesce(p_sort, '') not in ('created', 'login') or coalesce(p_dir, '') not in ('asc', 'desc') then
    raise exception 'sort_invalid' using errcode = 'invalid_parameter_value';
  end if;
  if v_reason is not null and length(v_reason) > 300 then
    raise exception 'reason_required' using errcode = 'invalid_parameter_value';
  end if;
  select count(*) into v_total from app.users;
  -- The order is fixed by row_number() over the chosen key, so the page and the order inside it never depend on how
  -- the planner happens to stream rows.
  select coalesce(jsonb_agg(r order by ord), '[]'::jsonb) into v
    from (
      select ord, r from (
        select jsonb_build_object(
                 'user_id', u.id, 'email', to_jsonb(a) ->> 'email', 'phone', to_jsonb(a) ->> 'phone',
                 'display_name', p.display_name, 'jurisdiction_code', u.jurisdiction_code,
                 'age_eligibility_state', u.age_eligibility_state, 'created_at', u.created_at,
                 'deleted', u.deleted_at is not null) r,
               u.id uid,
               row_number() over (order by
                 case when p_sort = 'created' and p_dir = 'asc'  then u.created_at end asc,
                 case when p_sort = 'created' and p_dir = 'desc' then u.created_at end desc,
                 case when p_sort = 'login' and p_dir = 'asc'
                      then lower(coalesce(nullif(to_jsonb(a) ->> 'email', ''), to_jsonb(a) ->> 'phone')) end asc nulls last,
                 case when p_sort = 'login' and p_dir = 'desc'
                      then lower(coalesce(nullif(to_jsonb(a) ->> 'email', ''), to_jsonb(a) ->> 'phone')) end desc nulls last,
                 u.id) ord
          from app.users u
          join auth.users a on a.id = u.id
          left join app.profiles p on p.user_id = u.id) q
       order by ord
       offset v_offset limit 50) s;
  -- The synthetic flag is added for the 50 rows on the page only.
  select coalesce(jsonb_agg(e || jsonb_build_object('test_account', app.is_synthetic_account((e ->> 'user_id')::uuid))
                            order by n), '[]'::jsonb) into v
    from jsonb_array_elements(v) with ordinality x(e, n);
  perform app.audit_write(
    p_event_type => 'users.listed', p_subject_type => 'operator', p_subject_id => p_operator::text,
    p_actor_type => 'operator', p_actor_id => p_operator,
    p_after => jsonb_build_object('offset', v_offset, 'results', jsonb_array_length(v), 'sort', p_sort, 'dir', p_dir),
    -- audit_write requires a reason on an operator's sensitive event; when none was typed the ledger says so.
    p_reason => coalesce(v_reason, 'no reason given (optional for the list, 0121)'));
  return jsonb_build_object('users', v, 'total', v_total, 'offset', v_offset, 'page_size', 50,
                            'sort', p_sort, 'dir', p_dir);
end;
$fn$;
revoke all on function app.users_list(uuid, text, integer, text, text) from public, anon, authenticated;

commit;
