/**
 * contact_notify_test.ts — M9-C. What a trusted contact can be told, and what cannot happen.
 *
 *   1. ONLY APPROVED DETAILS. The alert is the approved neutral sentence; the time and the
 *      place appear only when the person chose them, and are omitted — never invented — when
 *      unavailable. There is no input that could carry the other participant.
 *   2. PRODUCTION REFUSES. The DEV outbox throws outside DEV, so the job records a failure
 *      and a check-in is never marked notified without a real delivery.
 *   3. THE TIME IS THE PERSON'S, in their zone, with the zone named, in the contact's language.
 */

import { assert, assertEquals, assertThrows } from "jsr:@std/assert@1";
import {
  confirmLink,
  contactNotifier,
  DevOutbox,
  formatWhen,
  maskAddress,
  type MessageParts,
  renderConfirmRequest,
  renderContactMessage,
} from "./contact_notify.ts";

const PARTS: MessageParts = {
  alert: "{sender} asked Twinnin to check in after a planned date and hasn't checked in yet.",
  alert_when: "The date was planned for {when}.",
  alert_venue: "The place: {venue}.",
  resolution: "{sender} has checked in with Twinnin. No action is needed.",
  confirm_request: "{sender} would like you as their trusted contact. To agree: {link}",
};

Deno.test("the alert is the approved neutral sentence, and nothing else by default", () => {
  const text = renderContactMessage("alert", PARTS, { sender: "Ada", when: null, venue: null });
  assertEquals(
    text,
    "Ada asked Twinnin to check in after a planned date and hasn't checked in yet.",
  );
  // NEUTRAL: nothing implying something happened.
  for (const word of ["emergency", "danger", "police", "missing", "unsafe", "help"]) {
    assert(!text.toLowerCase().includes(word), word);
  }
});

Deno.test("time and place appear only when shared", () => {
  const text = renderContactMessage("alert", PARTS, {
    sender: "Ada",
    when: "Saturday, November 21, 2026 at 5:00 PM EST",
    venue: "Dark Horse Espresso, 215 Spadina Ave",
  });
  assert(text.includes("planned for Saturday"));
  assert(text.includes("The place: Dark Horse Espresso"));
});

Deno.test("the resolution says they checked in, and carries no detail", () => {
  const text = renderContactMessage("resolution", PARTS, {
    sender: "Ada",
    when: "anything",
    venue: "anything",
  });
  assertEquals(text, "Ada has checked in with Twinnin. No action is needed.");
});

Deno.test("the outbox refuses in production, and selection refuses with it", () => {
  Deno.env.set("TWINNIN_ENV", "production");
  try {
    assertThrows(() => contactNotifier());
    assertThrows(() =>
      new DevOutbox().send({ channel: "sms", address: "+14165550123", text: "x" })
    );
  } finally {
    Deno.env.delete("TWINNIN_ENV");
  }
});

Deno.test("an unknown provider is refused rather than guessed", () => {
  Deno.env.set("TWINNIN_CONTACT_PROVIDER", "some_sms_vendor");
  try {
    assertThrows(() => contactNotifier());
  } finally {
    Deno.env.delete("TWINNIN_CONTACT_PROVIDER");
  }
});

Deno.test("an address is masked for any response", () => {
  assertEquals(maskAddress("sms", "+14165550123"), "•••23");
  assertEquals(maskAddress("email", "sam@example.invalid"), "s•••@example.invalid");
});

Deno.test("the time is in the person's zone, named, in the contact's language", () => {
  const en = formatWhen("2026-11-21T22:00:00Z", "en-CA", "America/Toronto");
  assert(en.includes("5:00") && /E[SD]T|GMT-5/.test(en), en);
  const fr = formatWhen("2026-11-21T22:00:00Z", "fr-CA", "America/Toronto");
  assert(fr.toLowerCase().includes("novembre"), fr);
  // No stored zone: UTC, NAMED — never a silent guess.
  assert(formatWhen("2026-11-21T22:00:00Z", "en-CA", null).includes("UTC"));
});

Deno.test("M9-D: the request carries the person's chosen name and the one-time link, nothing else", () => {
  const link = confirmLink("a".repeat(64));
  const text = renderConfirmRequest(PARTS, "Ada", link);
  assertEquals(text, `Ada would like you as their trusted contact. To agree: ${link}`);
  assert(!text.includes("{"), "no placeholder is left unfilled");
});

Deno.test("M9-D: the link ends in the token and has no other parameters", () => {
  const link = confirmLink("b".repeat(64));
  assert(link.endsWith("b".repeat(64)));
  assert(link.startsWith("https://"));
  assert(!link.includes("?"), "nothing about the contact or the person rides in a query string");
});
