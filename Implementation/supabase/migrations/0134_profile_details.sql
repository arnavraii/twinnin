-- 0134 — CR-079 (owner, 2026-12-09): ABOUT YOU — structured profile details.
--
-- The owner's brief adds Basics, Relationship, Family, Lifestyle and Background to Edit Your Story, and a public
-- "At a glance" summary to the Discover story. Owner decisions on the CR-079 draft (2026-12-09):
--   * gender identity keeps M0 10.1's options (genderqueer and bigender are added to the server's set; nothing
--     already stored changes), and M0 10.4's limit — ONE change per 90 days, audited — is enforced here, by trigger;
--   * orientation, religion, ethnicity and relationship style are built now (owner: "build fully now"). They are
--     SENSITIVE personal information (Law 25 express consent; US state opt-in, M0 C7). They are PRIVATE BY DEFAULT and
--     reach another person ONLY through `app.public_profile_details`, ONLY when the owner turned their own flag on.
--     The privacy assessment and consent design are recorded as OPEN in CR-079 — never reported as done;
--   * "Looking for" (M0 10.5 `intent`) is REQUIRED FOR DISCOVER — as versioned policy data on
--     `policy.profile_requirements`, read by the ONE definition `app.profile_completeness` (CR-075). It is still
--     never a hard eligibility FILTER between two people (M0 10.5);
--   * M0 10.2's trans-status display attribute is added: `not_specified` by default, never an eligibility input,
--     never a filter, never served when not shown.
--
-- REUSED, never duplicated (CR-079 §26): gender identity, its self-description and the hidden matching category stay
-- on `app.profiles`; "Interested in" stays `app.profile_preferences.seeking_genders`; age stays derived from the
-- declared date of birth, which never leaves the server.
--
-- Every value is NULLABLE and no default personal value is fabricated: an absent value is an absent fact. A `*_public`
-- flag is false until the person turns it on. Forward-only; nothing is dropped.
begin;

