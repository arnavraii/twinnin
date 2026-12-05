/**
 * log.ts — the logging rule, enforced in code.
 *
 * Rule 50 / TDD E5. Operational logs must NEVER contain:
 *   private messages, game answers, prompt responses, dating-preference payloads,
 *   user location values, biometric or ID information, access tokens, private date
 *   addresses, report narratives, or credential-bearing media URLs.
 *
 * Use opaque ids and correlation ids.
 *
 * This is not hygiene. Platform logs are ingested and stored OUTSIDE the primary region
 * (M5 region verification §2.7), so a log line containing an answer is also an
 * international transfer of intimate personal data.
 *
 * The approach is deny-by-default on field NAMES plus value shape checks. A denied field
 * is dropped and the event is annotated, rather than the log call throwing in production —
 * losing a diagnostic line is better than losing the request, but the annotation means the
 * violation is visible. In dev it throws, so the mistake is caught at authoring time.
 */

const DENIED_KEY_PATTERNS: RegExp[] = [
  // message and conversation content
  /(^|_)(message|messages|body|text|content|transcript|narrative)(_|$)/i,
  // game content
  /(^|_)(answer|answers|response|responses|prompt|prompt_text|choice_label|option_label)(_|$)/i,
  // WHAT A FIELD MEANS, NOT WHAT IT IS CALLED.
  //
  // `option_key` was the field that got through: it is neither "answer" nor
  // "option_label", and `option_id` is even allowlisted for date plans — yet an option key
  // IS the answer, and platform logs leave Canada. Denying that one name would have fixed
  // one name. These two patterns deny the SEMANTIC families instead, so the next field
  // that carries a choice or a private decision is denied before anyone writes it.
  //
  // A choice a user made, under any of the words people reach for:
  /(^|_)(option|options|choice|choices|chose|selection|selected|pick|picked|vote|votes)(_|$)/i,
  // A reaction to a revealed round (PL-22, 2026-11-26) is a person's response to another person's answer.
  /(^|_)(reaction|reactions|react|reacted)(_|$)/i,
  // A private consent or disclosure decision, including Keep Talking (PL-27). PL-30 is
  // non-attributing, so a logged `keep = false` discloses to a log store outside Canada
  // exactly what the product refuses to disclose to the other participant (rules 29, 50).
  /(^|_)(keep|keep_talking|consent|consented|decision|declined|accepted|opt_in|opt_out)(_|$)/i,
  // preferences that are themselves intimate
  /(^|_)(preference|preferences|seeking|comfort|intensity_choice|kink)(_|$)/i,
  // location values of any precision
  /(^|_)(lat|latitude|lon|lng|longitude|coord|coords|coordinate|geo|address|postal|postcode|zip|cell_lat|cell_lon|cell_idx)(_|$)/i,
  // biometric / identity document
  /(^|_)(biometric|template|face|selfie|liveness|document|passport|licence|license|id_number|sin|ssn|dob|birth_date|birthdate)(_|$)/i,
  // credentials and tokens
  /(^|_)(token|jwt|bearer|secret|password|passwd|api_key|apikey|service_role|anon_key|authorization|auth_header|session_key|refresh)(_|$)/i,
  // CR-057 / M11-G decision 5: a closed-beta invitation code IS a credential — it admits a person. Denied by name
  // (`invitation`, `invite`, `*_invite_code`, `*_invitation_token` …), and by value shape below — whatever the name.
  // The bare names `invitation` / `invite` are the code itself; an `..._id` (an invitation's UUID) is an opaque id.
  /^(invitation|invite)$|(^|_)(invite_code|invitation_code|invite_token|invitation_token)(_|$)/i,
  // media that may carry a credential in the query string
  /(^|_)(signed_url|media_url|photo_url|image_url|avatar_url|download_url)(_|$)/i,
  // safety reports and blocks — BY MEANING, the lesson of `option_key` (rule 78) applied
  // before the field exists rather than after it got through.
  //
  // The narrative is the obvious one. The less obvious ones are the PAIRING and the
  // REASON: "a blocked b" and "a reported b for harassment" are claims about two named
  // people, and a platform log is stored outside Canada. `report_id` and
  // `connection_ended` stay loggable on purpose — an opaque id and an operational
  // boolean are what make a support question answerable without disclosing anything.
  /(^|_)(report_detail|report_text|report_reason_text|abuse_narrative)(_|$)/i,
  /(^|_)(report_reason|reported|reported_user|reported_by|subject_user|abuse_reason)(_|$)/i,
  /(^|_)(block|blocks|blocked|blocker|blocked_by|blocked_user|block_reason)(_|$)/i,
  // contact details
  /(^|_)(email|phone|msisdn|display_name|full_name|first_name|last_name)(_|$)/i,
  // M8-C — NOTIFICATIONS, denied by MEANING rather than by the one field name.
  //
  // A rendered notification TITLE carries a display name: "New message from Noor" is a
  // contact record, and a log store outside Canada is the last place for one. So the
  // whole rendered-copy family goes, not just `title`.
  /(^|_)(title|subtitle|headline|push_title|push_body|notification_title|notification_body|template)(_|$)/i,
  // A QUIET WINDOW IS A SLEEP SCHEDULE, which is as personal as any other routine. The
  // dispatcher has no reason to log one, and `cache_hit` carries the only operationally
  // useful fact — whether a window is set at all.
  /(^|_)(quiet|quiet_start|quiet_end|quiet_hours|sleep|wake)(_|$)/i,
  // A device token is already denied by the `token` family above. Named here too,
  // because the next field to carry one will be called something else: a registration id
  // IS the address of a person's device.
  /(^|_)(device_token|push_token|registration_token|fcm|apns|endpoint_arn)(_|$)/i,
  // M8-D — CALLING. Three families, each for its own reason.
  //
  // 1. THE JOIN MATERIAL. A room name plus a signed token is admission to somebody's
  //    private conversation, and the media key is what makes the call end-to-end
  //    encrypted at all. The token family above already denies the credential; the room
  //    and the key are named here because they are the other half of it and neither is
  //    called "token".
  /(^|_)(room|room_name|e2ee|e2ee_key|media_key|sfu_room)(_|$)/i,
  // 2. WHY A CALL ENDED — and NARROWLY, which took a correction worth recording.
  //
  //    The first version of this pattern also denied `refusal_reason`, and broke M8-B's
  //    paired positive control, which asserts that one IS loggable. Reading back why: a
  //    chat refusal reason only ever takes the COLLAPSED value `unavailable`, which is the
  //    value designed to disclose nothing — it covers a block, an ineligible counterparty
  //    and a closed connection alike, exactly the ambiguity the other participant sees. So
  //    logging it discloses nothing, and M8-B's decision to keep the send path diagnosable
  //    stands. Broadening a deny list must not quietly reverse a recorded decision.
  //
  //    A CALL's end reason is different, and it is `declined` that makes it so. `completed`,
  //    `cancelled`, `missed` and `unavailable` would all be harmless; `declined` attributes
  //    a social refusal to a named pair in a store outside Canada. The operational need is
  //    already met by `state` — ringing / connected / ended is what makes a media fault
  //    diagnosable and says nothing about why — so the reason has no reason to be there.
  /(^|_)(end_reason|call_reason|decline_reason)(_|$)/i,
  // 3. ANYTHING THAT MEASURES THE CALL ITSELF. Not content, but close enough to it: how
  //    long two people spoke, and how much either of them talked, is a description of a
  //    private conversation. Recording and transcription are off and have nowhere to be
  //    stored (0053); this keeps their cheaper substitutes out of the logs too.
  /(^|_)(call_duration|talk_time|speaking|audio_level|audio_energy|volume|waveform)(_|$)/i,
  // M9-B — VENUES. Where two people are going on a date is a location, and the place they
  // searched for is where they might be. A place ID resolves to a street address in one
  // call, so it is denied with the venue and the area, and so is the query that would
  // spell the area out. Counts, error codes and plan/option ids stay loggable.
  /(^|_)(place|places|place_id|venue|venue_id|venue_ref|venue_name|area|area_id|area_name|query|text_query|search_query|search_text)(_|$)/i,
  // M9-C — THE SAFETY CHECK-IN AND POST-DATE FEEDBACK. A trusted contact is a NON-USER whose
  // name and address we hold for one purpose; the name a person signs with is how someone
  // close to them knows them; the time of a check-in is when they expect to be home; and a
  // second-date intent is a private decision about another person. None is loggable.
  /(^|_)(contact|contact_name|contact_address|contact_channel|trusted_contact|sender|sender_name|due_at|checkin_time|intent|second_date|feedback_answer)(_|$)/i,
];

