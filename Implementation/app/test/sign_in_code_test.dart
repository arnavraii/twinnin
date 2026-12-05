/// The emailed/texted one-time code screen accepts the code the SERVER issues.
///
/// This exists because of a defect that no test and no hosted run could see.
/// The screen required exactly six digits; the hosted DEV project issues
/// **eight**. The field refused the last two characters of every real code and
/// the Confirm control never enabled, so email sign-in could not be completed
/// on a device at all — while every suite passed, because the hosted harness
/// mints its tokens through the service-role admin path and never types a code
/// into this screen.
///
/// Supabase's OTP length is project configuration in the range 6-10. A client
/// that hardcodes one value is asserting a server fact it does not own
/// (rules 6, 71).
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/features/onboarding/account_screen.dart';
import 'package:twinnin/l10n/app_localizations.dart';

Widget _harness(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Localizations(
    locale: const Locale('en'),
    delegates: L10n.localizationsDelegates,
    child: MediaQuery(
      data: const MediaQueryData(size: Size(400, 900)),
      child: child,
    ),
  ),
);

void main() {
  for (final length in [6, 7, 8, 9, 10]) {
    testWidgets('a $length-digit code can be entered and confirmed', (
      tester,
    ) async {
      String? confirmed;
      await tester.pumpWidget(
        _harness(
          AccountCodeScreen(
            contact: 'someone@twinnin-dev.test',
            onConfirm: (code) => confirmed = code,
            onResend: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      final code = '1234567890'.substring(0, length);
      await tester.enterText(find.byType(EditableText), code);
      await tester.pumpAndSettle();

      // The whole code survives the input formatter — this is the half that
      // silently truncated.
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        code,
      );

      final confirm = find.text(
        L10n.of(
          tester.element(find.byType(AccountCodeScreen)),
        ).accountCodeConfirm,
      );
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(
        confirmed,
        code,
        reason: 'Confirm did not fire for a $length-digit code',
      );
    });
  }

  testWidgets('a code shorter than the minimum cannot be confirmed', (
    tester,
  ) async {
    var fired = false;
    await tester.pumpWidget(
      _harness(
        AccountCodeScreen(
          contact: 'someone@twinnin-dev.test',
          onConfirm: (_) => fired = true,
          onResend: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(EditableText), '12345');
    await tester.pumpAndSettle();
    await tester.tap(
      find.text(
        L10n.of(
          tester.element(find.byType(AccountCodeScreen)),
        ).accountCodeConfirm,
      ),
    );
    await tester.pumpAndSettle();
    expect(fired, isFalse);
  });
}
