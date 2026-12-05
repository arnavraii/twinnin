/// date_safety_test.dart — M9-C. Calendar, trusted-contact share, check-in, "How did it go?".
///
/// FIVE PROPERTIES THESE DEFEND:
///
///   1. NOTHING ABOUT THE OTHER PERSON CAN LEAVE. The share text, the calendar entry and the
///      check-in request are built from the person's own choices and the date's time and
///      place — never the other participant's name.
///   2. ONLY APPROVED DETAILS. Sharing is off until each detail is chosen; status copy
///      ("Loading venue details") never becomes a calendar title or a shared place.
///   3. THE CHECK-IN IS ASKED, NOT SIMULATED. The interstitial appears from the server's
///      state, "I'm OK" calls the server, and "Not now" is not an answer.
///   4. THE SURFACE SAYS WHAT WILL HAPPEN: a reminder held by quiet hours, push off, the
///      masked contact — and the rule that refused a check-in, in words.
///   5. FEEDBACK IS PRIVATE AND FINAL, and its analytics event carries no answer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/app/date_safety_controller.dart';
import 'package:twinnin/app/dates_controller.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/domain/api_transport.dart';
import 'package:twinnin/domain/date_safety.dart';
import 'package:twinnin/domain/dates.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/dates/date_plan_flow.dart';
import 'package:twinnin/features/dates/date_safety_screens.dart';
import 'package:twinnin/features/shared/choice_row.dart';
import 'package:twinnin/l10n/app_localizations.dart';
import 'package:twinnin/observability/analytics.dart';

