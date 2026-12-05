-- 0024 — Prompt catalogue.
--
-- M7, first blocking requirement (FDD D1 / TDD B20, rules 10 and 35). The model is
-- `M4-Prompt-Catalogue-Model.md`, frozen at M4 — implemented here, not reinterpreted.
--
-- Five rules this migration exists to hold, each structural rather than conventional:
--
--   * **A source carries NO TEXT.** `app.prompt_sources` has no prompt column, so a
--     parallel English and French library cannot be built even by accident (rule 35).
--     Text exists only in renderings tied to a specific source VERSION.
--   * **Scoring compares option KEYS, never rendered strings** (D-M4-15). The key lives on
--     the locale-independent slot; the label lives in the rendering.
--   * **Relevance and safety are tagged ONCE, on the source**, and every rendering is
--     cleared against the safety class independently (D-M4-16). Register differs between
--     languages: a prompt that is playful in English can read as crude in Québécois
--     French, and a rendering that lands harder than its class is rewritten, never
--     reclassified.
--   * **A `machine_draft` can never reach `reviewed` without a human** (D-M4-18), and a
--     rendering over its character budget can never reach `reviewed` (D-M4-17). Both are
--     enforced by trigger, because both are the kind of rule that a bulk import quietly
--     ignores.
--   * **Retire a source, never delete it** (rule 35). Answered history must stay
--     interpretable, so deletion is refused outright.
--
-- Servability is checked at **ROUND CONSTRUCTION**, not at render time (rule 35) —
-- `app.servable_prompt_sources()` is the only way to choose a prompt, and it returns the
-- empty set rather than a fallback when parity is not met.
--
-- Purpose: game content. **Retention class: not personal data.** These tables hold
-- authored editorial content and no user reference of any kind, so they carry no
-- retention period and are untouched by erasure. Player answers are a separate concern
-- and are not created here.

begin;

-- ---------------------------------------------------------------- the five games
-- Named once, here, because rule 34 forbids the catalogue size appearing in consumer copy
-- and rule 4 forbids a generic game surface. An enum means a sixth game is a migration
-- and a decision, not a string someone passes in.
create type app.game_type as enum (
  'would_you_rather',
  'red_green_flag',
  'guess_me',
  'chemistry_cards',
  'who_is_more_likely'
);

create type app.prompt_source_status as enum ('draft', 'in_review', 'approved', 'retired');

create type app.prompt_option_structure as enum (
  'binary', 'ternary', 'scenario_flag', 'avatar_pick', 'open_card'
);

-- A property of the CONCEPT. The class caps the intensity the source may be assigned to,
-- and the jurisdiction ceiling caps it again at serve time (rule 11).
create type app.prompt_safety_class as enum ('general', 'suggestive', 'intimacy', 'reserved');

create type app.rendering_status as enum ('draft', 'machine_draft', 'in_review', 'reviewed');

-- `none` is deliberately ABSENT. A dimension a prompt gives no evidence for is a MISSING
-- ROW, not a zero — which is what makes "render nothing" the default rather than a
-- discipline (M4 §2.2, rule 31).
create type app.relevance_weight as enum ('high', 'some');

-- ---------------------------------------------------------------- configuration
-- Character budgets per game and locale family. A table rather than a constraint literal:
-- budgets come from measured French length and will move once the first tranche is
-- authored (CR-020), and rule 71's "no hardcoded values" applies to the server too.
create table app.game_char_budgets (
  game_type      app.game_type not null,
  prompt_budget  integer not null check (prompt_budget > 0),
  option_budget  integer null check (option_budget is null or option_budget > 0),
  review_due     text not null,
  primary key (game_type)
);

comment on table app.game_char_budgets is
  'M4 §4.1. PROVISIONAL configuration with a review-due marker, never compiled into code
   (rule 36). Budgets are set from FRENCH length, so Would You Rather''s 28 characters per
   option is the binding constraint in the whole catalogue — which is why that game is
   authored first.';

insert into app.game_char_budgets (game_type, prompt_budget, option_budget, review_due) values
  ('would_you_rather',   90,  28, 'first WYR tranche, CR-020'),
  ('red_green_flag',    140, null, 'first WYR tranche, CR-020'),
  ('guess_me',          100,  32, 'first WYR tranche, CR-020'),
  ('chemistry_cards',   110,  36, 'first WYR tranche, CR-020'),
  ('who_is_more_likely', 100, null, 'first WYR tranche, CR-020');