-- ================================================================ 1. the details
create table app.profile_details (
  user_id               uuid primary key references app.users(id) on delete cascade,

  -- BASICS
  gender_public         boolean not null default false,  -- gender identity itself lives on app.profiles
  trans_visibility      text not null default 'not_specified'
                        check (trans_visibility in ('not_specified', 'shown')),           -- M0 10.2
  pronouns              text check (pronouns in ('he_him', 'she_her', 'they_them', 'he_they', 'she_they',
                                                 'self_describe', 'prefer_not_to_show')),
  pronouns_self         text check (pronouns_self is null or char_length(pronouns_self) between 1 and 30),
  pronouns_public       boolean not null default false,
  orientation           text check (orientation in ('straight', 'gay', 'lesbian', 'bisexual', 'pansexual',
                                                    'asexual', 'queer', 'self_describe', 'prefer_not_to_say')),
  orientation_self      text check (orientation_self is null or char_length(orientation_self) between 1 and 30),
  orientation_public    boolean not null default false,

  -- RELATIONSHIP
  intent                text check (intent in ('long_term', 'short_term', 'open_to_either', 'friends_first',
                                               'not_sure')),                               -- M0 10.5
  intent_public         boolean not null default false,
  relationship_style    text check (relationship_style in ('monogamous', 'non_monogamous', 'open_relationship',
                                                           'polyamorous', 'exploring', 'prefer_not_to_say')),
  relationship_style_public boolean not null default false,

  -- FAMILY
  children              text check (children in ('have', 'dont_have', 'prefer_not_to_say')),
  children_public       boolean not null default false,
  family_plans          text check (family_plans in ('want', 'dont_want', 'open', 'unsure', 'prefer_not_to_say')),
  family_plans_public   boolean not null default false,

  -- LIFESTYLE
  smoking               text check (smoking in ('never', 'occasionally', 'socially', 'regularly', 'trying_to_quit',
                                                'prefer_not_to_say')),
  smoking_public        boolean not null default false,
  drinking              text check (drinking in ('never', 'occasionally', 'socially', 'regularly', 'sober',
                                                 'prefer_not_to_say')),
  drinking_public       boolean not null default false,
  cannabis              text check (cannabis in ('never', 'occasionally', 'socially', 'regularly',
                                                 'prefer_not_to_say')),
  cannabis_public       boolean not null default false,

  -- BACKGROUND
  height_cm             smallint check (height_cm between 90 and 250),
  height_public         boolean not null default false,
  occupation            text check (occupation is null or (char_length(occupation) between 1 and 60
                                                           and occupation = btrim(occupation))),
  occupation_public     boolean not null default false,
  education             text check (education in ('high_school', 'college', 'university', 'graduate', 'trade',
                                                  'other', 'prefer_not_to_say')),
  education_public      boolean not null default false,
  religion              text check (religion in ('agnostic', 'atheist', 'buddhist', 'christian', 'hindu', 'jewish',
                                                 'muslim', 'sikh', 'spiritual', 'self_describe',
                                                 'prefer_not_to_say')),
  religion_self         text check (religion_self is null or char_length(religion_self) between 1 and 30),
  religion_public       boolean not null default false,
  ethnicity             text[] check (ethnicity is null or (cardinality(ethnicity) between 1 and 9 and ethnicity <@
                                      array['black', 'east_asian', 'south_asian', 'southeast_asian',
                                            'hispanic_latino', 'middle_eastern_north_african', 'indigenous',
                                            'pacific_islander', 'white', 'self_describe',
                                            'prefer_not_to_say']::text[])),
  ethnicity_self        text check (ethnicity_self is null or char_length(ethnicity_self) between 1 and 30),
  ethnicity_public      boolean not null default false,
  hometown              text check (hometown is null or (char_length(hometown) between 1 and 60
                                                         and hometown = btrim(hometown))),
  hometown_public       boolean not null default false,
  languages             text[] check (languages is null or (cardinality(languages) between 1 and 8 and languages <@
                                      array['en', 'fr', 'es', 'hi', 'pa', 'zh', 'yue', 'ar', 'tl', 'pt', 'it', 'de',
                                            'ur', 'vi', 'ko', 'ja', 'ru', 'fa', 'ta', 'gu', 'bn', 'pl', 'uk', 'el',
                                            'tr', 'he', 'asl']::text[])),
  languages_public      boolean not null default false,

  updated_at            timestamptz not null default now(),

  -- A self-description exists only with its `self_describe` choice, and that choice needs one.
  constraint details_pronouns_self check ((pronouns = 'self_describe') = (pronouns_self is not null)),
  constraint details_orientation_self check ((orientation = 'self_describe') = (orientation_self is not null)),
  constraint details_religion_self check ((religion = 'self_describe') = (religion_self is not null)),
  constraint details_ethnicity_self check (
    coalesce('self_describe' = any (ethnicity), false) = (ethnicity_self is not null)),
  -- "Prefer not to say / show" is never shown: it is an answer for the person, not a fact for others.
  constraint details_pronouns_hidden check (pronouns is distinct from 'prefer_not_to_show' or not pronouns_public),
  constraint details_prefer_not_hidden check (
        (orientation is distinct from 'prefer_not_to_say' or not orientation_public)
    and (relationship_style is distinct from 'prefer_not_to_say' or not relationship_style_public)
    and (children is distinct from 'prefer_not_to_say' or not children_public)
    and (family_plans is distinct from 'prefer_not_to_say' or not family_plans_public)
    and (smoking is distinct from 'prefer_not_to_say' or not smoking_public)
    and (drinking is distinct from 'prefer_not_to_say' or not drinking_public)
    and (cannabis is distinct from 'prefer_not_to_say' or not cannabis_public)
    and (education is distinct from 'prefer_not_to_say' or not education_public)
    and (religion is distinct from 'prefer_not_to_say' or not religion_public)
    and (ethnicity is null or not ('prefer_not_to_say' = any (ethnicity)) or not ethnicity_public)),
  -- "Prefer not to say" stands alone in a multi-select.
  constraint details_ethnicity_alone check (
    ethnicity is null or not ('prefer_not_to_say' = any (ethnicity)) or cardinality(ethnicity) = 1)
);

