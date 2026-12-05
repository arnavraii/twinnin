-- 0034_profile_media.sql
--
-- Profile photos. Post-M7 prerequisite remediation, step 1 items 4-7: the media
-- itself, the storage architecture, private delivery, and the minimum moderation
-- a profile photo requires before another person can be shown it.
--
-- WHY THIS IS NOT JUST A URL COLUMN ON `profiles`.
--
--   * A photo has a LIFECYCLE a profile row does not: uploaded, reviewed, shown,
--     replaced, removed. Each state change is a thing somebody may later have to
--     answer for.
--   * It is PERSONAL DATA OF A PARTICULAR KIND. A dating profile photo identifies
--     a real person to strangers, so who may read it, for how long, and through
--     what URL are all load-bearing, and `policy.retention` has to be able to name
--     it as a category of its own.
--   * It is the first thing in this product that a user uploads and ANOTHER USER
--     SEES. Everything before it was answers and preferences, which are only ever
--     shown back as derived state.
--
-- WHAT IS DELIBERATELY ABSENT.
--
--   * **No Photo Verified.** It is outside MVP and stays outside (rule 64, CR-027
--     decision C): no column, no table, no workflow. Its absence is reported as an
--     unimplemented capability, never as `false`.
--   * **No face detection, no automated classification, no biometric anything.**
--     Deriving a face template from a profile photo would be biometric processing,
--     which requires the legal review that has not happened (rule 12, rule 65).
--     This migration stores a file reference and a human review state. Nothing
--     here looks at the picture.
--   * **No bytes in this database.** The object lives in Storage; this table holds
--     the key, so destruction means deleting an object AND a row, and a restore of
--     this database cannot resurrect an image on its own.
--
-- THE MODERATION MINIMUM, which is the part that cannot be deferred: media is
-- `pending_review` when it arrives and is **not servable to anyone else** until a
-- human approves it. The product owner's instruction is explicit that basic safety
-- controls do not wait for operations tooling, and "a stranger's photo appears
-- before anyone has looked at it" is the failure that cannot be taken back.

begin;

-- `profile_media` is its own retention category: a photo's lifecycle is not a
-- profile row's, and C16 has to be able to set a period for one without the other.
alter table policy.retention drop constraint retention_category_known;
alter table policy.retention add constraint retention_category_known check (
  data_category in (
    'abandoned_unverified_account',
    'assurance_result',
    'assurance_artefact',
    'audit_event',
    'profile',
    'profile_media',
    'messages',
    'game_answers',
    'location_cell',
    'safety_case',
    'operational_logs'
  )
);

create type app.media_state as enum (
  -- Uploaded, and seen by nobody but its owner.
  'pending_review',
  -- A human looked at it. Only this state is servable to another user.
  'approved',
  -- A human looked at it and said no. The reason is recorded; the object is
  -- scheduled for deletion by the retention job, not kept as evidence of taste.
  'rejected',
  -- The owner removed it. Distinct from `rejected` because who decided matters.
  'removed'
);

create table app.profile_media (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null references app.users(id) on delete cascade,

  -- The object key in the PRIVATE bucket. Never a public URL: a URL that works
  -- without a signature is a photo of a real person on the open internet
  -- (rule 47 — personal media is signed and non-cached).
  storage_path  text not null unique,

  content_type  text not null,
  byte_size     integer not null,

  -- The owner's chosen order. First one is the card photo.
  position      smallint not null,

  state         app.media_state not null default 'pending_review',

  -- Set when the upload is confirmed. A row whose upload never completed has
  -- this null and is never served or counted.
  uploaded_at   timestamptz,

  reviewed_at   timestamptz,
  reviewed_by   text,
  -- A short, non-free-text reason. Never the reviewer's prose about a person.
  review_reason text,

  created_at    timestamptz not null default now(),

  constraint profile_media_position_range check (position between 0 and 5),
  constraint profile_media_size check (byte_size > 0 and byte_size <= 8388608),
  constraint profile_media_type check (
    content_type in ('image/jpeg', 'image/png', 'image/webp')
  ),
  -- A decision is recorded when one was made, and not before. `removed` is
  -- deliberately unconstrained: an owner may remove a photo BEFORE a reviewer
  -- reaches it or long after it was approved, and both are ordinary. The first
  -- version of this check said removal implied no review, which made it
  -- impossible to take down one's own approved photo.
  constraint profile_media_reviewed_pairing check (
    (state = 'pending_review' and reviewed_at is null)
    or (state in ('approved', 'rejected') and reviewed_at is not null)
    or state = 'removed'
  ),
  constraint profile_media_reason_only_on_reject check (
    review_reason is null or state = 'rejected'
  )
);

comment on table app.profile_media is
  'Profile photos. PERSONAL DATA, retention category `profile_media` (M0 C16). The
   bytes live in the private Storage bucket of the same name; this table holds the
   key, the owner, the order and the review state. Purpose: letting a matched or
   discoverable user see who they are talking to — and nothing else. It is never an
   input to matching, never scored, and never analysed: deriving anything from the
   image itself would be biometric processing, which requires a legal review that
   has not happened (rules 12 and 65).';

comment on column app.profile_media.state is
  'THE MODERATION GATE. Media is `pending_review` on arrival and only `approved`
   media is servable to another user. A human decides; nothing automated approves
   anything here.';

comment on column app.profile_media.storage_path is
  'The object key in the PRIVATE bucket. Access is by short-lived signed URL only
   (rule 47). A path is not a capability: possessing it grants nothing.';

-- At most six, and one of each position. The index enforces the ordering claim
-- rather than trusting every writer to check it.
create unique index profile_media_user_position
  on app.profile_media (user_id, position)
  where state <> 'removed' and state <> 'rejected';

create index profile_media_user_state on app.profile_media (user_id, state);

alter table app.profile_media enable row level security;

-- DEFENCE IN DEPTH, NEVER THE ONLY CONTROL (rule 42). The domain functions below
-- are the writers; these policies exist so that a direct read, if one is ever
-- granted, still cannot reach another person's unreviewed photo.
revoke all on app.profile_media from anon, authenticated;

create policy profile_media_owner_reads on app.profile_media
  for select using (user_id = app.current_user_id());

commit;