-- Safety class -> the highest intensity it may be assigned to (M4 §3).
create table app.safety_class_ceilings (
  safety_class  app.prompt_safety_class primary key,
  max_intensity app.intensity_level not null,
  servable      boolean not null default true,
  note          text not null
);

insert into app.safety_class_ceilings (safety_class, max_intensity, servable, note) values
  ('general',    'spicy',     true,  'No intimacy content; permitted at any level'),
  ('suggestive', 'flirty',    true,  'Flirtatious, innuendo-bearing, non-graphic'),
  ('intimacy',   'chemistry', true,  'Attraction and intimacy preferences, non-graphic'),
  ('reserved',   'spicy',     false, 'Requires the Spicy tier, which is UNAUTHORED and UNSERVABLE (M0 S4)');

comment on column app.safety_class_ceilings.servable is
  'false keeps a class in the catalogue while making it unservable. `reserved` sources may
   exist and can never be served while the Spicy tier has no authored content (M0 S4) —
   modelled as data so that enabling the tier is a policy edit and a decision, not a code
   change.';

-- ---------------------------------------------------------------- the five dimensions
create table app.chemistry_dimensions (
  code       text primary key,
  label_key  text not null unique,
  reads      text not null
);

comment on table app.chemistry_dimensions is
  'FDD 5.10 / M4 §1. `label_key` is an i18n key, never a user-facing string: a dimension
   label is localized like everything else (rule 9).';

insert into app.chemistry_dimensions (code, label_key, reads) values
  ('humour',        'chemistryDimensionHumour',
   'Alignment on playful, absurd and self-deprecating choices'),
  ('communication', 'chemistryDimensionCommunication',
   'Directness, warmth and conflict posture in scenario responses'),
  ('lifestyle',     'chemistryDimensionLifestyle',
   'Habits, pace, social energy, how weekends get spent'),
  ('intent',        'chemistryDimensionIntent',
   'Relationship posture, pace, exclusivity expectations'),
  ('alignment',     'chemistryDimensionAlignment',
   'Raw agreement rate across all answered prompts');

-- ---------------------------------------------------------------- source records
create table app.prompt_sources (
  id               uuid primary key default gen_random_uuid(),
  version          integer not null default 1 check (version >= 1),
  game_type        app.game_type not null,
  intensity_level  app.intensity_level not null,
  option_structure app.prompt_option_structure not null,
  safety_class     app.prompt_safety_class not null,
  status           app.prompt_source_status not null default 'draft',
  superseded_by    uuid null references app.prompt_sources (id),
  created_at       timestamptz not null default now(),
  approved_at      timestamptz null,
  approved_by      text null,

  -- A source is approved by a person, with a time. Both or neither.
  constraint prompt_sources_approval_complete check (
    (status <> 'approved') or (approved_at is not null and approved_by is not null)
  ),
  constraint prompt_sources_superseded_not_self check (superseded_by is distinct from id),
  unique (id, version)
);

-- There is NO prompt_text column here, and that is the load-bearing part of this table.
comment on table app.prompt_sources is
  'Locale-independent source records (D-M4-14, rule 35). **A source carries no text**:
   it is a concept with a structure, and text lives only in app.prompt_renderings tied to
   a specific source VERSION. This is what makes prompt parity a schema guarantee rather
   than a convention — two players in different locales cannot be served different
   prompts, because there is only one prompt.';

comment on column app.prompt_sources.version is
  'Increments on a MEANING-CHANGING edit; a typo fix does not. A change to safety_class or
   to relevance is meaning-changing, because both alter how answers are used (M4 §5).';

create index prompt_sources_servable_idx
  on app.prompt_sources (game_type, intensity_level, status)
  where status = 'approved' and superseded_by is null;

-- Rule 35: retire a source, never delete it. Answers reference (source_id, version), so a
-- deleted source makes stored history uninterpretable.
create or replace function app.refuse_prompt_source_delete()
returns trigger
language plpgsql
set search_path = app, pg_temp
as $$
begin
  raise exception
    'a prompt source is RETIRED, never deleted (rule 35): answers reference '
    '(source_id, source_version) and deleting the source makes stored history '
    'uninterpretable. Set status = ''retired'' instead.'
    using errcode = 'restrict_violation';
