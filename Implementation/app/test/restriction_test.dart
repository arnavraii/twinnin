/// restriction_test.dart — M11-A (CR-047). SF-09 states the server's restriction and its routes;
/// it carries nothing the server does not send, and it never strands the person.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:twinnin/config/environment.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/domain/api_transport.dart';
import 'package:twinnin/domain/chat.dart';
import 'package:twinnin/domain/restriction.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/safety/restriction_screen.dart';
import 'package:twinnin/l10n/app_localizations.dart';

const _temp = Restriction(
  kind: RestrictionKind.temporary,
  category: 'harassment',
  until: null,
  appeal: AppealState.none,
);

void main() {
  test(
    'the wire: kind, category, end date and appeal — and null when there is none',
    () async {
      final r = await HttpRestrictionClient(
        _Wire({
          'restriction': {
            'kind': 'suspension',
            'category': 'spam_or_scam',
            'effective_from': '2026-11-18T10:00:00Z',
            'expires_at': '2026-12-18T10:00:00Z',
            'appeal': 'open',
          },
        }),
      ).status();
      final v = (r as Ok<Restriction?>).value!;
      expect(v.kind, RestrictionKind.suspension);
      expect(v.until, isNotNull);
      expect(v.appeal, AppealState.open);
      final none = await HttpRestrictionClient(
        _Wire({'restriction': null}),
      ).status();
      expect((none as Ok<Restriction?>).value, isNull);
    },
  );

  test(
    'the model has no field for a rationale, operator, report or reporter',
    () {
      final src = File('lib/domain/restriction.dart')
          .readAsStringSync()
          .split('\n')
          .where(
            (l) =>
                !l.trimLeft().startsWith('///') &&
                !l.trimLeft().startsWith('//'),
          )
          .join('\n');
      expect(
        RegExp(
          r'(rationale|operator|report|reporter|reviewer)',
          caseSensitive: false,
        ).hasMatch(src),
        isFalse,
      );
    },
  );

  test(
    "the sender's own restriction has its own words; the counterparty's stays `unavailable`",
    () {
      expect(
        SendRefusal.fromKey('account_restricted'),
        SendRefusal.accountRestricted,
      );
      expect(SendRefusal.fromKey('unavailable'), SendRefusal.unavailable);
    },
  );

  test(
    'the transport SIGNALS an `account_restricted` refusal — and nothing else',
    () async {
      final restricted = _transport(403, 'account_restricted');
      await restricted.callFunction(
        'chat-send',
        body: const {},
        authenticated: false,
      );
      expect(restricted.restrictedRefusals.value, 1);
      final other = _transport(403, 'cannot_send');
      await other.callFunction(
        'chat-send',
        body: const {},
        authenticated: false,
      );
      expect(
        other.restrictedRefusals.value,
        0,
        reason: 'a block or an unavailable counterparty is not this',
      );
      // CR-055: a suspended jurisdiction is not a moderation decision — no SF-09, nothing to appeal.
      final suspended = _transport(403, 'jurisdiction_unavailable');
      await suspended.callFunction(
        'chat-send',
        body: const {},
        authenticated: false,
      );
      expect(
        suspended.restrictedRefusals.value,
        0,
        reason: 'a jurisdiction suspension never shows SF-09',
      );
    },
  );

  testWidgets('a protected surface is active exactly while it is mounted', (
    t,
  ) async {
    expect(ProtectedSurface.isActive, isFalse);
    await _pump(
      t,
      RestrictionScreen(restriction: _temp, onAppeal: () {}, onContinue: () {}),
    );
    expect(
      ProtectedSurface.isActive,
      isTrue,
      reason: 'SF-09 itself: never stacked on itself',
    );
    await t.pumpWidget(const SizedBox());
    expect(ProtectedSurface.isActive, isFalse);
  });

  testWidgets('Help is a protected surface — SF-09 never interrupts it', (
    t,
  ) async {
    final src = File(
      'lib/features/account/help_screen.dart',
    ).readAsStringSync();
    expect(
      'return ProtectedSurface('.allMatches(src).length,
      3,
      reason: 'list, compose and thread',
    );
    final shell = File('lib/features/shell/root_shell.dart').readAsStringSync();
    expect(shell.contains('ProtectedSurface.isActive'), isTrue);
  });

  testWidgets(
    'SF-09: scope, end date, reason, what still works — and two STATED routes',
    (t) async {
      var appealed = 0, continued = 0;
      await _pump(
        t,
        RestrictionScreen(
          restriction: Restriction(
            kind: RestrictionKind.temporary,
            category: 'harassment',
            until: DateTime(2026, 11, 25),
            appeal: AppealState.none,
          ),
          onAppeal: () => appealed++,
          onContinue: () => continued++,
        ),
      );
      expect(find.text('Your account is restricted'), findsOneWidget);
      expect(find.textContaining('Until November 25, 2026'), findsOneWidget);
      expect(find.textContaining('Reason: harassment.'), findsOneWidget);
      expect(
        find.textContaining('You can still read your conversations'),
        findsOneWidget,
      );
      // M11-G decision 8 (2026-11-24): data-rights workflows are not active, so SF-09 offers a REQUEST, never the act.
      expect(
        find.textContaining(
          'request access to, export or deletion of your data',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('download or delete'), findsNothing);
      await t.tap(find.text('Appeal'));
      await t.tap(find.text('Continue (read only)'));
      expect((appealed, continued), (1, 1));
    },
  );

  testWidgets(
    'SF-09 has no implicit dismiss: system back does nothing (severity 3)',
    (t) async {
      await _pump(
        t,
        RestrictionScreen(
          restriction: _temp,
          onAppeal: () {},
          onContinue: () {},
        ),
      );
      final pop = t.widget<PopScope>(find.byType(PopScope).first);
      expect(pop.canPop, isFalse);
    },
  );

  testWidgets(
    'with an appeal OPEN there is no second appeal route, and the footnote says so',
    (t) async {
      await _pump(
        t,
        RestrictionScreen(
          restriction: const Restriction(
            kind: RestrictionKind.permanent,
            category: 'other_policy',
            until: null,
            appeal: AppealState.open,
          ),
          onAppeal: () {},
          onContinue: () {},
        ),
      );
      expect(find.text('Appeal'), findsNothing);
      expect(
        find.textContaining("someone who wasn't involved"),
        findsOneWidget,
      );
      expect(find.textContaining("doesn't end on a set date"), findsOneWidget);
    },
  );

  testWidgets('French renders the notice with no English left over', (t) async {
    await _pump(
      t,
      RestrictionScreen(restriction: _temp, onAppeal: () {}, onContinue: () {}),
      locale: const Locale('fr', 'CA'),
    );
    expect(find.text('Votre compte est restreint'), findsOneWidget);
    expect(find.text('Continuer (lecture seule)'), findsOneWidget);
  });

  testWidgets('the appeal sends the person\'s own words, once there are some', (
    t,
  ) async {
    final client = _Fake();
    var sent = 0;
    await _pump(
      t,
      RestrictionAppealScreen(
        client: client,
        onBack: () {},
        onSent: () => sent++,
      ),
    );
    await t.enterText(
      find.byType(EditableText),
      'This was a misunderstanding.',
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Send appeal'));
    await t.pumpAndSettle();
    expect(client.appeals, ['This was a misunderstanding.']);
    expect(sent, 1);
  });
}

ApiTransport _transport(int status, String error) => ApiTransport(
  config: const AppConfig(
    environment: AppEnvironment.dev,
    apiBaseUrl: 'https://project.supabase.co',
    publishableKey: 'anon-key',
  ),
  httpClient: MockClient(
    (_) async => http.Response(
      '{"error":"$error"}',
      status,
      headers: {'content-type': 'application/json'},
    ),
  ),
);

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

class _Fake implements RestrictionClient {
  final appeals = <String>[];

  @override
  final Listenable refusals = ValueNotifier<int>(0);

  @override
  Future<Result<void>> appeal(String body) async {
    appeals.add(body);
    return const Result.ok(null);
  }

  @override
  Future<Result<Restriction?>> status() async => const Result.ok(null);
}

class _Wire implements ApiTransport {
  _Wire(this.reply);
  final Map<String, dynamic> reply;

  @override
  Future<Result<Map<String, dynamic>>> callFunction(
    String name, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) async => Result.ok(reply);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
