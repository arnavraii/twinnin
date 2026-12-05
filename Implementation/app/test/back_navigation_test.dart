/// Back navigation.
///
/// The rule being protected: **the back control and the system back gesture are
/// the same action.** On Android back is a first-class navigation affordance,
/// and a flow that draws a control but lets the gesture close the app has two
/// different back behaviours. The first Android run did exactly that, which is
/// why these are tests rather than a convention.
///
/// And the exceptions, which are deliberate rather than omissions:
///
///   * `welcome` — the top of the flow. Back leaves the app.
///   * `ineligible` — ON-09 is terminal (M0 §4.1), and a severity-3 interstitial
///     has **no dismiss, only the stated route** (D-UX-09).
///   * `complete` — a root tab is the top of its own stack.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/app/session.dart';
import 'package:twinnin/domain/client.dart';
import 'package:twinnin/domain/eligibility.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/observability/analytics.dart';

void main() {
  Session session() => Session(
    client: FixtureDomainClient(),
    analytics: const ConsoleAnalytics(),
  );

  test('every onboarding step either goes back or says why it cannot', () {
    // Total over the enum, so a new step cannot be added without deciding what
    // back means for it.
    const expected = <OnboardingStep, OnboardingStep?>{
      OnboardingStep.welcome: null,
      OnboardingStep.jurisdiction: OnboardingStep.welcome,
      // NOWHERE TO GO BACK TO. By the time a date of birth is asked for the
      // account exists and has been verified; "back" would mean undoing
      // something already recorded on the server, which this control does not
      // do. D-UX-02's order is jurisdiction, then account, then eligibility.
      OnboardingStep.dateOfBirth: null,
      OnboardingStep.accountContact: OnboardingStep.jurisdiction,
      OnboardingStep.accountCode: OnboardingStep.accountContact,
      OnboardingStep.evaluating: null,
      OnboardingStep.ineligible: null,
      OnboardingStep.additionalRequired: null,
      OnboardingStep.complete: null,
    };

    expect(
      expected.keys.toSet(),
      OnboardingStep.values.toSet(),
      reason: 'A new onboarding step must declare its back behaviour.',
    );

    for (final entry in expected.entries) {
      final s = session()..goTo(entry.key);
      expect(s.backStep, entry.value, reason: 'back from ${entry.key.name}');
    }
  });

  test('a mistyped contact can be corrected', () {
    // The one that matters most in practice: without a route back from the code
    // screen, a typo strands the user on a code they can never receive.
    final s = session()..goTo(OnboardingStep.accountCode);
    expect(s.goBack(), isTrue);
    expect(s.step, OnboardingStep.accountContact);
  });

  test('the terminal screen does not go back', () {
    final s = session()..goTo(OnboardingStep.ineligible);
    expect(
      s.goBack(),
      isFalse,
      reason:
          'ON-09 is terminal and severity 3 has no dismiss. A back route '
          'here would hand the user something the approved design withheld.',
    );
    expect(s.step, OnboardingStep.ineligible);
  });

  test('back never walks into the gate', () {
    // There is no `ineligible -> eligible` edge on the server, so "back out of
    // the gate" is not a transition that exists to offer.
    //
    // **Test defect, corrected (rule 58).** The first version asserted that
    // after `goBack()` the step is never `complete`. That failed for the right
    // reason and the wrong one: starting *at* `complete`, back is correctly
    // refused, so the step is still `complete` — and the assertion read that
    // as a violation. What the rule actually forbids is back *arriving at*
    // `complete` from somewhere else, so the assertion now checks the
    // transition rather than the resting state.
    for (final step in OnboardingStep.values) {
      final s = session()..goTo(step);
      final moved = s.goBack();
      if (!moved) continue;
      expect(
        s.step,
        isNot(OnboardingStep.complete),
        reason: 'back reached the interactive shell from ${step.name}',
      );
    }
  });

  test('welcome leaves the app rather than looping', () {
    final s = session()..goTo(OnboardingStep.welcome);
    expect(s.goBack(), isFalse);
    expect(s.step, OnboardingStep.welcome);
  });

  // Owner, emulator, 2026-12-03: back from the sign-in screen while a Google hand-off was still open left the country
  // screen greyed out — Ontario chosen, Continue disabled — because `busy` stayed set until a request that never
  // answered. Leaving a step abandons the wait, and the abandoned answer is ignored when it finally arrives.
  test(
    'going back while a request is in flight clears busy, and the late answer is ignored',
    () async {
      final client = _HangingGoogle();
      final s = Session(client: client, analytics: const ConsoleAnalytics())
        ..goTo(OnboardingStep.accountContact);
      unawaited(s.signInWithGoogle());
      expect(s.busy, isTrue);

      expect(s.goBack(), isTrue);
      expect(s.step, OnboardingStep.jurisdiction);
      expect(
        s.busy,
        isFalse,
        reason: 'the country screen must be usable again',
      );

      // The abandoned hand-off answers late: it must not move the person off the screen they are on.
      client.answer.complete(const Ok(EligibilityStatus.unknown()));
      await Future<void>.delayed(Duration.zero);
      expect(s.step, OnboardingStep.jurisdiction);
      expect(s.busy, isFalse);
    },
  );
}

class _HangingGoogle extends FixtureDomainClient {
  final answer = Completer<Result<EligibilityStatus>>();

  @override
  Future<Result<EligibilityStatus>> signInWithGoogle() => answer.future;
}
