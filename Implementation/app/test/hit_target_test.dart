/// Hit targets — CR-031.
///
/// The Android device run measured every primary control at **44.2 dp** against
/// Android's **48 dp** minimum. 44 pt is the iOS figure and is correct there;
/// Android and iOS are both shipping products (rule 72), so a minimum that
/// satisfies one and fails the other is not a minimum.
///
/// **The approved resolution separates two things that had been one number**:
///
/// * `Layout.touchTarget` (44) is the **visual** minimum from
///   `M2-Design-Tokens.md` §9. It is unchanged, and no frozen baseline moves.
/// * `Layout.hitTarget` (48) is the **hit and semantic** minimum. The painted
///   object may stay 44; what a finger and a screen reader address must be 48.
///
/// Why this test measures the **semantics tree** rather than widget sizes: the
/// semantic rect is what TalkBack announces and what `uiautomator` reports, so
/// it is the thing the device check measured. A `GestureDetector` with a
/// generous hit area but a small semantic node would pass a widget-size check
/// and still fail on the device — which is the failure mode that produced
/// CR-031 in the first place.
///
/// This is the regression test CR-031 asked for. A logical-pixel assertion is
/// exactly what failed to catch the original defect, so this asserts in logical
/// pixels **and** `android_validation` converts dp at the device density.
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/game.dart';
import 'package:twinnin/features/play/play_controller.dart';
import 'package:twinnin/app/discovery_controller.dart';
import 'package:twinnin/design/components/screen.dart';
import 'package:twinnin/design/surface.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/design/tokens/space.dart';
import 'package:twinnin/domain/discovery.dart';
import 'package:twinnin/domain/discovery_fixtures.dart';
import 'package:twinnin/domain/eligibility.dart';
import 'package:twinnin/features/account/verification_status_screen.dart';
import 'package:twinnin/features/connections/connections_screen.dart';
import 'package:twinnin/features/discovery/discover_screen.dart';
import 'package:twinnin/features/discovery/match_screen.dart';
import 'package:twinnin/features/discovery/preferences_screen.dart';
import 'package:twinnin/features/onboarding/account_screen.dart';
import 'package:twinnin/features/onboarding/date_of_birth_screen.dart';
import 'package:twinnin/features/onboarding/welcome_screen.dart';
import 'package:twinnin/features/shell/root_shell.dart';
import 'package:twinnin/l10n/app_localizations.dart';
import 'package:twinnin/observability/analytics.dart';

const _phone = Size(390, 844);

/// One undersized target, named well enough to find.
class _Short {
  _Short(this.label, this.size);
  final String label;
  final Size size;

  @override
  String toString() {
    // A semantic label often repeats itself across a newline (uiautomator shows
    // the same doubling). The first line is the readable name.
    final name = label.isEmpty ? '(unlabelled)' : label.split('\n').first;
    return '"$name" '
        '${size.width.toStringAsFixed(1)}x${size.height.toStringAsFixed(1)}';
  }
}

/// Every node a user can activate, with its semantic rect.
List<_Short> _undersizedTargets(WidgetTester tester) {
  final short = <_Short>[];

  void visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    final activatable =
        data.hasAction(SemanticsAction.tap) || data.flagsCollection.isButton;

    if (activatable) {
      // The rect in the node's own coordinates, scaled by any transform on the
      // way up. `node.rect` is local; the transform is what makes it comparable.
      final rect = MatrixUtils.transformRect(
        node.transform ?? Matrix4.identity(),
        node.rect,
      );
      final size = rect.size;
      // RULE 58 (2026-12-04): a control PART-SCROLLED out of a list reports only its visible sliver (the Discover
      // profile story, owner's redesign, put a full-size "Invite to play" button half below the fold). A screen reader
      // scrolls a control fully into view before activating it, so the sliver is not the target's size. Exempt ONLY a
      // node whose rect meets an ancestor's paint clip — an unclipped short control still fails exactly as before.
      final clip = node.parentPaintClipRect;
      final clipped =
          clip != null &&
          (node.rect.top <= clip.top + 0.01 ||
              node.rect.bottom >= clip.bottom - 0.01 ||
              node.rect.left <= clip.left + 0.01 ||
              node.rect.right >= clip.right - 0.01);
      // Zero-sized nodes are offstage or clipped away and are not targets.
      if (size.width > 0 && size.height > 0 && !clipped) {
        if (size.width + 0.01 < Layout.hitTarget ||
            size.height + 0.01 < Layout.hitTarget) {
          short.add(_Short(data.label, size));
        }
      }
    }
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  // Entered through `getSemantics`, which is the supported accessor.
  // `rootPipelineOwner.semanticsOwner` is null under the test binding, and the
  // older `pipelineOwner` spelling is deprecated.
  visit(tester.getSemantics(find.byType(MaterialApp)));
  return short;
}