end;
$$;

create trigger prompt_sources_no_delete
  before delete on app.prompt_sources
  for each row execute function app.refuse_prompt_source_delete();

-- ---------------------------------------------------------------- option slots
create table app.prompt_option_slots (
  source_id      uuid not null references app.prompt_sources (id) on delete restrict,
  slot_index     integer not null check (slot_index >= 0),
  option_key     text not null check (option_key ~ '^[a-z][a-z0-9_]{0,38}$'),
  is_correct_for uuid null references app.prompt_sources (id),
  primary key (source_id, slot_index),
  unique (source_id, option_key)
);

comment on table app.prompt_option_slots is
  'Locale-independent. `option_key` is the stable identifier **scoring compares**
   (D-M4-15, rule 10) — never a rendered string, which would make a score depend on the
   language it was answered in.';

comment on column app.prompt_option_slots.is_correct_for is
  'Null for every preference game. Used only by Guess Me, where one option is the subject
   user''s actual answer. A preference game has no correct option, and a schema that
   suggested otherwise would invite a right/wrong treatment that rule 24 forbids.';

-- ---------------------------------------------------------------- renderings
create table app.prompt_renderings (
  source_id      uuid not null,
  source_version integer not null,
  locale         text not null,
  prompt_text    text not null check (length(btrim(prompt_text)) > 0),
  char_count     integer generated always as (length(prompt_text)) stored,
  status         app.rendering_status not null default 'draft',
  translated_by  text null,
  reviewed_by    text null,
  reviewed_at    timestamptz null,
  created_at     timestamptz not null default now(),

  primary key (source_id, source_version, locale),
  foreign key (source_id) references app.prompt_sources (id) on delete restrict,
  constraint prompt_renderings_version_positive check (source_version >= 1),
  constraint prompt_renderings_locale_supported
    check (locale in ('en-CA', 'en-US', 'fr-CA')),
  -- D-M4-18. A machine draft cannot become reviewed by itself; review is a person.
  constraint prompt_renderings_review_is_human check (
    (status <> 'reviewed') or (reviewed_by is not null and reviewed_at is not null)
  )
);

comment on table app.prompt_renderings is
  'One per locale per source VERSION (rule 35). A meaning-changing edit returns the
   rendering to `in_review` and the prompt becomes unservable in that locale until
   re-reviewed — deliberately, because a stale translation is worse than an absent one:
   an absent one is visible as a gap.';

comment on column app.prompt_renderings.char_count is
  'Generated, never supplied. A caller-supplied count is a caller-controlled budget check.';

create table app.prompt_option_renderings (
  source_id      uuid not null,
  source_version integer not null,
  slot_index     integer not null,
  locale         text not null,
  label          text not null check (length(btrim(label)) > 0),
  char_count     integer generated always as (length(label)) stored,
  status         app.rendering_status not null default 'draft',
  translated_by  text null,
  reviewed_by    text null,
  reviewed_at    timestamptz null,

  primary key (source_id, source_version, slot_index, locale),
  foreign key (source_id, slot_index)
    references app.prompt_option_slots (source_id, slot_index) on delete restrict,
  constraint prompt_option_renderings_version_positive check (source_version >= 1),
  constraint prompt_option_renderings_locale_supported
    check (locale in ('en-CA', 'en-US', 'fr-CA')),
  constraint prompt_option_renderings_review_is_human check (
    (status <> 'reviewed') or (reviewed_by is not null and reviewed_at is not null)
  )
);

-- Why `source_version` carries no composite foreign key to (id, version).
--
-- The obvious schema is `foreign key (source_id, source_version) references
-- app.prompt_sources (id, version)`. It was written that way first, and it makes the M4
-- lifecycle IMPOSSIBLE: bumping a source to version 2 is refused while any version-1
-- rendering still references it, and version-1 renderings must survive, because answers
-- reference (source_id, source_version) and stored history has to stay interpretable
-- (M4 §5).
--
-- So the integrity is expressed as a RANGE instead: a rendering may name any version from
-- 1 to the source's current one, never a version that does not exist yet. That keeps the
-- M4 model exactly as frozen — `version` is a field on the source record — while leaving
-- superseded renderings in place, where the servability join simply stops selecting them.
create or replace function app.enforce_rendering_version()
returns trigger
language plpgsql
set search_path = app, pg_temp
as $$
declare v_current integer;
begin
  select version into v_current from app.prompt_sources where id = new.source_id;

  if v_current is null then
    raise exception 'rendering references prompt source % which does not exist', new.source_id
      using errcode = 'foreign_key_violation';
  end if;

  if new.source_version > v_current then
    raise exception
      'rendering names source version % but source % is at version % — a rendering '
      'cannot belong to a version that does not exist yet',
      new.source_version, new.source_id, v_current
      using errcode = 'foreign_key_violation';
  end if;

  return new;
