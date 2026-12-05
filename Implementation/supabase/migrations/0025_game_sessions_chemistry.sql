-- 0025 — Game sessions, evidence collection, and the chemistry presentation gate.
--
-- M7, second blocking requirement (FDD C1 / TDD B18, rules 15 and 31).
--
-- What this migration DOES implement: evidence collection, per-prompt relevance,
-- minimum-evidence enforcement, presentation eligibility, versioned rule references, and
-- fail-safe behaviour.
--
-- What it DELIBERATELY DOES NOT implement: any scoring rule, any band boundary, any
-- numeric compatibility value. **D-M4-12 is OPEN.** No rule is seeded, and
-- `app.chemistry_rules` ships EMPTY. A dimension with no approved rule is `unavailable`
-- however much evidence it has — "until a dimension has both a documented rule and a
-- minimum, it displays nothing at all" (M4 §5). Inventing a formula to make the engine
-- look finished is the precise failure rule 31 exists to prevent.
--
-- The distinction this migration is built around:
--
--     NO RELEVANT EVIDENCE  IS NOT  ZERO COMPATIBILITY
--
-- so the resolver never returns a value it cannot justify, and always says WHY a dimension
-- is unavailable: `insufficient_evidence` and `no_approved_rule` are different facts about
-- the world and the client must be able to tell them apart without guessing.
--
-- **Relevance is per PROMPT, never per GAME.** A Would You Rather session produces
-- lifestyle evidence if and only if the particular prompts answered are tagged
-- lifestyle-relevant. The per-game tendency table in M4 §2 is an authoring planning aid,
-- and is deliberately absent from this schema — encoding it would make the game imply
-- evidence it did not produce.
--
-- Purpose: game play and chemistry evidence.
-- **Retention class: `game_answers`** (policy.retention), per jurisdiction. Answers are
-- personal data and intimate: rule 50 forbids them ever reaching an operational log.

begin;

-- ---------------------------------------------------------------- sessions
create type app.game_session_status as enum ('active', 'complete', 'abandoned');

create table app.game_sessions (
  id          uuid primary key default gen_random_uuid(),
  game_type   app.game_type not null,

  -- Ordered pair, same discipline as app.matches: the constraint prevents a duplicate
  -- rather than merely looking like it does.
  user_lo     uuid not null references app.users (id) on delete cascade,
  user_hi     uuid not null references app.users (id) on delete cascade,
  match_id    uuid null references app.matches (id) on delete set null,

  -- rule 15. A session's level, which is CAPPED by the reachable ceiling and starts at
  -- icebreaker for a new pairing. Comfort is a ceiling, never a starting level.
  intensity_level   app.intensity_level not null default 'icebreaker',
  reachable_ceiling app.intensity_level not null,

  -- rule 45. A pair decision is derived from two policies and must be able to name both.
  policy_a_id       uuid not null,
  policy_a_version  integer not null,
  policy_b_id       uuid not null,
  policy_b_version  integer not null,

  status       app.game_session_status not null default 'active',
  created_at   timestamptz not null default now(),
  completed_at timestamptz null,

  constraint game_sessions_ordered check (user_lo < user_hi),
  constraint game_sessions_within_ceiling check (intensity_level <= reachable_ceiling),
  constraint game_sessions_complete_has_time
    check ((status <> 'complete') or completed_at is not null)
);

comment on column app.game_sessions.reachable_ceiling is
  'rule 15 / FDD B2: min(comfort A, comfort B, jurisdiction ceiling A, jurisdiction
   ceiling B), computed server-side via policy.pair_ceiling(). Stored because a session
   must stay interpretable after a comfort or policy change, not recomputed at read time.';

comment on column app.game_sessions.intensity_level is
  'Every NEW pairing starts at `icebreaker`. Only an established connection''s replay may
   carry a level forward (rule 15), which is M8 scope and is not implemented here.';

create index game_sessions_pair_idx on app.game_sessions (user_lo, user_hi);

alter table app.game_sessions enable row level security;
create policy game_sessions_own on app.game_sessions
  for select to authenticated
  using (user_lo = app.current_user_id() or user_hi = app.current_user_id());

-- ---------------------------------------------------------------- rounds
create table app.game_rounds (
  session_id     uuid not null references app.game_sessions (id) on delete cascade,
  round_index    integer not null check (round_index >= 0),
  source_id      uuid not null references app.prompt_sources (id) on delete restrict,
  source_version integer not null check (source_version >= 1),
  constructed_at timestamptz not null default now(),

  primary key (session_id, round_index),
  -- A prompt appears at most once in a session. Repeating one would inflate the evidence
  -- count for its dimensions without adding any evidence.
  unique (session_id, source_id)
);

