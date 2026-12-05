/**
 * assurance.ts — age-assurance provider abstraction.
 *
 * NO VENDOR IS SELECTED. M0 C3 is blocking: the biometric legal evaluation precedes
 * vendor selection, and that evaluation has not landed. This module exists so that
 * engineering is never blocked on procurement, and so the vendor decision changes one
 * file rather than the identity flow.
 *
 * Spec: FDD E5 / TDD E7, M0 C3 and C4. Rules 12, 46. D-M5-14.
 *
 * Design constraints that are NOT negotiable per provider:
 *   1. A non-biometric path must exist in every jurisdiction (M0 C4, blocking).
 *   2. Artefacts never enter the application datastore. Provider-held is preferred;
 *      an isolated store is used only where provider or legal requirements force it.
 *   3. Consent is recorded BEFORE any biometric capture (rule 12).
 *   4. Destruction must be confirmable, or the obligation cannot be evidenced.
 *   5. A provider change must not change user-visible flow.
 */

export type MethodClass =
  | "document"
  | "biometric_estimation"
  | "biometric_match"
  | "credit_reference"
  | "mobile_network"
  | "vouching";

export const NON_BIOMETRIC_METHODS: ReadonlySet<MethodClass> = new Set<MethodClass>([
  "document",
  "credit_reference",
  "mobile_network",
  "vouching",
]);

export type Outcome = "passed" | "failed" | "inconclusive" | "abandoned" | "expired";
export type ArtefactCustody = "provider_held" | "isolated_store" | "none_captured";

export interface AssuranceRequest {
  /** Opaque. Never a name, email, phone or date of birth (rule 50). */
  userRef: string;
  methodClass: MethodClass;
  jurisdictionCode: string;
  locale: "en-CA" | "en-US" | "fr-CA";
  /** Minimum age the jurisdiction's policy requires. Always from the resolver. */
  ageFloor: number;
  correlationId: string;
}

export interface AssuranceStart {
  /** Provider-side session handle. Opaque, and not an artefact. */
  providerRef: string;
  /**
   * Where the user completes the check. Provider-hosted screens must be localized
   * (rule 9) — a provider that cannot render fr-CA fails jurisdictional requirements
   * in Quebec, which is a selection criterion, not an integration detail.
   */
  redirectUrl?: string;
  custody: ArtefactCustody;
  /** When the provider must have destroyed any artefact it holds. */
  destroyDueAt: Date | null;
}

export interface AssuranceOutcome {
  providerRef: string;
  outcome: Outcome;
  /**
   * Deliberately absent: any age estimate, confidence score, document image,
   * biometric template or liveness capture. We take the pass/fail decision and the
   * handle, and nothing else (FDD E5).
   */
  custody: ArtefactCustody;
  destroyDueAt: Date | null;
}

export interface AssuranceProvider {
  readonly name: string;
  readonly supports: ReadonlySet<MethodClass>;
  start(req: AssuranceRequest): Promise<AssuranceStart>;
  /** Called by the provider callback, or polled. Must be idempotent. */
  outcome(providerRef: string): Promise<AssuranceOutcome>;
  /** Request destruction of any artefact the provider holds. Must be confirmable. */
  requestDestruction(providerRef: string): Promise<{ confirmed: boolean }>;
}

/**
 * The stub. Used in dev and staging so M5 can complete with no vendor committed, and so
 * CI can exercise the whole identity flow deterministically.
 *
 * It is NOT a mock of a specific vendor — mocking a vendor we have not chosen would bake
 * in assumptions about the one we eventually do.
 */
export class StubProvider implements AssuranceProvider {
  readonly name = "stub";
  readonly supports = new Set<MethodClass>([
    "document",
    "biometric_estimation",
    "biometric_match",
    "credit_reference",
    "mobile_network",
    "vouching",
  ]);

  // deno-lint-ignore require-await
  async start(req: AssuranceRequest): Promise<AssuranceStart> {
    if (!isNonProduction()) {
      throw new Error("StubProvider must never run in production");
    }
    const biometric = req.methodClass.startsWith("biometric");
    return {
      providerRef: `stub_${crypto.randomUUID()}`,
      custody: biometric ? "provider_held" : "none_captured",
      // A short schedule by default: the destruction window should be the shortest the
      // method allows, not the longest the law permits.
      destroyDueAt: biometric ? new Date(Date.now() + 24 * 3600_000) : null,
    };
  }

  // deno-lint-ignore require-await
  async outcome(providerRef: string): Promise<AssuranceOutcome> {
    if (!isNonProduction()) {
      throw new Error("StubProvider must never run in production");
    }
    // Deterministic from the ref so tests can assert each branch.
    const tail = providerRef.slice(-1).toLowerCase();
    let outcome: Outcome = "passed";
    if (tail === "0") outcome = "failed";
    else if (tail === "1") outcome = "inconclusive";
    else if (tail === "2") outcome = "abandoned";

    return {
      providerRef,
      outcome,
      custody: "provider_held",
      destroyDueAt: new Date(Date.now() + 24 * 3600_000),
    };
  }

  // deno-lint-ignore require-await
  async requestDestruction(_providerRef: string): Promise<{ confirmed: boolean }> {
    if (!isNonProduction()) {
      throw new Error("StubProvider must never run in production");
    }
    return { confirmed: true };
  }
}

function isNonProduction(): boolean {
  return (Deno.env.get("TWINNIN_ENV") ?? "dev") !== "production";
}

/**
 * Provider selection. Production returns nothing on purpose: there is no approved vendor,
 * and a silent fallback to the stub in production would be the worst possible failure —
 * it would verify everyone.
 */
export function provider(): AssuranceProvider {
  const configured = Deno.env.get("TWINNIN_ASSURANCE_PROVIDER") ?? "stub";
  if (configured === "stub") {
    if (!isNonProduction()) {
      throw new Error(
        "no age-assurance provider is approved for production (M0 C3): vendor selection " +
          "is blocked pending the legal/provider gate",
      );
    }
    return new StubProvider();
  }
  throw new Error(`unknown assurance provider "${configured}"; none is approved (M0 C3)`);
}

/**
 * M0 C4 is blocking: a jurisdiction must offer at least one non-biometric path. Checked
 * against the policy-permitted set at request time, not just at seeding, because the
 * permitted set is data and can change.
 */
export function assertNonBiometricPathAvailable(
  permitted: readonly MethodClass[],
  jurisdictionCode: string,
): void {
  const hasPath = permitted.some((m) => NON_BIOMETRIC_METHODS.has(m));
  if (!hasPath) {
    throw new Error(
      `no non-biometric assurance path permitted in ${jurisdictionCode} (M0 C4, blocking)`,
    );
  }
}