/** Values that look like a credential or a coordinate regardless of their field name. */
const DENIED_VALUE_PATTERNS: RegExp[] = [
  /\beyJ[A-Za-z0-9_-]{10,}\./, // JWT (legacy anon / service_role)
  /\bsb[a-z]?_[A-Za-z0-9]{20,}\b/, // older Supabase-style key
  // New-style Supabase keys, e.g. sb_secret_… and sb_publishable_…. The older pattern
  // above does NOT match these: it expects 20+ alphanumerics straight after "sb_", and
  // the underscore in "sb_secret_" breaks the run. Added once a real sb_secret_ key
  // existed in the project — a secret key reaching a log would be an incident, and the
  // logs leave Canada.
  /\bsb_(secret|publishable|admin)_[A-Za-z0-9_-]{8,}/i,
  /\bBearer\s+[A-Za-z0-9._-]{10,}/i,
  /[?&](token|key|signature|sig|x-amz-signature)=/i, // credential-bearing URL
  // CR-057 / M11-G decision 5: an invitation code is 64 hexadecimal characters. Any such bare value is refused,
  // whatever field it arrives in, and so is an invitation in a URL (query or fragment).
  /(^|[^0-9a-f])[0-9a-f]{64}([^0-9a-f]|$)/i,
  /[?&#](invitation|invite|code)=/i,
  /-{5}BEGIN [A-Z ]*PRIVATE KEY-{5}/,
  // A GOOGLE API KEY (M9-B, the Places key). It is a bearer credential with no
  // application restriction a Supabase function can satisfy, so a logged one is usable
  // by whoever reads the log.
  /\bAIza[0-9A-Za-z_-]{35}\b/,
];

/** Coordinate-pair shape, e.g. "43.6532,-79.3832". Separate so it is readable. */
const COORDINATE_PAIR = /-?\d{1,3}\.\d{3,}\s*,\s*-?\d{1,3}\.\d{3,}/;

const ALLOWED_KEYS = new Set([
  "event",
  "level",
  "correlation_id",
  "request_id",
  "user_id",
  "actor_id",
  "jurisdiction_code",
  "policy_id",
  "policy_version",
  "duration_ms",
  "status",
  "outcome",
  "method_class",
  "verification_state",
  "release_state",
  "scope",
  "conversation_id",
  // OPAQUE, and allowlisted BECAUSE the `message` family is denied by name. A message id
  // is a random uuid that identifies a row nobody outside the two participants can read,
  // and without it a support question about a send that failed is unanswerable. Same
  // reasoning as `report_id` (rule 78's paired control): the rule has to leave the path
  // diagnosable, or it makes chat unsafe to operate instead of safe.
  "message_id",
  // The ordering cursor. A sequence number, not content.
  "seq",
  "plan_id",
  "option_id",
  "session_id",
  "source_id",
  "source_version",
  "locale",
  "band_key",
  "count",
  "error_code",
  "function",
  "region",
  "cache_hit",
  "retry",
  "table",
  "operation",
]);

export type LogLevel = "debug" | "info" | "warn" | "error";

export interface LogFields {
  [key: string]: string | number | boolean | null | undefined;
}

const isDev = (Deno.env.get("TWINNIN_ENV") ?? "dev") === "dev";

export class LoggingRuleViolation extends Error {
  constructor(public readonly field: string, reason: string) {
    super(`logging rule violation (rule 50): field "${field}" ${reason}`);
    this.name = "LoggingRuleViolation";
  }
}

function keyIsDenied(key: string): boolean {
  return DENIED_KEY_PATTERNS.some((re) => re.test(key));
}

function valueIsDenied(value: unknown): boolean {
  if (typeof value !== "string") return false;
  if (COORDINATE_PAIR.test(value)) return true;
  return DENIED_VALUE_PATTERNS.some((re) => {
    try {
      return re.test(value);
    } catch {
      return false;
    }
  });
}

/**
 * Scrubs a field bag. Unknown keys are permitted only if they are not denied and their
 * value is not a denied shape — an allowlist alone would make adding a benign diagnostic
 * field a chore, which is how people end up logging an object wholesale instead.
 */
export function scrub(fields: LogFields): LogFields {
  const out: LogFields = {};
  const dropped: string[] = [];

  for (const [key, value] of Object.entries(fields)) {
    if (value === undefined) continue;

    if (!ALLOWED_KEYS.has(key) && keyIsDenied(key)) {
      dropped.push(key);
      if (isDev) throw new LoggingRuleViolation(key, "is a denied field name");
      continue;
    }

    if (valueIsDenied(value)) {
      dropped.push(key);
      if (isDev) {
        throw new LoggingRuleViolation(
          key,
          "has a value shaped like a credential, token or coordinate",
        );
      }
      continue;
    }

    // Free text is not a log field. Bound it hard: anything long is suspicious.
    if (typeof value === "string" && value.length > 200) {
      dropped.push(key);
      if (isDev) {
        throw new LoggingRuleViolation(key, "exceeds 200 characters; logs carry ids, not prose");
      }
      continue;
    }

    out[key] = value;
  }

  if (dropped.length > 0) {
    out.logging_rule_dropped = dropped.sort().join(",");
  }
  return out;
}

function emit(level: LogLevel, event: string, fields: LogFields): void {
  const line = {
    level,
    event,
    ts: new Date().toISOString(),
    ...scrub(fields),
  };
  const serialised = JSON.stringify(line);
  if (level === "error" || level === "warn") {
    console.error(serialised);
  } else {
    console.log(serialised);
  }
}

export const log = {
  debug: (event: string, fields: LogFields = {}) => emit("debug", event, fields),
  info: (event: string, fields: LogFields = {}) => emit("info", event, fields),
  warn: (event: string, fields: LogFields = {}) => emit("warn", event, fields),
  error: (event: string, fields: LogFields = {}) => emit("error", event, fields),
};

/**
 * Errors are logged by CODE and type, never by message: a thrown message can contain a
 * row value, a prompt, or a provider payload.
 */
export function logError(event: string, err: unknown, fields: LogFields = {}): void {
  const code = (err as { code?: string })?.code;
  log.error(event, {
    ...fields,
    error_code: typeof code === "string" ? code : "unknown",
    error_type: err instanceof Error ? err.name : typeof err,
  });
}

export function newCorrelationId(): string {
  return crypto.randomUUID();
}

/**
 * The caller's correlation id, but only if it is actually a UUID.
 *
 * Several domain functions pass this straight into a `uuid` parameter — `audit_write`'s
 * `p_correlation_id` among them — so a caller-supplied value that is not a UUID turns an
 * ordinary request into a 500 with SQLSTATE 22P02, after the handler has already done its
 * work. The Flutter client emitted sixteen hex characters, which is a perfectly good id
 * and not a UUID, and it broke account provisioning on the first real device run while
 * every curl-driven hosted check passed, because curl sent no header at all.
 *
 * So the boundary normalises rather than trusting: a well-formed header is honoured, so
 * client and server logs still correlate; anything else is replaced. A malformed header
 * must never be able to fail a request (rule 74's shape — the ONE path a test harness
 * does not exercise is the one that breaks).
 */
export function correlationIdFrom(req: Request): string {
  const supplied = req.headers.get("x-correlation-id");
  const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
  return supplied && UUID.test(supplied) ? supplied : newCorrelationId();
}
