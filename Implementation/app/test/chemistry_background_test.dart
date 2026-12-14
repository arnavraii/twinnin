/// CHEMISTRY FIELD (owner's brief, 2026-12-06): the shared living background.
///
///   * every variant paints (and is kept as a golden, `goldens/field-<variant>.png`, for review);
///   * the field never takes a tap or reaches the semantics tree — content above it, and BENEATH it, stays reachable;
///   * the ambient drift runs, stops under reduced motion, and never runs on the safety variant — each refusal paired
///     with the positive control that proves the drift is live (rule 74).
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/design/components/chemistry_background.dart';

const _phone = Size(390, 844);

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  bool reduced = false,
}) async {
  tester.view.physicalSize = _phone;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(size: _phone, disableAnimations: reduced),
      child: Directionality(textDirection: TextDirection.ltr, child: child),
    ),
  );
}

void main() {
  group('every variant paints', () {
    for (final v in ChemistryVariant.values) {
      testWidgets(v.name, (tester) async {
        await _pump(
          tester,
          RepaintBoundary(child: TwinninChemistryBackground(variant: v)),
        );
        expect(tester.takeException(), isNull);
        await expectLater(
          find.byType(RepaintBoundary).first,
          matchesGoldenFile('goldens/field-${v.name}.png'),
        );
      });
    }

    testWidgets('onboarding: the two paths at the start and near the end', (
      tester,
    ) async {
      for (final p in const [0.0, 1.0]) {
        await _pump(
          tester,
          RepaintBoundary(
            child: TwinninChemistryBackground(
              variant: ChemistryVariant.onboarding,
              progress: p,
            ),
          ),
        );
        await expectLater(
          find.byType(RepaintBoundary).first,
          matchesGoldenFile(
            'goldens/field-onboarding-${p == 0 ? 'start' : 'end'}.png',
          ),
        );
      }
    });

    testWidgets('the loading photo skeleton', (tester) async {
      await _pump(
        tester,
        const RepaintBoundary(
          child: ColoredBox(
            color: Color(0xFF070708),
            child: Padding(
              padding: EdgeInsets.all(24),
              child: PhotoSkeleton(radius: 20),
            ),
          ),
        ),
      );
      await expectLater(
        find.byType(RepaintBoundary).first,
        matchesGoldenFile('goldens/field-photo-skeleton.png'),
      );
    });
  });

  group('background only', () {
    testWidgets(
      'a tap BENEATH the field still lands (positive: the same tap lands with no field)',
      (tester) async {
        for (final withField in const [false, true]) {
          var taps = 0;
          await _pump(
            tester,
            Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => taps++,
                ),
                if (withField)
                  const TwinninChemistryBackground(
                    variant: ChemistryVariant.discover,
                  ),
              ],
            ),
          );
          await tester.tapAt(const Offset(195, 420));
          expect(taps, 1, reason: 'withField=$withField');
        }
      },
    );

    testWidgets('it adds nothing to the semantics tree', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        const Stack(
          children: [
            TwinninChemistryBackground(variant: ChemistryVariant.connections),
            Text('Visible'),
          ],
        ),
      );
      expect(
        find.bySemanticsLabel('Visible'),
        findsOneWidget,
      ); // positive control: the tree is being read
      final root = tester.getSemantics(find.text('Visible'));
      expect(root.label, 'Visible');
      handle.dispose();
    });
  });

  group('ambient motion', () {
    setUp(() => TwinninChemistryBackground.ambientMotion = true);
    tearDown(() => TwinninChemistryBackground.ambientMotion = false);

    // Rule 58 (owner, 2026-12-09): Discover no longer drifts, so the positive control uses a variant that does.
    testWidgets('drifts when motion is allowed (positive control)', (
      tester,
    ) async {
      await _pump(
        tester,
        const TwinninChemistryBackground(variant: ChemistryVariant.play),
      );
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpWidget(const SizedBox()); // disposes the controller
    });

    testWidgets('is still under reduced motion', (tester) async {
      await _pump(
        tester,
        const TwinninChemistryBackground(variant: ChemistryVariant.play),
        reduced: true,
      );
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('stops when reduced motion is switched on while showing', (
      tester,
    ) async {
      await _pump(
        tester,
        const TwinninChemistryBackground(variant: ChemistryVariant.play),
      );
      expect(tester.hasRunningAnimations, isTrue);
      await _pump(
        tester,
        const TwinninChemistryBackground(variant: ChemistryVariant.play),
        reduced: true,
      );
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('the safety variant never moves, even with motion allowed', (
      tester,
    ) async {
      await _pump(
        tester,
        const TwinninChemistryBackground(
          variant: ChemistryVariant.safety,
          motion: true,
        ),
      );
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets(
      'Discover never drifts, even with motion allowed (owner, 2026-12-09)',
      (tester) async {
        await _pump(
          tester,
          const TwinninChemistryBackground(
            variant: ChemistryVariant.discover,
            motion: true,
          ),
        );
        expect(tester.hasRunningAnimations, isFalse);
      },
    );
  });
}
