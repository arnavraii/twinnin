/**
 * contact_notify.ts — M9-C. How a trusted contact is told that a check-in was missed.
 *
 * **THE CONTACT IS NOT A TWINNIN USER.** They have no device registered here, so push cannot
 * reach them; reaching them takes a channel to the outside world — SMS or email — and that
 * means a provider. **No provider is selected.** One is a new subprocessor carrying a
 * non-user's phone number or email address and a sentence about someone's date, so it is a
 * C17 register entry and a product decision BEFORE it is a dependency (standing requirement
 * 1). This file is the seam that decision plugs into, and nothing more.
 *
 * **DEV: `dev_outbox`.** Nothing leaves the system. The message is rendered exactly as it
 * would be sent and returned to the job's own caller, so the hosted suite can read what a
 * contact WOULD receive and prove it carries only approved details; it is never stored and
 * never logged.
 *
 * **PRODUCTION REFUSES.** Like the assurance stub, the outbox throws outside DEV. The job
 * then records the delivery as FAILED, the check-in stays `due` and is retried — **not
 * delivered is never recorded as notified**. A safety feature that claimed to have told
 * someone it had not told would be worse than no feature.
 */

export type ContactChannel = "sms" | "email";

export interface ContactMessage {
  channel: ContactChannel;
  address: string;
  text: string;
}

export interface ContactDelivery {
  delivered: boolean;
  /** The provider's opaque reference. Never the address, never the text. */
  ref: string | null;
  errorCode: string | null;
}

export interface ContactNotifier {
  readonly name: string;
  send(message: ContactMessage): Promise<ContactDelivery>;
}

function isNonProduction(): boolean {
  return (Deno.env.get("TWINNIN_ENV") ?? "dev") !== "production";
}

/** Renders and accepts, sends nothing. DEV only. */
export class DevOutbox implements ContactNotifier {
  readonly name = "dev_outbox";
  readonly sent: ContactMessage[] = [];

  send(message: ContactMessage): Promise<ContactDelivery> {
    if (!isNonProduction()) {
      throw new Error("the DEV outbox must never run in production");
    }
    this.sent.push(message);
    return Promise.resolve({
      delivered: true,
      ref: `dev-outbox-${crypto.randomUUID()}`,
      errorCode: null,
    });
  }
}

/**
 * Provider selection. Production returns nothing on purpose: no provider is approved, and a
 * silent fallback to the outbox would tell the person their contact had been reached.
 */
export function contactNotifier(): ContactNotifier {
  const configured = Deno.env.get("TWINNIN_CONTACT_PROVIDER") ?? "dev_outbox";
  if (configured === "dev_outbox") {
    if (!isNonProduction()) {
      throw new Error(
        "no trusted-contact delivery provider is approved for production: SMS/email is a " +
          "new subprocessor and a C17 entry before it is a dependency",
      );
    }
    return new DevOutbox();
  }
  throw new Error(`unknown contact provider "${configured}"; none is approved`);
}

/** For a DEV response: enough to recognise the address, never enough to use it. */
export function maskAddress(channel: ContactChannel, address: string): string {
  if (channel === "sms") return `•••${address.slice(-2)}`;
  const [local, domain] = address.split("@");
  return `${(local ?? "").slice(0, 1)}•••@${domain ?? ""}`;
}

export interface MessageParts {
  alert: string;
  alert_when: string;
  alert_venue: string;
  resolution: string;
  /** M9-D: the one message a contact can receive before agreeing — what may be sent. */
  confirm_request: string;
}

/**
 * THE MESSAGE, from reviewed templates and nothing else. `{sender}` is the name the person
 * typed for their contact; `{when}` and `{venue}` appear ONLY if the person chose to share
 * them, and are omitted — never invented — when they are unavailable. There is no input
 * here that could carry the other participant.
 */
export function renderContactMessage(
  kind: "alert" | "resolution",
  parts: MessageParts,
  input: { sender: string; when: string | null; venue: string | null },
): string {
  if (kind === "resolution") {
    return parts.resolution.replaceAll("{sender}", input.sender);
  }
  const lines = [parts.alert.replaceAll("{sender}", input.sender)];
  if (input.when) lines.push(parts.alert_when.replaceAll("{when}", input.when));
  if (input.venue) lines.push(parts.alert_venue.replaceAll("{venue}", input.venue));
  return lines.join(" ");
}

/**
 * M9-D. THE REQUEST: the only message a contact can get before they agree. It says what
 * Twinnin may send and holds their one-time link; it says nothing about any date.
 */
export function renderConfirmRequest(parts: MessageParts, sender: string, link: string): string {
  return parts.confirm_request.replaceAll("{sender}", sender).replaceAll("{link}", link);
}

/** Where a contact's one-time link points: the confirmation page (externally gated). */
export function confirmLink(token: string): string {
  const base = Deno.env.get("TWINNIN_CONTACT_CONFIRM_URL") ??
    "https://confirm.twinnin-dev.invalid/c/";
  return `${base}${token}`;
}

/** The date's time, in the PERSON's own zone and the contact's language, zone named. */
export function formatWhen(at: string, locale: string, timeZone: string | null): string {
  // Explicit components: `dateStyle`/`timeStyle` cannot be combined with `timeZoneName`,
  // and the zone MUST be named — a contact reading "5:00 PM" cannot know whose 5:00.
  return new Intl.DateTimeFormat(locale, {
    weekday: "long",
    year: "numeric",
    month: "long",
    day: "numeric",
    hour: "numeric",
    minute: "2-digit",
    timeZone: timeZone ?? "UTC",
    timeZoneName: "short",
  }).format(new Date(at));
}
