/**
 * ratelimit.ts — M11-F, CR-051 (F1). Which throttling buckets each consumer endpoint draws on.
 * `serve()` checks it on every call, AFTER eligibility and the restriction gate — a third gate
 * beside them, never inside either (rules 63, 82).
 *
 * **FAIL CLOSED.** An endpoint missing here is refused (`endpoint_unclassified`), and
 * `ratelimit_test.ts` fails the build first — a new endpoint cannot ship unclassified.
 *
 * **`null` = never throttled.** Every PROTECTED path — block, report (deduplicated instead, F2),
 * safety resources, check-in, date feedback, the restriction notice and appeal, Help & support
 * (its own M10-D limits), consent withdrawal, eligibility and assurance — and leaving or ending
 * something (abandon, end a call, cancel a date). Safety access never waits on a counter.
 *
 * Every limited endpoint draws on `general` (abusive patterns across the API) plus, where the
 * action is a known abuse vector, its own bucket. The numbers are policy rows
 * (`policy.rate_limits`), never constants here (rule 7).
 */

const G = "general";

export const RATE_BUCKETS: Readonly<Record<string, readonly string[] | null>> = {
  // ---- known abuse vectors: their own bucket as well as the general ceiling
  "chat-send": [G, "chat_send_minute", "chat_send_day"],
  "discovery-feed": [G, "discovery_feed_minute"],
  "discovery-decide": [G, "discovery_decide_minute", "discovery_decide_day"],
  "games-invite": [G, "game_invite_hour"],
  "calls-start": [G, "call_start_hour"],
  "dates-plan": [G, "date_write_minute"],
  "dates-option": [G, "date_write_minute"],
  "dates-vote": [G, "date_write_minute"],
  "dates-venues": [G, "venue_search_minute"],
  "dates-venue-details": [G, "venue_search_minute"],
  "profile-upsert": [G, "profile_write_minute"],
  "interests-set": [G, "profile_write_minute"],
  "profile-prompts-set": [G, "profile_write_minute"],
  "profile-details-set": [G, "profile_write_minute"],
  "preferences-update": [G, "profile_write_minute"],
  "location-update": [G, "profile_write_minute"],
  "media-slot": [G, "media_write_minute"],
  "media-confirm": [G, "media_write_minute"],
  "secret-spark-slot": [G, "media_write_minute"],
  "secret-spark-confirm": [G, "media_write_minute"],
  "secret-spark-grant": [G, "profile_write_minute"],
  "media-reorder": [G, "profile_write_minute"],

  // ---- everything else ordinary: the general ceiling only (reads and polling included)
  "games-invitation-respond": [G],
  "games-ready": [G],
  "games-round": [G],
  "games-answer": [G],
  "games-complete": [G],
  "games-keep-talking": [G],
  "games-escalation": [G],
  "games-now": [G],
  "calls-game": [G],
  "games-reactions": [G],
  "games-state": [G],
  "games-reveal": [G],
  "chemistry-summary": [G],
  "calls-accept": [G],
  "calls-token": [G],
  "calls-status": [G],
  "calls-incoming": [G],
  "chat-header": [G],
  "chat-messages": [G],
  "conversations-archive": [G],
  "connections-list": [G],
  "matches-list": [G],
  "dates-view": [G],
  "dates-booking": [G],
  "media-list": [G],
  "secret-spark-status": [G],
  "verification": [G],
  "secret-spark-view": [G],
  "secret-spark-shared": [G],
  "secret-spark-remove": [G],
  "secret-spark-revoke": [G],
  "media-review": [G],
  "interests-list": [G],
  "profile-prompts": [G],
  "profile-details": [G],
  "profile-readiness": [G],
  "profile-onboarding-complete": [G, "profile_write_minute"],
  "entitlements-view": [G],
  "flags-view": [G],
  "notifications-preferences": [G],
  "notifications-register": [G],
  "account-settings": [G],
  "safety-blocks": [G],

  // ---- leaving or ending: never trapped behind a counter
  "games-abandon": null,
  "calls-end": null,
  "dates-cancel": null,
  "media-remove": null,
  "connections-unmatch": null,

  // ---- PROTECTED: never throttled
  "safety-block": null,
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
  // 0140 (CR-085): withdrawing a verification or AI-training consent is never throttled (rule 57).
  "verification-withdraw": null,
};

/** Endpoints that must never be throttled, whatever the table above says. Asserted by test. */
export const NEVER_THROTTLED: readonly string[] = [
  "safety-block",
  "safety-report",
  "safety-resources",
  "dates-checkin",
  "dates-feedback",
  "restriction-status",
  "support-cases",
  "consent-withdraw",
  "games-abandon",
  "calls-end",
  "dates-cancel",
  "connections-unmatch",
];
