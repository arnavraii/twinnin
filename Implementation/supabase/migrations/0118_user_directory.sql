-- 0118 — CR-062 (approved by the product owner 2026-11-27): the user directory in the admin portal.
--
-- Reverses M10-D's "no search" BY DECISION, for the `owner` role only. Every search and every record opened is
-- AUDITED with a required reason, in the same transaction (rule 44). Corrections are domain functions, never a raw
-- client write (rule 42). Account deletion for a real person is still ONLY privacy.request/plan/execute_account_deletion
-- and still refuses while its switch is off (C16) — nothing here changes that.
--
-- The product owner asked to see LOGIN IDENTIFIERS (email / phone) to know which account is which: shown in full to
-- the owner. Never a password (Auth does not hold one in readable form), never a token.
--
-- NEVER returned: messages, game answers, Keep Talking / escalation decisions, location cells, date plans, trusted
-- contacts, report narratives, push tokens, age-assurance artefacts, the date of birth (an age BAND only).
begin;

-- ---------------------------------------------------------------- 1. permissions: owner only
insert into policy.operator_permissions (role, permission) values
  ('owner', 'users.read'), ('owner', 'users.correct'), ('owner', 'users.delete')
on conflict do nothing;

create or replace function policy.users_permission_designation() returns trigger
language plpgsql as $$
begin
  if new.permission like 'users.%' and new.role::text <> 'owner' then
    raise exception '% may only be granted to owner (CR-062)', new.permission using errcode = 'insufficient_privilege';
  end if;
  return new;
end $$;
revoke all on function policy.users_permission_designation() from public, anon, authenticated;
create trigger operator_permissions_users before insert or update on policy.operator_permissions
  for each row execute function policy.users_permission_designation();

-- ---------------------------------------------------------------- helpers
create or replace function app.users_require_reason(p_reason text) returns text
language plpgsql immutable as $$
begin
  if coalesce(btrim(p_reason), '') = '' or length(p_reason) > 300 then
    raise exception 'reason_required' using errcode = 'invalid_parameter_value';
  end if;
  return btrim(p_reason);
end $$;
revoke all on function app.users_require_reason(text) from public, anon, authenticated;

-- The age BAND, never the date of birth.
create or replace function app.users_age_band(p_dob date) returns text
language sql stable as $$
  select case when p_dob is null then null
              when age(p_dob) < interval '25 years' then '18-24'
              when age(p_dob) < interval '35 years' then '25-34'
              when age(p_dob) < interval '45 years' then '35-44'
              when age(p_dob) < interval '55 years' then '45-54'
              else '55+' end
$$;
revoke all on function app.users_age_band(date) from public, anon, authenticated;

-- ---------------------------------------------------------------- 2. search (audited)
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
               'deleted', u.deleted_at is not null) r
        from app.users u
        join auth.users a on a.id = u.id
        left join app.profiles p on p.user_id = u.id
       where (v_kind = 'id' and u.id = v_q::uuid)
          or (v_kind = 'email' and lower(to_jsonb(a) ->> 'email') = lower(v_q))
          or (v_kind = 'phone' and to_jsonb(a) ->> 'phone' = regexp_replace(v_q, '[^0-9]', '', 'g'))
          or (v_kind = 'name' and p.display_name ilike replace(replace(v_q, '%', ''), '_', '') || '%')
       order by u.created_at desc
       limit 50) s;

  -- The QUERY is not stored (it is itself personal data); its kind and the result count are.
  perform app.audit_write(
    p_event_type => 'users.searched', p_subject_type => 'operator', p_subject_id => p_operator::text,
    p_actor_type => 'operator', p_actor_id => p_operator,
    p_after => jsonb_build_object('query_kind', v_kind, 'results', jsonb_array_length(v)),
    p_reason => v_reason);
  return v;
end;
$fn$;
revoke all on function app.users_search(uuid, text, text) from public, anon, authenticated;

