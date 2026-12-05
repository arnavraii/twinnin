/// dates_controller.dart — M9-A. The date-planning surface's state.
///
/// **It decides nothing about the plan** (rule 6). Confirmation, eligibility and whether a
/// notice is outstanding all arrive from the server, and every action here re-reads the
/// authoritative view rather than patching the local copy. The one thing this class
/// genuinely owns is what the person is doing right now — which screen, which draft.
///
/// **Busy is per-action, not global.** A single `busy` flag would grey out the whole
/// surface while one vote is in flight, which on a shared plan means the other person's
/// option appears frozen for no reason they can see.
library;

import 'package:flutter/foundation.dart';

import '../observability/analytics.dart';
import '../domain/dates.dart';
import '../domain/result.dart';

enum DatesPhase { idle, loading, planning, failed }

class DatesController extends ChangeNotifier {
  DatesController({required DatesClient client, Analytics? analytics})
    : _client = client,
      _analytics = analytics ?? const ConsoleAnalytics();

  final DatesClient _client;
  final Analytics _analytics;

  DatesPhase _phase = DatesPhase.idle;
  DatesPhase get phase => _phase;

  DatePlan? _plan;
  DatePlan? get plan => _plan;

  List<VenueChoice> _venues = const [];
  List<VenueChoice> get venues => _venues;

  List<SearchArea> _areas = const [];
  List<SearchArea> get areas => _areas;

  /// The area the person chose, or null for anywhere. NEVER derived from where they are —
  /// the product does not know and does not ask (rule 43).
  String? selectedAreaId;

  /// Which date type the venue list is filtered to, so the surface can offer the
  /// categories that type implies.
  DateType? venueFilterType;

  /// PROVIDER MODE: the category the person chose. A filter, never an input to a decision.
  String? selectedCategory;

  /// True with a real provider: a search needs an area NAME to send, so there is no
  /// "anywhere" — and the product will not fill one in from where the person is.
  bool requiresArea = false;

  /// The categories to choose between in provider mode. Empty for fixtures.
  List<String> categories = const [];

  /// Why the venue list failed, when it did: `venue_provider_timeout` is worth retrying,
  /// and anything else reads as unavailable.
  String? venueFailureCode;

  /// PROVIDER DISPLAY, held only while this controller lives. Fetched at render time and
  /// never written anywhere — Google's terms give it no caching exception, so the place ID
  /// is the only thing that outlives the surface.
  final Map<String, VenueDetailsResult> _details = {};

  /// The display for one option: `none` until asked, then whatever came back.
  VenueDetailsResult detailsFor(String optionId) =>
      _details[optionId] ?? const VenueDetailsResult(VenueDetailsStatus.none);

  /// True when the venue list itself failed. DISTINCT from a failed plan: the options
  /// already proposed stay readable and votable, and only adding a new one is unavailable.
  bool venuesUnavailable = false;

  BookingStatus? _booking;
  BookingStatus? get booking => _booking;

  String? _conversationId;

  /// The last failure's code, for a surface that wants to say something true.
  String? failureCode;

  /// Which option has an action in flight. Null when nothing is pending.
  String? pendingOptionId;

  bool _busy = false;
  bool get busy => _busy;

  /// Opens the connection's plan, creating one only if the person asked for it.
  ///
  /// READ FIRST, CREATE ON REQUEST. Entering the surface should not create a date plan as
  /// a side effect of looking — a plan is a thing the other person can see.
  Future<void> load(
    String conversationId, {
    bool createIfMissing = false,
  }) async {
    _conversationId = conversationId;
    _details.clear();
    _photoAsked.clear();
    _phase = DatesPhase.loading;
    failureCode = null;
    notifyListeners();

    final existing = await _client.current(conversationId: conversationId);
    switch (existing) {
      case Ok<DatePlan?>(:final value):
        if (value == null) {
          if (!createIfMissing) {
            _plan = null;
            _phase = DatesPhase.planning;
            notifyListeners();
            return;
          }
          final created = await _client.open(conversationId: conversationId);
          _apply(created);
          if (created is Ok<DatePlan>) {
            _analytics.record(AnalyticsEvent('date_plan_started'));
          }
        } else {
          _apply(await _client.view(planId: value.id));
        }
      case Failure<DatePlan?>(:final failure):
        failureCode = failure.code;
        _phase = DatesPhase.failed;
        notifyListeners();
    }

    if (_phase == DatesPhase.planning) await _loadVenues();
  }

