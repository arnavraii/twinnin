/**
 * log_test.ts — the logging rule is a control, so it has tests.
 *
 * Rule 50 / TDD E5. Run: deno test --allow-env
 */

import { assert, assertEquals, assertThrows } from "jsr:@std/assert@1";
import { LoggingRuleViolation, scrub } from "./log.ts";

// The module reads TWINNIN_ENV at import time; dev throws on violation, which is what we
// want to assert here. Production behaviour (drop and annotate) is asserted separately
// via the dropped-field annotation on allowed-but-oversized values.
Deno.env.set("TWINNIN_ENV", "dev");

Deno.test("permits opaque identifiers and diagnostics", () => {
  const out = scrub({
    user_id: "9f1c2b7e-0000-4000-8000-000000000000",
    correlation_id: "abc",
    jurisdiction_code: "CA-ON",
    policy_version: 3,
    duration_ms: 42,
    band_key: "distance.under_5km",
    cache_hit: true,
  });
  assertEquals(out.jurisdiction_code, "CA-ON");
  assertEquals(out.policy_version, 3);
  assert(!("logging_rule_dropped" in out), "nothing should have been dropped");
});

Deno.test("rejects private message content", () => {
  assertThrows(() => scrub({ message: "are you free saturday" }), LoggingRuleViolation);
  assertThrows(() => scrub({ message_body: "hello" }), LoggingRuleViolation);
  assertThrows(() => scrub({ transcript: "..." }), LoggingRuleViolation);
});

Deno.test("rejects game answers and prompt responses", () => {
  assertThrows(() => scrub({ answer: "left" }), LoggingRuleViolation);
  assertThrows(() => scrub({ answers: "a,b" }), LoggingRuleViolation);
  assertThrows(() => scrub({ prompt_text: "would you rather" }), LoggingRuleViolation);
  assertThrows(() => scrub({ option_label: "early riser" }), LoggingRuleViolation);
  assertThrows(() => scrub({ response: "yes" }), LoggingRuleViolation);
  // PL-22 (2026-11-26): a reaction to a revealed round is a response to another person's answer.
  assertThrows(() => scrub({ reaction: "was_fun" }), LoggingRuleViolation);
  assertThrows(() => scrub({ their_reaction: "surprised" }), LoggingRuleViolation);
});

Deno.test("rejects dating-preference payloads", () => {
  assertThrows(() => scrub({ preferences: "..." }), LoggingRuleViolation);
  assertThrows(() => scrub({ seeking_genders: "..." }), LoggingRuleViolation);
  assertThrows(() => scrub({ comfort_ceiling: "flirty" }), LoggingRuleViolation);
});

Deno.test("rejects location values at any precision", () => {
  assertThrows(() => scrub({ latitude: 43.6532 }), LoggingRuleViolation);
  assertThrows(() => scrub({ lon: -79.3832 }), LoggingRuleViolation);
  assertThrows(() => scrub({ cell_lat_idx: 1234 }), LoggingRuleViolation);
  assertThrows(() => scrub({ postal_code: "M5V 2T6" }), LoggingRuleViolation);
  // a coordinate pair hidden in a value with an innocent key
  assertThrows(() => scrub({ note: "43.6532,-79.3832" }), LoggingRuleViolation);
});

Deno.test("rejects biometric and identity-document fields", () => {
  assertThrows(() => scrub({ biometric_template: "x" }), LoggingRuleViolation);
  assertThrows(() => scrub({ selfie: "x" }), LoggingRuleViolation);
  assertThrows(() => scrub({ document_number: "x" }), LoggingRuleViolation);
  assertThrows(() => scrub({ birth_date: "1990-01-01" }), LoggingRuleViolation);
});