-- ---------------------------------------------------------------- 3. the record (audited)
create or replace function app.user_record(p_operator uuid, p_user uuid, p_reason text)
returns jsonb
language plpgsql volatile security definer set search_path = app, pg_temp
as $fn$
declare u app.users; a jsonb; p app.profiles; v_reason text; v jsonb;
begin
  perform app.require_operator_permission(p_operator, 'users.read');
  v_reason := app.users_require_reason(p_reason);
  select * into u from app.users where id = p_user;
  if u.id is null then raise exception 'unknown user' using errcode = 'no_data_found'; end if;
  select to_jsonb(x) into a from auth.users x where x.id = p_user;
  select * into p from app.profiles where user_id = p_user;

  v := jsonb_build_object(
    'user_id', u.id,
    'login', jsonb_build_object('email', a ->> 'email', 'phone', a ->> 'phone',
                                'last_sign_in_at', a ->> 'last_sign_in_at',
                                'method', case when coalesce(a ->> 'phone', '') <> '' then 'phone'
                                               when a ->> 'email' is not null then 'email' end),
    'account', jsonb_build_object('created_at', u.created_at, 'last_active_at', u.last_active_at,
                                  'jurisdiction_code', u.jurisdiction_code, 'locale', u.locale,
                                  'timezone', u.timezone, 'deleted_at', u.deleted_at,
                                  'account_verified', u.account_verified_at is not null,
                                  'age_eligibility_state', u.age_eligibility_state,
                                  'age_band', app.users_age_band(u.declared_birth_date),
                                  'comfort_ceiling', u.comfort_ceiling),
    'profile', case when p.user_id is null then null else jsonb_build_object(
                 'display_name', p.display_name, 'bio', p.bio, 'gender_identity', p.gender_identity,
                 'updated_at', p.updated_at,
                 'interests', coalesce((select jsonb_agg(tag_code order by tag_code)
                                          from app.profile_interests where user_id = u.id), '[]'::jsonb)) end,
    'photos', coalesce((select jsonb_agg(jsonb_build_object('photo_id', m.id, 'position', m.position,
                                                            'state', m.state, 'uploaded_at', m.uploaded_at)
                                         order by m.position)
                          from app.profile_media m where m.user_id = u.id and m.state <> 'removed'), '[]'::jsonb),
    'restrictions', coalesce((select jsonb_agg(jsonb_build_object('restriction_id', r.id, 'kind', r.kind,
                                                                  'category', r.category,
                                                                  'effective_from', r.effective_from,
                                                                  'expires_at', r.expires_at, 'lifted_at', r.lifted_at)
                                               order by r.effective_from desc)
                                from app.account_restrictions r where r.user_id = u.id), '[]'::jsonb),
    'counts', jsonb_build_object(
                'reports_made', (select count(*) from app.user_reports where reporter_id = u.id),
                'reports_received', (select count(*) from app.user_reports where subject_id = u.id),
                'matches', (select count(*) from app.matches where u.id in (user_lo, user_hi)),
                'connections', (select count(*) from app.connections where u.id in (user_a, user_b))),
    'support_cases', coalesce((select jsonb_agg(jsonb_build_object('case_id', c.id, 'category', c.category,
                                                                   'status', c.status, 'created_at', c.created_at)
                                                order by c.created_at desc)
                                 from app.support_cases c where c.user_id = u.id), '[]'::jsonb),
    'test_account', app.is_synthetic_account(u.id));

  perform app.audit_write(
    p_event_type => 'users.viewed', p_subject_type => 'user', p_subject_id => u.id::text,
    p_actor_type => 'operator', p_actor_id => p_operator, p_reason => v_reason);
  return v;
end;
$fn$;

-- ---------------------------------------------------------------- 4. corrections (audited, same transaction)
create or replace function app.user_correct(p_operator uuid, p_user uuid, p_field text, p_value text, p_reason text)
returns void
language plpgsql volatile security definer set search_path = app, pg_temp
as $fn$
declare v_reason text; v_before text; v_value text := nullif(btrim(coalesce(p_value, '')), '');
begin
  perform app.require_operator_permission(p_operator, 'users.correct');
  v_reason := app.users_require_reason(p_reason);
  if not exists (select 1 from app.users where id = p_user) then
    raise exception 'unknown user' using errcode = 'no_data_found';
  end if;
  case p_field
    when 'display_name' then
      if v_value is null or length(v_value) > 40 then
        raise exception 'value_invalid' using errcode = 'invalid_parameter_value';
      end if;
      select display_name into v_before from app.profiles where user_id = p_user;
      update app.profiles set display_name = v_value, updated_at = now() where user_id = p_user;
    when 'bio' then
      -- Moderation: an operator may only CLEAR or shorten a bio, never write new words for a person.
      select bio into v_before from app.profiles where user_id = p_user;
      if v_value is not null and (v_before is null or position(v_value in v_before) = 0) then
        raise exception 'bio_may_only_be_cleared_or_trimmed' using errcode = 'invalid_parameter_value';
      end if;
      update app.profiles set bio = v_value, updated_at = now() where user_id = p_user;
    when 'locale' then
      if v_value not in ('en-CA', 'en-US', 'fr-CA') then
        raise exception 'value_invalid' using errcode = 'invalid_parameter_value';
      end if;
      select locale into v_before from app.users where id = p_user;
      update app.users set locale = v_value where id = p_user;
    else
      raise exception 'field_not_correctable' using errcode = 'invalid_parameter_value';
  end case;
  if not found then raise exception 'no_profile' using errcode = 'no_data_found'; end if;

  -- The new value is not copied into the ledger for name/bio (profile content); the field and the fact are.
  perform app.audit_write(
    p_event_type => 'users.corrected', p_subject_type => 'user', p_subject_id => p_user::text,
    p_actor_type => 'operator', p_actor_id => p_operator,
    p_after => jsonb_build_object('field', p_field) ||
               case when p_field = 'locale' then jsonb_build_object('from', v_before, 'to', v_value)
                    else jsonb_build_object('cleared', v_value is null) end,
    p_reason => v_reason);
