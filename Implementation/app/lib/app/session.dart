/// Session state — what the client knows, and nothing it decided.
///
/// The server is authoritative (rule 6). This holds the last answer the server
/// gave and the onboarding step the user is on; it never derives eligibility,
/// and `refresh()` is the only way the eligibility fields change.
library;

import 'package:flutter/foundation.dart';

import '../domain/client.dart';
import '../domain/eligibility.dart';
import '../domain/result.dart';
import '../observability/analytics.dart';

/// Where the user is in the revised onboarding sequence (CR-027 UX amendment
/// §2.1):
///
///   jurisdiction → account → **DOB** → **account verification** → profile →
///   **eligibility check** → discoverable
///
/// The camera-permission, biometric-consent and scan steps are **not** in this
/// enum. They left the standard path and are reachable only via step-up.
enum OnboardingStep {
  welcome,

  /// Where the person is. D-UX-02 puts this BEFORE account creation, because
  /// jurisdiction decides the age floor, the content ceiling, the required
  /// locales and whether registration is open at all.
  jurisdiction,

  dateOfBirth,
  accountContact,
  accountCode,

  /// The silent server evaluation. No user-facing step unless it returns
  /// `additional_required`.
  evaluating,

  /// Terminal. ON-09.
  ineligible,

  /// Blocking-but-resolvable. The step-up route.
  additionalRequired,

  /// Through. The root tabs open.
  complete,
}

class Session extends ChangeNotifier {
  Session({required DomainClient client, required Analytics analytics})
    : _client = client,
      _analytics = analytics;

  final DomainClient _client;
  final Analytics _analytics;

  OnboardingStep _step = OnboardingStep.welcome;
  EligibilityStatus _status = const EligibilityStatus.unknown();
  DomainFailure? _failure;
  bool _busy = false;

  /// Which request the screen is waiting for. Leaving a step ([goTo]) ABANDONS the wait: busy clears at once and the
  /// abandoned request's late answer is ignored. Without this, going back while a request was in flight (a Google
  /// hand-off whose browser was closed, a slow code request) left `busy` set, and the previous screen stayed greyed
  /// out with its choice made and Continue disabled (owner, emulator, 2026-12-03).
  int _request = 0;

  /// The contact being verified. Held in memory for the duration of the flow and
  /// never logged — `accountCodeSentTo` renders it, telemetry never does.
  String? _pendingContact;

  OnboardingStep get step => _step;
  EligibilityStatus get status => _status;
  DomainFailure? get failure => _failure;
  bool get busy => _busy;
  String get pendingContact => _pendingContact ?? '';

  /// Whether provider sign-in can run here. Null until asked.
  ///
  /// Null and false render identically — the affordance is absent — but they
  /// are kept apart so a review build can tell "not supported" from "not yet
  /// asked" when the answer looks wrong.
  bool? _providerAvailable;
  bool get providerSignInAvailable => _providerAvailable ?? false;

  /// Asked once, before the contact screen draws its affordances.
  Future<void> checkProviderSignIn() async {
    if (_providerAvailable != null) return;
    _providerAvailable = await _client.providerSignInAvailable();
    notifyListeners();
  }

  /// Google sign-in. Satisfies concept 2 and routes on the server's answer.
  ///
  /// A cancelled hand-off is not a failure the user needs told about — they
  /// closed the browser, so they already know. It clears `busy` and leaves the
  /// screen exactly as it was.
  Future<void> signInWithGoogle() => _providerSignIn(_client.signInWithGoogle);

  /// Sign in with Apple (iOS only). Same handling as Google.
  Future<void> signInWithApple() => _providerSignIn(_client.signInWithApple);

  Future<void> _providerSignIn(
    Future<Result<EligibilityStatus>> Function() signIn,
  ) async {
    final ticket = ++_request;
    _busy = true;
    _failure = null;
    notifyListeners();

    final result = await signIn();
    if (ticket != _request) return;
    _busy = false;
    switch (result) {
      case Ok<EligibilityStatus>(:final value):
        _status = value;
        _step = _stepFor(value);
      case Failure<EligibilityStatus>(:final failure):
        if (failure.code != 'provider_cancelled') _failure = failure;
    }
    notifyListeners();
  }

  /// The gate, read from the server's answer. Not computed here.
  bool get canInteract => _status.canInteract;

  /// The step the system back gesture should land on, or null where going back
  /// is not a route this flow offers.
  ///
  /// **This exists because the back control and the system back gesture must be
  /// the same action.** On Android, back is a first-class navigation
  /// affordance; a flow that draws a back control but lets the gesture close
  /// the app has two different back behaviours, and the user learns neither.
  /// The first Android run did exactly that.
  ///
  /// Null for the three steps where there is deliberately nowhere to go:
  ///
  ///   * `welcome` — the top of the flow. Back leaves the app, correctly.
  ///   * `ineligible` — ON-09 is terminal (M0 §4.1), and severity 3 has no
  ///     dismiss. Returning a step here would hand the user a route the
  ///     approved design withheld.
  ///   * `complete` — a root tab is the top of its own stack.
  ///
  /// `evaluating` is also null: a request is in flight, and backing out of a
  /// decision the server is already making would leave the client's idea of the
  /// state behind the server's.
  /// The place the server said is not open, if that was the last answer.
  String? _closedPlace;
  String? get closedPlace => _closedPlace;

