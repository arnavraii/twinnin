-- 0030_option_parity_where_options_exist.sql
--
-- M7 · G5. A latent defect, found by the first renderer that needed it.
--
-- THE DEFECT. Two correct rules that could not both be satisfied:
--
--   * `app.enforce_rendering_budget()` REFUSES an option rendering for a game whose
--     `option_budget` is null, and its own comment names the two: "A game with no option
--     budget (Red/Green Flag, Who Is More Likely) has no option renderings to bound."
--     That is right. M4 §3.5 says it plainly — the answer is a participant, "so there
--     are no option strings".
--
--   * `app.servable_prompt_sources()` requires a `reviewed` option rendering for EVERY
--     option slot in EVERY required locale, unconditionally.
--
-- So a Who Is More Likely prompt could not be made servable: the parity check demanded
-- option labels and the budget trigger refused to accept them. **Neither game could ever
-- have served a round**, and nothing noticed, because the catalogue held only
-- `would_you_rather` and `chemistry_cards` — both of which do have option strings. The
-- first fixture written for the balance hit it immediately.
--
-- THE FIX, and what is NOT being relaxed. Parity exists because "a prompt whose third
-- option is untranslated is unservable, not servable with two options" (rule 35, FDD
-- A2.1). That reasoning is about TEXT: a rendered string one participant cannot read.
-- Where the options carry no text there is no string to be missing, and the requirement
-- is vacuous rather than lenient. So the check now applies where the game HAS option
-- strings, and the test of that is the existing configuration — `option_budget is not
-- null` — rather than a game name in a predicate (rule 7).
--
-- Prompt-text parity is untouched and still absolute for every game.
--
-- WHAT THIS IS NOT (product owner, 2026-11-10, recorded with the approval).
--
-- **This does not establish a general exception allowing untranslated textual catalogue
-- options.** The exception exists for exactly one reason: Who Is More Likely's choices
-- are stable SEMANTIC participant keys — `self` and `counterparty` — whose human-readable
-- presentation is resolved at runtime from authoritative session state, so there is no
-- authored string that could be out of parity. Any game whose options carry text keeps
-- the full requirement, and `option_budget is not null` is the test of which is which.
--
-- A future game that acquires option strings acquires option parity with them, by
-- configuration and without touching this function. A future attempt to serve
-- untranslated option TEXT by removing a budget row would be a parity breach wearing
-- this exception's clothes, and `tests/sql/210_participant_pick_servability.sql` §C is
-- the control that catches it: a half-translated Would You Rather prompt must stay
-- unservable.
--
-- Forward-only: 0024's definition is not edited, it is replaced (rule 53).

begin;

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
    join app.game_char_budgets b on b.game_type = s.game_type
   where s.game_type = p_game_type
     and s.status = 'approved'
     and s.superseded_by is null
     -- the source is authored at or below the session's level
     and s.intensity_level <= p_intensity
     -- and its safety class permits that level, and the class is servable at all
     and c.servable
     and p_intensity <= c.max_intensity
     -- at least one option slot, or there is nothing to answer. Still required for
     -- every game: a participant-pick prompt has two slots carrying the KEYS `self`
     -- and `counterparty`, which is what an answer is validated against, even though
     -- neither slot carries a label.
     and exists (
       select 1 from app.prompt_option_slots o where o.source_id = s.id
     )
     -- PARITY, as a join rather than a promise (FDD A2.1): a reviewed rendering at THIS
     -- version for EVERY required locale. Absolute, every game, unchanged.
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
     -- ...and for every option slot in every required locale, WHERE THE OPTIONS CARRY
     -- TEXT. A null `option_budget` is the existing declaration that this game's options
     -- have no labels (M4 §3.5); where there is no string there is none to be missing.
     -- This is not a relaxation of parity, it is parity applied to what parity is about.
     and (
       b.option_budget is null
       or not exists (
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
     )
$$;

comment on function app.servable_prompt_sources is
  'The only way a prompt is chosen. Returns the EMPTY SET rather than a fallback when
   parity is not met (rule 35) — prompt-text parity binds every game absolutely, and
   option-label parity binds every game whose options carry text. A game with a null
   option_budget answers with a participant rather than a string (M4 §3.5), so it has no
   option labels to be out of parity; 0030 corrected a version of this function that
   required them anyway and so could never serve Who Is More Likely or Red/Green Flag.';

commit;
