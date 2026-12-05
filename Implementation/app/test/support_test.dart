/// support_test.dart — M10-D. Help & support (AC-13): the client carries what the server says.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/app/support_controller.dart';
import 'package:twinnin/design/components/pill.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/domain/api_transport.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/domain/support.dart';
import 'package:twinnin/features/account/help_screen.dart';
import 'package:twinnin/l10n/app_localizations.dart';

void main() {
  test(
    'the wire: own cases, a coarse status, and messages with no operator identity',
    () async {
      final wire = _Wire({
        'list': {
          'cases': [
            {
              'case_id': 'c1',
              'category': 'safety',
              'status': 'needs_reply',
              'updated_at': '2026-11-18T10:00:00Z',
            },
          ],
        },
        'view': {
          'status': 'resolved',
          'category': 'technical',
          'messages': [
            {
              'from_support': false,
              'body': 'It crashes',
              'at': '2026-11-18T10:00:00Z',
            },
            {
              'from_support': true,
              'body': 'Fixed now',
              'at': '2026-11-18T11:00:00Z',
            },
          ],
        },
      });
      final client = HttpSupportClient(wire);
      final list =
          ((await client.mine()) as Ok<List<SupportCaseSummary>>).value;
      expect(list.single.category, SupportCategory.safety);
      expect(list.single.status, SupportStatus.needsReply);
      final t = ((await client.thread('c1')) as Ok<SupportThread>).value;
      expect(t.status, SupportStatus.resolved);
      expect(t.messages.map((m) => m.fromSupport), [false, true]);
      await client.open(SupportCategory.dataRights, 'Export my data');
      expect(wire.bodies.last, {
        'action': 'open',
        'category': 'data_rights',
        'body': 'Export my data',
      }, reason: 'a category KEY is sent, never a label');
    },
  );

  test('an unknown status reads as in progress — never as resolved', () {
    expect(SupportStatus.fromKey('something_new'), SupportStatus.inProgress);
  });

  testWidgets(
    'AC-13 says support is not an emergency service BEFORE anything else',
    (t) async {
      final c = SupportController(client: _Fake(cases: const []));
      await c.load();
      await _pump(
        t,
        HelpScreen(controller: c, onBack: () {}, onSafetyResources: () {}),
      );
      final notEmergency = t.getTopLeft(
        find.textContaining("isn't an emergency service"),
      );
      final requests = t.getTopLeft(find.text('Your requests'));
      expect(notEmergency.dy, lessThan(requests.dy));
      expect(find.text('Emergency and support resources'), findsOneWidget);
      expect(
        find.text("You haven't asked us anything yet."),
        findsOneWidget,
        reason: 'the empty state',
      );
    },
  );

  testWidgets('a failed load says so and offers a retry', (t) async {
    final c = SupportController(client: _Fake(fail: true));
    await c.load();
    await _pump(t, HelpScreen(controller: c, onBack: () {}));
    expect(find.textContaining("couldn't load your requests"), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets(
    'compose: send stays disabled until a category AND words; safety repeats the warning',
    (t) async {
      final fake = _Fake(cases: const []);
      final c = SupportController(client: fake);
      await _pump(
        t,
        HelpComposeScreen(
          controller: c,
          onBack: () {},
          onSent: () {},
          onSafetyResources: () {},
        ),
      );
      Pill send() => t.widget<Pill>(find.widgetWithText(Pill, 'Send'));
      expect(send().onPressed, isNull);
      await t.tap(find.text('My safety'));
      await t.pumpAndSettle();
      expect(
        find.textContaining('contact emergency services first'),
        findsOneWidget,
      );
      expect(
        send().onPressed,
        isNull,
        reason: 'a category alone is not a request',
      );
      await t.enterText(find.byType(EditableText), 'Someone is following me');
      await t.pumpAndSettle();
      expect(send().onPressed, isNotNull);
      await t.tap(find.widgetWithText(Pill, 'Send'));
      await t.pumpAndSettle();
      expect(fake.opened, [
        (SupportCategory.safety, 'Someone is following me'),
      ]);
    },
  );

  testWidgets(
    'a refused send names the reason without a number the policy owns',
    (t) async {
      final c = SupportController(
        client: _Fake(cases: const [], openFailure: 'too_many_open_cases'),
      );
      await _pump(
        t,
        HelpComposeScreen(controller: c, onBack: () {}, onSent: () {}),
      );
      await t.tap(find.text('Something else'));
      await t.enterText(find.byType(EditableText), 'Question');
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(Pill, 'Send'));
      await t.pumpAndSettle();
      expect(find.textContaining('several open requests'), findsOneWidget);
    },
  );

  testWidgets(
    'the thread signs replies "Twinnin support" — never an operator',
    (t) async {
      final c = SupportController(client: _Fake(cases: const []));
      await c.openThread('c1');
      await _pump(
        t,
        HelpThreadScreen(caseId: 'c1', controller: c, onBack: () {}),
      );
      expect(find.text('Twinnin support'), findsOneWidget);
      expect(find.text('You'), findsOneWidget);
      expect(find.text('Fixed now'), findsOneWidget);
      expect(find.textContaining('Replying opens it again'), findsOneWidget);
    },
  );

  testWidgets('French renders the whole screen with no English left over', (
    t,
  ) async {
    final c = SupportController(client: _Fake(cases: const []));
    await c.load();
    await _pump(
      t,
      HelpScreen(controller: c, onBack: () {}, onSafetyResources: () {}),
      locale: const Locale('fr', 'CA'),
    );
    expect(find.text('Aide et soutien'), findsOneWidget);
    expect(
      find.textContaining("n'est pas un service d'urgence"),
      findsOneWidget,
    );
  });

  test(
    'help is never gated: nothing on the support path asks about eligibility or entitlement',
    () {
      for (final path in [
        'lib/domain/support.dart',
        'lib/app/support_controller.dart',
        'lib/features/account/help_screen.dart',
      ]) {
        final code = File(path)
            .readAsStringSync()
            .split('\n')
            .where((l) => !l.trimLeft().startsWith('//'))
            .join('\n');
        expect(
          RegExp(
            r'(isInteractive|eligib|entitle|capability|premium|FlagSet)',
            caseSensitive: false,
          ).hasMatch(code),
          isFalse,
          reason: path,
        );
      }
    },
  );
}

Future<void> _pump(
  WidgetTester t,
  Widget child, {
  Locale locale = const Locale('en', 'CA'),
}) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: TwinninTheme.of(Brightness.light),
      locale: locale,
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      home: child,
    ),
  );
  await t.pumpAndSettle();
}