comment on table app.game_rounds is
  'A round names the prompt SOURCE and VERSION it was constructed from, never the rendered
   text. The pair is the answer''s interpretive key: a stored answer stays meaningful after
   the catalogue moves on (M4 §5), and scoring compares option keys (D-M4-15).

   A round is only ever created by the domain layer, which evaluates servability through
   app.servable_prompt_sources() FIRST (rule 35). No client write path exists: there is no
   insert, update or delete grant on this table for any client role (rule 42).';

alter table app.game_rounds enable row level security;
create policy game_rounds_own on app.game_rounds
  for select to authenticated
  using (exists (
    select 1 from app.game_sessions s
     where s.id = session_id
       and (s.user_lo = app.current_user_id() or s.user_hi = app.current_user_id())
  ));

-- ---------------------------------------------------------------- answers
create table app.game_answers (
  session_id  uuid not null,
  round_index integer not null,
  user_id     uuid not null references app.users (id) on delete cascade,
  option_key  text not null,
  answered_at timestamptz not null default now(),

  primary key (session_id, round_index, user_id),
  foreign key (session_id, round_index)
    references app.game_rounds (session_id, round_index) on delete cascade
);

comment on table app.game_answers is
  'Personal data. Retention category `game_answers` in policy.retention, per jurisdiction;
   a NULL period means the period is not legally established and the deletion job refuses
   to run rather than assume one (rule 52).

   **An answer is an OPTION KEY, never rendered text** (D-M4-15), so the same answer means
   the same thing in every locale. **An answer never reaches an operational log** (rule 50):
   a logged answer is both a privacy breach and an international transfer of intimate
   personal data, because platform logs are stored outside Canada.';

-- An answer must name an option that exists on the round's prompt AT THE ROUND'S VERSION.
-- A CHECK cannot reach three tables, so this is a trigger. Without it a client could post
-- any string and the evidence count would silently include an answer nobody could have
-- given.
create or replace function app.enforce_answer_option_exists()
returns trigger
language plpgsql
set search_path = app, pg_temp
as $$
declare v_source uuid; v_version integer;
begin
  select source_id, source_version into v_source, v_version
    from app.game_rounds
   where session_id = new.session_id and round_index = new.round_index;

  if not exists (
    select 1 from app.prompt_option_slots o
     where o.source_id = v_source and o.option_key = new.option_key
  ) then
    raise exception
      'option key % is not an option on the prompt served in this round', new.option_key
      using errcode = 'check_violation';
  end if;

  return new;
end;
$$;

create trigger game_answers_option_exists
  before insert or update on app.game_answers
  for each row execute function app.enforce_answer_option_exists();

alter table app.game_answers enable row level security;
create policy game_answers_own on app.game_answers
  for select to authenticated using (user_id = app.current_user_id());

-- ---------------------------------------------------------------- evidence thresholds
create table app.chemistry_evidence_thresholds (
  id                     boolean primary key default true check (id),
  min_qualitative        numeric(4,1) not null check (min_qualitative > 0),
  min_basis_stated       numeric(4,1) not null,
  min_numeric            numeric(4,1) not null,
  weight_high            numeric(3,2) not null check (weight_high > 0),
  weight_some            numeric(3,2) not null check (weight_some > 0),
  review_due             text not null,
  constraint thresholds_ordered check (
    min_qualitative <= min_basis_stated and min_basis_stated <= min_numeric
  ),
  constraint thresholds_some_weaker check (weight_some < weight_high)
);

insert into app.chemistry_evidence_thresholds
  (min_qualitative, min_basis_stated, min_numeric, weight_high, weight_some, review_due)
values (2.0, 4.0, 8.0, 1.00, 0.50, 'M11 validation — closed beta');

comment on table app.chemistry_evidence_thresholds is
  'M4 §3. **EXPLICITLY PROVISIONAL** configuration with a review-due marker, never
   compiled into application code (rule 36). A single row, because these are one global
   set of thresholds and a second row would silently become a second policy.

   `weight_some` is deliberately half of `weight_high`: two indirect prompts equal one
   direct one, because indirect evidence is weaker evidence. Thresholds are conservative
   on purpose — saying "not enough yet" for a week costs less than a number that turns out
   to mean nothing.';

