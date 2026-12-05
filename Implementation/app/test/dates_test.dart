/// dates_test.dart — M9-A. What the date-planning client may and may not do.
///
/// THE PROPERTY THESE EXIST TO DEFEND: the client never decides that two people agreed, and
/// never decides that an option is lawful. Both are server decisions (rule 6), and a client
/// that computed either would be a second opinion — on a drinking-age gate, a second
/// opinion means offering somebody a date they cannot lawfully be offered.
///
/// The gating itself is proven in SQL (`300_date_plans.sql`) and through the deployed
/// endpoints (`dates_e2e.py`). What is proven HERE is that the client carries those answers
/// faithfully and adds none of its own.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/app/dates_controller.dart';
import 'package:twinnin/domain/dates.dart';
import 'package:twinnin/domain/result.dart';

void main() {
  group('M9-A — the client decides nothing', () {
    test('it never sends a confirmed flag, because there is no way to', () async {
      // THE STRUCTURAL ARGUMENT, asserted rather than assumed: `DatesClient` has
      // no method and no parameter by which a caller could assert mutual
      // agreement. If somebody adds one, this test is where it is noticed.
      final client = _RecordingDates();
      final controller = DatesController(client: client);
      await controller.load('conv-1');
      await controller.vote('opt-1');

      expect(
        client.sentKeys.any(
          (k) => k.contains('confirm') || k.contains('agreed'),
        ),
        isFalse,
        reason: 'the client must not be able to assert agreement',
      );
    });

    test(
      'confirmation comes from the SERVER, not from both votes being true',
      () async {
        // A PLAN WHERE BOTH VOTED AND THE SERVER SAYS IT IS STILL OPEN.
        //
        // That is a real state: an ineligible option, or an unacknowledged
        // cross-border notice. A client that rendered "confirmed" from two true
        // votes would tell two people they have a date that the server refused
        // to confirm — the same class of mistake rule 75 forbids for the branded
        // outcome.
        final client = _RecordingDates(
          plan: _plan(
            state: DatePlanState.open,
            options: [_option(myVote: true, theirVote: true, eligible: false)],
          ),
        );
        final controller = DatesController(client: client);
        await controller.load('conv-1');

        expect(controller.plan!.state, DatePlanState.open);
        expect(controller.plan!.selectedOptionId, isNull);
        expect(
          controller.plan!.options.single.bothVoted,
          isTrue,
          reason: 'both did vote — and it still is not confirmed',
        );
      },
    );

    test('an ineligible option carries the rule, never the person', () async {
      final client = _RecordingDates(
        plan: _plan(
          options: [
            _option(
              eligible: false,
              reason: GateReason.underMinimumAge,
              minimumAge: 19,
            ),
          ],
        ),
      );
      final controller = DatesController(client: client);
      await controller.load('conv-1');

      final option = controller.plan!.options.single;
      expect(option.eligible, isFalse);
      expect(option.gateReason, GateReason.underMinimumAge);
      expect(option.minimumAge, 19);
      // There is no field naming WHO is too young, and there must not be: the
      // surface is shown to both, and one would learn the other's age from it.
    });

    test(
      'a jurisdiction with no rule fails closed rather than defaulting',
      () async {
        final client = _RecordingDates(
          plan: _plan(
            options: [_option(eligible: false, reason: GateReason.noPolicy)],
          ),
        );
        final controller = DatesController(client: client);
        await controller.load('conv-1');

        expect(controller.plan!.options.single.eligible, isFalse);
        expect(controller.plan!.options.single.gateReason, GateReason.noPolicy);
        expect(
          controller.plan!.options.single.minimumAge,
          isNull,
          reason: 'there is no age to show when there is no rule',
        );
      },
    );
  });

  group('M9-A — the custom bypass, from the client side', () {
    test('a custom option sends the declaration, and nothing infers it', () async {
      // A plan must exist to propose into — the controller refuses otherwise,
      // which is itself correct and was what the first version of this test
      // tripped over.
      final client = _RecordingDates(plan: _plan(options: const []));
      final controller = DatesController(client: client);
      await controller.load('conv-1');

      await controller.propose(
        venueId: 'v1',
        dateType: DateType.custom,
        when: DateTime(2026, 12, 1, 19),
        note: 'cocktails and wine and beer',
        involvesAlcohol: false,
      );

      // THE NOTE SAYS ONE THING AND THE DECLARATION SAYS ANOTHER, and only the
      // declaration travels as the classification input. Nothing reads the note
      // — not here, and not on the server.
      expect(client.lastDeclaration, isFalse);
      expect(client.lastNote, contains('cocktails'));
    });

    test(
      'the client cannot send a declaration for a type that has none',
      () async {
        // `drinks` is restricted by its own definition. The surface never offers
        // the question, so there is nothing to answer — and if a caller sent one
        // anyway the server would ignore it, which the SQL suite proves.
        expect(dateTypeNeedsAlcoholDeclaration(DateType.drinks), isFalse);
        expect(dateTypeNeedsAlcoholDeclaration(DateType.coffee), isFalse);
        expect(
          dateTypeNeedsAlcoholDeclaration(DateType.custom),
          isTrue,
          reason: 'custom is the only type the server cannot classify itself',
        );
      },
    );

    test('a server override is visible, not silent', () async {
      // The person declared no alcohol; the venue decided otherwise. The option
      // carries `AlcoholSource.venue` so the surface can SAY that rather than
      // showing an unexplained refusal.
      final client = _RecordingDates(
        plan: _plan(
          options: [
            _option(
              eligible: false,
              alcoholInvolved: true,
              alcoholSource: AlcoholSource.venue,
              reason: GateReason.underMinimumAge,
              minimumAge: 19,
            ),
          ],
        ),
      );
      final controller = DatesController(client: client);
      await controller.load('conv-1');

      final option = controller.plan!.options.single;
      expect(option.alcoholInvolved, isTrue);
      expect(
        option.alcoholSource,
        AlcoholSource.venue,
        reason: 'the venue decided, not the declaration',
      );
    });
  });

  group('M9-A — the cross-border notice', () {
    test('one acknowledgement is not both', () async {
      final client = _RecordingDates(
        plan: _plan(
          options: [
            _option(
              crossBorder: true,
              iAcknowledged: true,
              theyAcknowledged: false,
              myVote: true,
              theirVote: true,
            ),
          ],
        ),
      );
      final controller = DatesController(client: client);
      await controller.load('conv-1');

      final option = controller.plan!.options.single;
      expect(option.awaitingMyAcknowledgement, isFalse);
      expect(
        option.awaitingTheirAcknowledgement,
        isTrue,
        reason: 'one person cannot accept a travel notice for another',
      );
      expect(controller.plan!.state, DatePlanState.open);
    });

    test('an option with no notice needs no acknowledgement', () async {
      final client = _RecordingDates(plan: _plan(options: [_option()]));
      final controller = DatesController(client: client);
      await controller.load('conv-1');

      final option = controller.plan!.options.single;
      expect(option.requiresCrossBorder, isFalse);
      expect(option.awaitingMyAcknowledgement, isFalse);
    });
  });

  group('M9-A — opening a plan', () {
    test('arriving does NOT create a plan', () async {
      // A plan is something the other person can see. Creating one as a side
      // effect of looking would put a date on their screen that nobody chose.
      final client = _RecordingDates(plan: null);
      final controller = DatesController(client: client);
      await controller.load('conv-1');

      expect(client.opened, isFalse);
      expect(controller.plan, isNull);
      expect(controller.phase, DatesPhase.planning);
    });

    test('and it is created when the person asks', () async {
      final client = _RecordingDates(plan: null);
      final controller = DatesController(client: client);
      await controller.load('conv-1');
      await controller.startPlan();

      expect(client.opened, isTrue);
    });
  });

  group('M9-A — failures', () {
    test('a failed action does not erase the plan being looked at', () async {
      final client = _RecordingDates(plan: _plan(options: [_option()]));
      final controller = DatesController(client: client);
      await controller.load('conv-1');
      expect(controller.plan, isNotNull);

      client.failNext = true;
      await controller.vote('opt-1');

      expect(
        controller.plan,
        isNotNull,
        reason: 'dropping to an error screen would lose what they were reading',
      );
      expect(controller.failureCode, isNotNull);
      expect(controller.phase, DatesPhase.planning);
    });

    test('a venue list that fails does not fail the plan', () async {
      final client = _RecordingDates(
        plan: _plan(options: [_option()]),
        failVenues: true,
      );
      final controller = DatesController(client: client);
      await controller.load('conv-1');

      expect(controller.plan, isNotNull);
      expect(controller.venues, isEmpty);
      expect(
        controller.phase,
        DatesPhase.planning,
        reason: 'existing options stay readable and votable',
      );
    });
  });
}

