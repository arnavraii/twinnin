/**
 * restriction.ts — M11-A (CR-047). Which capability each consumer endpoint serves, for the
 * account-restriction check `serve()` makes on EVERY call, beside age eligibility (rule 63
 * untouched: this is a second, separate gate).
 *
 * **FAIL CLOSED.** An endpoint that is not listed here refuses every request (`serve()` throws
 * before the handler), and `restriction_test.ts` fails if any `serve()` endpoint is missing —
 * so a new endpoint cannot ship unclassified.
 *
 * `null` means "never refused by a restriction": reads (history is preserved — behaviour A),
 * leaving or ending something (abandon, end a call, cancel a date), and every PROTECTED path —
 * block, report, safety resources, check-in, the notice and appeal, data rights, Help & support
 * (CR-047 rows 6, 10–14). A capability string is a key of `policy.enforcement_capabilities`;
 * whether it is refused is decided server-side by `app.restricted_for` against the approved
 * matrix — this file never decides it.
 *
 * The SQL gates enforce the same thing for BOTH participants (behaviour A); this check is the
 * person's own request, refused before any work is done.
 */

export const RESTRICTION_TARGETS: Readonly<Record<string, string | null>> = {
  // ---- refused under a restriction (matrix rows 1–5, 7–9)
  "discovery-feed": "discovery.participate",
  "discovery-decide": "discovery.participate",
  "games-invite": "play.participate",
  "games-invitation-respond": "play.participate",
  "games-ready": "play.participate",
  "games-round": "play.participate",
  "games-answer": "play.participate",
  "games-complete": "play.participate",
  "games-keep-talking": "play.participate",
  "games-escalation": "play.participate",
  // Game Now: joining and answering are play; leaving is an action inside the same endpoint and is always
  // permitted by the SQL (the restriction refuses the request before any action, so "leave" is answered by
  // the pool entry simply expiring). See games-now.
  "games-now": "play.participate",
  // In-call games (2026-11-26) and round reactions (PL-22) are play: the same capability as every games-* write.
  "calls-game": "play.participate",
  "games-reactions": "play.participate",
  "chat-send": "connection.basic_messaging",
  "calls-start": "call.participate",
  "calls-accept": "call.participate",
  "calls-token": "call.participate",
  "dates-plan": "dates.participate",
  "dates-option": "dates.participate",
  "dates-vote": "dates.participate",
  "dates-venues": "dates.participate",
  "profile-upsert": "profile.edit",
  "interests-set": "profile.edit",
  "profile-prompts-set": "profile.edit",
  "profile-details-set": "profile.edit",
  "profile-onboarding-complete": "profile.edit",
  "preferences-update": "profile.edit",
  "location-update": "profile.edit",
  "media-slot": "profile.edit",
  // Secret Spark (0127): uploading is profile building; sharing and viewing are messaging an unlocked connection.
  "secret-spark-slot": "profile.edit",
  // 0140 (CR-085): video verification is profile building. Withdrawing a consent is PROTECTED (below).
  "verification": "profile.edit",
  "secret-spark-confirm": "profile.edit",
  "secret-spark-grant": "connection.basic_messaging",
  "secret-spark-view": "connection.basic_messaging",
  "secret-spark-shared": "connection.basic_messaging",
  "media-reorder": "profile.edit",
  "media-confirm": "profile.edit",

  // ---- reads: history and state are preserved (rows 6, 8 read-only)
  "chat-header": null,
  "chat-messages": null,
  "conversations-archive": null,
  "connections-list": null,
  "matches-list": null,
  "games-state": null,
  "games-reveal": null,
  "chemistry-summary": null,
  "dates-view": null,
  "dates-venue-details": null,
  "calls-status": null,
  "calls-incoming": null,
  "media-list": null,
  "interests-list": null,
  "profile-prompts": null,
  "profile-details": null,
  "profile-readiness": null,
  "entitlements-view": null,
  "flags-view": null,
  "notifications-preferences": null,
  "notifications-register": null,

  // ---- leaving or ending: never trapped in something (the SQL write gates still apply where
  //      a mixed endpoint also writes, e.g. a booking handoff)
  "games-abandon": null,
  "calls-end": null,
  "dates-cancel": null,
  "dates-booking": null,
  "media-remove": null,
  // Never restricted: reading one's own status, taking down one's own private photo, withdrawing a share.
  "secret-spark-status": null,
  "secret-spark-remove": null,
  "secret-spark-revoke": null,
  "media-review": null,

  // ---- PROTECTED (rows 10–14): never refused
  "safety-block": null,
  // Functional completion (2026-11-25): managing one's own blocks, leaving a pairing, own settings.
  "safety-blocks": null,
  "connections-unmatch": null,
  "account-settings": null,
  "safety-report": null,
  "safety-resources": null,
  "dates-checkin": null,
  "dates-feedback": null,
  "restriction-status": null,
  "support-cases": null,
  "consent-withdraw": null,
  "age-eligibility-status": null,
  "age-eligibility-submit": null,
  "assurance-start": null,
  // 0140 (CR-085): withdrawing a verification or AI-training consent is never blocked (rule 57).
  "verification-withdraw": null,
};