end;
$fn$;
revoke all on function app.user_correct(uuid, uuid, text, text, text) from public, anon, authenticated;

-- A photo is TAKEN DOWN by marking it `rejected` (never deleted here): the object is removed by the audited
-- storage cleanup, as for any rejection.
create or replace function app.user_reject_photo(p_operator uuid, p_photo uuid, p_reason text)
returns void
language plpgsql volatile security definer set search_path = app, pg_temp
as $fn$
declare o app.operators; v_reason text; v_user uuid;
begin
  o := app.require_operator_permission(p_operator, 'users.correct');
  v_reason := app.users_require_reason(p_reason);
  select user_id into v_user from app.profile_media where id = p_photo and state not in ('removed', 'rejected');
  if v_user is null then raise exception 'unknown photo' using errcode = 'no_data_found'; end if;
  -- A TAKEDOWN: app.review_media decides only `pending_review` media, so an approved or pending photo is set to
  -- `rejected` here with the operator and reason, exactly the fields a review records.
  update app.profile_media
     set state = 'rejected', reviewed_at = now(), reviewed_by = 'operator:' || o.id::text, review_reason = v_reason
   where id = p_photo and state not in ('removed', 'rejected');
  perform app.audit_write(
    p_event_type => 'users.photo_rejected', p_subject_type => 'user', p_subject_id => v_user::text,
    p_actor_type => 'operator', p_actor_id => p_operator,
    p_after => jsonb_build_object('photo_id', p_photo), p_reason => v_reason);
end;
$fn$;
revoke all on function app.user_reject_photo(uuid, uuid, text) from public, anon, authenticated;

-- Removing age eligibility routes the account to `additional_required` (rule 67: there is NO path to `eligible`).
create or replace function app.user_require_age_check(p_operator uuid, p_user uuid, p_reason text)
returns app.age_eligibility_state
language plpgsql volatile security definer set search_path = app, pg_temp
as $fn$
declare v_reason text;
begin
  perform app.require_operator_permission(p_operator, 'users.correct');
  v_reason := app.users_require_reason(p_reason);
  return app.set_age_eligibility_state(p_user, 'additional_required', 'operator', p_operator,
                                       null, null, v_reason, null);
end;
$fn$;
revoke all on function app.user_require_age_check(uuid, uuid, text) from public, anon, authenticated;

-- ---------------------------------------------------------------- 5. delete
-- A SYNTHETIC account is one whose every login identifier is reserved for fiction: an email on the `.invalid` TLD
-- (RFC 2606) or a phone in the NANP 555-0100..0199 range. A real person's account is never synthetic.
create or replace function app.is_synthetic_account(p_user uuid) returns boolean
language sql stable security definer set search_path = app, pg_temp as $$
  select coalesce((select (j ->> 'email' is null or j ->> 'email' ~* '\.invalid$')
                      and (coalesce(j ->> 'phone', '') = '' or j ->> 'phone' ~ '^1?55555501[0-9]{2}$')
                      and (j ->> 'email' is not null or coalesce(j ->> 'phone', '') <> '')
                     from (select to_jsonb(a) j from auth.users a where a.id = p_user) s), false)
$$;
revoke all on function app.is_synthetic_account(uuid) from public, anon, authenticated;

-- DEV ONLY (the endpoint refuses to call this outside the DEV project). A real account can never pass the synthetic
-- test, so even a mis-deployed call cannot remove a real person: that is ONLY privacy.execute_account_deletion.
create or replace function app.delete_test_account(p_operator uuid, p_user uuid, p_reason text)
returns void
language plpgsql volatile security definer set search_path = app, pg_temp
as $fn$
declare v_reason text;
begin
  perform app.require_operator_permission(p_operator, 'users.delete');
  v_reason := app.users_require_reason(p_reason);
  if not exists (select 1 from auth.users where id = p_user) then
    raise exception 'unknown user' using errcode = 'no_data_found';
  end if;
  if not app.is_synthetic_account(p_user) then
    raise exception 'not_a_test_account' using errcode = 'insufficient_privilege';
  end if;
  perform app.audit_write(
    p_event_type => 'users.test_account_deleted', p_subject_type => 'user', p_subject_id => p_user::text,
    p_actor_type => 'operator', p_actor_id => p_operator, p_reason => v_reason);
  delete from auth.users where id = p_user;
end;
$fn$;
revoke all on function app.delete_test_account(uuid, uuid, text) from public, anon, authenticated;

revoke all on function app.user_record(uuid, uuid, text) from public, anon, authenticated;

insert into audit.sensitive_event_types (event_type, rationale) values
  ('users.searched',             'An operator looked people up (CR-062)'),
  ('users.viewed',               'An operator opened a person''s record (CR-062)'),
  ('users.corrected',            'An operator changed a person''s profile or account field (CR-062)'),
  ('users.photo_rejected',       'An operator removed a person''s photo (CR-062)'),
  ('users.test_account_deleted', 'A synthetic DEV account was deleted (CR-062)')
on conflict do nothing;

commit;