void main() {
  late L10n l10n;
  setUpAll(() async => l10n = await L10n.delegate.load(const Locale('en')));

  group('M9-C — the share text', () {
    test('carries only the chosen details', () {
      final text = composeShareText(
        l10n,
        when: 'Saturday, 5:00 PM',
        place: 'Dark Horse Espresso, 215 Spadina Ave',
        includeWhen: true,
        includePlace: false,
      );
      expect(text, contains('Saturday, 5:00 PM'));
      expect(text, isNot(contains('Dark Horse')));
    });

    test('has no input that could carry the other person', () {
      // THE SIGNATURE IS THE PROOF: there is no parameter for a name, a photo or a profile.
      final text = composeShareText(
        l10n,
        when: null,
        place: null,
        includeWhen: true,
        includePlace: true,
      );
      expect(text, l10n.dateShareIntro);
    });
  });

  group('M9-C — what leaves the device', () {
    test(
      'a check-in sends the person\'s choices and nothing about the other person',
      () async {
        final wire = _Wire();
        await HttpDateSafetyClient(wire).schedule(
          CheckinRequest(
            planId: 'p1',
            dueAt: DateTime.utc(2026, 11, 22, 1),
            graceMinutes: 30,
            senderName: '  Ada ',
            contactName: 'Sam',
            channel: ContactChannel.sms,
            address: '+14165550123',
            contactLocale: 'en-CA',
            shareTime: true,
            shareVenue: false,
          ),
        );
        final body = wire.bodies.single;
        expect(body.keys.toSet(), {
          'action',
          'plan_id',
          'due_at',
          'grace_minutes',
          'sender_name',
          'contact_name',
          'contact_channel',
          'contact_address',
          'contact_locale',
          'share_time',
          'share_venue',
        });
        expect(
          body['due_at'],
          '2026-11-22T01:00:00.000Z',
          reason: 'UTC on the wire',
        );
        expect(body['sender_name'], 'Ada');
        for (final key in body.keys) {
          expect(
            RegExp(
              r'(counterparty|other|partner|match|lat|lng|location)',
            ).hasMatch(key),
            isFalse,
            reason: key,
          );
        }
      },
    );

    test(
      '"I\'m OK" and "turn off" are different actions on the wire',
      () async {
        final wire = _Wire();
        await HttpDateSafetyClient(wire).resolve(checkinId: 'c1');
        await HttpDateSafetyClient(wire).resolve(checkinId: 'c1', cancel: true);
        expect(wire.bodies.map((b) => b['action']), ['ok', 'cancel']);
      },
    );

    test('feedback sends one of three answers', () async {
      final wire = _Wire(reply: {'intent': 'unsure'});
      final r = await HttpDateSafetyClient(
        wire,
      ).recordFeedback(planId: 'p1', intent: SecondDateIntent.unsure);
      expect(wire.bodies.single, {
        'action': 'record',
        'plan_id': 'p1',
        'intent': 'unsure',
      });
      expect((r as Ok<DateFeedback>).value.intent, SecondDateIntent.unsure);
    });
  });

  group('M9-C — the controller', () {
    test('a refused check-in keeps the rule that refused it', () async {
      final c = DateSafetyController(
        client: _Safety(refuse: 'due_outside_window'),
      );
      final ok = await c.schedule(_request());
      expect(ok, isFalse);
      expect(c.checkinFailure, 'due_outside_window');
    });

    test(
      'feedback is recorded once, and its event carries no answer',
      () async {
        final analytics = _Analytics();
        final c = DateSafetyController(client: _Safety(), analytics: analytics);
        await c.load('p1');
        await c.recordFeedback(SecondDateIntent.notAgain);
        expect(analytics.events.single.name, 'post_date_feedback');
        expect(
          analytics.events.single.properties,
          isEmpty,
          reason: 'THAT, never WHAT',
        );
      },
    );

    test('a hand-off nothing could take says so', () async {
      final c = DateSafetyController(
        client: _Safety(),
        actions: _Actions(succeed: false),
      );
      await c.addToCalendar(_entry);
      expect(c.actionUnavailable, isTrue);
    });
  });

  group('M9-C — the confirmed date, in the flow', () {
    testWidgets(
      'the after-care rows are offered; feedback only once the date has happened',
      (t) async {
        await _pump(t, _flow(_Safety()));
        expect(find.text('Add to calendar'), findsOneWidget);
        expect(find.text('Share with someone you trust'), findsOneWidget);
        expect(find.text('Safety check-in'), findsOneWidget);
        expect(find.text('How did it go?'), findsNothing);

        await _pump(t, _flow(_Safety(feedbackOpen: true)));
        expect(find.text('How did it go?'), findsOneWidget);
      },
    );

    testWidgets('the calendar entry is titled by the PLACE, never the person', (
      t,
    ) async {
      final actions = _Actions();
      await _pump(t, _flow(_Safety(), actions: actions));
      await t.tap(find.text('Add to calendar'));
      await t.pumpAndSettle();
      expect(actions.entries.single.title, 'Date at Dark Horse Espresso');
      expect(actions.entries.single.location, '215 Spadina Ave, Toronto');
      expect(actions.entries.single.title, isNot(contains('Bo')));
    });

    testWidgets('a Google venue still loading never becomes the title', (
      t,
    ) async {
      final actions = _Actions();
      await _pump(t, _flow(_Safety(), actions: actions, google: true));
      await t.tap(find.text('Add to calendar'));
      await t.pumpAndSettle();
      expect(
        actions.entries.single.title,
        'Date',
        reason: 'not "Loading venue details"',
      );
      expect(actions.entries.single.location, '');
    });

    testWidgets('sharing is off until a detail is chosen', (t) async {
      final actions = _Actions();
      await _pump(t, _flow(_Safety(), actions: actions));
      await t.tap(find.text('Share with someone you trust'));
      await t.pumpAndSettle();
      expect(find.text('Choose at least one detail.'), findsOneWidget);
      await t.tap(find.text('Share'));
      await t.pumpAndSettle();
      expect(actions.shared, isEmpty, reason: 'nothing chosen, nothing shared');

      await t.tap(find.text('When'));
      await t.pumpAndSettle();
      await t.tap(find.text('Share'));
      await t.pumpAndSettle();
      expect(actions.shared.single, contains('When:'));
      expect(actions.shared.single, isNot(contains('Where:')));
      expect(
        find.text('Never included: who the date is with.'),
        findsOneWidget,
      );
    });

    testWidgets(
      'a due check-in asks, "I\'m OK" answers it, and "Not now" does not',
      (t) async {
        final safety = _Safety(checkin: _checkin(CheckinState.due));
        await _pump(t, _flow(safety));
        expect(find.text('Are you OK?'), findsOneWidget);
        await t.tap(find.text('Not now'));
        await t.pumpAndSettle();
        expect(find.text('Are you OK?'), findsNothing);
        expect(
          safety.resolved,
          isEmpty,
          reason: 'setting it aside is not an answer',
        );

        await _pump(t, _flow(safety));
        await t.tap(find.text("I'm OK"));
        await t.pumpAndSettle();
        expect(safety.resolved, [false]);
      },
    );

    testWidgets('the check-in status says when quiet hours hold the reminder', (
      t,
    ) async {
      final held = _checkin(CheckinState.scheduled, held: true);
      await _pump(t, _flow(_Safety(checkin: held)));
      await t.tap(find.text('Safety check-in'));
      await t.pumpAndSettle();
      expect(
        find.textContaining('Your quiet hours will delay the reminder'),
        findsOneWidget,
      );
      expect(find.text('•••23'), findsOneWidget, reason: 'the address, masked');
      expect(find.textContaining('4165550'), findsNothing);
    });

    testWidgets('and when push is off, that there will be no reminder', (
      t,
    ) async {
      await _pump(
        t,
        _flow(
          _Safety(checkin: _checkin(CheckinState.scheduled, pushOff: true)),
        ),
      );
      await t.tap(find.text('Safety check-in'));
      await t.pumpAndSettle();
      expect(
        find.text('Notifications are off, so there will be no reminder.'),
        findsOneWidget,
      );
    });

    testWidgets('the form is built from SERVER policy, not numbers of its own', (
      t,
    ) async {
      // Different rows than the approved ones: the form must follow them, which a
      // compiled-in 15/30/60/120 and "date + 3 h" could not.
      const policy = CheckinSettings(
        graceDefault: 45,
        graceChoices: [20, 45, 90],
        dueDefaultAfterDate: Duration(minutes: 120),
      );
      await _pump(t, _flow(_Safety(policy: policy)));
      await t.tap(find.text('Safety check-in'));
      await t.pumpAndSettle();
      for (final m in ['20 min', '45 min', '90 min']) {
        expect(find.text(m), findsOneWidget);
      }
      expect(find.text('15 min'), findsNothing);
      expect(find.text('120 min'), findsNothing);
      final row = t.widget<ChoiceRow>(find.widgetWithText(ChoiceRow, '45 min'));
      expect(row.selected, isTrue, reason: "the default is the server's");
    });

    testWidgets('with no policy, no form — never a fallback', (t) async {
      await _pump(t, _flow(_Safety(policy: null)));
      await t.tap(find.text('Safety check-in'));
      await t.pumpAndSettle();
      expect(find.text('Turn on check-in'), findsNothing);
      expect(find.text('30 min'), findsNothing);
      expect(
        find.text('Something on our side. Try again in a moment.'),
        findsOneWidget,
      );
    });

    testWidgets('a refused check-in names the rule, never a code', (t) async {
      await _pump(t, _flow(_Safety(refuse: 'checkin_limit')));
      await t.tap(find.text('Safety check-in'));
      await t.pumpAndSettle();
      // The form's text fields each own a Scrollable, so scroll the SCREEN's, explicitly.
      final screen = find
          .descendant(
            of: find.byType(SingleChildScrollView),
            matching: find.byType(Scrollable),
          )
          .first;
      await t.scrollUntilVisible(
        find.text('Turn on check-in'),
        300,
        scrollable: screen,
      );
      await t.tap(find.text('Turn on check-in'));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text("You've set the most check-ins allowed today."),
        300,
        scrollable: screen,
      );
      expect(
        find.text("You've set the most check-ins allowed today."),
        findsOneWidget,
      );
      expect(find.text('checkin_limit'), findsNothing);
    });

    testWidgets('feedback is final once given', (t) async {
      final safety = _Safety(feedbackOpen: true);
      await _pump(t, _flow(safety));
      await t.tap(find.text('How did it go?'));
      await t.pumpAndSettle();
      await t.tap(find.text('Yes'));
      await t.pumpAndSettle();
      await t.tap(find.text('No'));
      await t.pumpAndSettle();
      expect(safety.feedbackCalls, 1, reason: 'the rows stop being controls');
      expect(
        find.text('Thanks. Nobody else sees this answer.'),
        findsOneWidget,
      );
    });
  });
}

