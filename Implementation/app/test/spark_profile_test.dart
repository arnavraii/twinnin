/// SPARK PROFILE (Neon Heart, 2026-12-10) — the redesigned "About you" step.
///
/// A visual redesign only: these tests pin what must NOT have changed (what Continue waits for, the stored values, the
/// limits) beside what is new (the Spark Line prompt selector, the preview), and that the screen holds up on a small
/// phone, at 200% text and with the keyboard open.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/features/onboarding/profile_screen.dart';
import 'package:twinnin/l10n/app_localizations.dart';

class _Saved {
  String? name;
  String? identity;
  String? bio;
  String? describe;
  int calls = 0;
}

Widget _screen(
  _Saved saved, {
  String? bio,
  String? name,
  String? identity,
  (int, int)? step = (1, 4),
}) => ProfileScreen(
  step: step,
  initialBio: bio,
  initialName: name,
  initialIdentity: identity,
  onSave:
      ({
        required String displayName,
        required String genderIdentity,
        String? bio,
        String? selfDescribe,
      }) {
        saved
          ..calls += 1
          ..name = displayName
          ..identity = genderIdentity
          ..bio = bio
          ..describe = selfDescribe;
      },
);

Future<void> _pump(
  WidgetTester t,
  Widget child, {
  Size size = const Size(412, 915),
  double textScale = 1,
  double keyboard = 0,
  bool reduceMotion = false,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          viewInsets: EdgeInsets.only(bottom: keyboard),
          disableAnimations: reduceMotion,
        ),
        child: app!,
      ),
      home: child,
    ),
  );
  await t.pumpAndSettle();
}

Finder get _name => find.byType(EditableText).at(0);
Finder get _answer => find.descendant(
  of: find.byKey(const ValueKey('spark-answer')),
  matching: find.byType(EditableText),
);

Future<void> _chooseGender(WidgetTester t, String label) async {
  await t.ensureVisible(find.text('Select your gender'));
  await t.tap(find.text('Select your gender'));
  await t.pumpAndSettle();
  await t.ensureVisible(find.text(label));
  await t.tap(find.text(label));
  await t.pumpAndSettle();
}

Future<void> _continue(WidgetTester t) async {
  await t.tap(find.text('Continue'));
  await t.pump();
}

