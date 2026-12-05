/// safety_resources_test.dart — M9-D. Safety resources (M0 C10) and the trusted contact's
/// confirmation, on the client.
///
/// WHAT THESE DEFEND:
///
///   1. NOTHING IS COMPILED IN, AND NOTHING UNSAFE IS ACTED ON: a row whose number is not
///      digits, or whose type is unknown, is not shown; the launcher refuses anything but
///      digits; the request carries a plan id at most — never a jurisdiction.
///   2. NEVER EMPTY BECAUSE THE NETWORK IS: the device copy is shown offline and says so; with
///      no copy, the screen still says to call the local emergency number.
///   3. ONE ACCENT FILL — calling the emergency number — and the date's jurisdiction first.
///   4. NO INVENTED FRENCH: a resource without an official French name shows its English one.
///   5. ANALYTICS NEVER SAYS WHICH SERVICE: not the number, the name, or the type.
///   6. NAMING IS NOT CONSENT: a pending contact is never described as someone who "is told".
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/app/date_safety_controller.dart';
import 'package:twinnin/app/safety_resources_controller.dart';
import 'package:twinnin/design/components/pill.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/domain/api_transport.dart';
import 'package:twinnin/domain/connections.dart';
import 'package:twinnin/domain/date_safety.dart';
import 'package:twinnin/domain/external_link.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/domain/safety_resources.dart';
import 'package:twinnin/domain/url_launcher_links.dart';
import 'package:twinnin/features/connections/connection_screen.dart';
import 'package:twinnin/features/dates/date_safety_screens.dart';
import 'package:twinnin/features/safety/safety_resources_screen.dart';
import 'package:twinnin/l10n/app_localizations.dart';
import 'package:twinnin/observability/analytics.dart';

