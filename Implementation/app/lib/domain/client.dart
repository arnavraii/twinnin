/// The domain client — the single boundary between the app and the server.
///
/// **The server is authoritative** (rule 6, FDD E1/TDD E1). No screen computes
/// eligibility, a ceiling, a match, a score or a jurisdiction; it asks. This
/// interface is where that is kept honest: there is no method here that returns a
/// decision the client made.
///
/// Two implementations:
///
/// * [FixtureDomainClient] — in-memory, synthetic, no network. Backs the offline
///   build and the widget tests.
/// * [HttpDomainClient] — the DEV wiring, in `http_client.dart`. Added at the
///   point the gate review required it: fixtures cannot demonstrate that the
///   authoritative path works, only that the UI is consistent with a guess
///   about it.
library;

import '../config/environment.dart';
import 'eligibility.dart';
import 'http_client.dart';
import 'result.dart';

abstract interface class DomainClient {
  /// Records where the person said they are, before an account exists.
  ///
  /// D-UX-02 puts jurisdiction resolution BEFORE account creation, so this is
  /// set from the jurisdiction screen and used when provisioning. The server
  /// still resolves it, still refuses an unknown or closed code, and still
  /// signs the result — declaring is not deciding (rule 6).
  void declareJurisdiction(String code);

  /// The five concepts, as five separate facts. Never a `verified` boolean.
  Future<Result<EligibilityStatus>> eligibilityStatus();

  /// Standard MVP onboarding: a declared date of birth plus whatever the
  /// platform age API reported, if anything.
  ///
  /// The client sends what it observed and the **server** decides. There is no
  /// parameter here by which the client could assert its own eligibility, and
  /// none by which it could claim its signal is trusted (rule 66).
  Future<Result<EligibilityStatus>> submitAgeEligibility({
    required DateTime declaredDateOfBirth,
    required PlatformAgeSignal signal,
  });

  /// Account verification — phone or email. Concept 2, and independent of
  /// concept 1 in both directions.
  Future<Result<void>> requestAccountVerificationCode({
    required String contact,
  });

  Future<Result<EligibilityStatus>> confirmAccountVerificationCode({
    required String contact,
    required String code,
  });

  /// Whether provider sign-in can run on this platform at all.
  ///
  /// Asked before the affordance is drawn. Android and iOS are the shipping
  /// products; desktop and web are review conveniences (rule 72), and a button
  /// that cannot work is worse on a review build than no button.
  Future<bool> providerSignInAvailable();

  /// Account verification by Google. **Concept 2 only.**
  ///
  /// Signing in with a Google account establishes that the user controls that
  /// account and nothing else. It is not identity verification, it is not photo
  /// verification, and it says nothing whatever about age — Google's assertion
  /// that an email is real is not an assertion that its owner is 18. The five
  /// concepts stay five (rule 64), so this returns the status read back from
  /// the server exactly as the code path does.
  Future<Result<EligibilityStatus>> signInWithGoogle();

  /// Sign in with Apple — the SAME provider hand-off as Google, offered on iOS only (owner, 2026-12-02). It
  /// establishes control of an Apple ID and nothing else: not identity, not age (rule 64).
  Future<Result<EligibilityStatus>> signInWithApple();
}

/// Synthetic fixtures. Addresses use the reserved `.invalid` TLD and no method
/// here touches a biometric or document path (rule 59).
class FixtureDomainClient implements DomainClient {
  FixtureDomainClient({EligibilityStatus? initial})
    : _status = initial ?? const EligibilityStatus.unknown();

  EligibilityStatus _status;

  /// Recorded and otherwise ignored: a fixture has no server to resolve it
  /// against, and inventing an answer here would let a review build believe a
  /// closed jurisdiction was open.
  @override
  void declareJurisdiction(String code) {}

  /// Stands in for network latency so loading states are visible in review
  /// rather than theoretical.
  static const _latency = Duration(milliseconds: 450);

  @override
  Future<Result<EligibilityStatus>> eligibilityStatus() async {
    await Future<void>.delayed(_latency);
    return Result.ok(_status);
  }