end;
$$;

create trigger prompt_renderings_version
  before insert or update on app.prompt_renderings
  for each row execute function app.enforce_rendering_version();

create trigger prompt_option_renderings_version
  before insert or update on app.prompt_option_renderings
  for each row execute function app.enforce_rendering_version();

-- D-M4-17, as a trigger because a CHECK cannot reach another table. Shared by both
-- rendering tables: the budget differs (prompt vs option) but the rule does not.
create or replace function app.enforce_rendering_budget()
returns trigger
language plpgsql
set search_path = app, pg_temp
as $$
declare
  v_game   app.game_type;
  v_budget integer;
  v_len    integer;
  v_kind   text;
begin
  if new.status <> 'reviewed' then
    return new;   -- the budget binds `reviewed`, so a draft may be over while it is edited
  end if;

  select game_type into v_game from app.prompt_sources where id = new.source_id;

  if tg_table_name = 'prompt_renderings' then
    select prompt_budget into v_budget from app.game_char_budgets where game_type = v_game;
    v_len := length(new.prompt_text);
    v_kind := 'prompt';
  else
    select option_budget into v_budget from app.game_char_budgets where game_type = v_game;
    v_len := length(new.label);
    v_kind := 'option label';
  end if;

  -- A game with no option budget (Red/Green Flag, Who Is More Likely) has no option
  -- renderings to bound. A NULL budget is "not applicable", never "unlimited".
  if v_budget is null then
    if v_kind = 'option label' then
      raise exception
        'game % has no option budget configured, so it has no option labels to review',
        v_game using errcode = 'check_violation';
    end if;
    return new;
  end if;

  if v_len > v_budget then
    raise exception
      'a % rendering of % characters cannot reach `reviewed`: the % budget for % is % '
      '(D-M4-17). Budgets are set from French length; rewrite shorter rather than '
      'raising the budget.',
      v_kind, v_len, v_kind, v_game, v_budget
      using errcode = 'check_violation';
  end if;

  return new;
end;
$$;

create trigger prompt_renderings_budget
  before insert or update on app.prompt_renderings
  for each row execute function app.enforce_rendering_budget();

create trigger prompt_option_renderings_budget
  before insert or update on app.prompt_option_renderings
  for each row execute function app.enforce_rendering_budget();

-- ---------------------------------------------------------------- relevance
create table app.prompt_dimension_relevance (
  source_id      uuid not null references app.prompt_sources (id) on delete restrict,
  dimension_code text not null references app.chemistry_dimensions (code),
  weight         app.relevance_weight not null,
  primary key (source_id, dimension_code)
);

comment on table app.prompt_dimension_relevance is
  'TDD B18, keyed to the source (M4 §2). **A dimension absent from this table scores 0 for
   this prompt and contributes nothing to its evidence count.** That absence is the whole
   mechanism behind rule 31: five rounds of Would You Rather produce no lifestyle evidence
   at all, so lifestyle must render unavailable — structurally, not by remembering to.';

-- ---------------------------------------------------------------- servability
-- Rule 35: servability is evaluated at ROUND CONSTRUCTION. This is the only sanctioned way
-- to choose a prompt, and it returns the EMPTY SET rather than a fallback when parity is
-- not met. An empty set stops a round being built; a fallback would serve one player a
-- prompt the other cannot read.
create or replace function app.session_required_locales(
  p_user_a uuid,
  p_user_b uuid
)
returns text[]
language sql
stable
set search_path = app, pg_temp
as $$
  select array_agg(distinct locale order by locale)
    from app.users
   where id in (p_user_a, p_user_b)
$$;

