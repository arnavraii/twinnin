-- wiml_prompts.sql — DEV FIXTURE prompts for Who Is More Likely.
--
-- **These are fixtures, not catalogue content**, and they are labelled so in the
-- columns that record provenance: `approved_by` and `reviewed_by` are
-- `m7-wiml-fixture`, exactly as the existing Would You Rather and Chemistry Cards
-- fixtures are labelled. Nothing here is a contribution to the real catalogue.
--
-- **Rule 39 is not bent by this file.** Prompt authoring is never automated
-- end-to-end and human review is mandatory before `reviewed` status. The real
-- catalogue for this game remains UNAUTHORED and is the parallel workstream's
-- (`WORKSTREAM-Prompt-Catalogue.md`); its readiness is coverage and quality,
-- never a count (rule 49). What this file does is make the renderer reachable on
-- a device, which is a verification need, not an authoring one — the same role
-- `m7-wyr-fixture` already plays.
--
-- **There are no option labels here, and that is the design.** The stored answer
-- is the key, `self` or `counterparty`, and keys are what scoring compares
-- (rule 10). `who_is_more_likely` carries a null `option_budget` — the schema's
-- existing statement that its answer is a participant rather than a string
-- (M4 §3.5) — so the two slots carry keys and nothing else. The names a player
-- reads are supplied by the renderer from authoritative session state.
-- Participant names are deliberately NOT authored into the catalogue: a
-- display-name change must never alter what a historical answer meant.

begin;

do $$
declare
  v_id uuid;
  r record;
begin
  for r in
    select * from (values
      ('text first after a good date',
       'écrire en premier après une bonne soirée', 'icebreaker'),
      ('suggest somewhere neither of you has been',
       'proposer un endroit où ni l''un ni l''autre n''est allé', 'icebreaker'),
      ('remember the other''s coffee order',
       'se rappeler la commande de café de l''autre', 'icebreaker'),
      ('talk to a stranger in a queue',
       'engager la conversation avec un inconnu dans une file', 'icebreaker'),
      ('change the plan an hour before',
       'changer le plan une heure avant', 'icebreaker'),
      ('say what they actually think of a film',
       'dire ce qu''ils pensent vraiment d''un film', 'icebreaker'),
      ('stay out later than planned',
       'rester dehors plus tard que prévu', 'romantic'),
      ('admit they looked the other one up first',
       'admettre avoir cherché l''autre en ligne d''abord', 'romantic'),
      ('make the first move',
       'faire le premier pas', 'flirty'),
      ('say it out loud before the other does',
       'le dire à voix haute avant l''autre', 'chemistry')
    ) as t(en, fr, level)
  loop
    insert into app.prompt_sources
      (game_type, intensity_level, option_structure, safety_class,
       status, approved_at, approved_by)
    values ('who_is_more_likely', r.level::app.intensity_level, 'avatar_pick',
            case when r.level in ('flirty','chemistry') then 'suggestive'
                 else 'general' end::app.prompt_safety_class,
            'approved', now(), 'm7-wiml-fixture')
    returning id into v_id;

    -- TWO SLOTS, always the same two, and `is_correct_for` stays null: this is a
    -- preference game and has no correct option. Slot order is the only thing
    -- that differs between them, and the renderer does not use it — it matches
    -- on the key.
    insert into app.prompt_option_slots (source_id, slot_index, option_key)
    values (v_id, 0, 'self'), (v_id, 1, 'counterparty');

    insert into app.prompt_renderings
      (source_id, source_version, locale, prompt_text, status,
       reviewed_by, reviewed_at)
    values
      (v_id, 1, 'en-CA', 'Who is more likely to ' || r.en || '?', 'reviewed',
       'm7-wiml-fixture', now()),
      (v_id, 1, 'en-US', 'Who is more likely to ' || r.en || '?', 'reviewed',
       'm7-wiml-fixture', now()),
      (v_id, 1, 'fr-CA', 'Qui est le plus susceptible de ' || r.fr || '?',
       'reviewed', 'm7-wiml-fixture', now());

    -- NO OPTION RENDERINGS, deliberately. `who_is_more_likely` has a null
    -- `option_budget`, which is the schema's existing statement that this game's
    -- answer is a participant rather than a string (M4 §3.5) — and the budget
    -- trigger refuses an option label for exactly that reason. The two slots
    -- above carry the KEYS, which is what an answer is validated against; the
    -- names the player reads are supplied by the renderer from authoritative
    -- session state and never stored here.
  end loop;
end;
$$;

commit;
