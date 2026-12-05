/**
 * profile-prompts — the prompt catalogue in the caller's language, and the caller's OWN answers (owner, 2026-12-04;
 * 0126). A question's French is served only to an fr-CA account and only where a French text exists; `text_locale`
 * says which language the text is actually in (rule 9 — an English text is never passed off as French).
 *
 * **Answers are never logged** (rule 50 names prompt responses): only counts leave in the log.
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
import { log } from "../_shared/log.ts";

serve(
  // Before discoverability, like every part of building a profile.
  { name: "profile-prompts", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");

    const questions = await db.query<{ code: string; text: string; text_locale: string }>(
      `select q.code,
              case when u.locale = 'fr-CA' and q.text_fr is not null then q.text_fr else q.text_en end as text,
              case when u.locale = 'fr-CA' and q.text_fr is not null then 'fr-CA' else 'en' end as text_locale
         from app.profile_prompt_questions q
         join app.users u on u.id = $1
        where q.active
        order by q.position`,
      [caller.userId],
    );
    const answers = await db.query<{ question_code: string; answer: string }>(
      `select question_code, answer from app.profile_prompt_answers where user_id = $1 order by position`,
      [caller.userId],
    );

    // The REVISION the editor loaded (0127): a save from a stale editor is refused rather than overwriting a newer one.
    const rev = await db.query<{ r: string }>(`select app.prompt_revision($1::uuid) as r`, [caller.userId]);

    log.info("profile.prompts_listed", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      count: answers.length,
    });

    return json({
      maximum: 3,
      revision: rev[0]?.r ?? null,
      questions,
      answers: answers.map((a) => ({ question: a.question_code, answer: a.answer })),
    });
  },
);
