-- 0126_profile_prompts.sql — PROFILE PROMPTS (owner, 2026-12-04: "Build profile prompts").
--
-- A person may answer up to THREE questions from a small catalogue; their answers appear in their Discover profile
-- story between photos (M3 §2.9 planned "a prompt answer set as a Fraunces quote"; until now no such data existed).
--
-- TWO TABLES, KEPT APART ON PURPOSE.
--   * `app.profile_prompt_questions` — the CATALOGUE. Content, not personal data: a stable code, the English text and
--     a French DRAFT. The questions are DEV DRAFTS written for the owner's review: `status = 'draft'` until the owner
--     approves the wording (the French is never presented as reviewed — the fr-CA ledger is the only record of review).
--     Retire a question (`active = false`); never delete one somebody may have answered.
--   * `app.profile_prompt_answers` — PERSONAL DATA (retention category `profile`, like the bio). The person's own
--     words, shown to people the feed already lets see them. Never scored, never analysed, never logged (rule 50:
--     prompt responses are named in the logging rule), never machine-translated (rule 9).
--
-- The domain function is the only writer (rule 42). Discover serves answers only for candidates the feed has already
-- decided the viewer may see.

begin;

create table app.profile_prompt_questions (
  code      text primary key check (code ~ '^[a-z][a-z0-9_]{1,40}$'),
  text_en   text not null check (length(text_en) between 3 and 80),
  -- A DRAFT until reviewed through the fr-CA ledger; never machine translation presented as reviewed (rule 9).
  text_fr   text check (text_fr is null or length(text_fr) between 3 and 100),
  position  smallint not null,
  active    boolean not null default true,
  -- `draft` until the product owner approves the wording.
  status    text not null default 'draft' check (status in ('draft', 'approved')),
  created_at timestamptz not null default now()
);

comment on table app.profile_prompt_questions is
  'Profile prompt CATALOGUE (owner, 2026-12-04). Content, not personal data. Questions are DEV drafts until the owner
   approves them (`status`); French is a draft until reviewed in the fr-CA ledger.';

create table app.profile_prompt_answers (
  user_id        uuid not null references app.users(id) on delete cascade,
  question_code  text not null references app.profile_prompt_questions(code),
  answer         text not null check (length(answer) between 1 and 150 and answer = btrim(answer)),
  position       smallint not null check (position between 0 and 2),
  updated_at     timestamptz not null default now(),
  primary key (user_id, question_code),
  unique (user_id, position)
);

comment on table app.profile_prompt_answers is
  'A person''s answers to profile prompts (at most three). PERSONAL DATA, retention category `profile`. Shown only to
   people the feed lets see them; never scored, analysed, logged or machine-translated.';

alter table app.profile_prompt_questions enable row level security;
alter table app.profile_prompt_answers enable row level security;
revoke all on app.profile_prompt_questions from anon, authenticated;
revoke all on app.profile_prompt_answers from anon, authenticated;
-- Defence in depth only (rule 42): the domain function is the writer.
create policy profile_prompt_answers_owner_reads on app.profile_prompt_answers
  for select using (user_id = app.current_user_id());

-- ---------------------------------------------------------------- the catalogue (DEV drafts for owner review)
insert into app.profile_prompt_questions (code, text_en, text_fr, position) values
  ('ideal_sunday',   'My ideal Sunday looks like',          'Mon dimanche idéal ressemble à',                1),
  ('ask_me_about',   'Ask me about',                        'Posez-moi des questions sur',                    2),
  ('beat_you_at',    'A game I''d beat you at',             'Un jeu où je vous battrais',                     3),
  ('green_flag',     'A green flag I look for',             'Un signe positif que je recherche',              4),
  ('small_joy',      'A small thing that makes my day',     'Une petite chose qui illumine ma journée',       5),
  ('best_trip',      'The best trip I''ve taken',           'Le plus beau voyage que j''ai fait',             6),
  ('learning_now',   'Something I''m learning right now',   'Ce que j''apprends en ce moment',                7),
  ('go_to_order',    'My go-to order',                      'Ma commande habituelle',                         8),
  ('harmless_take',  'My most harmless hot take',           'Mon opinion tranchée la plus inoffensive',       9),
  ('first_date',     'A first date I''d love',              'Un premier rendez-vous qui me plairait',        10),
  ('rewatch',        'A show I''ll always rewatch',         'Une série que je revois toujours',              11),
  ('weekend_plan',   'This weekend you''ll find me',        'Ce week-end, vous me trouverez',                12);

-- ---------------------------------------------------------------- the only writer
create or replace function app.set_profile_prompts(p_user_id uuid, p_answers jsonb)
returns integer
language plpgsql
security definer
set search_path = app, pg_temp
as $$
declare
  v_n integer;
  e   jsonb;
  i   integer := 0;
  v_answer text;
begin
  if p_answers is null or jsonb_typeof(p_answers) <> 'array' then
    raise exception 'answers_invalid' using errcode = 'invalid_parameter_value';
  end if;
  v_n := jsonb_array_length(p_answers);
  if v_n > 3 then
    raise exception 'answers_invalid' using errcode = 'invalid_parameter_value';
  end if;
  -- Each question once, each from the ACTIVE catalogue, each answer 1-150 characters after trimming.
  if (select count(distinct x ->> 'question') from jsonb_array_elements(p_answers) x) <> v_n then
    raise exception 'answers_invalid' using errcode = 'invalid_parameter_value';
  end if;
  if exists (select 1 from jsonb_array_elements(p_answers) x
              where not exists (select 1 from app.profile_prompt_questions q
                                 where q.code = x ->> 'question' and q.active)
                 or length(btrim(coalesce(x ->> 'answer', ''))) not between 1 and 150) then
    raise exception 'answers_invalid' using errcode = 'invalid_parameter_value';
  end if;

  -- The whole set is replaced: what the person sees on their screen is exactly what is stored.
  delete from app.profile_prompt_answers where user_id = p_user_id;
  for e in select * from jsonb_array_elements(p_answers) loop
    v_answer := btrim(e ->> 'answer');
    insert into app.profile_prompt_answers (user_id, question_code, answer, position)
    values (p_user_id, e ->> 'question', v_answer, i);
    i := i + 1;
  end loop;
  return v_n;
end;
$$;

revoke all on function app.set_profile_prompts(uuid, jsonb) from public, anon, authenticated;

comment on function app.set_profile_prompts is
  'Replaces the caller''s profile prompt answers (0-3), validated against the active catalogue (owner, 2026-12-04).';

-- ---------------------------------------------------------------- privacy registers (suites 420, 450)
insert into privacy.table_inventory (table_name, personal, subject, data_category, purpose, on_user_delete, disposition)
values
  ('app.profile_prompt_questions', false, 'none', null,
   'configuration, catalogue or policy data; holds no person''s data', 'not_linked', 'not_applicable'),
  ('app.profile_prompt_answers', true, 'user', 'profile',
   'a person''s answers to profile prompts, shown on their profile', 'cascade', 'pending_policy');

insert into privacy.export_rules (table_name, mode, own_filter, columns, reason) values
  ('app.profile_prompt_answers', 'own_rows', 't.user_id = $1', array['question_code', 'answer', 'position', 'updated_at'],
   'their own prompt answers');

commit;