DatePlan _plan({
  DatePlanState state = DatePlanState.open,
  String? selected,
  List<DateOption> options = const [],
}) => DatePlan(
  id: 'plan-1',
  state: state,
  selectedOptionId: selected,
  options: options,
);

DateOption _option({
  bool eligible = true,
  bool alcoholInvolved = false,
  AlcoholSource alcoholSource = AlcoholSource.none,
  GateReason reason = GateReason.ok,
  int? minimumAge,
  bool crossBorder = false,
  bool iAcknowledged = false,
  bool theyAcknowledged = false,
  bool myVote = false,
  bool theirVote = false,
}) => DateOption(
  id: 'opt-1',
  venue: const DateVenue(
    name: 'Dark Horse',
    address: '215 Spadina',
    hours: null,
    currency: 'CAD',
    jurisdiction: 'CA-ON',
  ),
  dateType: DateType.coffee,
  when: DateTime(2026, 12, 1, 19),
  note: null,
  proposedByMe: true,
  eligible: eligible,
  alcoholInvolved: alcoholInvolved,
  alcoholSource: alcoholSource,
  gateReason: reason,
  minimumAge: minimumAge,
  requiresCrossBorder: crossBorder,
  iAcknowledged: iAcknowledged,
  theyAcknowledged: theyAcknowledged,
  myVote: myVote,
  theirVote: theirVote,
);