Future<void> _pump(
  WidgetTester tester,
  Widget screen, {
  Brightness mode = Brightness.dark,
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = _phone * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: TwinninTheme.of(mode),
      locale: const Locale('en', 'CA'),
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          platformBrightness: mode,
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
      home: screen,
    ),
  );
  // The fixture client simulates latency with Future.delayed, and
  // `pumpAndSettle` does not advance past a pending timer — it settles the
  // animation clock. The screens that load from a controller need the delay
  // flushed first, or they leave a pending timer and fail the test for a reason
  // that has nothing to do with hit targets.
  await tester.pump(const Duration(milliseconds: 800));
  await tester.pumpAndSettle();
}

const _candidate = Candidate(
  id: 'f1000000-0000-4000-8000-000000000001',
  displayName: 'Rae',
  age: 29,
  bio: 'Maps the city by its coffee. Will lose at cards gracefully.',
  distanceBand: 'distance.under_5km',
  effectiveCeiling: IntensityLevel.flirty,
);

final _matches = [
  MatchSummary(
    id: 'm1',
    counterpartyId: 'f1000000-0000-4000-8000-000000000002',
    displayName: 'Noor',
    matchedAt: DateTime.utc(2026, 10, 31, 9),
    distanceBand: 'distance.5_10km',
    effectiveCeiling: IntensityLevel.romantic,
    connected: false,
  ),
];

void main() {
  DiscoveryController controller() {
    final c = DiscoveryController(
      client: FixtureDiscoveryClient(),
      analytics: const ConsoleAnalytics(),
    );
    addTearDown(c.dispose);
    return c;
  }

  const eligible = EligibilityStatus(
    ageEligibility: AgeEligibilityState.eligible,
    accountVerified: true,
    photoVerification: Capability.unavailable('not_implemented_in_mvp'),
    identityVerification: Capability.unavailable('not_implemented_in_mvp'),
  );

  /// Every screen M6 delivers that carries a control.
  final screens = <String, Widget Function()>{
    'ON-02 Welcome': () => WelcomeScreen(onContinue: () {}, onSignIn: () {}),
    'ON-08 Date of birth': () => DateOfBirthScreen(onSubmit: (_, _) {}),
    'ON-05 Account contact': () => AccountContactScreen(onSend: (_) {}),
    'ON-06 Verification code': () => AccountCodeScreen(
      contact: 'you@example.invalid',
      onConfirm: (_) {},
      onResend: () {},
    ),
    'Verification status': () =>
        const VerificationStatusScreen(status: eligible),
    'DS-01 Discover': () =>
        DiscoverScreen(candidate: _candidate, onDecide: (_) {}),
    'DS-06 Discover empty': () => TwinninScreen(
      surfaceClass: SurfaceClass.gallery,
      child: DiscoverEmpty(onAdjustPreferences: () {}),
    ),
    'The match moment': () => MatchScreen(
      counterpartyName: 'Noor',
      onPlayNow: () {},
      onKeepLooking: () {},
    ),
    'CN-01 Connections': () => TwinninScreen(
      surfaceClass: SurfaceClass.gallery,
      child: ConnectionsScreen(
        matches: _matches,
        onPlay: (_) {},
        onOpen: (_) {},
      ),
    ),
    'PB-09 Preferences': () => PreferencesScreen(
      initial: const DiscoveryPreferences(hideDistance: true),
      onSave: (_) {},
      onBack: () {},
    ),
    'Root shell — four tabs': () => RootShell(
      play: PlayController(client: const UnavailableGameClient()),
      status: eligible,
      discovery: controller(),
      onContinueSetup: () {},
    ),
    'Root shell — gated': () => RootShell(
      play: PlayController(client: const UnavailableGameClient()),
      status: const EligibilityStatus.unknown(),
      discovery: controller(),
      onContinueSetup: () {},
    ),
  };

  group('CR-031 — every activatable target meets the hit minimum', () {
    for (final entry in screens.entries) {
      testWidgets('${entry.key} at 100%', (tester) async {
        final handle = tester.ensureSemantics();
        await _pump(tester, entry.value());

        final short = _undersizedTargets(tester);
        expect(
          short,
          isEmpty,
          reason:
              '${entry.key}: ${short.length} target(s) below '
              '${Layout.hitTarget}pt — $short\n'
              'The painted object may stay ${Layout.touchTarget}pt; what a '
              'finger and a screen reader address may not.',
        );
        handle.dispose();
      });
    }

    testWidgets('and at 200% text, where layouts reflow', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        WelcomeScreen(onContinue: () {}, onSignIn: () {}),
        textScale: 2.0,
      );
      expect(_undersizedTargets(tester), isEmpty);
      handle.dispose();
    });
  });

  group('the two minimums stay distinct', () {
    test('the visual minimum is unchanged and the hit minimum is larger', () {
      // M2-Design-Tokens §9 is a frozen approved baseline. CR-031 does not
      // move it: it adds a second, larger number for a different job. If these
      // ever collapse back into one, one of the two requirements is being
      // dropped silently.
      expect(
        Layout.touchTarget,
        44.0,
        reason: 'the approved VISUAL minimum (M2 §9) must not drift',
      );
      expect(
        Layout.hitTarget,
        greaterThanOrEqualTo(48.0),
        reason: "Android's minimum, which also satisfies iOS's 44",
      );
      expect(Layout.hitTarget, greaterThan(Layout.touchTarget));
    });
  });
}