comment on table app.profile_details is
  'CR-079. A person''s optional structured profile details. PERSONAL DATA, retention category `profile`; orientation,
   religion, ethnicity and relationship style are SENSITIVE. PRIVATE BY DEFAULT: a value reaches another person only
   through app.public_profile_details and only when its own *_public flag is on. Never a matching input, a filter, a
   score or a log field. Written only by app.set_profile_details.';

alter table app.profile_details enable row level security;
revoke all on app.profile_details from anon, authenticated;
-- Defence in depth only (rule 42): the domain function is the writer.
create policy profile_details_owner_reads on app.profile_details
  for select using (user_id = app.current_user_id());

create trigger profile_details_touch before update on app.profile_details
  for each row execute function app.touch_updated_at();

-- ================================================================ 2. the only writer
-- The WHOLE set is replaced, as the editor sends it. Anything not sent is cleared — a missing key is never "keep".
create or replace function app.set_profile_details(p_user_id uuid, p jsonb)
returns void
language plpgsql security definer set search_path = app, pg_temp
as $fn$
declare
  v_known text[] := array[
    'gender_public', 'trans_visibility', 'pronouns', 'pronouns_self', 'pronouns_public', 'orientation',
    'orientation_self', 'orientation_public', 'intent', 'intent_public', 'relationship_style',
    'relationship_style_public', 'children', 'children_public', 'family_plans', 'family_plans_public', 'smoking',
    'smoking_public', 'drinking', 'drinking_public', 'cannabis', 'cannabis_public', 'height_cm', 'height_public',
    'occupation', 'occupation_public', 'education', 'education_public', 'religion', 'religion_self',
    'religion_public', 'ethnicity', 'ethnicity_self', 'ethnicity_public', 'hometown', 'hometown_public',
    'languages', 'languages_public'];
  k text;