Deno.test("rejects tokens and credentials by name and by shape", () => {
  assertThrows(() => scrub({ access_token: "x" }), LoggingRuleViolation);
  assertThrows(() => scrub({ api_key: "x" }), LoggingRuleViolation);
  assertThrows(() => scrub({ authorization: "x" }), LoggingRuleViolation);
  // a JWT in a field with a harmless name
  assertThrows(
    () => scrub({ status: "eyJhbGciOiJIUzI1NiJ9.payload" }),
    LoggingRuleViolation,
  );
  assertThrows(
    () => scrub({ outcome: "Bearer abcdefghijklmnop" }),
    LoggingRuleViolation,
  );
});

Deno.test("rejects new-style Supabase keys by shape", () => {
  // Added after a real sb_secret_ key existed in the project. The older sb-prefixed
  // pattern did not match these, because the underscore in "sb_secret_" breaks its
  // 20-alphanumeric run.
  assertThrows(
    () => scrub({ status: "sb_secret_Ab_C7hQ_tmtQsk1iONGgJA_iqph_Q4_" }),
    LoggingRuleViolation,
  );
  assertThrows(
    () => scrub({ outcome: "sb_publishable_Ab_C7hQ_tmtQsk1iONGgJA" }),
    LoggingRuleViolation,
  );
  // And still caught when it hides in an otherwise allowed field.
  assertThrows(
    () => scrub({ correlation_id: "sb_secret_abcdefghij1234567890" }),
    LoggingRuleViolation,
  );
});

Deno.test("rejects private date addresses and report narratives", () => {
  assertThrows(() => scrub({ address: "12 Elm St" }), LoggingRuleViolation);
  assertThrows(() => scrub({ report_detail: "..." }), LoggingRuleViolation);
  assertThrows(() => scrub({ abuse_narrative: "..." }), LoggingRuleViolation);
});

Deno.test("rejects credential-bearing media URLs", () => {
  assertThrows(() => scrub({ photo_url: "https://x/y.jpg" }), LoggingRuleViolation);
  assertThrows(() => scrub({ signed_url: "https://x/y" }), LoggingRuleViolation);
  // a signed URL in an allowed field
  assertThrows(
    () => scrub({ status: "https://cdn.example/p.jpg?token=abcdef123456" }),
    LoggingRuleViolation,
  );
});

Deno.test("rejects contact details", () => {
  assertThrows(() => scrub({ email: "a@b.c" }), LoggingRuleViolation);
  assertThrows(() => scrub({ phone: "+14165550123" }), LoggingRuleViolation);
  assertThrows(() => scrub({ display_name: "Jordan" }), LoggingRuleViolation);
});

Deno.test("rejects prose: logs carry ids, not free text", () => {
  assertThrows(
    () => scrub({ status: "x".repeat(201) }),
    LoggingRuleViolation,
    "exceeds 200 characters",
  );
});

Deno.test("allowlisted keys survive even where a pattern might match", () => {
  // 'outcome' and 'method_class' are assurance diagnostics we DO need.
  const out = scrub({ outcome: "passed", method_class: "credit_reference" });
  assertEquals(out.outcome, "passed");
  assertEquals(out.method_class, "credit_reference");
});

Deno.test("rejects a game answer by its real field name", () => {
  // The answer is the OPTION KEY. These three field names are how an M7 answer would
  // plausibly reach a log, and none of them contains the word "answer".
  assertThrows(() => scrub({ option_key: "early" }), LoggingRuleViolation);
  assertThrows(() => scrub({ own_option_key: "early" }), LoggingRuleViolation);
  assertThrows(() => scrub({ other_option_key: "late" }), LoggingRuleViolation);
});

Deno.test("denies a choice or a private decision by MEANING, not by the one name that broke", () => {
  // The field that got through was `option_key`. Denying that string would have fixed that
  // string. These are the words the same value would arrive under next, and none of them
  // was ever written in this codebase — which is the point: the deny list has to be ahead
  // of the field, because a log line is an international transfer the moment it is written.
  for (
    const key of [
      "chosen_option",
      "choice",
      "selection",
      "selected_option",
      "picked",
      "vote",
      "user_choice",
      "answer_choice",
    ]
  ) {
    assertThrows(() => scrub({ [key]: "early" }), LoggingRuleViolation, key);
  }
  for (const key of ["consent", "consented", "decision", "declined", "opt_in"]) {
    assertThrows(() => scrub({ [key]: true }), LoggingRuleViolation, key);
  }
});