void main() {
  group('M9-D — what a resource row may be', () {
    test('a number that is not digits, or an unknown type, is not shown', () {
      expect(SafetyResource.fromJson(_row(phone: 'tel:911')), isNull);
      expect(SafetyResource.fromJson(_row(type: 'pizza')), isNull);
      expect(
        SafetyResource.fromJson(_row(phone: '911')),
        isNotNull,
        reason: 'paired control',
      );
    });

    test(
      'a non-https link is dropped, and a row with no way to reach it is not shown',
      () {
        expect(
          SafetyResource.fromJson(
            _row(phone: null, url: 'http://plain.invalid'),
          ),
          isNull,
        );
        expect(
          SafetyResource.fromJson(
            _row(phone: null, url: 'https://988.ca/'),
          )?.url?.host,
          '988.ca',
        );
      },
    );

    test('no French name is invented — the official English one is shown', () {
      final r = SafetyResource.fromJson(_row(nameFr: null))!;
      expect(r.name('fr'), r.nameEn);
      expect(
        SafetyResource.fromJson(_row(nameFr: '9-1-1 (fr)'))!.name('fr'),
        '9-1-1 (fr)',
      );
    });

    test(
      'the launcher refuses anything but digits, before any plugin is reached',
      () async {
        const l = UrlLauncherResources();
        expect(await l.dial('tel:911'), isFalse);
        expect(await l.dial('911; rm'), isFalse);
        expect(await l.text('+1 416'), isFalse);
      },
    );

    test(
      'the request carries a plan id at most — never a jurisdiction',
      () async {
        final wire = _Wire(reply: _payload());
        final client = HttpSafetyResourcesClient(wire);
        await client.load();
        await client.load(planId: 'p1');
        expect(wire.bodies, [
          {},
          {'plan_id': 'p1'},
        ]);
      },
    );
  });

  group('M9-D — never empty because the network is', () {
    test('a served list is shown and saved on the device', () async {
      final store = _Store();
      final c = _controller(_Client(_payload()), store);
      await c.load();
      expect(c.status, ResourcesStatus.ready);
      expect(store.saved.keys, ['home']);
    });

    test(
      'offline, the device copy is shown and says when it is from',
      () async {
        final store = _Store()
          ..saved['home'] = SavedResources(
            SafetyResources.fromJson(_payload()),
            DateTime(2026, 11, 1),
          );
        final c = _controller(_Client(null), store);
        await c.load();
        expect(c.status, ResourcesStatus.saved);
        expect(c.savedAt, DateTime(2026, 11, 1));
        expect(c.resources!.home!.resources.first.phone, '911');
      },
    );

    test(
      'a date list offline falls back to the home copy rather than nothing',
      () async {
        final store = _Store()
          ..saved['home'] = SavedResources(
            SafetyResources.fromJson(_payload()),
            DateTime(2026, 11, 1),
          );
        final c = _controller(_Client(null), store);
        await c.load(planId: 'p1');
        expect(c.status, ResourcesStatus.saved);
      },
    );

    test(
      'with no copy at all, it is unavailable — and the screen still says what to do',
      () async {
        final c = _controller(_Client(null), _Store());
        await c.load();
        expect(c.status, ResourcesStatus.unavailable);
      },
    );

    testWidgets(
      'the unavailable screen tells the person to call their local emergency number',
      (t) async {
        final c = _controller(_Client(null), _Store());
        await c.load();
        await _pump(
          t,
          SafetyResourcesScreen(controller: c, onBack: () {}, onRetry: () {}),
        );
        expect(
          find.textContaining('call your local emergency number'),
          findsOneWidget,
        );
        expect(find.text('Try again'), findsOneWidget);
      },
    );

    testWidgets('the saved copy is labelled as saved', (t) async {
      final store = _Store()
        ..saved['home'] = SavedResources(
          SafetyResources.fromJson(_payload()),
          DateTime(2026, 11, 1),
        );
      final c = _controller(_Client(null), store);
      await c.load();
      await _pump(t, SafetyResourcesScreen(controller: c, onBack: () {}));
      expect(find.textContaining('Saved on this phone'), findsOneWidget);
      expect(find.text('Call 911'), findsOneWidget);
    });
  });

  group('M9-D — the screen', () {
    testWidgets('ONE accent fill: calling the emergency number', (t) async {
      final c = _controller(_Client(_payload()), _Store());
      await c.load();
      await _pump(t, SafetyResourcesScreen(controller: c, onBack: () {}));
      final filled = t
          .widgetList<Pill>(find.byType(Pill))
          .where((p) => p.emphasis == PillEmphasis.filled);
      expect(filled.map((p) => p.label), ['Call 911']);
    });

    testWidgets(
      'a cross-border date lists the date\'s jurisdiction first, and fills ITS emergency call',
      (t) async {
        final c = _controller(_Client(_payload(withDate: true)), _Store());
        await c.load(planId: 'p1');
        await _pump(t, SafetyResourcesScreen(controller: c, onBack: () {}));
        final date = t.getTopLeft(find.text('Where your date is — New York'));
        final home = t.getTopLeft(find.text('Where you live — Ontario'));
        expect(date.dy, lessThan(home.dy));
        final filled = t
            .widgetList<Pill>(find.byType(Pill))
            .where((p) => p.emphasis == PillEmphasis.filled);
        expect(filled.length, 1, reason: 'still one accent fill (rule 22)');
      },
    );

    testWidgets(
      'fr-CA: the region in French, the service by its official name',
      (t) async {
        final c = _controller(_Client(_payload()), _Store());
        await c.load();
        await _pump(
          t,
          SafetyResourcesScreen(controller: c, onBack: () {}),
          locale: const Locale('fr', 'CA'),
        );
        expect(find.text('Là où vous habitez — Ontario (fr)'), findsOneWidget);
        expect(
          find.text('9-8-8: Suicide Crisis Helpline'),
          findsOneWidget,
          reason: 'no invented French',
        );
      },
    );

    testWidgets('analytics never says which service', (t) async {
      final analytics = _Analytics();
      final c = SafetyResourcesController(
        client: _Client(_payload()),
        store: _Store(),
        launcher: _Launcher(),
        analytics: analytics,
      );
      await c.load();
      await c.use(c.resources!.home!.resources[1], ResourceAction.call);
      final used = analytics.events.singleWhere(
        (e) => e.name == 'safety_resource_used',
      );
      expect(used.properties, {'action': 'call'});
    });

    testWidgets('a launch nothing could handle is said where it happened', (
      t,
    ) async {
      final c = SafetyResourcesController(
        client: _Client(_payload()),
        store: _Store(),
        launcher: _Launcher(succeed: false),
      );
      await c.load();
      await _pump(t, SafetyResourcesScreen(controller: c, onBack: () {}));
      await t.tap(find.text('Call 911'));
      await t.pumpAndSettle();
      expect(
        find.textContaining('Nothing on this phone could open that'),
        findsOneWidget,
      );
    });

    testWidgets('the connection offers it in Safety, even while busy', (
      t,
    ) async {
      var opened = 0;
      await _pump(
        t,
        ConnectionScreen(
          connection: _connection(),
          onBack: () {},
          onBlock: () {},
          onReport: () {},
          busy: true,
          onSafetyResources: () => opened++,
        ),
      );
      await t.ensureVisible(find.text('Safety resources'));
      await t.tap(find.text('Safety resources'));
      expect(opened, 1, reason: 'help is never something to wait for');
    });
  });

  group('M9-D — naming is not consent', () {
    testWidgets('a PENDING contact is never described as someone who is told', (
      t,
    ) async {
      await _pump(t, _checkinScreen(ContactState.pending));
      expect(find.textContaining("Sam hasn't agreed yet"), findsOneWidget);
      expect(find.textContaining('Sam is told'), findsNothing);
    });

    testWidgets('a CONFIRMED contact is', (t) async {
      await _pump(t, _checkinScreen(ContactState.confirmed));
      expect(find.textContaining('Sam is told'), findsOneWidget);
    });

    testWidgets(
      'a declined, withdrawn or expired contact: nobody will be told',
      (t) async {
        for (final s in [
          ContactState.declined,
          ContactState.revoked,
          ContactState.expired,
        ]) {
          await _pump(t, _checkinScreen(s));
          expect(
            find.textContaining("didn't agree, so nobody will be told"),
            findsOneWidget,
            reason: s.name,
          );
        }
      },
    );

    testWidgets(
      'REGRESSION (device): the check-in re-reads the server each time it opens',
      (t) async {
        // The contact agrees on THEIR phone. A state loaded when the plan opened kept saying
        // "hasn't agreed" afterwards — found on the emulator, after every test passed.
        final client = _Mutable(ContactState.pending);
        final c = DateSafetyController(client: client);
        await c.load('p1');
        client.state = ContactState.confirmed;
        await _pump(
          t,
          CheckinScreen(
            controller: c,
            planId: 'p1',
            dateAt: DateTime(2026, 11, 21, 22),
            timeLabel: (_) => '10:00 p.m.',
            onBack: () {},
          ),
        );
        expect(find.textContaining('Sam is told'), findsOneWidget);
        expect(find.textContaining("hasn't agreed"), findsNothing);
      },
    );

    test('the server\'s contact state is read, never inferred', () {
      expect(contactStateFrom('confirmed'), ContactState.confirmed);
      expect(contactStateFrom('anything-else'), isNull);
    });
  });
}