comment on function app.session_required_locales is
  'The locales a prompt must be reviewed in to be servable to this pair: each
   participant''s OWN locale (rule 11 — per-user rules follow each user''s own
   jurisdiction).

   Deliberately NOT the union of both jurisdictions'' legally required locales. That is a
   different question with a different home: jurisdiction locale completeness gates
   RELEASE STATE (policy release criterion 5, `locale_complete`), not which prompt this
   pair can be shown. Conflating them would make a Québec user with an en-CA preference
   unable to play until the whole catalogue was translated, which is neither the legal
   requirement nor the M4 model ("servable to English-only sessions while fr-CA is
   pending", D-M4-19).';

create or replace function app.servable_prompt_sources(
  p_game_type app.game_type,
  p_intensity app.intensity_level,
  p_locales   text[]
)
returns table (
  source_id      uuid,
  source_version integer
)
language sql
stable
set search_path = app, pg_temp
as $$
  select s.id, s.version
    from app.prompt_sources s
    join app.safety_class_ceilings c on c.safety_class = s.safety_class
   where s.game_type = p_game_type
     and s.status = 'approved'
     and s.superseded_by is null
     -- the source is authored at or below the session's level
     and s.intensity_level <= p_intensity
     -- and its safety class permits that level, and the class is servable at all
     and c.servable
     and p_intensity <= c.max_intensity
     -- at least one option slot, or there is nothing to answer
     and exists (
       select 1 from app.prompt_option_slots o where o.source_id = s.id
     )
     -- PARITY, as a join rather than a promise (FDD A2.1): a reviewed rendering at THIS
     -- version for EVERY required locale...
     and not exists (
       select 1
         from unnest(p_locales) as want(locale)
        where not exists (
          select 1
            from app.prompt_renderings r
           where r.source_id = s.id
             and r.source_version = s.version
             and r.locale = want.locale
             and r.status = 'reviewed'
        )
     )
     -- ...and for every option slot in every required locale. A prompt whose third option
     -- is untranslated is unservable, not servable with two options.
     and not exists (
       select 1
         from app.prompt_option_slots o
         cross join unnest(p_locales) as want(locale)
        where o.source_id = s.id
          and not exists (
            select 1
              from app.prompt_option_renderings orr
             where orr.source_id = o.source_id
               and orr.source_version = s.version
               and orr.slot_index = o.slot_index
               and orr.locale = want.locale
               and orr.status = 'reviewed'
          )
     )
$$;

comment on function app.servable_prompt_sources is
  'FDD D1 / TDD B20, rule 35. The ONLY sanctioned way to choose a prompt, evaluated at
   round construction rather than at render time.

   Returns the EMPTY SET when parity is not met. That is the design: an empty set stops a
   round being built, whereas a fallback would serve one player a prompt the other cannot
   read. Character budgets are not re-checked here — a rendering over budget cannot reach
   `reviewed` at all, so an unreviewable rendering can never reach this join.

   Note `s.intensity_level <= p_intensity`: the enum ordering IS the intensity ladder, so
   a session at `flirty` may serve an `icebreaker` prompt but never the reverse.';

-- Defence in depth (rule 42). These tables carry no user reference and no client grant,
-- so RLS is not the control here — the control is that no client role can reach them at
-- all. It is enabled anyway, with NO policy, so the default is deny: if a grant is ever
-- added by accident, the tables stay closed until someone writes a policy deliberately.
alter table app.prompt_sources            enable row level security;
alter table app.prompt_option_slots       enable row level security;
alter table app.prompt_renderings         enable row level security;
alter table app.prompt_option_renderings  enable row level security;
alter table app.prompt_dimension_relevance enable row level security;
alter table app.game_char_budgets         enable row level security;
alter table app.safety_class_ceilings     enable row level security;
alter table app.chemistry_dimensions      enable row level security;

-- A prompt catalogue is editorial content, reachable only through the domain layer
-- (rule 73). No client-facing grant, in either direction.
revoke all on app.prompt_sources, app.prompt_option_slots, app.prompt_renderings,
               app.prompt_option_renderings, app.prompt_dimension_relevance,
               app.game_char_budgets, app.safety_class_ceilings,
               app.chemistry_dimensions
  from anon, authenticated;

revoke all on function app.servable_prompt_sources, app.session_required_locales
  from public, anon, authenticated;

commit;