  /// Records where the person says they are, then carries on. **The server
  /// resolves it**; this only remembers what to send.
  void chooseJurisdiction(String code, String name) {
    _closedPlace = null;
    _client.declareJurisdiction(code);
    _pendingPlace = name;
    // D-UX-02's ORDER: jurisdiction resolves before account creation, and the
    // account is built before age assurance. The date of birth cannot be asked
    // for first — submitting it is an authenticated call, so before an account
    // exists there is nobody to submit it as, and the screen would sit there
    // silently refusing. Found on a device, walking the real flow.
    goTo(OnboardingStep.accountContact);
  }

  String? _pendingPlace;

  /// CR-065 Screen 2: the place this person chose earlier in THIS session (their own choice, never inferred), so the
  /// country screen can restore it when they come back to it. Null until they choose.
  String? get chosenPlace => _pendingPlace;

  /// Called when provisioning came back `registration_unavailable`, so the
  /// jurisdiction screen can name the place rather than saying "somewhere".
  void jurisdictionClosed() {
    _closedPlace = _pendingPlace;
    goTo(OnboardingStep.jurisdiction);
  }

  OnboardingStep? get backStep => switch (_step) {
    OnboardingStep.welcome => null,
    OnboardingStep.jurisdiction => OnboardingStep.welcome,
    // NOWHERE TO GO BACK TO. By the time a date of birth is asked for, the
    // account exists and has been verified; going "back" would mean undoing
    // something already recorded on the server, which this control does not do.
    OnboardingStep.dateOfBirth => null,
    OnboardingStep.accountContact => OnboardingStep.jurisdiction,
    OnboardingStep.accountCode => OnboardingStep.accountContact,
    OnboardingStep.evaluating => null,
    OnboardingStep.ineligible => null,
    OnboardingStep.additionalRequired => null,
    OnboardingStep.complete => null,
  };

  /// Handles a system back. Returns true when it was consumed.
  bool goBack() {
    final target = backStep;
    if (target == null) return false;
    goTo(target);
    return true;
  }

  void goTo(OnboardingStep step) {
    _step = step;
    _failure = null;
    // Leaving a step abandons whatever it was waiting for (see [_request]).
    _request++;
    _busy = false;
    // The step name is not personal data; the contact and the date are, and
    // neither is in this event.
    _analytics.record(
      AnalyticsEvent('onboarding.step', properties: {'step': step.name}),
    );
    notifyListeners();
  }

  Future<void> submitDateOfBirth(DateTime dob, PlatformAgeSignal signal) =>
      _run(
        () => _client.submitAgeEligibility(
          declaredDateOfBirth: dob,
          signal: signal,
        ),
      );

  Future<void> sendCode(String contact) async {
    _pendingContact = contact;
    final ticket = ++_request;
    _busy = true;
    _failure = null;
    notifyListeners();

    final result = await _client.requestAccountVerificationCode(
      contact: contact,
    );
    if (ticket != _request) return;
    _busy = false;
    switch (result) {
      case Ok<void>():
        _step = OnboardingStep.accountCode;
      case Failure<void>(:final failure):
        _failure = failure;
    }
    notifyListeners();
  }

  Future<void> confirmCode(String code) => _run(
    () => _client.confirmAccountVerificationCode(
      contact: _pendingContact ?? '',
      code: code,
    ),
  );

  Future<void> refresh() => _run(_client.eligibilityStatus);

  Future<void> _run(Future<Result<EligibilityStatus>> Function() call) async {
    final ticket = ++_request;
    _busy = true;
    _failure = null;
    notifyListeners();

    final result = await call();
    if (ticket != _request) return;
    _busy = false;

    switch (result) {
      case Ok<EligibilityStatus>(:final value):
        _status = value;
        _step = _stepFor(value);
      case Failure<EligibilityStatus>(:final failure):
        _failure = failure;
    }
    notifyListeners();
  }

  /// Routes from the server's state. Deliberately total over the enum: a new
  /// server state must be routed here explicitly rather than falling through to
  /// something permissive.
  OnboardingStep _stepFor(
    EligibilityStatus status,
  ) => switch (status.ageEligibility) {
    AgeEligibilityState.eligible => OnboardingStep.complete,
    AgeEligibilityState.ineligible => OnboardingStep.ineligible,
    AgeEligibilityState.additionalRequired => OnboardingStep.additionalRequired,
    // Not yet established. Continue the sequence; the account step is what is
    // still outstanding once a date of birth has been accepted.
    AgeEligibilityState.unknown =>
      status.accountVerified
          ? OnboardingStep.dateOfBirth
          : OnboardingStep.accountContact,
  };
}
