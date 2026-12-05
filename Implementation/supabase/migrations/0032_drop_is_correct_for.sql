-- 0032_drop_is_correct_for.sql
--
-- M7 · G3 decision 2. The CONTRACT step of the Guess Me round model: 0031 expanded, this
-- removes the column the new model replaces. Destructive DDL, alone in its own migration
-- (rule 53). Approved explicitly by the product owner, 2026-11-11, as a renderer-required
-- domain correction under rule 78.
--
-- WHAT IS REMOVED. `app.prompt_option_slots.is_correct_for` — a nullable pointer from an
-- option slot to a prompt source, added in 0024 as a placeholder for "the correct answer"
-- of a guessing game.
--
-- WHY IT CANNOT STAY. Guess Me has no catalogue-level correct answer. The truth of a round
-- is the SUBJECT's own answer: participant-specific, per round, and unknown until that
-- participant gives it. A column on an option slot is authored once for every pair who
-- will ever see the prompt, so it cannot express that relationship at any value. Keeping
-- it would leave a schema that says a prompt option can be "correct" — which is false for
-- every game in the catalogue and is precisely the framing rule 24 rules out. The truth
-- now lives where it is actually recorded: `app.game_rounds.subject_user_id` (0031) plus
-- the subject's ordinary row in `app.game_answers`.
--
-- PROOF OF NON-USE, taken before the drop. A search of `Implementation/` for
-- `is_correct_for` returned its definition and comment in 0024, and one explanatory
-- comment in `tests/hosted/wiml_prompts.sql`. No domain function, edge function, SQL
-- suite, hosted suite or client file reads or writes it. `tests/sql/220_guess_me_subject`
-- §H asserts the same thing against the live catalog — no function body mentions it —
-- BEFORE asserting the column is gone, and it was NULL in every row of every environment
-- because nothing ever wrote it.

begin;

alter table app.prompt_option_slots drop column is_correct_for;

commit;