void main() {
  group('header', () {
    testWidgets('the Spark heading, the intro and the REAL step', (t) async {
      await _pump(t, _screen(_Saved(), step: (2, 5)));
      expect(
        find.bySemanticsLabel('Create Your Spark Profile'),
        findsOneWidget,
      );
      expect(
        find.text(
          'A few quick details to help the right people connect with you.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Step 2 of 5'),
        findsOneWidget,
        reason: 'from the flow, never a hardcoded "1 of 4"',
      );
    });

    testWidgets('editing from You keeps "About you" and Save, no step', (
      t,
    ) async {
      await _pump(t, _screen(_Saved(), step: null));
      expect(find.bySemanticsLabel('About you'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
      expect(find.textContaining('Step '), findsNothing);
    });
  });

  group('name', () {
    testWidgets('ONE name input (no separate preview card above it)', (
      t,
    ) async {
      await _pump(t, _screen(_Saved()));
      expect(find.text('Your name'), findsOneWidget);
      expect(find.text('Enter your name'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('spark-preview')),
        findsNothing,
        reason: 'the preview is collapsed until asked for',
      );
    });

    testWidgets('trimmed on save, and still limited to 40', (t) async {
      final saved = _Saved();
      await _pump(t, _screen(saved));
      await t.enterText(_name, '  Sam  ');
      await _chooseGender(t, 'Woman');
      await _continue(t);
      expect(saved.name, 'Sam');
      await t.enterText(_name, 'x' * 60);
      await t.pump();
      expect(
        t.widget<EditableText>(_name).controller.text.length,
        40,
        reason: 'the existing limit, unchanged',
      );
    });
  });

  group('gender', () {
    testWidgets(
      'the existing list and STORED values; matching-only line kept',
      (t) async {
        final saved = _Saved();
        await _pump(t, _screen(saved));
        expect(find.text('Your gender'), findsOneWidget);
        expect(
          find.text('Used for matching and is not shown as a label.'),
          findsOneWidget,
        );
        await t.enterText(_name, 'Sam');
        await _chooseGender(t, 'Two-Spirit');
        await _continue(t);
        expect(saved.identity, 'two_spirit');
        expect(find.textContaining('Trans'), findsNothing, reason: 'rule 20');
      },
    );

    testWidgets('self-describe still needs its words before Continue', (
      t,
    ) async {
      final saved = _Saved();
      await _pump(t, _screen(saved));
      await t.enterText(_name, 'Sam');
      await _chooseGender(t, "I'll describe it myself");
      await _continue(t);
      expect(saved.calls, 0);
      final describe = find.byType(EditableText).at(1);
      await t.enterText(describe, 'In my own way');
      await t.pump();
      await _continue(t);
      expect(saved.calls, 1);
      expect(saved.describe, 'In my own way');
    });
  });

  group('Continue', () {
    testWidgets('waits for a name AND a gender, exactly as before', (t) async {
      final saved = _Saved();
      await _pump(t, _screen(saved));
      await _continue(t);
      expect(saved.calls, 0, reason: 'nothing entered');
      await t.enterText(_name, 'Sam');
      await t.pump();
      await _continue(t);
      expect(saved.calls, 0, reason: 'no gender yet');
      await _chooseGender(t, 'Man');
      await _continue(t);
      expect(saved.calls, 1);
      expect(saved.bio, isNull, reason: 'the line stays OPTIONAL');
    });
  });

  group('Spark Line', () {
    testWidgets('defaults to the weekend prompt; the line is phrase + answer', (
      t,
    ) async {
      final saved = _Saved();
      await _pump(t, _screen(saved, name: 'Sam', identity: 'woman'));
      expect(find.text('My perfect weekend looks like…'), findsOneWidget);
      expect(find.text('Finish the thought…'), findsOneWidget);
      await t.enterText(_answer, 'a long walk.');
      await t.pump();
      await _continue(t);
      expect(
        saved.bio,
        'My perfect weekend looks like a long walk.',
        reason: 'the SAME shape the old starters stored, in the same field',
      );
    });

    testWidgets('switching prompts KEEPS the answer (arrows, chips, swipe)', (
      t,
    ) async {
      final saved = _Saved();
      await _pump(t, _screen(saved, name: 'Sam', identity: 'woman'));
      await t.enterText(_answer, 'live music');
      await t.pump();

      await t.ensureVisible(find.bySemanticsLabel('Next prompt'));
      await t.tap(find.bySemanticsLabel('Next prompt'));
      await t.pumpAndSettle();
      expect(find.text('I’m into…'), findsWidgets);
      expect(t.widget<EditableText>(_answer).controller.text, 'live music');

      await t.ensureVisible(find.bySemanticsLabel('You’ll find me…'));
      await t.tap(find.bySemanticsLabel('You’ll find me…'));
      await t.pumpAndSettle();
      await _continue(t);
      expect(saved.bio, 'You’ll find me live music');

      await t.ensureVisible(find.bySemanticsLabel('Previous prompt'));
      await t.tap(find.bySemanticsLabel('Previous prompt'));
      await t.pumpAndSettle();
      await _continue(t);
      expect(saved.bio, 'I’m into live music');

      await t.ensureVisible(find.bySemanticsLabel('Own words'));
      await t.tap(find.bySemanticsLabel('Own words'));
      await t.pumpAndSettle();
      await _continue(t);
      expect(saved.bio, 'live music', reason: 'own words: no phrase');
    });

    testWidgets('one chip is SELECTED, announced as such', (t) async {
      final handle = t.ensureSemantics();
      await _pump(t, _screen(_Saved()));
      final weekend = t.getSemantics(find.bySemanticsLabel('Perfect weekend'));
      expect(weekend, isSemantics(isSelected: true, isButton: true));
      final into = t.getSemantics(find.bySemanticsLabel('I’m into…'));
      expect(into, isSemantics(isSelected: false, isButton: true));
      handle.dispose();
    });

    testWidgets('an existing line opening with a prompt is read back whole', (
      t,
    ) async {
      final saved = _Saved();
      await _pump(
        t,
        _screen(
          saved,
          name: 'Sam',
          identity: 'woman',
          bio: 'I’m into trail running and bad puns',
        ),
      );
      expect(
        t.widget<EditableText>(_answer).controller.text,
        'trail running and bad puns',
      );
      await _continue(t);
      expect(
        saved.bio,
        'I’m into trail running and bad puns',
        reason: 'unchanged',
      );
    });

    testWidgets('any other existing line is kept WHOLE, in own words', (
      t,
    ) async {
      final saved = _Saved();
      const line = 'Coffee first, questions later. Then a museum.';
      await _pump(t, _screen(saved, name: 'Sam', identity: 'woman', bio: line));
      expect(t.widget<EditableText>(_answer).controller.text, line);
      expect(find.text('In your own words'), findsOneWidget);
      await _continue(t);
      expect(saved.bio, line, reason: 'never trimmed into a prompt');
    });

    testWidgets('the 500 limit holds for the WHOLE line, and is counted', (
      t,
    ) async {
      final saved = _Saved();
      await _pump(t, _screen(saved, name: 'Sam', identity: 'woman'));
      expect(find.text('0/500'), findsOneWidget);
      await t.enterText(_answer, 'x' * 600);
      await t.pump();
      expect(find.text('500/500'), findsOneWidget);
      await _continue(t);
      expect(saved.bio!.length, 500);
    });

    testWidgets('a prompt the answer would not fit under cannot be chosen', (
      t,
    ) async {
      await _pump(
        t,
        _screen(_Saved(), name: 'Sam', identity: 'woman', bio: 'y' * 495),
      );
      // A 495-character line in own words: no prompt's phrase fits in front of it.
      await t.ensureVisible(find.bySemanticsLabel('Perfect weekend'));
      await t.tap(find.bySemanticsLabel('Perfect weekend'));
      await t.pumpAndSettle();
      expect(find.text('In your own words'), findsOneWidget);
      expect(t.widget<EditableText>(_answer).controller.text, 'y' * 495);
    });

    testWidgets('the answer field grows with its text (never truncated)', (
      t,
    ) async {
      await _pump(t, _screen(_Saved()));
      final before = t.getSize(find.byKey(const ValueKey('spark-answer')));
      await t.enterText(_answer, 'word ' * 40);
      await t.pump();
      final after = t.getSize(find.byKey(const ValueKey('spark-answer')));
      expect(after.height, greaterThan(before.height));
    });
  });

  group('preview', () {
    testWidgets('collapsed; opens with the TYPED name and line; closes', (
      t,
    ) async {
      await _pump(t, _screen(_Saved()));
      await t.ensureVisible(find.bySemanticsLabel('Preview'));
      await t.tap(find.bySemanticsLabel('Preview'));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('spark-preview')), findsOneWidget);
      expect(
        find.text('Your Spark Line will appear here.'),
        findsOneWidget,
        reason: 'a neutral placeholder, never invented text',
      );

      await t.enterText(_name, 'Sam');
      await t.enterText(_answer, 'a long lunch.');
      await t.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('spark-preview')),
          matching: find.text('My perfect weekend looks like a long lunch.'),
        ),
        findsOneWidget,
      );

      await t.ensureVisible(find.bySemanticsLabel('Preview'));
      await t.tap(find.bySemanticsLabel('Preview'));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('spark-preview')), findsNothing);
    });
  });

  group('layout', () {
    for (final (name, size, scale, keyboard) in [
      ('small phone', const Size(320, 568), 1.0, 0.0),
      ('small phone, 200% text', const Size(320, 568), 2.0, 0.0),
      ('small phone, keyboard open', const Size(320, 568), 1.0, 260.0),
      ('large phone, keyboard + 150%', const Size(430, 932), 1.5, 330.0),
      ('tablet', const Size(820, 1180), 1.0, 0.0),
    ]) {
      testWidgets('$name: no overflow; Continue stays on screen', (t) async {
        await _pump(
          t,
          _screen(_Saved(), bio: 'I’m into ${'long walks ' * 20}'),
          size: size,
          textScale: scale,
          keyboard: keyboard,
        );
        expect(t.takeException(), isNull);
        final button = t.getRect(find.text('Continue'));
        expect(
          button.bottom,
          lessThanOrEqualTo(size.height - keyboard),
          reason: 'above the keyboard',
        );
        // Every control can be scrolled to and is hittable.
        await t.ensureVisible(find.bySemanticsLabel('Preview'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('reduced motion renders the same controls', (t) async {
      await _pump(t, _screen(_Saved()), reduceMotion: true);
      await t.ensureVisible(find.bySemanticsLabel('Next prompt'));
      await t.tap(find.bySemanticsLabel('Next prompt'));
      await t.pumpAndSettle();
      expect(find.text('I’m into…'), findsWidgets);
    });
  });

  group('accessibility', () {
    testWidgets('48 dp targets, labelled; the heart has no semantics', (
      t,
    ) async {
      final handle = t.ensureSemantics();
      await _pump(t, _screen(_Saved()));
      await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      // The painted backdrop is excluded from semantics: nothing it draws is a node.
      final paints = find.byWidgetPredicate(
        (w) =>
            w is CustomPaint &&
            w.painter.runtimeType.toString() == '_TheatrePainter',
      );
      expect(paints, findsOneWidget);
      expect(
        find.ancestor(of: paints, matching: find.byType(ExcludeSemantics)),
        findsWidgets,
      );
      handle.dispose();
    });

    testWidgets('the heart never takes a tap meant for a field', (t) async {
      await _pump(t, _screen(_Saved()));
      await t.tap(find.text('Enter your name'));
      await t.pump();
      expect(t.widget<EditableText>(_name).focusNode.hasFocus, isTrue);
    });
  });
}