// ------------------------------------------------------------------ fixtures
Map<String, dynamic> _row({
  String type = 'emergency',
  String? phone = '911',
  String? url,
  String? nameFr,
}) => {
  'key': 'k',
  'version': 1,
  'type': type,
  'name_en': '9-1-1',
  'name_fr': nameFr,
  'phone': phone,
  'sms': null,
  'url': url,
  'languages': ['en'],
  'status': 'cited_unverified',
};

Map<String, dynamic> _payload({bool withDate = false}) => {
  'home': {
    'jurisdiction': 'CA-ON',
    'name_en': 'Ontario',
    'name_fr': 'Ontario (fr)',
    'resources': [
      {
        'key': 'ca-emergency',
        'version': 1,
        'type': 'emergency',
        'name_en': '9-1-1',
        'name_fr': '9-1-1',
        'phone': '911',
        'sms': null,
        'url': null,
      },
      {
        'key': 'ca-988',
        'version': 1,
        'type': 'crisis',
        'name_en': '9-8-8: Suicide Crisis Helpline',
        'name_fr': null,
        'phone': '988',
        'sms': '988',
        'url': 'https://988.ca/',
      },
    ],
  },
  'date': withDate
      ? {
          'jurisdiction': 'US-NY',
          'name_en': 'New York',
          'name_fr': 'New York',
          'resources': [
            {
              'key': 'us-emergency',
              'version': 1,
              'type': 'emergency',
              'name_en': '911',
              'name_fr': null,
              'phone': '911',
              'sms': null,
              'url': null,
            },
          ],
        }
      : null,
};

SafetyResourcesController _controller(
  SafetyResourcesClient client,
  ResourceStore store,
) => SafetyResourcesController(
  client: client,
  store: store,
  launcher: _Launcher(),
  analytics: _Analytics(),
);

