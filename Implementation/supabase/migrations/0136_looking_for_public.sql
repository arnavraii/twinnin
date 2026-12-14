-- 0136 — CR-079 amendment 2 (owner, 2026-12-10): "Looking for" is a PROFILE ESSENTIAL and is ALWAYS PUBLIC once
-- supplied.
--
-- The owner's field-classification brief: "Looking for — required to provide for a completed profile: YES. Required
-- public once supplied: YES … No visibility toggle is needed." It stays PROMPTED, NEVER BLOCKING (0135, policy v3 —
-- unchanged here): a profile without it remains in Discover and is never given a default value.
--
-- The rule is the SERVER's, not the client's (rule 6): whatever a caller sends, `intent_public` is exactly "a value is
-- set". A value that is not set is never public (nothing is served). `app.public_profile_details` already serves
-- `intent` only when `intent_public`, so it needs no change.
--
-- Existing rows: on DEV, 272 rows held a value with `intent_public = false` — ALL on synthetic accounts (measured
-- 2026-12-10 with `app.is_synthetic_account`); no real person's hidden choice is published by this migration. No other
-- environment exists (rule 3).
begin;

create or replace function app.profile_details_intent_public() returns trigger
language plpgsql security definer set search_path = app, pg_temp
as $$
begin
  new.intent_public := new.intent is not null;
  return new;
end;
$$;
revoke all on function app.profile_details_intent_public() from public, anon, authenticated;

create trigger profile_details_intent_public before insert or update on app.profile_details
  for each row execute function app.profile_details_intent_public();

-- Brings every existing row in line (the trigger sets the flag; the WHERE limits the write to rows that differ).
update app.profile_details set intent_public = (intent is not null)
 where intent_public is distinct from (intent is not null);

commit;
