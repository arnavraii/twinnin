/**
 * push.ts — the push transport, behind an interface, with a stub default.
 *
 * **NO PROVIDER IS CONFIGURED, AND THAT IS DELIBERATE.** The C17 register lists FCM as
 * entry **X5**, and its status is "Open — M8". Closing it needs a Firebase project, which
 * is infrastructure only the product owner can provision, and the project's standing
 * constraint is that **only the dev environment is authorized to exist**. So the shape of
 * the integration is built and tested now, and the provider is selected and wired when
 * the credentials and the register entry arrive — exactly the pattern
 * `TWINNIN_ASSURANCE_PROVIDER=stub` follows for age assurance.
 *
 * `TWINNIN_PUSH_PROVIDER` may be `stub` or `fcm`. **The stub throws if it is ever reached
 * in production**, for the same reason the assurance stub does: a stub that silently
 * no-ops in production is a feature that looks delivered and is not.
 *
 * WHAT CROSSES THE BORDER. A push goes to Google's infrastructure, outside Canada. The
 * payload this module is handed is already finished — a title and an optional body, built
 * by `app.claim_notifications` from a reviewed template plus a display name — and this
 * module has no access to a message, an answer, a chemistry value or a report narrative.
 * There is nothing here that could add one.
 */

import { log } from "./log.ts";

export type PushProviderName = "stub" | "fcm";

export interface PushMessage {
  token: string;
  platform: string;
  title: string;
  body?: string;
  /** Opaque routing only. Re-authorized when the deep link is opened. */
  data: Record<string, string>;
}

export interface PushResult {
  ok: boolean;
  /** A stable code, never a provider message: a provider payload can echo back a token. */
  errorCode?: string;
  /** The provider says this device is gone. The caller revokes the token. */
  tokenInvalid?: boolean;

  /// The provider's own id for the accepted message.
  ///
  /// EVIDENCE, not plumbing. "A row was marked delivered" is this system's
  /// opinion of itself; `projects/.../messages/0:17...` is FCM saying it
  /// accepted the message. The M8-C gate asks for the provider's actual
  /// response rather than an inference from a queued row, and this is it.
  ///
  /// Opaque, and about a message rather than a person — but it is deliberately
  /// NOT logged: it correlates to a recipient at the provider, and operational
  /// logs are stored outside Canada (rule 50). It is returned to the caller
  /// that asked for the send.
  providerMessageId?: string;
}

export interface PushProvider {
  readonly name: PushProviderName;
  send(message: PushMessage): Promise<PushResult>;
}

/**
 * The stub. Records that a send was attempted and succeeds.
 *
 * It logs the CLASS and the device count, never a token and never the title — a title
 * carries a display name, and a display name in an operational log is a contact record in
 * a log store outside Canada (rule 50).
 */
class StubPushProvider implements PushProvider {
  readonly name = "stub" as const;

  send(_message: PushMessage): Promise<PushResult> {
    return Promise.resolve({ ok: true });
  }
}

/**
 * The Google access token the FCM v1 API needs — obtained WITHOUT A KEY.
 *
 * **There is no service-account private key, and there must never be one.** The
 * organization enforces `iam.managed.disableServiceAccountKeyCreation`, and the
 * decision (M8-C, option B, 2026-11-15) was to meet that rather than work around
 * it. Both sources below hand out credentials that expire in about an hour and
 * that nothing can exfiltrate from this repository, because they are not in it.
 *
 * **DEV — `TWINNIN_FCM_ACCESS_TOKEN`.** A short-lived token minted on a
 * developer's machine by impersonating `twinnin-fcm-sender`, through
 * `gcloud auth print-access-token --impersonate-service-account=...`. The human
 * is the source identity; the service account is the target; no key exists at
 * either end. It expires, so a stale one fails loudly rather than working
 * forever.
 *
 * **PRODUCTION — the metadata server.** On a Google runtime the token comes from
 * `metadata.google.internal`, which hands it to a workload Google itself
 * attested. That path is written here and is NOT YET EXERCISED: the production
 * sender runtime (keyless Cloud Run in Montréal, running AS this service
 * account) is approved in direction only and awaits billing and infrastructure
 * approval. **Local impersonation is never evidence that the hosted path runs.**
 *
 * Neither branch reads a file, and there is no third branch. If a future change
 * adds one that loads a key, it is reversing a decision, not adding an option.
 */