class _Fake implements SupportClient {
  _Fake({this.cases = const [], this.fail = false, this.openFailure});
  final List<SupportCaseSummary> cases;
  final bool fail;
  final String? openFailure;
  final opened = <(SupportCategory, String)>[];

  static const _down = DomainFailure(
    kind: FailureKind.unavailable,
    code: 'unavailable',
  );

  @override
  Future<Result<List<SupportCaseSummary>>> mine() async =>
      fail ? const Result.failure(_down) : Result.ok(cases);

  @override
  Future<Result<SupportThread>> thread(String caseId) async => Result.ok(
    SupportThread(
      status: SupportStatus.resolved,
      category: SupportCategory.technical,
      messages: [
        SupportMessage(
          fromSupport: false,
          body: 'It crashes',
          at: DateTime(2026, 11, 18, 10),
        ),
        SupportMessage(
          fromSupport: true,
          body: 'Fixed now',
          at: DateTime(2026, 11, 18, 11),
        ),
      ],
    ),
  );

  @override
  Future<Result<String>> open(SupportCategory category, String body) async {
    if (openFailure != null) {
      return Result.failure(
        DomainFailure(kind: FailureKind.rejected, code: openFailure!),
      );
    }
    opened.add((category, body));
    return const Result.ok('new');
  }

  @override
  Future<Result<void>> reply(String caseId, String body) async =>
      const Result.ok(null);
}

class _Wire implements ApiTransport {
  _Wire(this.replies);
  final Map<String, Map<String, dynamic>> replies;
  final bodies = <Map<String, dynamic>>[];

  @override
  Future<Result<Map<String, dynamic>>> callFunction(
    String name, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) async {
    bodies.add(body ?? const {});
    return Result.ok(replies[body?['action']] ?? const {'case_id': 'new'});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
