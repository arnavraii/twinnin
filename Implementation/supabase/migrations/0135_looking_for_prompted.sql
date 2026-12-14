-- 0135 — CR-079 amendment (owner, 2026-12-10): "Looking for" is PROMPTED, NOT BLOCKING.
--
-- The owner's Profile Details brief: "Looking for remains prompted, not blocking … Do not remove existing profiles from
-- Discover because it is missing." This supersedes the 2026-12-09 decision ("Required for Discover", 0134).
--
-- Append-only policy data (CR-075 / 0134): a NEW version with `require_intent = false`. Versions 1 and 2 are untouched,
-- so the record of what was decided, and when, survives. `app.profile_completeness` reads the current version, so every
-- Discover and Game Now path stops requiring it in this one statement. The editor still PROMPTS for it.
begin;

insert into policy.profile_requirements (version, min_public_photos, min_answers, require_intent, approver, reason)
select 3, r.min_public_photos, r.min_answers, false, 'product owner',
       'CR-079 amendment, 2026-12-10: "Looking for" is prompted, not blocking; never removes a profile from Discover.'
  from policy.profile_requirements r where r.version = 2;

commit;