ConnectionSummary _connection() => ConnectionSummary(
  id: 'c1',
  counterpartyId: 'u2',
  displayName: 'Bo',
  connectedAt: DateTime(2026, 11, 1),
  conversationId: 'v1',
  originGameType: 'would_you_rather',
);

Widget _checkinScreen(ContactState state) {
  final c = DateSafetyController(
    client: _Safety(
      DateCheckin(
        id: 'c1',
        state: CheckinState.scheduled,
        dueAt: DateTime(2026, 11, 22, 1),
        alertAt: DateTime(2026, 11, 22, 1, 30),
        reminderAt: DateTime(2026, 11, 22, 1),
        graceMinutes: 30,
        contactName:
            state == ContactState.pending || state == ContactState.confirmed
            ? 'Sam'
            : null,
        contactHint: '•••23',
        shareTime: false,
        shareVenue: false,
        notifiedAt: null,
        resolutionPending: false,
        contactState: state,
      ),
    ),
  );
  c.load('p1');
  return CheckinScreen(
    controller: c,
    planId: 'p1',
    dateAt: DateTime(2026, 11, 21, 22),
    timeLabel: (_) => '10:00 p.m.',
    onBack: () {},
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

class _Client implements SafetyResourcesClient {
  _Client(this.reply);
  final Map<String, dynamic>? reply;

  @override
  Future<Result<SafetyResources>> load({String? planId}) async => reply == null
      ? const Result.failure(
          DomainFailure(kind: FailureKind.offline, code: 'offline'),
        )
      : Result.ok(SafetyResources.fromJson(reply!));
}

class _Store implements ResourceStore {
  final saved = <String, SavedResources>{};

  @override
  Future<SavedResources?> read(String scope) async => saved[scope];

  @override
  Future<void> write(String scope, SafetyResources r, DateTime at) async =>
      saved[scope] = SavedResources(r, at);
}

class _Launcher implements ResourceLauncher {
  _Launcher({this.succeed = true});
  final bool succeed;

  @override
  Future<bool> dial(String digits) async => succeed;
  @override
  Future<bool> text(String digits) async => succeed;
  @override
  Future<bool> open(ExternalLink link) async => succeed;
}

class _Analytics implements Analytics {
  final events = <AnalyticsEvent>[];
  @override
  void record(AnalyticsEvent event, {String? jurisdiction, String? locale}) =>
      events.add(event);
}

class _Wire implements ApiTransport {
  _Wire({this.reply = const {}});
  final Map<String, dynamic> reply;
  final bodies = <Map<String, dynamic>>[];

  @override
  Future<Result<Map<String, dynamic>>> callFunction(
    String name, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) async {
    bodies.add(body ?? const {});
    return Result.ok(reply);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Safety implements DateSafetyClient {
  _Safety(this.held);
  final DateCheckin held;

  @override
  Future<Result<DateCheckin?>> checkin({required String planId}) async =>
      Result.ok(held);
  @override
  Future<Result<DateFeedback>> feedback({required String planId}) async =>
      const Result.ok(DateFeedback(eligible: false, intent: null));
  @override
  Future<Result<CheckinSettings>> settings() async => const Result.ok(
    CheckinSettings(
      graceDefault: 30,
      graceChoices: [15, 30, 60, 120],
      dueDefaultAfterDate: Duration(minutes: 180),
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Mutable implements DateSafetyClient {
  _Mutable(this.state);
  ContactState state;

  @override
  Future<Result<DateCheckin?>> checkin({required String planId}) async =>
      Result.ok(
        DateCheckin(
          id: 'c1',
          state: CheckinState.scheduled,
          dueAt: DateTime(2026, 11, 22, 1),
          alertAt: DateTime(2026, 11, 22, 1, 30),
          reminderAt: DateTime(2026, 11, 22, 1),
          graceMinutes: 30,
          contactName: 'Sam',
          contactHint: '•••23',
          shareTime: false,
          shareVenue: false,
          notifiedAt: null,
          resolutionPending: false,
          contactState: state,
        ),
      );
  @override
  Future<Result<DateFeedback>> feedback({required String planId}) async =>
      const Result.ok(DateFeedback(eligible: false, intent: null));
  @override
  Future<Result<CheckinSettings>> settings() async => const Result.ok(
    CheckinSettings(
      graceDefault: 30,
      graceChoices: [15, 30, 60, 120],
      dueDefaultAfterDate: Duration(minutes: 180),
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
