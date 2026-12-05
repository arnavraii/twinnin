-- 0089 — M11-B E3: the three ATTRIBUTION foreign keys that refused an account deletion (2026-11-19).
--
-- MEASURED ON DEV (rolled back): deleting any app.users row that ever created, cancelled or proposed
-- in a date plan failed on `date_plans_created_by_fkey` — the three keys below were NO ACTION, so the
-- database refused rather than deciding anything.
--
-- THE NARROW FIX (approved scope): each becomes ON DELETE SET NULL, and the two NOT NULL columns become
-- nullable. A deleted person's ATTRIBUTION is cleared; the shared plan itself is not touched by this
-- change. Nothing reads these columns for authorization: `proposed_by = p_actor` only produces the
-- caller's "proposed by me" flag, which reads false for a cleared attribution.
--
-- WHAT THIS DOES NOT DO, ON PURPOSE: it introduces no new cascade into shared conversations, audit
-- records or safety evidence; it deletes nothing; and it does not make account deletion possible —
-- `app.age_eligibility_evidence` is append-only and still refuses (an erasure-vs-evidence question for
-- counsel), and no deletion lifecycle exists. Existing cascades into shared and safety data are recorded
-- in the inventory (0090) and left for an approved policy.
begin;

alter table app.date_plans alter column created_by drop not null;
alter table app.date_plans
  drop constraint date_plans_created_by_fkey,
  add constraint date_plans_created_by_fkey
    foreign key (created_by) references app.users(id) on delete set null;

alter table app.date_plans
  drop constraint date_plans_cancelled_by_fkey,
  add constraint date_plans_cancelled_by_fkey
    foreign key (cancelled_by) references app.users(id) on delete set null;

alter table app.date_plan_options alter column proposed_by drop not null;
alter table app.date_plan_options
  drop constraint date_plan_options_proposed_by_fkey,
  add constraint date_plan_options_proposed_by_fkey
    foreign key (proposed_by) references app.users(id) on delete set null;

comment on column app.date_plans.created_by is
  'Who opened the plan. NULL only after that person''s account was deleted (0089): attribution cleared, plan kept.';
comment on column app.date_plan_options.proposed_by is
  'Who proposed the option. NULL only after that person''s account was deleted (0089).';

commit;
