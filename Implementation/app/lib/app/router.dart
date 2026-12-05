/// Routing.
///
/// The onboarding sequence is **state-driven, not stack-driven**: the screen
/// shown is a function of [Session.step], which is itself a function of the
/// server's answer. There is no `Navigator.push` into eligibility, because a
/// pushed route can be popped, and "back out of the gate" is not a transition the
/// state machine has.
///
/// That mirrors the server deliberately. `app.age_eligibility_transitions` has no
/// `ineligible -> eligible` edge, and the client should not be able to express one
/// either — not even as a back gesture.
library;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../config/environment.dart';
import '../design/components/interstitial.dart';
import '../design/components/screen.dart';
import '../design/components/text.dart';
import '../design/surface.dart';
import '../design/theme.dart';
import '../design/tokens/motion.dart';
import '../design/tokens/space.dart';
import '../domain/result.dart';

import '../features/onboarding/account_screen.dart';
import '../features/onboarding/date_of_birth_screen.dart';
import '../features/onboarding/welcome_screen.dart';
import '../features/play/play_controller.dart';
import '../features/onboarding/jurisdiction_screen.dart';
import '../features/onboarding/profile_controller.dart';
import '../features/onboarding/profile_flow.dart';
import '../features/shell/root_shell.dart';
import '../l10n/app_localizations.dart';
import 'discovery_controller.dart';
import '../domain/chat.dart';
import '../domain/date_safety.dart';
import '../domain/safety_resources.dart';
import '../domain/support.dart';
import '../domain/restriction.dart';
import '../domain/dates.dart';
import 'call_controller.dart';
import 'connections_controller.dart';
import 'notifications_controller.dart';
import 'push_controller.dart';
import 'session.dart';

class TwinninRouter extends StatelessWidget {
  const TwinninRouter({
    required this.session,
    required this.discovery,
    required this.play,
    this.profile,
    this.connections,
    this.chat,
    this.dates,
    this.dateSafety,
    this.safetyResources,
    this.support,
    this.restriction,
    this.regionUnavailable,
    this.notifications,
    this.push,
    this.calls,
    super.key,
  });

  final Session session;
  final DiscoveryController discovery;
  final PlayController play;

  /// M8-A. Null where there is no server to ask, for the same reason
  /// [profile] is: a fixture build has no connections, and a list of invented
  /// ones would be a surface that cannot be wrong.
  final ConnectionsController? connections;

  /// M8-B. Null in a fixture build, for the same reason [connections] is.
  final ChatClient? chat;

  /// M9-A. Null where there is no server.
  final DatesClient? dates;

  /// M9-C after-care; null where it is not offered.
  final DateSafetyClient? dateSafety;

  /// M9-D: safety resources; null where none is wired.
  final SafetyResourcesClient? safetyResources;

  /// M10-D: Help & support (AC-13). Null in a fixture build.
  final SupportClient? support;

  /// M11-A: the restriction notice (SF-09) and appeal. Null in a fixture build.
  final RestrictionClient? restriction;

  /// CR-055: fires when the server answers `jurisdiction_unavailable` (SY-12). Null in a fixture build.
  final Listenable? regionUnavailable;

  /// M8-C. Null in a fixture build: a quiet window set against no server would
  /// be a preference that silently does nothing.
  final NotificationsController? notifications;

  /// M8-C. Null where there is no server to register with.
  final PushController? push;

  /// M8-D. Null in a fixture build: there is nobody to call and nobody to be
  /// called by, and a ring invented locally would be a surface that cannot be
  /// wrong.
  final CallController? calls;

  /// Null where there is no server to ask — a fixture build has no profile to
  /// build, and showing an empty flow would be worse than showing the tabs.
  final ProfileController? profile;