begin
  if p is null or jsonb_typeof(p) <> 'object' then
    raise exception 'details_invalid' using errcode = 'check_violation';
  end if;
  for k in select jsonb_object_keys(p) loop
    if not (k = any (v_known)) then
      raise exception 'details_invalid' using errcode = 'check_violation';
    end if;
  end loop;
  if not exists (select 1 from app.users where id = p_user_id and deleted_at is null) then
    raise exception 'no such user' using errcode = 'no_data_found';
  end if;

  -- The row's CHECK constraints are the validation: an unknown value, an orphan self-description or a shown
  -- "prefer not to say" fails the whole write (23514) and changes nothing.
  insert into app.profile_details as d (
    user_id, gender_public, trans_visibility, pronouns, pronouns_self, pronouns_public, orientation, orientation_self,
    orientation_public, intent, intent_public, relationship_style, relationship_style_public, children,
    children_public, family_plans, family_plans_public, smoking, smoking_public, drinking, drinking_public, cannabis,
    cannabis_public, height_cm, height_public, occupation, occupation_public, education, education_public, religion,
    religion_self, religion_public, ethnicity, ethnicity_self, ethnicity_public, hometown, hometown_public, languages,
    languages_public)
  values (
    p_user_id,
    coalesce((p->>'gender_public')::boolean, false),
    coalesce(p->>'trans_visibility', 'not_specified'),
    p->>'pronouns', nullif(btrim(p->>'pronouns_self'), ''), coalesce((p->>'pronouns_public')::boolean, false),
    p->>'orientation', nullif(btrim(p->>'orientation_self'), ''), coalesce((p->>'orientation_public')::boolean, false),
    p->>'intent', coalesce((p->>'intent_public')::boolean, false),
    p->>'relationship_style', coalesce((p->>'relationship_style_public')::boolean, false),
    p->>'children', coalesce((p->>'children_public')::boolean, false),
    p->>'family_plans', coalesce((p->>'family_plans_public')::boolean, false),
    p->>'smoking', coalesce((p->>'smoking_public')::boolean, false),
    p->>'drinking', coalesce((p->>'drinking_public')::boolean, false),
    p->>'cannabis', coalesce((p->>'cannabis_public')::boolean, false),
    (p->>'height_cm')::smallint, coalesce((p->>'height_public')::boolean, false),
    nullif(btrim(p->>'occupation'), ''), coalesce((p->>'occupation_public')::boolean, false),
    p->>'education', coalesce((p->>'education_public')::boolean, false),
    p->>'religion', nullif(btrim(p->>'religion_self'), ''), coalesce((p->>'religion_public')::boolean, false),
    case when jsonb_typeof(p->'ethnicity') = 'array' and jsonb_array_length(p->'ethnicity') > 0
         then array(select jsonb_array_elements_text(p->'ethnicity')) end,
    nullif(btrim(p->>'ethnicity_self'), ''), coalesce((p->>'ethnicity_public')::boolean, false),
    nullif(btrim(p->>'hometown'), ''), coalesce((p->>'hometown_public')::boolean, false),
    case when jsonb_typeof(p->'languages') = 'array' and jsonb_array_length(p->'languages') > 0
         then array(select distinct jsonb_array_elements_text(p->'languages')) end,
    coalesce((p->>'languages_public')::boolean, false))
  on conflict (user_id) do update set
    gender_public = excluded.gender_public, trans_visibility = excluded.trans_visibility,
    pronouns = excluded.pronouns, pronouns_self = excluded.pronouns_self, pronouns_public = excluded.pronouns_public,
    orientation = excluded.orientation, orientation_self = excluded.orientation_self,
    orientation_public = excluded.orientation_public, intent = excluded.intent, intent_public = excluded.intent_public,
    relationship_style = excluded.relationship_style, relationship_style_public = excluded.relationship_style_public,
    children = excluded.children, children_public = excluded.children_public,
    family_plans = excluded.family_plans, family_plans_public = excluded.family_plans_public,
    smoking = excluded.smoking, smoking_public = excluded.smoking_public,
    drinking = excluded.drinking, drinking_public = excluded.drinking_public,
    cannabis = excluded.cannabis, cannabis_public = excluded.cannabis_public,
    height_cm = excluded.height_cm, height_public = excluded.height_public,
    occupation = excluded.occupation, occupation_public = excluded.occupation_public,
    education = excluded.education, education_public = excluded.education_public,
    religion = excluded.religion, religion_self = excluded.religion_self, religion_public = excluded.religion_public,
    ethnicity = excluded.ethnicity, ethnicity_self = excluded.ethnicity_self,
    ethnicity_public = excluded.ethnicity_public,
    hometown = excluded.hometown, hometown_public = excluded.hometown_public,
    languages = excluded.languages, languages_public = excluded.languages_public;
exception
  when invalid_text_representation or numeric_value_out_of_range then
    raise exception 'details_invalid' using errcode = 'check_violation';
end $fn$;
comment on function app.set_profile_details is
  'CR-079. Replaces the person''s own structured details. Unknown keys, unknown values, an orphan self-description
   and a shown "prefer not to say" are refused and change nothing.';
revoke all on function app.set_profile_details(uuid, jsonb) from public, anon, authenticated;

create or replace function app.own_profile_details(p_user_id uuid)
returns setof app.profile_details
language sql stable security definer set search_path = app, pg_temp
as $$ select * from app.profile_details where user_id = p_user_id $$;
comment on function app.own_profile_details is 'CR-079. The person''s OWN details and flags. Never anyone else''s.';
revoke all on function app.own_profile_details(uuid) from public, anon, authenticated;