Deno.test("rejects a private Keep Talking decision", () => {
  // PL-30 is non-attributing to the other participant; a log line stored outside Canada
  // must not be the place it becomes attributable.
  assertThrows(() => scrub({ keep: false }), LoggingRuleViolation);
  assertThrows(() => scrub({ keep_talking: "declined" }), LoggingRuleViolation);
});

Deno.test("round and session identifiers are still loggable", () => {
  // The negative control for the two tests above: opaque ids remain usable, or the rule
  // would have made the game path undiagnosable instead of safe.
  const out = scrub({ session_id: "0f0e", round_index: 2, source_version: 1 });
  assertEquals(out.session_id, "0f0e");
  assertEquals(out.round_index, 2);
});

Deno.test("denies the safety PAIRING and the reason, not only the narrative", () => {
  // M8-A. A report narrative was always denied. These are the fields a block or a report
  // would otherwise arrive under, and each is a claim about two named people: who blocked
  // whom, who reported whom, and what for. Written before any of them exists, because a
  // log line is an international transfer the moment it is written (rule 50).
  for (
    const key of [
      "blocked_user_id",
      "blocker_id",
      "blocked_by",
      "block_reason",
      "reported_user_id",
      "reported_by",
      "report_reason",
      "abuse_reason",
      "report_narrative",
    ]
  ) {
    assertThrows(() => scrub({ [key]: "harassment" }), LoggingRuleViolation, key);
  }
});

Deno.test("the safety path stays diagnosable", () => {
  // The PAIRED POSITIVE CONTROL (rule 74). A deny list that also swallowed the opaque
  // report id and the operational outcome would make an unanswerable support question out
  // of "my conversation disappeared" — safe and useless at the same time.
  const out = scrub({
    report_id: "a1b2",
    connection_ended: true,
    match_ended: false,
    correlation_id: "c9",
  });
  assertEquals(out.report_id, "a1b2");
  assertEquals(out.connection_ended, true);
  assertEquals(out.match_ended, false);
});

Deno.test("denies a message body under every name it would arrive under", () => {
  // M8-B. A message is the most private content in the product, and platform logs are
  // stored outside Canada — so a logged message is an international transfer of intimate
  // personal data, not a tidiness problem (rule 50).
  //
  // A LENGTH and a HASH are denied for the same reason as the body. A length is close to
  // content for a short message, and a hash is a confirmation oracle for a guessed one:
  // "did they say yes" is answerable from a hash without ever logging the text.
  for (
    const key of [
      "body",
      "message",
      "message_body",
      "message_text",
      "message_preview",
      "message_content",
      "last_message",
      "draft_body",
      "text",
      "content",
      "transcript",
      "body_length",
      "message_hash",
    ]
  ) {
    assertThrows(() => scrub({ [key]: "see you at eight" }), LoggingRuleViolation, key);
  }
});

Deno.test("the chat path stays diagnosable", () => {
  // The PAIRED POSITIVE CONTROL (rule 74). The deny list above would otherwise make chat
  // unsafe to OPERATE rather than safe: without an opaque message id, a sequence number
  // and the idempotence outcome, "my message did not send" has no answer. Each of these
  // is an identifier or an operational fact, and none of them is content.
  const out = scrub({
    message_id: "7d1f",
    seq: 412,
    conversation_id: "0f0e",
    deduped: true,
    can_send: false,
    refusal_reason: "unavailable",
    count: 50,
    correlation_id: "c9",
  });
  assertEquals(out.message_id, "7d1f");
  assertEquals(out.seq, 412);
  assertEquals(out.deduped, true);
  assertEquals(out.can_send, false);
  assertEquals(out.refusal_reason, "unavailable");
  assertEquals(out.count, 50);
});