  /// The name of a place, for the sentence that says it is not open yet.
  /// Looked up rather than stored: the code is what travels.
  static String _placeName(String code) {
    for (final place in [...canadianPlaces, ...unitedStatesPlaces]) {
      if (place.code == code) return place.name;
    }
    return code;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    // The PROFILE decides between the profile flow and the tabs (below), so the router must rebuild
    // when it changes, not only when the session does. M11-F device QA found the dead end: session
    // and profile refresh concurrently at launch; when readiness landed after the session's last
    // change, the flow reached "done", called followServer(), and nothing rebuilt the router — the
    // person sat on "That is everything." with no tabs and no way out.
    listenable: Listenable.merge([session, ?profile]),
    builder: (context, _) {
      final motion = MotionPolicy.of(context);

      // The system back gesture is the SAME action as the back control.
      //
      // The flow is state-driven rather than stack-driven, so there is nothing
      // for the platform to pop: without this, Android back closed the app from
      // the middle of onboarding while the on-screen control went back a step.
      // Two different back behaviours is worse than one, whichever one is
      // right. `canPop` is false only where the session says back is a real
      // route, so the terminal and root cases still leave the app.
      return PopScope(
        canPop: session.backStep == null,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) session.goBack();
        },
        child: AnimatedSwitcher(
          duration: motion.duration(
            MotionDuration.transition,
            isMovement: false,
          ),
          switchInCurve: motion.curve(Easings.standard),
          child: KeyedSubtree(
            key: ValueKey(session.step),
            child: _screenFor(context),
          ),
        ),
      );
    },
  );

  Widget _screenFor(BuildContext context) {
    final l10n = L10n.of(context);

    return switch (session.step) {
      OnboardingStep.welcome => WelcomeScreen(
        onContinue: () => session.goTo(OnboardingStep.jurisdiction),
        onSignIn: () => session.goTo(OnboardingStep.accountContact),
        backdrop: WelcomeScreen.artwork,
        logo: const Image(image: WelcomeScreen.logoAsset),
      ),

      OnboardingStep.jurisdiction => JurisdictionScreen(
        busy: session.busy,
        closedPlace: session.closedPlace,
        // CR-065: restore ONLY the person's own earlier choice in this session; nothing is inferred.
        restoredPlace: session.closedPlace ?? session.chosenPlace,
        onChoose: (code) => session.chooseJurisdiction(code, _placeName(code)),
        onBack: () => session.goTo(OnboardingStep.welcome),
      ),

      // AFTER the account exists. Submitting a date of birth is an
      // authenticated call, and the server is what decides eligibility from it.
      OnboardingStep.dateOfBirth => DateOfBirthScreen(
        busy: session.busy,
        onSubmit: session.submitDateOfBirth,
      ),

      OnboardingStep.accountContact => AccountContactScreen(
        busy: session.busy,
        onSend: session.sendCode,
        country: countryOfPlace(session.chosenPlace),
        onGoogle: session.providerSignInAvailable
            ? session.signInWithGoogle
            : null,
        // Apple: iOS ONLY, and only once the provider is configured (owner, 2026-12-02).
        onApple:
            session.providerSignInAvailable &&
                defaultTargetPlatform == TargetPlatform.iOS &&
                AppConfig.appleSignInEnabled
            ? session.signInWithApple
            : null,
        onBack: () => session.goTo(OnboardingStep.jurisdiction),
      ),

      OnboardingStep.accountCode => AccountCodeScreen(
        contact: session.pendingContact,
        busy: session.busy,
        invalid: session.failure?.code == 'invalid_code',
        onConfirm: session.confirmCode,
        onResend: () => session.sendCode(session.pendingContact),
        // Back to contact entry. Without this a mistyped address strands the
        // user on a code they can never receive.
        onBack: () => session.goTo(OnboardingStep.accountContact),
      ),

      // The eligibility evaluation is silent. This surface exists only because a
      // network round trip takes time; it says nothing about what is being
      // evaluated, because the user was never told a check was happening.
      OnboardingStep.evaluating => const EvaluatingScreen(),

      // ON-09. Severity 3, terminal: no routes at all, and no dismiss.
      OnboardingStep.ineligible => BlockingInterstitial(
        severity: Severity.blocking,
        // Filled glyph — one of the three signals carrying severity 3.
        glyph: Icons.block,
        headline: l10n.under18Headline,
        body: l10n.under18Body,
        footnote: l10n.under18Footnote,
      ),

      // The new severity-2 interstitial. Blocking-but-resolvable.
      //
      // It states that interaction is paused and what completes it. It must NOT
      // state why it was triggered where the trigger was a report: disclosing
      // that would identify the reporter and invite retaliation. That is a safety
      // requirement, not a copy preference.
      OnboardingStep.additionalRequired => BlockingInterstitial(
        severity: Severity.actionRequired,
        glyph: Icons.lock_clock_outlined,
        headline: l10n.additionalHeadline,
        body: l10n.additionalBody,
        routes: [
          InterstitialRoute(
            label: l10n.additionalContinue,
            // Step-up is the only route into `eligible` from here, and it is
            // the server that grants it. M6 does not build the step-up flow.
            onSelected: session.refresh,
          ),
          InterstitialRoute(
            label: l10n.additionalLater,
            onSelected: () => session.goTo(OnboardingStep.complete),
          ),
        ],
      ),

      // ELIGIBLE, BUT NOT YET SOMEBODY ANOTHER PERSON CAN SEE. The profile
      // flow stands between eligibility and the tabs, routed from the
      // SERVER's readiness rather than from a local step counter — so
      // somebody who closes the app halfway through lands where they are.
      OnboardingStep.complete
          when profile != null && profile!.step != ProfileStep.done =>
        ProfileFlow(
          controller: profile!,
          onDone: () => profile!.followServer(),
        ),

      OnboardingStep.complete => RootShell(
        status: session.status,
        discovery: discovery,
        play: play,
        connections: connections,
        chat: chat,
        dates: dates,
        dateSafety: dateSafety,
        safetyResources: safetyResources,
        support: support,
        restriction: restriction,
        regionUnavailable: regionUnavailable,
        notifications: notifications,
        push: push,
        calls: calls,
        onContinueSetup: () => session.goTo(OnboardingStep.dateOfBirth),
      ),
    };
  }
}