// ------------------------------------------------------------------ fixtures
CheckinRequest _request() => CheckinRequest(
  planId: 'p1',
  dueAt: DateTime.utc(2026, 11, 22, 1),
  graceMinutes: 30,
  senderName: 'Ada',
  contactName: 'Sam',
  channel: ContactChannel.sms,
  address: '+14165550123',
  contactLocale: 'en-CA',
  shareTime: false,
  shareVenue: false,
);

final _entry = CalendarEntry(
  title: 'Date',
  begin: DateTime.utc(2026, 11, 21, 22),
  end: DateTime.utc(2026, 11, 22),
  location: '',
);

final _when = DateTime.now().add(const Duration(days: 3));

DateCheckin _checkin(
  CheckinState state, {
  bool held = false,
  bool pushOff = false,
}) {
  final due = _when.add(const Duration(hours: 3));
  return DateCheckin(
    id: 'c1',
    state: state,
    dueAt: state == CheckinState.due
        ? DateTime.now().subtract(const Duration(minutes: 1))
        : due,
    alertAt: due.add(const Duration(minutes: 30)),
    reminderAt: pushOff
        ? null
        : (held ? due.add(const Duration(hours: 1)) : due),
    graceMinutes: 30,
    contactName: 'Sam',
    contactHint: '•••23',
    shareTime: true,
    shareVenue: false,
    notifiedAt: null,
    resolutionPending: false,
  );
}

