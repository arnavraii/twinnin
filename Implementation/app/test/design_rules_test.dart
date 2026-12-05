/// Tests for the design-system rules that are otherwise review conventions.
///
/// The ones worth automating are the ones where a reviewer has to remember
/// something: `ground.0` belonging to Class A, one accent fill per screen, and
/// the two Dynamic Type behaviours. A test that only re-states a token's hex
/// value would prove nothing, so none of those are here.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/design/components/pill.dart';
import 'package:twinnin/design/components/screen.dart';
import 'package:twinnin/design/surface.dart';
import 'package:twinnin/design/tokens/colours.dart';
import 'package:twinnin/design/tokens/typography.dart';

void main() {
  group('M3 rule 1 — ground.0 belongs to Class A', () {
    test('Theatre takes ground.0 and ignores the system appearance', () {
      for (final mode in Brightness.values) {
        final surface = Surface.resolve(
          surfaceClass: SurfaceClass.theatre,
          systemBrightness: mode,
        );
        expect(
          surface.brightness,
          Brightness.dark,
          reason: 'A game at noon is still a lit stage.',
        );
        expect(surface.ground, Grounds.ground0.dark);
      }
    });

    test(
      'no Gallery or Workshop surface resolves to dark ground.0, in any mode',
      () {
        for (final cls in [SurfaceClass.gallery, SurfaceClass.workshop]) {
          for (final mode in Brightness.values) {
            final surface = Surface.resolve(
              surfaceClass: cls,
              systemBrightness: mode,
            );
            expect(
              surface.ground,
              isNot(Grounds.ground0.dark),
              reason: '$cls in $mode reached the theatre floor.',
            );
          }
        }
      },
    );

    test('navigation chrome is ground.2, never ground.0 — D-M3-08', () {
      // The chrome exception was proposed at M3 and rejected. This is the test
      // that would have failed under the version I recommended.
      for (final cls in SurfaceClass.values) {
        for (final mode in Brightness.values) {
          final surface = Surface.resolve(
            surfaceClass: cls,
            systemBrightness: mode,
          );
          expect(surface.chrome, Grounds.ground2.of(surface.brightness));
          expect(surface.chrome, isNot(Grounds.ground0.dark));
        }
      }
    });
  });

  group('M2 typography §3.3 — Dynamic Type', () {
    test('display steps down to title metrics beyond 150%', () {
      final at140 = DynamicType.resolve(
        TypeScale.displayL,
        scaler: const TextScaler.linear(1.4),
        isDisplay: true,
      );
      expect(
        at140.fontFamily,
        Families.display,
        reason: 'Still a display headline at 140%.',
      );

      final at180 = DynamicType.resolve(
        TypeScale.displayL,
        scaler: const TextScaler.linear(1.8),
        isDisplay: true,
      );
      expect(
        at180.fontFamily,
        Families.text,
        reason:
            'Beyond 150% it takes title metrics rather than wrapping a '
            '44pt serif to five lines.',
      );
    });

    test('caption never scales below its floor', () {
      // A scaler below 1.0 is reachable: some platforms expose a smaller-text
      // setting, and the floor is a floor in both directions.
      final small = DynamicType.resolve(
        TypeScale.caption,
        scaler: const TextScaler.linear(0.5),
      );
      expect(small.fontSize, TypeScale.captionFloor);
    });

    test('scaling is capped at 200%', () {
      final huge = DynamicType.resolve(
        TypeScale.body,
        scaler: const TextScaler.linear(4),
      );
      expect(huge.fontSize, TypeScale.body.fontSize! * DynamicType.maxScale);
    });
  });

  group('M3 rule 2 — one accent-filled element per screen', () {
    testWidgets('a single filled pill is fine', (tester) async {
      await tester.pumpWidget(
        _screen([
          Pill(
            label: 'Continue',
            onPressed: () {},
            emphasis: PillEmphasis.filled,
          ),
          Pill(
            label: 'Not now',
            onPressed: () {},
            emphasis: PillEmphasis.outlined,
          ),
        ]),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('a second filled pill is reported', (tester) async {
      await tester.pumpWidget(
        _screen([
          Pill(
            label: 'Continue',
            onPressed: () {},
            emphasis: PillEmphasis.filled,
          ),
          Pill(
            label: 'Also me',
            onPressed: () {},
            emphasis: PillEmphasis.filled,
          ),
        ]),
      );
      // Reported after the frame, so the complaint is about the design rule and
      // not about a half-built element tree.
      await tester.pump();

      final error = tester.takeException();
      expect(
        error,
        isStateError,
        reason: 'A screen with two ember fills has no primary action.',
      );
      expect((error as StateError).message, contains('rule 2'));
    });
  });
}

Widget _screen(List<Widget> children) => MaterialApp(
  home: TwinninScreen(
    surfaceClass: SurfaceClass.workshop,
    child: PillAccentScope(
      screenName: 'test',
      child: Column(children: children),
    ),
  ),
);