  Future<void> _loadVenues() async {
    final areas = await _client.areas();
    if (areas case Ok<VenueAreas>(:final value)) {
      _areas = value.areas;
      requiresArea = value.requiresArea;
      categories = value.categories;
    }

    // WITH A REAL PROVIDER, NOTHING IS SEARCHED until the person has said where and
    // what. An empty list here is "choose first", not "nothing there".
    if (requiresArea && (selectedAreaId == null || selectedCategory == null)) {
      _venues = const [];
      venuesUnavailable = false;
      venueFailureCode = null;
      notifyListeners();
      return;
    }

    final result = await _client.venues(
      areaId: selectedAreaId,
      dateType: requiresArea ? null : venueFilterType,
      category: requiresArea ? selectedCategory : null,
    );
    switch (result) {
      case Ok<List<VenueChoice>>(:final value):
        _venues = value;
        venuesUnavailable = false;
        venueFailureCode = null;
      case Failure<List<VenueChoice>>(:final failure):
        _venues = const [];
        venuesUnavailable = true;
        venueFailureCode = failure.code;
    }
    notifyListeners();
    // A FAILED VENUE LIST IS NOT A FAILED PLAN. The options already proposed are still
    // readable and votable; only adding a new one is unavailable, and the surface says so
    // where the control would have been.
  }

  /// Re-runs the search for a chosen area and type. The search is TRANSIENT: nothing about
  /// it is stored here or on the server, and there is no history to accumulate.
  Future<void> searchVenues({
    String? areaId,
    DateType? dateType,
    String? category,
  }) async {
    selectedAreaId = areaId;
    venueFilterType = dateType;
    if (category != null) selectedCategory = category;
    await _loadVenues();
  }

  /// Chooses a category in provider mode, keeping the chosen area.
  Future<void> chooseCategory(String category) async {
    selectedCategory = category;
    await _loadVenues();
  }

  /// Fetches a provider venue's display for one option, once per surface.
  ///
  /// [includePhoto] is asked only for the EMPHASISED option: one media request for the
  /// decision, not one per row. A failed or stale answer is kept as a state the surface
  /// renders; a timeout can be retried with [force].
  Future<void> loadDetails(
    DateOption option, {
    bool includePhoto = false,
    bool force = false,
  }) async {
    if (option.venue.source != VenueSource.googlePlaces) return;
    final status = _details[option.id]?.status;
    if (!force) {
      // ALREADY IN FLIGHT, or already known to be gone.
      if (status == VenueDetailsStatus.loading ||
          status == VenueDetailsStatus.stale) {
        return;
      }
      // Already answered — unless this is the first time a photo was asked for.
      if (status == VenueDetailsStatus.ok &&
          (!includePhoto || _photoAsked.contains(option.id))) {
        return;
      }
    }
    _details[option.id] = const VenueDetailsResult(VenueDetailsStatus.loading);
    notifyListeners();
    final result = await _client.venueDetails(
      optionId: option.id,
      includePhoto: includePhoto,
    );
    if (includePhoto) _photoAsked.add(option.id);
    _details[option.id] = switch (result) {
      Ok<VenueDetailsResult>(:final value) => value,
      Failure<VenueDetailsResult>() => const VenueDetailsResult(
        VenueDetailsStatus.unavailable,
      ),
    };
    notifyListeners();
  }

  final Set<String> _photoAsked = {};

  Future<void> loadBooking() async {
    final id = _plan?.id;
    if (id == null) return;
    final result = await _client.booking(planId: id);
    if (result case Ok<BookingStatus>(:final value)) {
      _booking = value;
      notifyListeners();
    }
  }

  /// Records that the person left for a venue's own page. NOT a reservation, and the
  /// surface must not say it is (FDD 5.12).
  Future<void> startHandoff(String optionId) async {
    final id = _plan?.id;
    if (id == null) return;
    final result = await _client.startHandoff(planId: id, optionId: optionId);
    if (result case Ok<BookingStatus>(:final value)) {
      _booking = value;
      _analytics.record(AnalyticsEvent('booking_started'));
      notifyListeners();
    }
  }

  Future<void> refresh() async {
    final id = _plan?.id;
    if (id == null) return;
    _apply(await _client.view(planId: id));
  }