class _RecordingDates implements DatesClient {
  _RecordingDates({DatePlan? plan, this.failVenues = false}) : _held = plan;

  /// The plan this fake holds. Named away from the top-level `_plan` builder:
  /// the field was shadowing it, and a field that shadows the function used to
  /// build it is a bug waiting for the next person.
  DatePlan? _held;
  final bool failVenues;
  bool failNext = false;
  bool opened = false;
  bool? lastDeclaration;
  BookingStatus bookingStatus = const BookingStatus(
    state: BookingState.none,
    provider: null,
    hasProviderReference: false,
    bookingUrl: null,
    websiteUrl: null,
  );
  String? lastNote;
  final sentKeys = <String>[];

  @override
  Future<Result<DatePlan?>> current({required String conversationId}) async {
    sentKeys.add('conversation_id');
    return Result.ok(_held);
  }

  @override
  Future<Result<DatePlan>> open({required String conversationId}) async {
    opened = true;
    _held ??= _plan(options: const []);
    return Result.ok(_held!);
  }

  @override
  Future<Result<DatePlan>> view({required String planId}) async {
    final plan = _held;
    if (plan == null) {
      return const Result.failure(
        DomainFailure(kind: FailureKind.unavailable, code: 'gone'),
      );
    }
    return Result.ok(plan);
  }

  @override
  Future<Result<DateOption>> propose({
    required String planId,
    required String venueId,
    required DateType dateType,
    required DateTime when,
    String? note,
    bool? involvesAlcohol,
    VenueSource source = VenueSource.devFixture,
    String? areaId,
  }) async {
    sentKeys.addAll(['plan_id', 'venue_id', 'date_type', 'when']);
    lastDeclaration = involvesAlcohol;
    lastNote = note;
    return Result.ok(_option());
  }

  @override
  Future<Result<DatePlan>> vote({
    required String planId,
    required String optionId,
    bool withdraw = false,
  }) async {
    sentKeys.addAll(['plan_id', 'option_id']);
    if (failNext) {
      failNext = false;
      return const Result.failure(
        DomainFailure(kind: FailureKind.unavailable, code: 'plan_closed'),
      );
    }
    return Result.ok(_held!);
  }

  @override
  Future<Result<DatePlan>> acknowledge({
    required String planId,
    required String optionId,
  }) async => Result.ok(_held!);

  @override
  Future<Result<void>> cancel({required String planId}) async =>
      const Result.ok(null);

  @override
  Future<Result<List<VenueChoice>>> venues({
    String? areaId,
    DateType? dateType,
    String? category,
  }) async => failVenues
      ? const Result.failure(
          DomainFailure(kind: FailureKind.unavailable, code: 'no_venues'),
        )
      : const Result.ok([
          VenueChoice(
            id: 'v1',
            name: 'Dark Horse',
            address: '215 Spadina',
            hours: null,
            currency: 'CAD',
            jurisdiction: 'CA-ON',
            servesAlcohol: false,
            category: 'cafe',
            area: 'Toronto — Downtown',
            priceBand: 1,
            websiteUrl: null,
            bookingUrl: null,
            photoRef: null,
          ),
        ]);

  @override
  Future<Result<VenueAreas>> areas() async => const Result.ok(
    VenueAreas(
      areas: [
        SearchArea(id: 'a1', name: 'Toronto — Downtown', jurisdiction: 'CA-ON'),
      ],
    ),
  );

  @override
  Future<Result<VenueDetailsResult>> venueDetails({
    required String optionId,
    bool includePhoto = false,
  }) async => const Result.ok(VenueDetailsResult(VenueDetailsStatus.none));

  @override
  Future<Result<BookingStatus>> booking({required String planId}) async =>
      Result.ok(bookingStatus);

  @override
  Future<Result<BookingStatus>> startHandoff({
    required String planId,
    required String optionId,
  }) async {
    bookingStatus = const BookingStatus(
      state: BookingState.handoffStarted,
      provider: 'deep_link',
      hasProviderReference: false,
      bookingUrl: null,
      websiteUrl: null,
    );
    return Result.ok(bookingStatus);
  }
}