Deno.test("denies rendered notification copy and a sleep schedule", () => {
  // M8-C. A rendered TITLE carries a display name — "New message from Noor" is a contact
  // record — and a quiet window is a sleep schedule. Both are personal data, and a
  // platform log is stored outside Canada (rule 50).
  for (
    const key of [
      "title",
      "notification_title",
      "push_title",
      "push_body",
      "notification_body",
      "headline",
      "quiet_start",
      "quiet_end",
      "quiet_hours",
      "device_token",
      "push_token",
      "registration_token",
      "fcm_token",
    ]
  ) {
    assertThrows(() => scrub({ [key]: "New message from Noor" }), LoggingRuleViolation, key);
  }
});

Deno.test("the notification path stays diagnosable", () => {
  // The PAIRED POSITIVE CONTROL (rule 74). Without these, "my notifications stopped"
  // has no answer: a dispatcher that can report nothing is safe and useless at once.
  // Each of these is a count, a configuration value or an opaque id — none is content
  // and none identifies a person to the log store.
  const out = scrub({
    count: 12,
    operation: "stub",
    cache_hit: true,
    user_id: "u1",
    correlation_id: "c9",
    error_code: "no_device",
  });
  assertEquals(out.count, 12);
  assertEquals(out.operation, "stub");
  assertEquals(out.cache_hit, true);
  assertEquals(out.error_code, "no_device");
});

Deno.test("denies call join material and why a call ended", () => {
  // M8-D. Three families, three different reasons — and the test states which, because a
  // deny list that reads as one undifferentiated blob is a deny list nobody will trim
  // correctly later.
  for (
    const key of [
      // 1. THE JOIN MATERIAL. A room name plus a token is admission to a private
      // conversation; the media key is what makes the call end-to-end encrypted at all.
      "room",
      "room_name",
      "sfu_room",
      "e2ee_key",
      "media_key",
      // 2. WHY IT ENDED. `declined` attributes a social refusal to a named pair.
      "end_reason",
      "call_reason",
      "decline_reason",
      // 3. ANYTHING THAT MEASURES THE CALL. Not content, but a description of a private
      // conversation — and the cheap substitute for the recording that has nowhere to go.
      "call_duration",
      "talk_time",
      "audio_level",
      "speaking_ms",
      "waveform",
    ]
  ) {
    assertThrows(() => scrub({ [key]: "c_8f21" }), LoggingRuleViolation, key);
  }

  // And the token itself, under every name somebody might reach for. Already covered by
  // the credential family; asserted here so a future trim of that family cannot quietly
  // open the call path.
  for (const key of ["livekit_token", "join_token", "access_token"]) {
    assertThrows(() => scrub({ [key]: "abc.def.ghi" }), LoggingRuleViolation, key);
  }
});

Deno.test("the call path stays diagnosable", () => {
  // The PAIRED POSITIVE CONTROL (rule 74), and it is load-bearing: without it the rule
  // above would make calling impossible to operate rather than safe. "The call would not
  // connect" needs an answer, and these five give one — an opaque call id, the lifecycle
  // state, the medium, a token lifetime and a correlation id. None is content, none names
  // a person, and none says why a call ended.
  const out = scrub({
    call_id: "3b9c",
    state: "ringing",
    medium: "video",
    duration_ms: 300000,
    retry: true,
    correlation_id: "c9",
    user_id: "u1",
    error_code: "call_not_joinable",
  });
  assertEquals(out.call_id, "3b9c");
  assertEquals(out.state, "ringing");
  assertEquals(out.medium, "video");
  assertEquals(out.duration_ms, 300000);
  assertEquals(out.retry, true);
  assertEquals(out.error_code, "call_not_joinable");
});

Deno.test("M8-B's refusal reason is still loggable", () => {
  // A REGRESSION TEST FOR A DENY LIST, which is an unusual thing to need. The first draft
  // of M8-D's "why a call ended" pattern also matched `refusal_reason` and broke this,
  // reversing a decision M8-B had recorded with its reasoning. A chat refusal reason only
  // ever carries the COLLAPSED value — the one designed to disclose nothing — so it stays.
  // Pinned here so the next broadening of the list has to notice.
  const out = scrub({ refusal_reason: "unavailable", can_send: false });
  assertEquals(out.refusal_reason, "unavailable");
  assertEquals(out.can_send, false);
});