-- ================================================================ 3. what another person may see
-- The ONE place another person's details are read. A value leaves ONLY when its owner turned its flag on; the gender
-- label only with gender_public (the hidden matching category NEVER); trans status only when `shown`. No date of birth,
-- no "Interested in", no flag values themselves. The caller of this function is the feed, which has already decided
-- the viewer may see this person at all.
create or replace function app.public_profile_details(p_subjects uuid[])
returns table (user_id uuid, details jsonb)
language sql stable security definer set search_path = app, pg_temp
as $$
  select d.user_id, jsonb_strip_nulls(jsonb_build_object(
    'gender',            case when d.gender_public then p.gender_identity end,
    'gender_self',       case when d.gender_public and p.gender_identity = 'self_describe'
                              then p.gender_self_describe end,
    'trans',             case when d.trans_visibility = 'shown' then true end,
    'pronouns',          case when d.pronouns_public then d.pronouns end,
    'pronouns_self',     case when d.pronouns_public then d.pronouns_self end,
    'orientation',       case when d.orientation_public then d.orientation end,
    'orientation_self',  case when d.orientation_public then d.orientation_self end,
    'intent',            case when d.intent_public then d.intent end,
    'relationship_style',case when d.relationship_style_public then d.relationship_style end,
    'children',          case when d.children_public then d.children end,
    'family_plans',      case when d.family_plans_public then d.family_plans end,
    'smoking',           case when d.smoking_public then d.smoking end,
    'drinking',          case when d.drinking_public then d.drinking end,
    'cannabis',          case when d.cannabis_public then d.cannabis end,
    'height_cm',         case when d.height_public then d.height_cm end,
    'occupation',        case when d.occupation_public then d.occupation end,
    'education',         case when d.education_public then d.education end,
    'religion',          case when d.religion_public then d.religion end,
    'religion_self',     case when d.religion_public then d.religion_self end,
    'ethnicity',         case when d.ethnicity_public then to_jsonb(d.ethnicity) end,
    'ethnicity_self',    case when d.ethnicity_public then d.ethnicity_self end,
    'hometown',          case when d.hometown_public then d.hometown end,
    'languages',         case when d.languages_public then to_jsonb(d.languages) end))
    from app.profile_details d
    join app.profiles p on p.user_id = d.user_id
   where d.user_id = any (p_subjects);
$$;
comment on function app.public_profile_details is
  'CR-079. ONLY the details each subject chose to show. Never a hidden value, the matching category, a date of birth
   or "Interested in".';
revoke all on function app.public_profile_details(uuid[]) from public, anon, authenticated;

-- ================================================================ 4. gender identity: one change per 90 days, audited
-- M0 10.4: editable, but rate-limited to once per 90 days and audited — unlimited changes are an impersonation
-- vector. The FIRST set (creating the profile) is never limited. The audit records THAT it changed, never the values.
alter table app.profiles add column gender_identity_changed_at timestamptz;
comment on column app.profiles.gender_identity_changed_at is
  'CR-079 / M0 10.4. When the person last CHANGED their gender identity (null: never changed since it was first set).';

insert into audit.sensitive_event_types (event_type, rationale) values
  ('profile.gender_identity_changed', 'M0 10.4: gender identity changes are rate-limited and audited')
on conflict (event_type) do nothing;

create or replace function app.profiles_gender_change_guard() returns trigger
language plpgsql security definer set search_path = app, pg_temp
as $fn$
begin
  if new.gender_identity is distinct from old.gender_identity then
    if old.gender_identity_changed_at is not null
       and old.gender_identity_changed_at > now() - interval '90 days' then
      raise exception 'gender_change_too_soon' using errcode = 'check_violation';
    end if;
    new.gender_identity_changed_at := now();
    perform app.audit_write(
      p_event_type   => 'profile.gender_identity_changed',
      p_subject_type => 'user',
      p_subject_id   => new.user_id::text,
      p_actor_type   => 'user',
      p_actor_id     => new.user_id,
      p_before       => '{}'::jsonb,
      p_after        => '{}'::jsonb);
  end if;
  return new;
end $fn$;
revoke all on function app.profiles_gender_change_guard() from public, anon, authenticated;
create trigger profiles_gender_change_guard before update of gender_identity on app.profiles
  for each row execute function app.profiles_gender_change_guard();