/// The silent evaluation, while a round trip is in flight.
///
/// **No progress indicator**, in keeping with the waiting beat: a bar that stalls
/// is worse than no bar. Here it is a slow light breath on a still surface.
class EvaluatingScreen extends StatelessWidget {
  const EvaluatingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    return TwinninScreen(
      surfaceClass: SurfaceClass.workshop,
      child: ContentColumn(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const LightBreath(),
            const SizedBox(height: Space.s8),
            TwinninText.displayL(
              l10n.checkingHeadline,
              align: TextAlign.center,
            ),
            const SizedBox(height: Space.s3),
            TwinninText.bodyL(
              l10n.checkingBody,
              ink: InkLevel.mid,
              align: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// A slow, continuous light breath: 100% → 88% → 100% over 2,400 ms,
/// `ease.light`. Not a spinner.
///
/// Under reduced motion it holds still rather than pulsing, and the copy beside
/// it is already literal — which is the contract rule 37 sets.
class LightBreath extends StatefulWidget {
  const LightBreath({super.key});

  @override
  State<LightBreath> createState() => _LightBreathState();
}

class _LightBreathState extends State<LightBreath>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: MotionDuration.breath,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MotionPolicy.of(context).reduced) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surface = SurfaceScope.of(context);

    return AnimatedBuilder(
      animation: CurvedAnimation(parent: _controller, curve: Easings.light),
      builder: (context, _) {
        // Opacity only — never layout, never size (§2.3).
        final intensity = 1.0 - (_controller.value * 0.12);
        return Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                surface.action.withValues(alpha: 0.22 * intensity),
                surface.action.withValues(alpha: 0.0),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The failure surface, shared by every asynchronous screen.
///
/// Copy is chosen from [FailureKind], never from server prose: raw server text is
/// unlocalised, and echoing a detailed reason would undo the disclosure parity
/// the backend maintains with constant-shape responses and a timing floor.
class FailureView extends StatelessWidget {
  const FailureView({required this.failure, required this.onRetry, super.key});

  final DomainFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    final (headline, body) = switch (failure.kind) {
      FailureKind.offline => (l10n.errorOfflineHeadline, l10n.errorOfflineBody),
      FailureKind.unavailable => (
        l10n.errorUnavailableHeadline,
        l10n.errorUnavailableBody,
      ),
      FailureKind.rejected || FailureKind.unauthenticated => (
        l10n.errorRejectedHeadline,
        l10n.errorRejectedBody,
      ),
    };

    return BlockingInterstitial(
      severity: Severity.informational,
      glyph: Icons.cloud_off_outlined,
      headline: headline,
      body: body,
      routes: [InterstitialRoute(label: l10n.errorRetry, onSelected: onRetry)],
    );
  }
}
