-- 0120 — CR-062 follow-up (product owner, 2026-11-27: "show all the users and update delete button on each").
--
-- app.users_list: EVERY account, newest first, 50 a page, with the total. Owner only (users.read). Each page viewed
-- is AUDITED with its reason, like a search (`users.listed`, offset and count — never the rows). Each row says
-- whether it is a SYNTHETIC test account, so the portal offers Delete only where the DEV test delete can act.
-- Search (app.users_search) now also returns that flag. Nothing else changes: deletion of a real account is still
-- only the M11-B path (OFF until C16).
begin;

create or replace function app.users_list(p_operator uuid, p_reason text, p_offset integer default 0)
returns jsonb
language plpgsql volatile security definer set search_path = app, pg_temp
as $fn$
declare v_reason text; v_offset integer := greatest(coalesce(p_offset, 0), 0); v jsonb; v_total bigint;
begin
  perform app.require_operator_permission(p_operator, 'users.read');
  v_reason := app.users_require_reason(p_reason);
  select count(*) into v_total from app.users;
  select coalesce(jsonb_agg(r order by (r ->> 'created_at') desc), '[]'::jsonb) into v
    from (
      select jsonb_build_object(
               'user_id', u.id, 'email', to_jsonb(a) ->> 'email', 'phone', to_jsonb(a) ->> 'phone',
               'display_name', p.display_name, 'jurisdiction_code', u.jurisdiction_code,
               'age_eligibility_state', u.age_eligibility_state, 'created_at', u.created_at,
               'deleted', u.deleted_at is not null, 'test_account', app.is_synthetic_account(u.id)) r
        from app.users u
        join auth.users a on a.id = u.id
        left join app.profiles p on p.user_id = u.id
       order by u.created_at desc, u.id
       offset v_offset limit 50) s;
  perform app.audit_write(
    p_event_type => 'users.listed', p_subject_type => 'operator', p_subject_id => p_operator::text,
    p_actor_type => 'operator', p_actor_id => p_operator,
    p_after => jsonb_build_object('offset', v_offset, 'results', jsonb_array_length(v)),
    p_reason => v_reason);
  return jsonb_build_object('users', v, 'total', v_total, 'offset', v_offset, 'page_size', 50);
end;
$fn$;
revoke all on function app.users_list(uuid, text, integer) from public, anon, authenticated;

-- Search: the same body as 0118 plus the test-account flag on each row.
create or replace function app.users_search(p_operator uuid, p_query text, p_reason text)
returns jsonb
language plpgsql volatile security definer set search_path = app, pg_temp
as $fn$
declare v_q text := btrim(coalesce(p_query, '')); v_reason text; v_kind text; v jsonb;
begin
  perform app.require_operator_permission(p_operator, 'users.read');
  v_reason := app.users_require_reason(p_reason);
  if length(v_q) < 2 or length(v_q) > 200 then
    raise exception 'query_invalid' using errcode = 'invalid_parameter_value';
  end if;
  v_kind := case when v_q ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then 'id'
                 when v_q like '%@%' then 'email'
                 when v_q ~ '^\+?[0-9 ()-]{7,}$' then 'phone'
                 else 'name' end;

  select coalesce(jsonb_agg(r order by (r ->> 'created_at') desc), '[]'::jsonb) into v
    from (
      select jsonb_build_object(
               'user_id', u.id, 'email', to_jsonb(a) ->> 'email', 'phone', to_jsonb(a) ->> 'phone',
               'display_name', p.display_name, 'jurisdiction_code', u.jurisdiction_code,
               'age_eligibility_state', u.age_eligibility_state, 'created_at', u.created_at,
               'deleted', u.deleted_at is not null, 'test_account', app.is_synthetic_account(u.id)) r
        from app.users u
        join auth.users a on a.id = u.id
        left join app.profiles p on p.user_id = u.id
       where (v_kind = 'id' and u.id = v_q::uuid)
          or (v_kind = 'email' and lower(to_jsonb(a) ->> 'email') = lower(v_q))
          or (v_kind = 'phone' and to_jsonb(a) ->> 'phone' = regexp_replace(v_q, '[^0-9]', '', 'g'))
          or (v_kind = 'name' and p.display_name ilike replace(replace(v_q, '%', ''), '_', '') || '%')
       order by u.created_at desc
       limit 50) s;

  perform app.audit_write(
    p_event_type => 'users.searched', p_subject_type => 'operator', p_subject_id => p_operator::text,
    p_actor_type => 'operator', p_actor_id => p_operator,
    p_after => jsonb_build_object('query_kind', v_kind, 'results', jsonb_array_length(v)),
    p_reason => v_reason);
  return v;
end;
$fn$;
revoke all on function app.users_search(uuid, text, text) from public, anon, authenticated;

insert into audit.sensitive_event_types (event_type, rationale) values
  ('users.listed', 'An operator viewed a page of the full account list (CR-062)')
on conflict do nothing;

commit;
