/// The five concepts, kept apart — CR-027 decision C, FDD G2, CLAUDE.md rule 64.
///
/// **There is no `verified` field in this file and there must never be one.** The
/// backend's `age-eligibility-status` endpoint deliberately returns named,
/// independent fields and no rolled-up boolean, and this is the client half of
/// that contract. A `bool get verified` here would undo it in one line.
///
/// The five:
///
/// 1. **Age eligible** — the interaction gate, and nothing more (rule 63).
/// 2. **Account verified** — phone or email. Independent in both directions.
/// 3. **Photo verified** — *not in MVP*. Reported as an unimplemented capability.
/// 4. **Identity verified** — *not in MVP*. **Age eligibility never establishes
///    identity.**
/// 5. **Additional verification required** — a state of (1), surfaced as a
///    severity-2 interstitial.
///
/// (3) and (4) are modelled as [Capability] rather than `false`, because an
/// unimplemented capability rendered as "unverified" reads as a negative, and in
/// a dating product a misleading trust signal is a safety problem.
library;

/// The server's age-eligibility state. The client **never** computes this and
/// never asserts it: eligibility fails closed and is never self-asserted
/// (rule 67).
enum AgeEligibilityState {
  /// Not yet evaluated. Inert and invisible.
  unknown,

  /// The gate is open. The only state in which the account may interact.
  eligible,

  /// Blocked. There is no `ineligible -> eligible` edge — a block is cleared by
  /// passing a check, routed through [additionalRequired], never by fiat.
  ineligible,

  /// Step-up needed. Blocking-but-resolvable.
  additionalRequired;

  static AgeEligibilityState parse(String? raw) => switch (raw) {
    'eligible' => eligible,
    'ineligible' => ineligible,
    'additional_required' => additionalRequired,
    // Fails closed: an unrecognised state is not a reason to let someone in.
    _ => unknown,
  };
}

/// A capability that may not exist in this build at all.
///
/// The distinction this preserves: `Capability.unavailable` is **not**
/// `Capability.no`. One says "we do not offer this"; the other would say "this
/// person failed it".
sealed class Capability {
  const Capability();

  /// The capability exists and has a value.
  const factory Capability.known(bool value) = CapabilityKnown;

  /// The capability is not implemented. Carries the server's stated reason.
  const factory Capability.unavailable(String reason) = CapabilityUnavailable;

  static Capability parse(
    Map<String, dynamic>? json, {
    String field = 'verified',
  }) {
    if (json == null) return const Capability.unavailable('absent');
    if (json['available'] == false) {
      return Capability.unavailable(
        json['reason'] as String? ?? 'not_implemented_in_mvp',
      );
    }
    return Capability.known(json[field] == true);
  }
}

final class CapabilityKnown extends Capability {
  const CapabilityKnown(this.value);
  final bool value;
}

final class CapabilityUnavailable extends Capability {
  const CapabilityUnavailable(this.reason);
  final String reason;
}

/// The whole status, as five separate facts.
class EligibilityStatus {
  const EligibilityStatus({
    required this.ageEligibility,
    required this.accountVerified,
    required this.photoVerification,
    required this.identityVerification,
  });

  const EligibilityStatus.unknown()
    : ageEligibility = AgeEligibilityState.unknown,
      accountVerified = false,
      photoVerification = const Capability.unavailable(
        'not_implemented_in_mvp',
      ),
      identityVerification = const Capability.unavailable(
        'not_implemented_in_mvp',
      );

  /// Concept 1.
  final AgeEligibilityState ageEligibility;

  /// Concept 2. Independent of concept 1 in both directions.
  final bool accountVerified;

  /// Concept 3 — absent from MVP.
  final Capability photoVerification;

  /// Concept 4 — absent from MVP. Never inferred from [ageEligibility].
  final Capability identityVerification;

  /// Concept 5.
  bool get additionalVerificationRequired =>
      ageEligibility == AgeEligibilityState.additionalRequired;

  /// **The gate.** `app.is_interactive()` reads age eligibility and nothing else,
  /// and so does this. The server is authoritative; this only decides what to
  /// draw, never what is permitted (rule 6).
  bool get canInteract => ageEligibility == AgeEligibilityState.eligible;

  factory EligibilityStatus.fromJson(Map<String, dynamic> json) {
    final age = json['age_eligibility'] as Map<String, dynamic>?;
    final account = json['account_verification'] as Map<String, dynamic>?;

    return EligibilityStatus(
      ageEligibility: AgeEligibilityState.parse(age?['state'] as String?),
      accountVerified: account?['verified'] == true,
      photoVerification: Capability.parse(
        json['photo_verification'] as Map<String, dynamic>?,
      ),
      identityVerification: Capability.parse(
        json['identity_verification'] as Map<String, dynamic>?,
      ),
    );
  }
}

/// What the client observed from the platform's age-signal API, before sending it
/// to the server.
///
/// The client **reports**; it never decides. Trust is derived server-side and is
/// never accepted from a client (rule 66), so there is deliberately no `trusted`
/// field here to send. The server derives it from [source] and [availability].
///
/// Equally deliberate: nothing here is persisted locally, and the signal is never
/// rendered — not to the user, not to another user, not as an explanation of a
/// block. Google Play's terms prohibit long-term storage of age data, and the
/// simplest way to honour that on the client is to hold the value only for the
/// duration of one request.
class PlatformAgeSignal {
  const PlatformAgeSignal({
    required this.source,
    required this.availability,
    this.band,
  });

  const PlatformAgeSignal.none()
    : source = AgeSignalSource.none,
      availability = AgeSignalAvailability.notRequested,
      band = null;

  final AgeSignalSource source;
  final AgeSignalAvailability availability;

  /// The returned age range, where the platform permits reading one. Never a
  /// birthdate: both platforms return a *range*.
  final String? band;

  Map<String, dynamic> toJson() => {
    'source': source.wire,
    'availability': availability.wire,
    if (band != null) 'band': band,
  };
}

enum AgeSignalSource {
  appleDeclaredAgeRange('apple_declared_age_range'),
  googlePlayAgeSignals('google_play_age_signals'),
  none('none');

  const AgeSignalSource(this.wire);
  final String wire;
}

enum AgeSignalAvailability {
  available('available'),

  /// The platform was asked and declined or had nothing. **Not a negative
  /// signal** — the server continues through the configured policy (rule 66).
  unavailable('unavailable'),

  /// The platform has no such API on this device or OS version.
  unsupported('unsupported'),

  /// We did not ask. The state on Windows, web and the Android emulator.
  notRequested('not_requested');

  const AgeSignalAvailability(this.wire);
  final String wire;
}