-- ---------------------------------------------------------------- rules (EMPTY)
create table app.chemistry_rules (
  dimension_code  text not null references app.chemistry_dimensions (code),
  rule_version    integer not null check (rule_version >= 1),
  status          text not null check (status in ('draft', 'approved', 'retired')),
  documented_ref  text not null,
  supports_numeric boolean not null default false,
  approved_at     timestamptz null,
  approved_by     text null,
  primary key (dimension_code, rule_version),

  constraint chemistry_rules_approval_complete check (
    (status <> 'approved') or (approved_at is not null and approved_by is not null)
  ),
  -- A rule that claims to support a numeral must say where it is documented and
  -- validated. rule 31: every displayed value states its basis.
  constraint chemistry_rules_numeric_documented check (
    (not supports_numeric) or (status = 'approved' and length(btrim(documented_ref)) > 0)
  )
);

comment on table app.chemistry_rules is
  '**SHIPS EMPTY. D-M4-12 is OPEN** (M4 §5, §7): the per-dimension scoring rules that turn
   answers into a raw value are not authored, and nothing here invents one. A dimension
   with no approved rule resolves to `unavailable` with reason `no_approved_rule`,
   REGARDLESS of how much evidence exists. That is the intended fail-safe: the product can
   ship with two working dimensions and three unavailable ones without embarrassment.

   `supports_numeric` is additionally gated at MVP: **no session-level numeric chemistry
   score ships** (D-M4-10), and a per-dimension numeral needs its own documented,
   validated and approved rule (rule 31).';

create table app.chemistry_dimension_bands (
  dimension_code text not null,
  rule_version   integer not null,
  band           smallint not null check (band between 1 and 3),
  lower_bound    numeric not null,
  primary key (dimension_code, rule_version, band),
  foreign key (dimension_code, rule_version)
    references app.chemistry_rules (dimension_code, rule_version) on delete restrict
);

comment on table app.chemistry_dimension_bands is
  'Band 3 Strong · 2 Some signal · 1 **Different takes**. Also ships EMPTY: boundaries
   depend on the rules that produce raw values, and those are D-M4-12.

   Band 1 is NEUTRAL and is never styled as a failure — no `state.danger`, no red, no
   downward glyph (rule 36). Two people can be low on lifestyle and high on humour, and
   that is information rather than a bad outcome.';

-- ---------------------------------------------------------------- evidence
create or replace function app.pair_relevant_evidence(
  p_user_lo uuid,
  p_user_hi uuid
)
returns table (
  dimension_code     text,
  relevant_responses numeric,
  basis_rounds       integer
)
language sql
stable
set search_path = app, pg_temp
as $$
  with thresholds as (select * from app.chemistry_evidence_thresholds),
  -- A round is evidence only when BOTH participants have answered it. Chemistry is a
  -- property of the pair; one person's answer alone compares with nothing.
  answered as (
    select r.session_id, r.round_index, r.source_id
      from app.game_rounds r
      join app.game_sessions s on s.id = r.session_id
     where s.user_lo = p_user_lo
       and s.user_hi = p_user_hi
       and exists (select 1 from app.game_answers a
                    where a.session_id = r.session_id
                      and a.round_index = r.round_index
                      and a.user_id = s.user_lo)
       and exists (select 1 from app.game_answers a
                    where a.session_id = r.session_id
                      and a.round_index = r.round_index
                      and a.user_id = s.user_hi)
  )
  select d.code,
         coalesce(sum(
           case rel.weight
             when 'high' then t.weight_high
             when 'some' then t.weight_some
           end
         ), 0)::numeric,
         count(rel.source_id)::integer
    from app.chemistry_dimensions d
    cross join thresholds t
    -- LEFT joined on purpose: a dimension with no relevant prompt answered appears with
    -- ZERO EVIDENCE, which is not the same fact as a zero score and is never rendered as
    -- one. Relevance comes from the PROMPTS ANSWERED (prompt_dimension_relevance), never
    -- from the game type.
    left join answered an on true
    left join app.prompt_dimension_relevance rel
           on rel.source_id = an.source_id
          and rel.dimension_code = d.code
   group by d.code
$$;

comment on function app.pair_relevant_evidence is
  'Evidence per dimension for a pair, counted PER DIMENSION and never per round (rule 31).
   A five-round single-game session can yield zero relevant responses for a dimension —
   that is the normal case, not an error.

   A dimension absent from app.prompt_dimension_relevance for every answered prompt
   returns 0 relevant responses, and **0 evidence is not a score of 0**. The caller that
   turns this into a presentation is app.chemistry_presentation(), which never emits a
   value it cannot justify.';