  Future<void> propose({
    required String venueId,
    required DateType dateType,
    required DateTime when,
    String? note,
    bool? involvesAlcohol,
    VenueSource source = VenueSource.devFixture,
    String? areaId,
  }) async {
    final id = _plan?.id;
    if (id == null) return;
    _busy = true;
    notifyListeners();

    final result = await _client.propose(
      planId: id,
      venueId: venueId,
      dateType: dateType,
      when: when,
      note: note,
      involvesAlcohol: involvesAlcohol,
      source: source,
      areaId: areaId,
    );
    _busy = false;
    switch (result) {
      case Ok<DateOption>():
        _analytics.record(AnalyticsEvent('proposal_sent'));
        await refresh();
      case Failure<DateOption>(:final failure):
        failureCode = failure.code;
        notifyListeners();
    }
  }

  Future<void> vote(String optionId, {bool withdraw = false}) async {
    final id = _plan?.id;
    if (id == null) return;
    pendingOptionId = optionId;
    notifyListeners();

    final before = _plan?.state;
    final result = await _client.vote(
      planId: id,
      optionId: optionId,
      withdraw: withdraw,
    );
    pendingOptionId = null;
    _apply(result);

    // ANALYTICS FOLLOWS THE SERVER, not the tap. `confirmed` is recorded when the plan
    // actually confirmed, which only the server decides — a client that fired it on a
    // second vote would count confirmations that never happened.
    if (before != DatePlanState.confirmed &&
        _plan?.state == DatePlanState.confirmed) {
      _analytics.record(AnalyticsEvent('confirmed'));
    }
  }

  Future<void> acknowledge(String optionId) async {
    final id = _plan?.id;
    if (id == null) return;
    pendingOptionId = optionId;
    notifyListeners();
    final before = _plan?.state;
    _apply(await _client.acknowledge(planId: id, optionId: optionId));
    pendingOptionId = null;
    if (before != DatePlanState.confirmed &&
        _plan?.state == DatePlanState.confirmed) {
      _analytics.record(AnalyticsEvent('confirmed'));
    }
  }

  Future<void> cancel() async {
    final id = _plan?.id;
    if (id == null) return;
    _busy = true;
    notifyListeners();
    final result = await _client.cancel(planId: id);
    _busy = false;
    switch (result) {
      case Ok<void>():
        await refresh();
      case Failure<void>(:final failure):
        failureCode = failure.code;
        notifyListeners();
    }
  }

  /// Starts a plan from a surface that has none yet.
  Future<void> startPlan() async {
    final conversationId = _conversationId;
    if (conversationId == null) return;
    await load(conversationId, createIfMissing: true);
  }

  /// Seeds a plan for a GOLDEN or a widget test, with no round trip.
  ///
  /// `@visibleForTesting` rather than a general setter: the only legitimate way
  /// for a plan to arrive in production is from the server, and a public setter
  /// would be a way for a surface to invent one.
  /// Seeds venues and areas for a GOLDEN, with no round trip.
  @visibleForTesting
  void debugSeedVenues(
    List<VenueChoice> venues,
    List<SearchArea> areas, {
    bool requiresArea = false,
    List<String> categories = const [],
    String? areaId,
    String? category,
  }) {
    _venues = venues;
    _areas = areas;
    this.requiresArea = requiresArea;
    this.categories = categories;
    selectedAreaId = areaId;
    selectedCategory = category;
    // An empty list with no failure is a REAL result — "nothing here" — and is
    // deliberately distinguishable from the venue list being unavailable.
    venuesUnavailable = false;
  }

  /// Seeds a provider venue's display for a GOLDEN, with no round trip.
  @visibleForTesting
  void debugSeedDetails(String optionId, VenueDetailsResult details) {
    _details[optionId] = details;
    _photoAsked.add(optionId);
  }

  @visibleForTesting
  void debugSeed(DatePlan plan) {
    _plan = plan;
    _phase = DatesPhase.planning;
  }

  void _apply(Result<DatePlan> result) {
    switch (result) {
      case Ok<DatePlan>(:final value):
        _plan = value;
        _phase = DatesPhase.planning;
        failureCode = null;
      case Failure<DatePlan>(:final failure):
        failureCode = failure.code;
        // A FAILED ACTION DOES NOT ERASE THE PLAN. Dropping to an error screen because one
        // vote failed would lose the thing the person is looking at; the surface keeps
        // rendering what it has and says that the last action did not go through.
        if (_plan == null) _phase = DatesPhase.failed;
    }
    notifyListeners();
  }
}