DatePlan _plan({bool google = false}) => DatePlan(
  id: 'p1',
  state: DatePlanState.confirmed,
  selectedOptionId: 'o1',
  options: [
    DateOption(
      id: 'o1',
      venue: DateVenue(
        name: google ? '' : 'Dark Horse Espresso',
        address: google ? null : '215 Spadina Ave, Toronto',
        hours: null,
        currency: 'CAD',
        jurisdiction: 'CA-ON',
        source: google ? VenueSource.googlePlaces : VenueSource.devFixture,
      ),
      dateType: DateType.coffee,
      when: _when,
      note: null,
      proposedByMe: true,
      eligible: true,
      alcoholInvolved: false,
      alcoholSource: AlcoholSource.none,
      gateReason: GateReason.ok,
      minimumAge: null,
      requiresCrossBorder: false,
      iAcknowledged: false,
      theyAcknowledged: false,
      myVote: true,
      theirVote: true,
    ),
  ],
);

Widget _flow(_Safety safety, {_Actions? actions, bool google = false}) {
  final dates = DatesController(client: _Dates())
    ..debugSeed(_plan(google: google));
  if (google) {
    dates.debugSeedDetails(
      'o1',
      const VenueDetailsResult(VenueDetailsStatus.loading),
    );
  }
  return DatePlanFlow(
    controller: dates,
    onBack: () {},
    safety: DateSafetyController(
      client: safety,
      actions: actions ?? _Actions(),
    ),
  );
}

Future<void> _pump(WidgetTester t, Widget child) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: TwinninTheme.of(Brightness.light),
      locale: const Locale('en', 'CA'),
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      home: child,
    ),
  );
  await t.pumpAndSettle();
}

const _approved = CheckinSettings(
  graceDefault: 30,
  graceChoices: [15, 30, 60, 120],
  dueDefaultAfterDate: Duration(minutes: 180),
);

class _Safety implements DateSafetyClient {
  _Safety({
    DateCheckin? checkin,
    this.feedbackOpen = false,
    this.refuse,
    this.policy = _approved,
  }) : held = checkin;

  /// The policy rows the server serves; null when the read fails.
  final CheckinSettings? policy;

  DateCheckin? held;
  final bool feedbackOpen;
  final String? refuse;
  final resolved = <bool>[];
  int feedbackCalls = 0;
  SecondDateIntent? _intent;

  // A FIELD AND A METHOD CANNOT SHARE A NAME, so the held check-in is `held`.

  // The approved rows (0071, 0072), as the server serves them.
  @override
  Future<Result<CheckinSettings>> settings() async => policy == null
      ? const Result.failure(
          DomainFailure(kind: FailureKind.unavailable, code: 'down'),
        )
      : Result.ok(policy!);
  @override
  Future<Result<DateCheckin?>> checkin({required String planId}) async =>
      Result.ok(held);

  @override
  Future<Result<void>> schedule(CheckinRequest request) async => refuse == null
      ? const Result.ok(null)
      : Result.failure(
          DomainFailure(kind: FailureKind.unavailable, code: refuse!),
        );

  @override
  Future<Result<void>> resolve({
    required String checkinId,
    bool cancel = false,
  }) async {
    resolved.add(cancel);
    held = null;
    return const Result.ok(null);
  }

  @override
  Future<Result<DateFeedback>> feedback({required String planId}) async =>
      Result.ok(DateFeedback(eligible: feedbackOpen, intent: _intent));

  @override
  Future<Result<DateFeedback>> recordFeedback({
    required String planId,
    required SecondDateIntent intent,
  }) async {
    feedbackCalls++;
    _intent ??= intent;
    return Result.ok(DateFeedback(eligible: true, intent: _intent));
  }
}

class _Actions implements DateActions {
  _Actions({this.succeed = true});

  final bool succeed;
  final entries = <CalendarEntry>[];
  final shared = <String>[];

  @override
  Future<bool> addToCalendar(CalendarEntry entry) async {
    entries.add(entry);
    return succeed;
  }

  @override
  Future<bool> shareText(String text) async {
    shared.add(text);
    return succeed;
  }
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

class _Dates implements DatesClient {
  @override
  Future<Result<VenueDetailsResult>> venueDetails({
    required String optionId,
    bool includePhoto = false,
  }) async => const Result.ok(VenueDetailsResult(VenueDetailsStatus.loading));

  @override
  Future<Result<BookingStatus>> booking({required String planId}) async =>
      const Result.ok(
        BookingStatus(
          state: BookingState.none,
          provider: null,
          hasProviderReference: false,
          bookingUrl: null,
          websiteUrl: null,
        ),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