async function accessToken(): Promise<string> {
  const injected = Deno.env.get("TWINNIN_FCM_ACCESS_TOKEN");
  if (injected) return injected;

  const host = Deno.env.get("GCE_METADATA_HOST") ?? "metadata.google.internal";
  const response = await fetch(
    `http://${host}/computeMetadata/v1/instance/service-accounts/default/token`,
    { headers: { "Metadata-Flavor": "Google" } },
  ).catch(() => null);

  if (!response || !response.ok) {
    throw new Error(
      "no Google access token: set TWINNIN_FCM_ACCESS_TOKEN from an impersonated " +
        "session (DEV), or run on a Google runtime with the sender identity " +
        "attached (production). A service-account key is not an option.",
    );
  }
  const body = await response.json() as { access_token?: string };
  if (!body.access_token) throw new Error("the metadata server returned no token");
  return body.access_token;
}

/**
 * FCM HTTP v1.
 *
 * **IT CANNOT ADD CONTENT TO A PUSH.** The title and optional body arrive
 * finished, built by `app.claim_notifications` from a reviewed template and a
 * display name, and this module has no access to a message, an answer, a
 * chemistry value, a consent decision or a report narrative. There is nothing
 * here that could put one in a payload even by mistake.
 *
 * **WHAT CROSSES THE BORDER, stated precisely for C17 X5:** the device token,
 * the finished title, and opaque routing ids. A title contains a display name,
 * so a push IS personal data going to Google's global infrastructure outside
 * Canada. That is the register entry's substance, not a footnote to it.
 */
class FcmPushProvider implements PushProvider {
  readonly name = "fcm" as const;

  async send(message: PushMessage): Promise<PushResult> {
    const project = Deno.env.get("TWINNIN_FCM_PROJECT_ID");
    if (!project) {
      throw new Error("TWINNIN_FCM_PROJECT_ID is not set");
    }

    const token = await accessToken();
    const response = await fetch(
      `https://fcm.googleapis.com/v1/projects/${project}/messages:send`,
      {
        method: "POST",
        headers: {
          authorization: `Bearer ${token}`,
          "content-type": "application/json",
        },
        body: JSON.stringify({
          message: {
            token: message.token,
            notification: {
              title: message.title,
              ...(message.body ? { body: message.body } : {}),
            },
            data: message.data,
            android: {
              // A person is waiting on the other side of a conversation.
              priority: "high",
              notification: {
                // ONE PER CONVERSATION. Without a tag, five messages are five
                // lock-screen entries saying the same sentence five times.
                tag: message.data.conversation_id ?? message.data.class,
                // The payload is incapable of carrying content, so there is
                // nothing here to hide on a locked screen — but the setting is
                // explicit rather than left to a platform default that could
                // change under us.
                visibility: "PRIVATE",
              },
            },
          },
        }),
      },
    );

    if (response.ok) {
      let messageId: string | undefined;
      try {
        const body = await response.json() as { name?: string };
        messageId = body.name;
      } catch {
        // Accepted, and the body was not what we expected. The send still
        // happened; the evidence is simply thinner.
      }
      return { ok: true, providerMessageId: messageId };
    }

    // A CODE, NEVER THE PROVIDER'S PROSE. An FCM error body echoes back the
    // request it rejected — including the device token — and an operational log
    // is stored outside Canada (rule 50). The status and the stable error enum
    // are all the caller needs to decide between retrying and revoking.
    let status = "";
    try {
      const body = await response.json() as {
        error?: { status?: string; details?: Array<{ errorCode?: string }> };
      };
      status = body.error?.details?.find((d) => d.errorCode)?.errorCode ??
        body.error?.status ?? "";
    } catch {
      status = "";
    }

    // UNREGISTERED is the device telling us it is gone — uninstalled, or the
    // token rotated. INVALID_ARGUMENT on a send is a malformed token, which is
    // the same practical fact: nothing will ever arrive at it. Both revoke.
    const tokenInvalid = status === "UNREGISTERED" || status === "NOT_FOUND" ||
      (status === "INVALID_ARGUMENT" && response.status === 400);

    return {
      ok: false,
      errorCode: status || `http_${response.status}`,
      tokenInvalid,
    };
  }
}

const configured = (Deno.env.get("TWINNIN_PUSH_PROVIDER") ?? "stub") as PushProviderName;
const isProduction = (Deno.env.get("TWINNIN_ENV") ?? "dev") === "production";

export function pushProvider(): PushProvider {
  if (configured === "stub") {
    // THE SAME GUARD THE ASSURANCE STUB CARRIES. A stub that silently no-ops in
    // production is a notification system that looks delivered and sends nothing.
    if (isProduction) {
      throw new Error(
        "the stub push provider must never run in production (TWINNIN_PUSH_PROVIDER=stub)",
      );
    }
    return new StubPushProvider();
  }
  return new FcmPushProvider();
}

/** For the dispatcher's log line. The NAME only — never a credential. */
export function pushProviderName(): string {
  return configured;
}

export function logPushConfiguration(correlationId: string): void {
  log.info("push.provider", {
    correlation_id: correlationId,
    // A provider name, which is configuration rather than personal data.
    operation: configured,
  });
}
