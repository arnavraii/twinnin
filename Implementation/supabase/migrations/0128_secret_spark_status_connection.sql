-- 0128_secret_spark_status_connection.sql — the owner can ALWAYS withdraw a share (README §5.1).
--
-- 0127's `secret_spark_status` named each share's connection through `chat_unlocked`, which answers null once a chat
-- is closed or a party is restricted — so a share that still existed could not be withdrawn from the app (withdrawal
-- needs the connection id). The status now names the PAIR's connection whatever its state. Nothing about who can SEE
-- the image changes: every view is still decided by `secret_spark_access`.

begin;

create or replace function app.secret_spark_status(p_user_id uuid)
returns jsonb
language sql stable security definer set search_path = app, pg_temp
as $$
  with cur as (
    select s.* from app.secret_sparks s
     where s.user_id = p_user_id and s.uploaded_at is not null and s.retired_at is null
     order by s.created_at desc limit 1)
  select jsonb_build_object(
    'spark_id', (select id from cur),
    'state', (select state::text from cur),
    'grants', coalesce((
      select jsonb_agg(jsonb_build_object(
               'connection_id', (select c.id from app.connections c
                                  where c.user_a = least(p_user_id, g.grantee_id)
                                    and c.user_b = greatest(p_user_id, g.grantee_id)),
               'display_name', p.display_name,
               'granted_at', g.granted_at) order by g.granted_at)
        from app.secret_spark_grants g
        join cur on cur.id = g.spark_id
        left join app.profiles p on p.user_id = g.grantee_id
       where g.revoked_at is null), '[]'::jsonb));
$$;
revoke all on function app.secret_spark_status(uuid) from public, anon, authenticated;

commit;
