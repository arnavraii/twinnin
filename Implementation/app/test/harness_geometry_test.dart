/// The device harness has to be able to find a text field.
///
/// `tests/hosted/device_ui.py` reads the accessibility tree. Flutter publishes
/// a text field as a node only if something gives it a label, and these fields
/// had none — so the harness could see the caption above and the button below
/// and nothing in between, and aimed at a fraction of the gap.
///
/// **No fraction works.** On the verification-code screen the field occupies
/// roughly 30% to 46% of that gap: the midpoint lands below it and a quarter
/// lands above it. The midpoint version silently missed, typed into nothing,
/// and the screen reported "that code didn't match" — which reads as a server
/// refusal. Three runs were spent on that, against an email allowance of two
/// an hour.
///
/// So the fields carry accessibility labels now, which they should have had
/// anyway (Milestones 6), and the harness finds them by name. This pins the
/// part that matters: **the label exists, and it is the only thing on screen
/// with those words**, so a tap cannot be ambiguous.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/features/onboarding/account_screen.dart';
import 'package:twinnin/l10n/app_localizations.dart';

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      home: child,
    ),
  );
  await tester.pumpAndSettle();
}

/// Matches the accessibility label the way `device_ui.py` does: on the text,
/// ignoring case.
Finder _labelled(String text) =>
    find.bySemanticsLabel(RegExp(RegExp.escape(text), caseSensitive: false));

void main() {
  testWidgets('the verification-code field is findable, and only once', (
    t,
  ) async {
    final handle = t.ensureSemantics();
    await _pump(
      t,
      AccountCodeScreen(
        contact: 'you@example.invalid',
        onConfirm: (_) {},
        onResend: () {},
      ),
    );

    final l10n = await L10n.delegate.load(const Locale('en'));

    expect(
      find.byWidgetPredicate(
        (w) => w is TextLine && w.semanticLabel == l10n.accountCodeLabel,
      ),
      findsOneWidget,
      reason: 'the field must carry its own accessibility label',
    );

    expect(
      _labelled(l10n.accountCodeLabel),
      findsOneWidget,
      reason:
          'the visible caption repeats these words; it must be excluded '
          'from semantics, or a screen reader says them twice and a harness '
          'cannot tell the caption from the field',
    );

    handle.dispose();
  });

  testWidgets('so is the contact field, with words of its own', (t) async {
    final handle = t.ensureSemantics();
    await _pump(t, AccountContactScreen(onSend: (_) {}, onGoogle: () {}));

    final l10n = await L10n.delegate.load(const Locale('en'));

    // RULE 58: the owner removed the email option from this screen (2026-12-02: Google or a phone number, plus
    // Apple on iOS). The field is now always the PHONE field, so it is checked by the phone label. The claim is
    // unchanged: the field is named by words of its own, distinct from the visible label above it, and findable.
    // RULE 58 (2026-12-03): the owner's mockup gave ON-05 its own phone field (flag, +1, number) instead of the
    // shared TextLine, so the field is found by its accessibility node rather than by widget type. Same claim.
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Semantics &&
            (w.properties.textField ?? false) &&
            w.properties.label == l10n.accountPhoneFieldLabel,
      ),
      findsOneWidget,
    );
    expect(l10n.accountPhoneFieldLabel, isNot(l10n.accountPhoneLabel));
    expect(_labelled(l10n.accountPhoneFieldLabel), findsAtLeastNWidgets(1));

    handle.dispose();
  });
}
