-- 0023_identity_primitive_hardening.sql
-- CR-033, approved with modification 2026-11-01: SECURITY HARDENING ONLY.
--
-- This migration pins `search_path` on app.current_user_id() and documents its
-- fail-closed contract. It changes NOTHING about how identity is resolved.
--
-- What was REJECTED and is deliberately NOT here:
--   * the proposed rewrite reading `request.jwt.claims`. Measured on postgres:15, that
--     body RAISES rather than denying for a service-role token with no `sub`, a malformed
--     `sub`, an unparseable claims value and an empty one, because it dropped the
--     `nullif(…, '')` guard and cast the claims GUC unguarded.
--   * any migration of the ~30 RLS call sites. Changing the shared primitive globally is
--     disproportionate to the immediate requirement.
--   * `app.request_user_id()`. Its architectural direction is approved, but it is
--     introduced only when a milestone actually requires the request-identity path, and
--     then independently specified and tested. It is not created here merely to close a CR.
--
-- The body below is BYTE-FOR-BYTE the body from 0001_foundation.sql. The only additions
-- are `set search_path` and the comment. Semantic identity resolution is untouched, and
-- `tests/sql/150_identity_context.sql` pins the observable behaviour of all twelve caller
-- contexts so that a later semantic change cannot pass as hardening.

begin;

-- Pinning search_path on a SECURITY INVOKER function is defence in depth, not a fix for a
-- live hole: exploiting an unpinned path needs CREATE on a schema that resolves earlier,
-- and neither `anon` nor `authenticated` holds CREATE anywhere (PG15 also revokes CREATE
-- on `public` from PUBLIC by default). It is pinned because every other security-relevant
-- function in this schema pins one, and an identity primitive is the last place to leave
-- an inconsistency.
--
-- `pg_catalog, pg_temp` is sufficient and minimal: the body references only
-- `current_setting`, `nullif` and the uuid input function, all in pg_catalog. pg_temp is
-- listed last so a temporary object can never shadow a catalog one.
create or replace function app.current_user_id()
returns uuid
language sql
stable
set search_path = pg_catalog, pg_temp
as $$
  select nullif(
    current_setting('request.jwt.claim.sub', true),
    ''
  )::uuid
$$;

comment on function app.current_user_id is
  'For RLS predicates. RLS is defence in depth and never the sole control over an
   authoritative mutation (rule 42).

   IDENTITY SOURCE: the LEGACY flattened GUC `request.jwt.claim.sub` ONLY. The JSON
   `request.jwt.claims` object is NOT read. PostgREST emits the flattened form only while
   `db-use-legacy-gucs` is true, which is today''s default and is deprecated upstream. If
   that ever stops, this function returns null for every request and every own-row policy
   DENIES, silently. That is a loss of availability, not of confidentiality, and it is
   recorded as CR-033 rather than patched here.

   FAIL-CLOSED CONTRACT, as tested in tests/sql/150_identity_context.sql:
     * GUC absent          -> null -> every own-row policy denies (null = x is not true)
     * GUC empty string    -> null -> denies
     * GUC malformed uuid  -> RAISES 22P02 -> the statement fails and discloses nothing
     * conflicting sources -> the legacy GUC wins, because it is the only source read
   Absent, malformed or untrusted identity NEVER resolves to a user, and never to a
   default, a fallback or a previous value.

   TRUST BOUNDARY: identity is session state. A caller that can execute arbitrary SQL can
   manufacture it with set_config and become any user; this function does not and cannot
   defend against that. The boundary is that NO CLIENT HAS A SQL CHANNEL (rule 73) and
   that no authoritative mutation relies on RLS as its only control (rule 42). Identity is
   never taken from a request payload (rule 56).';

commit;
