/**
 * interests-list — the approved interest taxonomy, in the caller's locale.
 *
 * The taxonomy is FROZEN AT M1 (`M1-Interest-Taxonomy.md`): 84 tags in eight
 * categories. This endpoint reads it; nothing adds to it, and a client cannot
 * invent a tag by sending one (`app.set_profile_interests` refuses anything
 * outside it).
 *
 * **Where a reviewed fr-CA label does not exist, the English one is returned and
 * SAID TO BE ENGLISH.** `label_locale` carries which language the string is
 * actually in. The alternative — returning it silently as French — is exactly
 * the machine-translation-by-omission rule 9 forbids, and a picker cannot mark
 * what it cannot see. M1 §5 requires all 84 reviewed before a French-requiring
 * jurisdiction reaches `public`.
 *
 * Ordering is the M1 category order, then the label **in the active locale**:
 * alphabetical order differs between English and French, so it is sorted at
 * render and never stored.
 */

import { type Caller, type Db, Errors, json, serve } from "../_shared/domain.ts";

serve(
  // Readable before a profile is complete and before discoverability: this is
  // one of the things a new account needs in order to BUILD a profile.
  { name: "interests-list", requiresAgeEligibility: false },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    if (req.method !== "POST") throw Errors.invalid("method_not_allowed");

    const rows = await db.query<{
      code: string;
      category: string;
      label: string;
      label_locale: string;
      sort_order: number;
    }>(
      `select t.code,
              t.category,
              -- The label in the CALLER's language: French only for an fr-CA account with a reviewed French label.
              -- (Was coalesce(label_fr, label_en), which served French to EVERYONE once 0088 filled label_fr —
              -- owner, 2026-12-03: "why the chip text are in french?". label_locale below was always right.)
              case when u.locale = 'fr-CA' and t.label_fr is not null
                   then t.label_fr else t.label_en end as label,
              case when u.locale = 'fr-CA' and t.label_fr is not null
                   then 'fr-CA' else 'en' end  as label_locale,
              t.sort_order
         from app.interest_tags t
         join app.users u on u.id = $1
        where t.active
        order by t.category, t.sort_order`,
      [caller.userId],
    );

    // The caller's current selection, so the picker opens on what they chose
    // rather than empty.
    const chosen = await db.query<{ tag_code: string }>(
      `select tag_code from app.profile_interests where user_id = $1`,
      [caller.userId],
    );

    return json({
      minimum: 3,
      maximum: 10,
      tags: rows,
      selected: chosen.map((r) => r.tag_code),
    });
  },
);
