/**
 * account-settings — functional completion (2026-11-25). M1 AC-07 Language and AC-10 Region status.
 *
 * POST `{}` (or GET) returns the caller's OWN locale, jurisdiction and its release state; nothing about anyone else.
 * POST `{ locale }` switches the language without reinstall or logout (FDD A2). The server's copy is
 * what matters: prompt parity (rule 10) and notification copy read it. The database constraint is
 * the authority on which locales exist; this function checks the shape only, so the refusal names
 * the field.
 *
 * POST `{ comfort }` sets the caller's OWN comfort ceiling (AC-05): a ceiling, never a starting level
 * (rule 15). Spicy is refused by the database. The response also carries the caller's own editable
 * profile fields so AC-02 can prefill them.
 *
 * Reachable before age eligibility (an account that is still setting up may change its language),
 * and never refused by a restriction or throttled into silence: it changes nobody else's experience.
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";
import { body, classify, SqlState } from "../_shared/game.ts";
import { log } from "../_shared/log.ts";

const LOCALE = /^(en-CA|en-US|fr-CA)$/;
const COMFORT = /^(icebreaker|romantic|flirty|chemistry)$/;

interface Row {
  locale: string;
  jurisdiction_code: string;
  jurisdiction_name_en: string;
  jurisdiction_name_fr: string;
  release_state: string | null;
}

interface ProfileRow {
  display_name: string | null;
  bio: string | null;
  gender_identity: string | null;
  gender_self_describe: string | null;
  comfort_ceiling: string;
}

async function read(db: Db, caller: Caller): Promise<Response> {
  const rows = await db.callFn<Row>("app.account_settings", { p_user: caller.userId });
  const r = rows[0];
  if (!r) throw Errors.notFound();
  const p = (await db.callFn<ProfileRow>("app.own_profile", { p_user: caller.userId }))[0];
  return json({
    locale: r.locale,
    comfort: p?.comfort_ceiling ?? "icebreaker",
    profile: p?.display_name == null ? null : {
      display_name: p.display_name,
      bio: p.bio,
      gender_identity: p.gender_identity,
      gender_self_describe: p.gender_self_describe,
    },
    jurisdiction: {
      code: r.jurisdiction_code,
      name_en: r.jurisdiction_name_en,
      name_fr: r.jurisdiction_name_fr,
      release_state: r.release_state,
    },
  });
}

serve(
  { name: "account-settings", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method === "GET") return await read(db, caller);
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");

    const b = await body<{ locale?: unknown; comfort?: unknown }>(req);
    if (b.comfort !== undefined) {
      if (typeof b.comfort !== "string" || !COMFORT.test(b.comfort)) {
        throw Errors.invalid("comfort_invalid");
      }
      try {
        await db.callFn("app.set_comfort_ceiling", { p_user: caller.userId, p_level: b.comfort });
      } catch (err) {
        classify(err, "account.set_comfort", caller, {
          [SqlState.checkViolation]: Errors.invalid("comfort_invalid"),
        });
      }
      log.info("account.comfort_changed", {
        user_id: caller.userId,
        correlation_id: caller.correlationId,
      });
      if (b.locale === undefined) return await read(db, caller);
    }
    if (b.locale === undefined) return await read(db, caller);
    if (typeof b.locale !== "string" || !LOCALE.test(b.locale)) {
      throw Errors.invalid("locale_unsupported");
    }
    try {
      await db.callFn("app.set_user_locale", { p_user: caller.userId, p_locale: b.locale });
    } catch (err) {
      classify(err, "account.set_locale", caller, {
        [SqlState.checkViolation]: Errors.invalid("locale_unsupported"),
      });
    }
    log.info("account.locale_changed", {
      user_id: caller.userId,
      correlation_id: caller.correlationId,
    });
    return await read(db, caller);
  },
);