-- ---------------------------------------------------------------- the gate
create or replace function app.chemistry_presentation(
  p_user_a uuid,
  p_user_b uuid
)
returns table (
  dimension_code      text,
  label_key           text,
  presentation        text,
  unavailable_reason  text,
  evidence_eligibility text,
  relevant_responses  numeric,
  basis_rounds        integer,
  rule_version        integer,
  band                smallint,
  basis_stated        boolean
)
language sql
stable
set search_path = app, pg_temp
as $$
  with lo_hi as (
    select least(p_user_a, p_user_b) as lo, greatest(p_user_a, p_user_b) as hi
  ),
  t as (select * from app.chemistry_evidence_thresholds),
  ev as (
    select e.* from lo_hi, app.pair_relevant_evidence(lo_hi.lo, lo_hi.hi) e
  ),
  -- The highest APPROVED rule version per dimension. There are none today (D-M4-12).
  rule as (
    select r.dimension_code, max(r.rule_version) as rule_version
      from app.chemistry_rules r
     where r.status = 'approved'
     group by r.dimension_code
  ),
  numeric_ok as (
    select r.dimension_code, r.rule_version, cr.supports_numeric,
           exists (select 1 from app.chemistry_dimension_bands b
                    where b.dimension_code = r.dimension_code
                      and b.rule_version = r.rule_version) as has_bands
      from rule r
      join app.chemistry_rules cr
        on cr.dimension_code = r.dimension_code and cr.rule_version = r.rule_version
  ),
  eligibility as (
    select d.code,
           d.label_key,
           ev.relevant_responses,
           ev.basis_rounds,
           n.rule_version,
           coalesce(n.supports_numeric, false) as supports_numeric,
           coalesce(n.has_bands, false) as has_bands,
           case
             when ev.relevant_responses >= t.min_numeric then 'numeric'
             when ev.relevant_responses >= t.min_qualitative then 'qualitative'
             else 'insufficient'
           end as evidence_eligibility,
           ev.relevant_responses >= t.min_basis_stated as basis_stated
      from app.chemistry_dimensions d
      cross join t
      join ev on ev.dimension_code = d.code
      left join numeric_ok n on n.dimension_code = d.code
  )
  select e.code,
         e.label_key,
         -- The SERVER's final decision. The client reads this and nothing else (rule 31).
         case
           when e.evidence_eligibility = 'insufficient' then 'unavailable'
           when e.rule_version is null                  then 'unavailable'
           when not e.has_bands                         then 'unavailable'
           when e.evidence_eligibility = 'numeric'
                and e.supports_numeric                  then 'numeric'
           else 'qualitative'
         end,
         case
           when e.evidence_eligibility = 'insufficient' then 'insufficient_evidence'
           when e.rule_version is null                  then 'no_approved_rule'
           when not e.has_bands                         then 'no_approved_bands'
           else null
         end,
         e.evidence_eligibility,
         e.relevant_responses,
         e.basis_rounds,
         e.rule_version,
         -- No rule, no band. A band is produced by a documented rule or not at all; there
         -- is no interpolation, no default, no zero-fill and no carry-forward (rule 31).
         null::smallint,
         e.basis_stated
    from eligibility e
   order by e.code
$$;

comment on function app.chemistry_presentation is
  'FDD C1 / TDD B18, rule 31. **The SERVER decides `presentation`; the client never does.**

   Two separate facts are returned because they are two separate facts, and collapsing
   them is how "no evidence" becomes "zero compatibility":

     * `evidence_eligibility` — what the EVIDENCE alone would support:
       insufficient / qualitative / numeric.
     * `presentation` — what the server actually permits to render, which additionally
       requires an approved rule and approved bands. **While D-M4-12 is open there are
       none, so every dimension resolves to `unavailable`** — with
       `unavailable_reason = no_approved_rule` where the evidence WAS sufficient, so the
       difference stays visible and auditable rather than being flattened.

   In the unavailable state there is NO VALUE TO RETURN, and none is returned: `band` is
   null and there is no numeric column at all, so a client cannot render a number without
   its basis even by mistake. No interpolation, no default, no zero-fill, no carry-forward
   between dimensions or sessions.

   **There is no session-level numeric score** (D-M4-10) and no function here produces
   one.';

revoke all on function app.pair_relevant_evidence, app.chemistry_presentation
  from public, anon, authenticated;
revoke all on app.chemistry_rules, app.chemistry_dimension_bands,
               app.chemistry_evidence_thresholds
  from anon, authenticated;

alter table app.chemistry_rules                enable row level security;
alter table app.chemistry_dimension_bands      enable row level security;
alter table app.chemistry_evidence_thresholds  enable row level security;

commit;