Deno.test("M9-B: denies where a date is and where somebody searched", () => {
  // A PLACE ID RESOLVES TO A STREET ADDRESS in one call, so it is denied with the venue,
  // the area and the query that would spell the area out.
  for (
    const key of [
      "place_id",
      "venue_id",
      "venue_name",
      "area_name",
      "area_id",
      "query",
      "text_query",
    ]
  ) {
    assertThrows(() => scrub({ [key]: "x" }), LoggingRuleViolation, undefined, key);
  }
  // A GOOGLE API KEY is a bearer credential with no application restriction a Supabase
  // function can satisfy, so its SHAPE is denied whatever the field is called.
  assertThrows(
    () => scrub({ note: "AIzaSyA1234567890abcdefghijklmnopqrstuv" }),
    LoggingRuleViolation,
  );
});

Deno.test("M9-B: the venue path stays diagnosable", () => {
  // THE PAIRED CONTROL: counts, an error code and the plan/option ids are what make a
  // provider failure answerable, and none says where anybody is going.
  const out = scrub({
    count: 7,
    dropped: 2,
    photo: true,
    error_code: "venue_provider_timeout",
    plan_id: "p1",
    option_id: "o1",
  });
  assertEquals(out.count, 7);
  assertEquals(out.dropped, 2);
  assertEquals(out.photo, true);
  assertEquals(out.error_code, "venue_provider_timeout");
  assertEquals(out.option_id, "o1");
});

Deno.test("M9-C: denies the trusted contact, the sender's name, the check-in time and the intent", () => {
  for (
    const key of ["contact_name", "contact_address", "contact", "sender_name", "due_at", "intent"]
  ) {
    assertThrows(() => scrub({ [key]: "x" }), LoggingRuleViolation, undefined, key);
  }
});

Deno.test("M9-C: the check-in path stays diagnosable", () => {
  // THE PAIRED CONTROL: a state, counts and the plan id answer a support question about a
  // check-in without saying who was to be told, when, or what anyone decided.
  const out = scrub({
    state: "notified",
    count: 2,
    delivered: 1,
    failed: 1,
    purged: 1,
    plan_id: "p1",
  });
  assertEquals(out.state, "notified");
  assertEquals(out.delivered, 1);
  assertEquals(out.purged, 1);
});

// CR-057 / M11-G decision 5: an invitation code admits a person, so it never reaches a log — by field name, by its
// 64-hex shape in any field, or inside a URL. Paired with a positive control: an opaque id (a UUID, a 16-hex
// correlation id) and an invitation's own UUID stay loggable, or the invitation path would be undiagnosable.
Deno.test("rejects an invitation code by name, by shape and in a URL", () => {
  const code = "a".repeat(32) + "0123456789abcdef0123456789abcdef";
  assertThrows(() => scrub({ invitation: code }), LoggingRuleViolation);
  assertThrows(() => scrub({ invite_code: "anything" }), LoggingRuleViolation);
  assertThrows(() => scrub({ detail: code }), LoggingRuleViolation);
  assertThrows(() => scrub({ detail: "redeemed " + code + " ok" }), LoggingRuleViolation);
  assertThrows(() => scrub({ path: "/invite?invitation=xyz" }), LoggingRuleViolation);
  assertThrows(() => scrub({ path: "twinnin://invite#invite=xyz" }), LoggingRuleViolation);
});

Deno.test("POSITIVE CONTROL: opaque ids around the invitation path stay loggable", () => {
  const out = scrub({
    beta_invitation_id: "9f1c2b7e-0000-4000-8000-000000000000",
    correlation_id: "0123456789abcdef",
    user_id: "9f1c2b7e-0000-4000-8000-000000000001",
    jurisdiction_code: "CA-ON",
  });
  assertEquals(out.jurisdiction_code, "CA-ON");
  assert(!("logging_rule_dropped" in out), "nothing should have been dropped");
});
