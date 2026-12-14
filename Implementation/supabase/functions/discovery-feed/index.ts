/**
 * discovery-feed — DS-01 candidates.
 *
 * **It widens rather than reporting nobody** (CR-040). The actor's own
 * `max_distance_km` is searched first, always; only when that finds nothing does
 * `app.discovery_feed_expanding` step out through the configured ladder to its
 * ceiling. Widening relaxes distance and nothing else — not eligibility, not a
 * ceiling, not age or gender, and not an already-made decision.
 *
 * A widened candidate is **never passed off as a near one**: `beyond_preference`
 * travels with each candidate so the surface can say so even where the candidate
 * hides their band, and `searched_km` is the actor's OWN search radius — a fact
 * about their search, never a distance to anybody.
 *
 * Gated on age eligibility (rule 63). An account that is not `eligible` gets an **empty
 * feed**, not an error: a refusal shaped differently from "nobody nearby" would tell a
 * caller which accounts are gated (TDD E2).
 *
 * What leaves this endpoint, and what never does:
 *
 *   * **Never** a coordinate, a cell index or a distance in metres (rule 43). A candidate
 *     carries an i18n band KEY, which the client renders; the client is not told how far
 *     away anyone is, only which band they fall in.
 *   * **Never** the counterparty's jurisdiction. The pair ceiling is the only thing
 *     derived from it that the client needs, and the code itself would narrow a user's
 *     location far below the band we are careful to serve.
 *   * The ceiling is the **pair** ceiling — stricter of the two (rule 11) — never the
 *     caller's own.
 *   * Their INTERESTS (owner, 2026-12-04; M3 §2.9's interest passage): approved taxonomy labels in the caller's
 *     language and whether the caller chose the same one. Never a compatibility number derived from them (rule 31).
 *   * Their PROFILE PROMPT answers (0126): the question in the caller's language and the person's own words.
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
import { log, logError } from "../_shared/log.ts";

serve(
  { name: "discovery-feed", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "GET" && req.method !== "POST") {
      throw Errors.invalid("method_not_allowed");
    }

    const url = new URL(req.url);
    const raw = Number.parseInt(url.searchParams.get("limit") ?? "20", 10);
    const limit = Number.isFinite(raw) ? Math.min(Math.max(raw, 1), 50) : 20;

    let rows: Array<{
      subject_id: string;
      display_name: string;
      birth_date: string | Date;
      bio: string | null;
      distance_band: string | null;
      effective_ceiling: string;
      policy_a_version: number;
      policy_b_version: number;
      beyond_preference: boolean;
      searched_km: number;
    }> = [];

    try {
      rows = await db.callFn("app.discovery_feed_expanding", {
        p_actor: caller.userId,
        p_limit: limit,
      });
    } catch (err) {
      logError("discovery.feed_failed", err, {
        user_id: caller.userId,
        correlation_id: caller.correlationId,
      });
      throw Errors.internal();
    }

    // Jurisdiction- and locale-segmented analytics (M0 6.1). A count, nothing else —
    // no user id, and the signature of `record_metric` could not accept one anyway.
    try {
      await db.callFn("app.record_metric", {
        p_metric: "discovery.feed_served",
        p_jurisdiction: caller.jurisdictionCode,
        p_locale: caller.locale,
        p_count: 1,
      });
    } catch {
      // A metrics failure must never fail a user's feed. It is a counter.
    }

    log.info("discovery.feed_served", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
      count: rows.length,
      // The radius is the actor's own filter, not a position: loggable, and
      // worth logging, because "we had to go to the ceiling" is the signal that
      // a region has no density.
      searched_km: rows.length > 0 ? rows[0].searched_km : null,
    });

    // INTERESTS on the profile story (M3 §2.9, "a passage of interests"; owner, 2026-12-04). Only for the people
    // this feed just decided the caller may see — never a lookup by an id the client names. Labels in the CALLER's
    // language, as `interests-list` serves them, and `shared` where the caller chose the same tag: a fact about two
    // selections, never a score. Opaque codes only reach the log (as a count).
    const interestsBy = new Map<string, { code: string; label: string; label_locale: string; shared: boolean }[]>();
    if (rows.length > 0) {
      const tags = await db.query<{
        user_id: string;
        code: string;
        label: string;
        label_locale: string;
        shared: boolean;
      }>(
        `select i.user_id, t.code,
                case when u.locale = 'fr-CA' and t.label_fr is not null then t.label_fr else t.label_en end as label,
                case when u.locale = 'fr-CA' and t.label_fr is not null then 'fr-CA' else 'en' end as label_locale,
                exists (select 1 from app.profile_interests mine
                         where mine.user_id = $1 and mine.tag_code = i.tag_code) as shared
           from app.profile_interests i
           join app.interest_tags t on t.code = i.tag_code and t.active
           join app.users u on u.id = $1
          where i.user_id = any($2::uuid[])
          order by i.user_id, shared desc, label`,
        [caller.userId, rows.map((r) => r.subject_id)],
      );
      for (const t of tags) {
        const list = interestsBy.get(t.user_id) ?? [];
        list.push({ code: t.code, label: t.label, label_locale: t.label_locale, shared: t.shared === true });
        interestsBy.set(t.user_id, list);
      }
    }

    // PROFILE PROMPTS (owner, 2026-12-04; 0126): the question in the VIEWER's language and the person's own answer, in
    // their order — only for the people this feed just decided the viewer may see. Never logged (rule 50).
    const promptsBy = new Map<string, { question: string; question_locale: string; answer: string }[]>();
    if (rows.length > 0) {
      const answers = await db.query<{
        user_id: string;
        question: string;
        question_locale: string;
        answer: string;
      }>(
        `select a.user_id,
                case when u.locale = 'fr-CA' and q.text_fr is not null then q.text_fr else q.text_en end as question,
                case when u.locale = 'fr-CA' and q.text_fr is not null then 'fr-CA' else 'en' end as question_locale,
                a.answer
           from app.profile_prompt_answers a
           join app.profile_prompt_questions q on q.code = a.question_code and q.active
           join app.users u on u.id = $1
          where a.user_id = any($2::uuid[])
          order by a.user_id, a.position`,
        [caller.userId, rows.map((r) => r.subject_id)],
      );
      for (const a of answers) {
        const list = promptsBy.get(a.user_id) ?? [];
        list.push({ question: a.question, question_locale: a.question_locale, answer: a.answer });
        promptsBy.set(a.user_id, list);
      }
    }

    // SECRET SPARK TEASER (0127): only WHETHER the person has an approved private photo — never anything about it.
    const sparkSet = new Set<string>();
    if (rows.length > 0) {
      const has = await db.query<{ user_id: string }>(
        `select u as user_id from unnest($1::uuid[]) u where app.has_secret_spark(u)`,
        [rows.map((r) => r.subject_id)],
      );
      for (const h of has) sparkSet.add(h.user_id);
    }

    // ABOUT YOU (CR-079): ONLY the values each person chose to show, read through the one function that enforces it.
    // Never a hidden value, the matching category, a birth date or "Interested in". Never logged (rule 50).
    const detailsBy = new Map<string, Record<string, unknown>>();
    if (rows.length > 0) {
      const shown = await db.query<{ user_id: string; details: Record<string, unknown> }>(
        `select user_id, details from app.public_profile_details($1::uuid[])`,
        [rows.map((r) => r.subject_id)],
      );
      for (const s of shown) detailsBy.set(s.user_id, s.details ?? {});
    }

    return json({
      candidates: rows.map((r) => ({
        id: r.subject_id,
        display_name: r.display_name,
        // The AGE, computed server-side from the birth date. The birth date itself does
        // not leave: it is a stronger identifier than the number anyone needs.
        age: ageFrom(r.birth_date),
        bio: r.bio,
        // An i18n key such as "distance.under_5km". Null means not shown — either we do
        // not know, or the candidate chose to hide it (D-M5-10). The client renders both
        // the same way and is told nothing about which it was.
        distance_band: r.distance_band,
        // The PAIR ceiling (rule 11).
        effective_ceiling: r.effective_ceiling,
        // TRUE where this person is outside the distance the actor asked for.
        // Separate from `distance_band` on purpose: a candidate who hides their
        // band has no band, and would otherwise be rendered as though they were
        // next door.
        beyond_preference: r.beyond_preference === true,
        // Their interests (see above), shared ones first.
        interests: interestsBy.get(r.subject_id) ?? [],
        // Their prompt answers (see above), in their order.
        prompts: promptsBy.get(r.subject_id) ?? [],
        // A locked teaser may show; nothing about the image ever leaves here.
        secret_spark: sparkSet.has(r.subject_id),
        // Only what they chose to show (CR-079).
        details: detailsBy.get(r.subject_id) ?? {},
      })),
      // The radius that produced this result, in km. The ACTOR'S own search
      // radius — not a distance to any candidate — so the surface can say it
      // looked further out instead of saying there is nobody.
      searched_km: rows.length > 0 ? rows[0].searched_km : null,
      // The policy versions behind the decision, so a support question can be answered
      // without guessing which policy was in force (rule 45).
      policy_versions: rows.length > 0
        ? { a: rows[0].policy_a_version, b: rows[0].policy_b_version }
        : null,
    });
  },
);

/** Whole years, UTC. The client never computes an age, and never receives a birth date. */
function ageFrom(value: string | Date): number | null {
  // THE DRIVER RETURNS A `date` AS A JS `Date`, not a string. Appending
  // "T00:00:00Z" to a stringified Date produces an invalid date, so every
  // candidate was served `age: null`. It went unnoticed because until CR-042
  // every new profile carried the 1900 placeholder and was filtered out of the
  // feed before it could be rendered — the age mapping had no live inputs.
  //
  // Both shapes are accepted rather than one being assumed: a driver's type
  // mapping is a dependency, and an age of null is the kind of wrong that a
  // screen renders as a blank rather than as a failure.
  const dob = value instanceof Date ? value : new Date(`${value}T00:00:00Z`);
  if (Number.isNaN(dob.getTime())) return null;
  const now = new Date();
  let age = now.getUTCFullYear() - dob.getUTCFullYear();
  const month = now.getUTCMonth() - dob.getUTCMonth();
  if (month < 0 || (month === 0 && now.getUTCDate() < dob.getUTCDate())) age--;
  return age;
}