-- ================================================================ 5. "Looking for" is required for Discover
-- As POLICY DATA on the CR-075 minimums (append-only: a column, then a new version), read by the ONE definition of
-- "complete". Version 1 keeps false, so nothing about the past is rewritten.
alter table policy.profile_requirements add column require_intent boolean not null default false;
insert into policy.profile_requirements (version, min_public_photos, min_answers, require_intent, approver, reason)
select 2, r.min_public_photos, r.min_answers, true, 'product owner',
       'CR-079, 2026-12-09: "Looking for" is required for Discover.'
  from policy.profile_requirements r where r.version = 1;

create or replace function app.profile_intent_status(p_user_id uuid)
returns table (intent_required boolean, intent_set boolean)
language sql stable security definer set search_path = app, pg_temp
as $$
  select coalesce((select r.require_intent from policy.profile_requirements r order by r.version desc limit 1), false),
         exists (select 1 from app.profile_details d where d.user_id = p_user_id and d.intent is not null);
$$;
comment on function app.profile_intent_status is
  'CR-079. Whether the current policy requires "Looking for", and whether this person has set it.';
revoke all on function app.profile_intent_status(uuid) from public, anon, authenticated;

create or replace function app.profile_completeness(p_user_id uuid)
returns table (
  has_profile    boolean,
  interest_count integer,
  approved_media integer,
  pending_media  integer,
  is_complete    boolean
)
language sql
stable
security definer
set search_path = app, pg_temp
as $$
  select
    exists (select 1 from app.profiles p where p.user_id = p_user_id),
    (select count(*)::integer from app.profile_interests i where i.user_id = p_user_id),
    (select count(*)::integer from app.profile_media m
      where m.user_id = p_user_id and m.state = 'approved'),
    (select count(*)::integer from app.profile_media m
      where m.user_id = p_user_id and m.state = 'pending_review' and app.media_is_live(m)),
    exists (select 1 from app.profiles p where p.user_id = p_user_id)
      and (select count(*) from app.profile_interests i where i.user_id = p_user_id) >= 3
      -- CR-075: the policy minimums, APPROVED photos only (a waiting photo never makes a profile discoverable).
      and (select s.discover_met from app.profile_requirements_status(p_user_id) s)
      -- CR-079: "Looking for", where the current policy requires it.
      and (select not s.intent_required or s.intent_set from app.profile_intent_status(p_user_id) s);
$$;
revoke all on function app.profile_completeness(uuid) from public, anon, authenticated;

-- ================================================================ 6. privacy registers (suites 420, 450)
insert into privacy.table_inventory (table_name, personal, subject, data_category, purpose, on_user_delete, disposition)
values
  ('app.profile_details', true, 'user', 'profile',
   'a person''s optional structured profile details, shown on their profile only where they chose to show each',
   'cascade', 'pending_policy');

insert into privacy.export_rules (table_name, mode, own_filter, columns, reason) values
  ('app.profile_details', 'own_rows', 't.user_id = $1', array[
     'gender_public', 'trans_visibility', 'pronouns', 'pronouns_self', 'pronouns_public', 'orientation',
     'orientation_self', 'orientation_public', 'intent', 'intent_public', 'relationship_style',
     'relationship_style_public', 'children', 'children_public', 'family_plans', 'family_plans_public', 'smoking',
     'smoking_public', 'drinking', 'drinking_public', 'cannabis', 'cannabis_public', 'height_cm', 'height_public',
     'occupation', 'occupation_public', 'education', 'education_public', 'religion', 'religion_self',
     'religion_public', 'ethnicity', 'ethnicity_self', 'ethnicity_public', 'hometown', 'hometown_public',
     'languages', 'languages_public', 'updated_at'],
   'their own structured profile details and what they chose to show');

-- The new app.profiles column is the person's own data too: their export carries it.
update privacy.export_rules
   set columns = columns || array['gender_identity_changed_at']
 where table_name = 'app.profiles' and not ('gender_identity_changed_at' = any (columns));

commit;