  @override
  Future<Result<EligibilityStatus>> submitAgeEligibility({
    required DateTime declaredDateOfBirth,
    required PlatformAgeSignal signal,
  }) async {
    await Future<void>.delayed(_latency);

    // A fixture of the server's ordered logic, NOT a reimplementation of it.
    // `app.evaluate_age_eligibility()` is the only thing that decides; this
    // exists so the three outcomes are reachable in review. If these ever
    // disagree, the server is right.
    final now = DateTime.now();
    var age = now.year - declaredDateOfBirth.year;
    final hadBirthday =
        now.month > declaredDateOfBirth.month ||
        (now.month == declaredDateOfBirth.month &&
            now.day >= declaredDateOfBirth.day);
    if (!hadBirthday) age--;

    // The hard block is checked FIRST (CR-027 decision D): a trusted, available
    // signal asserting sub-minimum blocks regardless of what was declared.
    final trusted =
        signal.source != AgeSignalSource.none &&
        signal.availability == AgeSignalAvailability.available;
    if (trusted && signal.band == 'under_18') {
      _status = _with(AgeEligibilityState.ineligible);
      return Result.ok(_status);
    }

    if (age < 18) {
      _status = _with(AgeEligibilityState.ineligible);
      return Result.ok(_status);
    }

    // Eligibility requires account verification as well — the MVP combination is
    // declared DOB **and** account verification, not either alone.
    _status = _with(
      _status.accountVerified
          ? AgeEligibilityState.eligible
          : AgeEligibilityState.unknown,
    );
    return Result.ok(_status);
  }

  @override
  Future<Result<void>> requestAccountVerificationCode({
    required String contact,
  }) async {
    await Future<void>.delayed(_latency);
    return const Result.ok(null);
  }

  @override
  Future<Result<EligibilityStatus>> confirmAccountVerificationCode({
    required String contact,
    required String code,
  }) async {
    await Future<void>.delayed(_latency);
    if (code != '000000') {
      return const Result.failure(
        DomainFailure(kind: FailureKind.rejected, code: 'invalid_code'),
      );
    }
    // CONCEPT 2 ONLY. Verifying a contact establishes that this person
    // controls that address and NOTHING else — it is not age eligibility, and
    // none of the five concepts implies another (rule 64). The fixture used to
    // promote an unknown eligibility to `eligible` here, which made a review
    // build skip the date-of-birth step entirely and disagree with the server
    // about the one rule the server is strictest on.
    _status = EligibilityStatus(
      ageEligibility: _status.ageEligibility,
      accountVerified: true,
      photoVerification: _status.photoVerification,
      identityVerification: _status.identityVerification,
    );
    return Result.ok(_status);
  }

  @override
  Future<bool> providerSignInAvailable() async => true;

  @override
  Future<Result<EligibilityStatus>> signInWithApple() => signInWithGoogle();

  @override
  Future<Result<EligibilityStatus>> signInWithGoogle() async {
    await Future<void>.delayed(_latency);
    // The fixture grants concept 2 and leaves concept 1 exactly where it was.
    // A fixture that handed back `eligible` would make the independence of the
    // five concepts untestable in review, which is the one thing review is for.
    _status = EligibilityStatus(
      ageEligibility: _status.ageEligibility,
      accountVerified: true,
      photoVerification: _status.photoVerification,
      identityVerification: _status.identityVerification,
    );
    return Result.ok(_status);
  }

  EligibilityStatus _with(AgeEligibilityState state) => EligibilityStatus(
    ageEligibility: state,
    accountVerified: _status.accountVerified,
    photoVerification: _status.photoVerification,
    identityVerification: _status.identityVerification,
  );
}

/// Chooses the implementation for the running configuration.
///
/// No longer a throwing boundary: `HttpDomainClient` and `HttpDiscoveryClient`
/// exist, so a configured DEV build takes the real path and only an unconfigured
/// one takes fixtures. The fixtures remain for the widget tests and for offline
/// visual review — a golden that needed a network would not be a golden.
DomainClient domainClientFor(AppConfig config) => config.isOffline
    ? FixtureDomainClient()
    : ApiClients.forConfig(config).domain;
