/// Regressions for the defects a device found and the tests did not.
///
/// Four of the six defects in M6 were invisible until the app ran on an Android
/// phone. The goldens were *correct pictures of wrong behaviour* in two cases,
/// which is the uncomfortable part: a golden records what the widget tree
/// produced, so a baseline captured after the defect was introduced enshrines
/// it. These tests assert the behaviour directly, so each one fails on the
/// defect rather than on a changed image.
///
/// The gate review asked that they stay covered where practical. Each group
/// below names the defect it guards and what it would have caught.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/app/call_controller.dart';
import 'package:twinnin/design/components/pill.dart';
import 'package:twinnin/design/components/screen.dart';
import 'package:twinnin/design/components/text.dart';
import 'package:twinnin/design/surface.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/design/tokens/colours.dart';
import 'package:twinnin/design/tokens/typography.dart';
import 'package:twinnin/domain/call_media.dart';
import 'package:twinnin/domain/calls.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/call/call_screen.dart';
import 'package:twinnin/l10n/app_localizations.dart';

/// Pumps [child] at a given text scale, inside the real theme.
Future<void> _pumpScaled(
  WidgetTester tester,
  Widget child, {
  double scale = 1.0,
  Brightness brightness = Brightness.dark,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: TwinninTheme.of(brightness),
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        // Every screen declares its surface class, and the text components
        // refuse to render without one (M3-Surface-Luminance-Strategy §2).
        // Gallery, because none of these fragments is a Theatre surface and
        // ground.0 is exclusive to that class (D-M3-08).
        child: SurfaceScope(
          surface: Surface.resolve(
            surfaceClass: SurfaceClass.gallery,
            systemBrightness: brightness,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: Center(child: child),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// The same wrapper for the tests that build their own tree.
Widget _inGallery(Widget child, {Brightness brightness = Brightness.dark}) =>
    SurfaceScope(
      surface: Surface.resolve(
        surfaceClass: SurfaceClass.gallery,
        systemBrightness: brightness,
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );

/// The font size actually painted, read off the rendered paragraph rather than
/// off the widget's declared style.
double _paintedSize(WidgetTester tester, String text) {
  final richText = tester.widget<RichText>(
    find.descendant(
      of: find.text(text),
      matching: find.byType(RichText),
      matchRoot: true,
    ),
  );
  final span = richText.text as TextSpan;
  final size = span.style?.fontSize;
  expect(size, isNotNull, reason: 'the painted span carries no font size');

  // The scaler the paragraph will apply on top of that size. If it is anything
  // but noScaling, the size above is not the size on screen.
  expect(
    richText.textScaler,
    TextScaler.noScaling,
    reason:
        'DynamicType.resolve has already applied the viewer scale. A paragraph '
        'that scales again multiplies the two — at a 200% setting the headline '
        'rendered at 400%.',
  );
  return size!;
}

void main() {
  // ----------------------------------------------------------------
  group('text is scaled exactly once (found on device)', () {
    // THE DEFECT: `DynamicType.resolve` applies the viewer's text scale itself,
    // because it has to — the display step-down and the caption floor are
    // decisions about the scaled size. `Text` then applied the ambient scaler
    // again. At a 200% setting a 44pt headline rendered at roughly 400%.
    //
    // Why the goldens missed it: the baselines were captured from the same
    // widget tree, so the picture matched. It looked plausible until it was on
    // a phone at the largest accessibility setting.

    testWidgets('a body string at 200% is twice its size, not four times', (
      tester,
    ) async {
      await _pumpScaled(tester, const TwinninText.body('Measure'), scale: 2.0);

      final painted = _paintedSize(tester, 'Measure');
      final base = TypeScale.body.fontSize!;

      expect(
        painted,
        closeTo(base * 2.0, 0.01),
        reason: 'the cap is 200% of the base size, applied once',
      );
    });

    testWidgets('each scale factor is applied once, across the range', (
      tester,
    ) async {
      for (final scale in [1.0, 1.3, 1.5, 2.0, 3.0]) {
        await _pumpScaled(
          tester,
          const TwinninText.body('Measure'),
          scale: scale,
        );
        final painted = _paintedSize(tester, 'Measure');
        final base = TypeScale.body.fontSize!;

        // Clamped at 200% (M2 §3.3) — a 300% system setting still renders at
        // 200%, which is a decision, not a cap we forgot to raise.
        final expected = base * scale.clamp(1.0, DynamicType.maxScale);
        expect(
          painted,
          closeTo(expected, 0.01),
          reason: 'at a ${scale}x setting the painted size should be $expected',
        );
      }
    });

    testWidgets('a display headline steps down rather than quadrupling', (
      tester,
    ) async {
      await _pumpScaled(
        tester,
        const TwinninText.displayL('Headline'),
        scale: 2.0,
      );

      final painted = _paintedSize(tester, 'Headline');

      // Beyond 150% a display headline takes TITLE metrics and the title size
      // is then scaled (M2 §3.3), so at 200% the correct answer is 21 x 2 = 42.
      //
      // The first version of this test asserted `lessThan(displayL)` — 34 —
      // which is wrong: stepping down does not mean getting smaller than the
      // unscaled display size, it means abandoning the display face. The
      // assertion that matters is that the DISPLAY size was not the thing
      // scaled, and was certainly not scaled twice.
      expect(
        painted,
        closeTo(TypeScale.title.fontSize! * 2.0, 0.01),
        reason: 'the stepped-down title scales once, to the 200% cap',
      );
      expect(
        painted,
        lessThan(TypeScale.displayL.fontSize! * DynamicType.maxScale),
        reason: 'the display face was stepped down, not scaled',
      );
      expect(
        painted,
        lessThan(TypeScale.displayL.fontSize! * 2 * 2),
        reason: 'and nowhere near the 4x the double-scaling defect produced',
      );
    });

    testWidgets('a caption never falls below its floor', (tester) async {
      await _pumpScaled(tester, const TwinninText.caption('Basis'), scale: 0.5);
      expect(
        _paintedSize(tester, 'Basis'),
        greaterThanOrEqualTo(TypeScale.captionFloor),
      );
    });
  });

  // ----------------------------------------------------------------
  group('nothing overflows at 200% (found on device)', () {
    // THE DEFECT: two layouts overflowed once text was genuinely twice as
    // large — a Row of working-mark text by 257px, and a review annotation by
    // 13px. An overflow is a thrown exception in a test, so asserting that
    // nothing was thrown is the whole check.

    testWidgets('a long label in a constrained pill does not overflow', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: TwinninTheme.of(Brightness.dark),
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
            child: _inGallery(
              Center(
                // A phone-width column, which is the constraint that actually
                // bites: a desktop review window hid both of these.
                child: SizedBox(
                  width: 390,
                  child: PillAccentScope(
                    screenName: 'regression',
                    child: Pill(
                      label: 'Continuer avec la vérification du compte',
                      onPressed: () {},
                      expand: true,
                      emphasis: PillEmphasis.filled,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester.takeException(),
        isNull,
        reason:
            'the longest fr-CA action label at 200% in a 390pt column must not '
            'overflow — French runs 15-25% longer than English (rule 9)',
      );
    });
  });

  // ----------------------------------------------------------------
  group('the bottom action clears the keyboard (found on device)', () {
    // THE DEFECT: `_BottomAction` padded by `viewPadding.bottom`, the gesture
    // bar, and not by `viewInsets.bottom`, the keyboard. There is no Scaffold
    // in the screen scaffold, so nothing resized the layout for the IME, and on
    // the date-of-birth screen the primary action sat underneath a docked
    // keyboard with no way to scroll to it.
    //
    // It survived the goldens because a golden has no keyboard.

    testWidgets('the action lifts above the IME inset', (tester) async {
      const keyboard = 320.0;

      Future<Rect> actionRect({required double insetBottom}) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: TwinninTheme.of(Brightness.dark),
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(390, 844),
                viewPadding: EdgeInsets.only(bottom: 24),
              ).copyWith(viewInsets: EdgeInsets.only(bottom: insetBottom)),
              child: TwinninScreen(
                surfaceClass: SurfaceClass.workshop,
                bottomAction: PillAccentScope(
                  screenName: 'inset regression',
                  child: Pill(
                    key: const Key('action'),
                    label: 'Continue',
                    onPressed: () {},
                    expand: true,
                    emphasis: PillEmphasis.filled,
                  ),
                ),
                child: ListView(
                  children: const [
                    SizedBox(height: 2000, child: Placeholder()),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        return tester.getRect(find.byKey(const Key('action')));
      }

      final resting = await actionRect(insetBottom: 0);
      final raised = await actionRect(insetBottom: keyboard);

      expect(
        raised.bottom,
        lessThanOrEqualTo(844 - keyboard),
        reason:
            'with a ${keyboard}pt keyboard up, the primary action must sit '
            'above it — not underneath, where it cannot be pressed',
      );
      expect(
        raised.bottom,
        lessThan(resting.bottom),
        reason: 'the action moved up when the keyboard appeared',
      );
      expect(
        tester.takeException(),
        isNull,
        reason:
            'and the content region absorbed the change without overflowing',
      );
    });

    testWidgets('a scrolling screen can reach its last item past the IME', (
      tester,
    ) async {
      // The date-of-birth screen's shape: the primary action is the LAST ITEM
      // IN THE LIST, not a bottomAction. With the viewport still at full height
      // the list had nothing to scroll, so the action under the keyboard could
      // not be reached at all. The fix is that the viewport shrinks, so this
      // asserts the viewport — not the pixel the action happens to land on.
      const keyboard = 320.0;
      await tester.pumpWidget(
        MaterialApp(
          theme: TwinninTheme.of(Brightness.dark),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              viewPadding: EdgeInsets.only(bottom: 24),
            ).copyWith(viewInsets: const EdgeInsets.only(bottom: keyboard)),
            child: TwinninScreen(
              surfaceClass: SurfaceClass.workshop,
              child: ListView(
                children: [
                  const SizedBox(height: 600),
                  const SizedBox(key: Key('last'), height: 44, width: 100),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final viewport = tester.getRect(find.byType(ListView));
      expect(
        viewport.bottom,
        lessThanOrEqualTo(844 - keyboard + 0.01),
        reason:
            'the scroll viewport must end above the keyboard. While it claimed '
            'the full height, its last item was unreachable by any gesture.',
      );

      // And the list is genuinely scrollable, which is what makes the last item
      // reachable rather than merely positioned somewhere.
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      expect(
        position.maxScrollExtent,
        greaterThan(0),
        reason: 'content taller than the shrunken viewport must scroll',
      );
    });

    testWidgets('with no keyboard it still clears the gesture bar', (
      tester,
    ) async {
      // The original behaviour, which was correct and must not be lost: the
      // action clears the gesture bar when there is no keyboard.
      await tester.pumpWidget(
        MaterialApp(
          theme: TwinninTheme.of(Brightness.dark),
          home: const MediaQuery(
            data: MediaQueryData(
              size: Size(390, 844),
              viewPadding: EdgeInsets.only(bottom: 24),
            ),
            child: TwinninScreen(
              surfaceClass: SurfaceClass.workshop,
              bottomAction: SizedBox(
                key: Key('action'),
                height: 44,
                width: 100,
              ),
              child: SizedBox.shrink(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester.getRect(find.byKey(const Key('action'))).bottom,
        lessThanOrEqualTo(844 - 24),
        reason: 'the action clears the 24pt gesture bar',
      );
    });
  });

  // ----------------------------------------------------------------
  group('a pill is a stadium, not a rounded rectangle (found on device)', () {
    // THE DEFECT: the radius was computed from an assumed 44pt minimum height.
    // Once the content made a pill taller than that, height/2 was wrong and the
    // pill rendered as a rounded rectangle. M2 gives three shape roles and pill
    // is `height/2` — so the shape has to be structural rather than arithmetic.

    testWidgets('the shape is a StadiumBorder at any height', (tester) async {
      for (final scale in [1.0, 2.0]) {
        await _pumpScaled(
          tester,
          PillAccentScope(
            screenName: 'regression',
            child: Pill(label: 'Continue', onPressed: () {}),
          ),
          scale: scale,
        );

        final decorated = tester
            .widgetList<DecoratedBox>(find.byType(DecoratedBox))
            .map((d) => d.decoration)
            .whereType<ShapeDecoration>()
            .toList();

        expect(
          decorated,
          isNotEmpty,
          reason:
              'a pill paints a ShapeDecoration, not a BoxDecoration with a '
              'computed borderRadius',
        );
        expect(
          decorated.any((d) => d.shape is StadiumBorder),
          isTrue,
          reason:
              'at a ${scale}x text scale the pill must still be a stadium — '
              'height/2 is a property of the shape, not a number to compute',
        );
      }
    });
  });

  // ----------------------------------------------------------------
  group('the accent budget counts every ember fill (found by reading a screen)', () {
    // THE DEFECT, and the most instructive one: the rule-2 counter watched
    // `Pill` only. A preferences screen carried an ember-filled toggle *and* an
    // ember-filled Save action — two fills, one primary action, and the test
    // written to catch exactly this said nothing. It was found by looking at
    // the rendered screen, not by the test meant to catch it.
    //
    // The fix was to widen the counter rather than recolour the toggle, because
    // recolouring would have left the next component to make the same mistake.

    testWidgets('a non-Pill widget that fills with ember is counted', (
      tester,
    ) async {
      final errors = <Object>[];
      final previous = FlutterError.onError;
      FlutterError.onError = (details) => errors.add(details.exception);

      await tester.pumpWidget(
        MaterialApp(
          theme: TwinninTheme.of(Brightness.dark),
          home: PillAccentScope(
            screenName: 'Preferences',
            child: _inGallery(
              Column(
                children: [
                  // The primary action.
                  Pill(
                    label: 'Save',
                    onPressed: () {},
                    emphasis: PillEmphasis.filled,
                  ),
                  // Anything else that fills with ember. This is the toggle's
                  // shape of mistake, reduced to its essentials.
                  const _EmberFilledThing(),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Restored BEFORE asserting: the test binding asserts if expect() runs
      // while onError is still overridden, which is a 10-minute timeout rather
      // than a readable failure.
      FlutterError.onError = previous;

      expect(
        errors.whereType<StateError>().any(
          (e) => e.message.contains('one accent-filled element'),
        ),
        isTrue,
        reason:
            'two ember fills on one screen must be reported whatever widget '
            'carries them — watching Pill alone is how this got through',
      );
    });

    testWidgets('one fill plus a non-accent control is silent', (tester) async {
      final errors = <Object>[];
      final previous = FlutterError.onError;
      FlutterError.onError = (details) => errors.add(details.exception);

      await tester.pumpWidget(
        MaterialApp(
          theme: TwinninTheme.of(Brightness.dark),
          home: PillAccentScope(
            screenName: 'Preferences',
            child: _inGallery(
              Column(
                children: [
                  Pill(
                    label: 'Save',
                    onPressed: () {},
                    emphasis: PillEmphasis.filled,
                  ),
                  Pill(label: 'Cancel', onPressed: () {}),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      FlutterError.onError = previous;

      expect(
        errors,
        isEmpty,
        reason:
            'one primary action is the rule, not a '
            'violation of it',
      );
    });
  });

  // ================================================================ M8-D
  group('M8-D — the remote video that never appeared', () {
    // THE DEFECT. A video call showed the self-view and a black screen where the
    // counterparty should have been, while the SFU reported two published video
    // tracks. The adapter listened for `ParticipantConnected` and nothing else,
    // so the UI rebuilt at the one moment a remote track is guaranteed NOT to
    // exist — somebody joining — and then never again. `remoteVideo()` was asked
    // once, returned null, and was never asked a second time.
    //
    // WHY NOTHING ELSE CAUGHT IT. The controller was right and the screen was
    // right; the gap was in the one client file that imports the calling SDK,
    // which cannot run in a widget test. It took a device, and the SFU was the
    // thing that proved the frames were arriving.
    //
    // WHAT THIS GUARDS is the contract the fix relies on: the call surface must
    // RE-READ the media layer whenever it reports a change, rather than caching
    // the first answer. A screen that cached would pass every other test here
    // and fail this one.
    testWidgets('the call surface re-reads remote video after a media event', (
      tester,
    ) async {
      final media = _CountingMedia();
      final controller = CallController(
        client: _SilentCalls(),
        mediaFactory: () => media,
      );

      await tester.runAsync(
        () => controller.place(connectionId: 'c', medium: CallMedium.video),
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          locale: const Locale('en', 'CA'),
          home: CallScreen(controller: controller),
        ),
      );
      final before = media.remoteReads;
      expect(before, greaterThan(0), reason: 'it must ask at least once');

      // The media layer reports that something about the remote side changed —
      // a track subscribed, muted or unmuted. The surface must ask again.
      media.emit();
      await tester.pump();
      await tester.pump();

      expect(
        media.remoteReads,
        greaterThan(before),
        reason: 'the surface cached the first answer and never asked again',
      );
      controller.dispose();
    });
  });
}

/// A widget that fills with `accent.ember` and is not a [Pill].
///
/// It registers with the scope, which is the contract every ember-filled widget
/// has to honour. If a future component forgets, this test does not catch it —
/// but the component is then the defect, and the register call is one line.
class _EmberFilledThing extends StatefulWidget {
  const _EmberFilledThing();

  @override
  State<_EmberFilledThing> createState() => _EmberFilledThingState();
}

class _EmberFilledThingState extends State<_EmberFilledThing> {
  AccentFill? _accents;

  @override
  void initState() {
    super.initState();
    // Captured here and released on dispose. Looking the scope up during
    // dispose() is unsafe — "looking up a deactivated widget's ancestor" — and
    // was its own defect earlier in the milestone.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _accents = PillAccentScope.registerAccentFill(context);
    });
  }

  @override
  void dispose() {
    if (_accents != null) _accents!.value--;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    width: 48,
    height: 28,
    decoration: const ShapeDecoration(
      color: Accents.ember,
      shape: StadiumBorder(),
    ),
  );
}

/// Media that counts how often the surface asks it for remote video.
class _CountingMedia implements CallMedia {
  final _events = StreamController<CallMediaEvent>.broadcast();
  int remoteReads = 0;

  void emit() => _events.add(CallMediaEvent.remoteJoined);

  @override
  Stream<CallMediaEvent> get events => _events.stream;
  @override
  CallMediaState get state => CallMediaState.connected;
  @override
  bool get remoteJoined => true;
  @override
  bool get micEnabled => true;
  @override
  bool get cameraEnabled => true;
  @override
  bool? get speakerOn => true;
  @override
  Future<void> connect({
    required String url,
    required String token,
    required String? e2eeKey,
    required bool video,
  }) async {}
  @override
  Future<void> setMicEnabled(bool enabled) async {}
  @override
  Future<void> setCameraEnabled(bool enabled) async {}
  @override
  Future<void> switchCamera() async {}
  @override
  Future<void> setSpeakerOn(bool on) async {}
  @override
  Widget? localVideo() => null;
  @override
  Widget? remoteVideo() {
    remoteReads++;
    return null;
  }

  @override
  Future<void> disconnect() async {}
  @override
  Future<void> dispose() async {
    await _events.close();
  }
}

/// A calling client that answers the one call this regression needs and nothing
/// else. This test is about rendering, not about the lifecycle.
class _SilentCalls implements CallsClient {
  @override
  Future<Result<CallHandle>> start({
    required String connectionId,
    required CallMedium medium,
  }) async => Result.ok(
    CallHandle(
      callId: 'ca11',
      state: CallState.connected,
      medium: medium,
      isInitiator: true,
      join: const JoinGrant(
        url: 'ws://media.invalid',
        token: 't',
        expiresIn: Duration(seconds: 300),
        e2eeKey: 'k',
      ),
    ),
  );

  @override
  Future<Result<IncomingCall?>> incoming() async => const Result.ok(null);
  @override
  Future<Result<CallHandle>> accept({required String callId}) =>
      throw UnimplementedError();
  @override
  Future<Result<CallStatus>> end({
    required String callId,
    bool decline = false,
  }) async => Result.ok(
    CallStatus(
      callId: callId,
      state: CallState.ended,
      medium: CallMedium.video,
      isInitiator: true,
    ),
  );
  @override
  Future<Result<CallStatus>> status({required String callId}) async =>
      Result.ok(
        CallStatus(
          callId: callId,
          state: CallState.connected,
          medium: CallMedium.video,
          isInitiator: true,
        ),
      );
  @override
  Future<Result<JoinGrant>> token({required String callId}) =>
      throw UnimplementedError();
}
