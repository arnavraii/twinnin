/// dates_http.dart — M9-A. The date-plan client, over the one transport.
///
/// **Parsing only.** Every decision in here was already made by the server: eligibility,
/// confirmation, whether a notice is outstanding (rule 6). This file turns JSON into types
/// and does not compute a single one of them — a client that recomputed eligibility would
/// be a second opinion about whether two people may lawfully be offered a drink.
library;

import 'api_transport.dart';
import 'dates.dart';
import 'result.dart';

class HttpDatesClient implements DatesClient {
  HttpDatesClient(this._api);

  final ApiTransport _api;

  @override
  Future<Result<DatePlan?>> current({required String conversationId}) async {
    final result = await _api.callFunction(
      'dates-view',
      body: {'conversation_id': conversationId},
    );
    return switch (result) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        // NULL IS A STATE, not an error: most connections have no date planned
        // most of the time, and a client that treated it as a failure would
        // show an error on a surface that is simply empty.
        value['plan'] == null
            ? null
            : _planFromCurrent(value['plan'] as Map<String, dynamic>),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<DatePlan>> open({required String conversationId}) async {
    final result = await _api.callFunction(
      'dates-plan',
      body: {'conversation_id': conversationId},
    );
    return switch (result) {
      Ok<Map<String, dynamic>>(:final value) => await view(
        planId: value['plan_id'] as String,
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<DatePlan>> view({required String planId}) async {
    final result = await _api.callFunction(
      'dates-view',
      body: {'plan_id': planId},
    );
    return switch (result) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(_plan(value)),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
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
    final result = await _api.callFunction(
      'dates-option',
      body: {
        'plan_id': planId,
        // A PROVIDER VENUE TRAVELS AS ITS PLACE ID AND NOTHING ELSE. Where it is and
        // what it is are read from the provider by the server, never from here.
        if (source == VenueSource.googlePlaces) ...{
          'place_id': venueId,
          // THE AREA, which decides the jurisdiction. Never a jurisdiction itself.
          'area_id': ?areaId,
        } else
          'venue_id': venueId,
        'date_type': dateTypeWire(dateType),
        // ALWAYS UTC ON THE WIRE. Each participant renders it in their OWN
        // timezone (FDD A7), which only works if what travels is unambiguous.
        'when': when.toUtc().toIso8601String(),
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        // OMITTED WHEN UNANSWERED, never sent as false. Silence is not a
        // declaration, and the server refuses a type that needs one.
        'involves_alcohol': ?involvesAlcohol,
      },
    );
    return switch (result) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        DateOption(
          id: value['option_id'] as String,
          venue: const DateVenue(
            name: '',
            address: null,
            hours: null,
            currency: null,
            jurisdiction: null,
          ),
          dateType: dateType,
          when: when,
          note: note,
          proposedByMe: true,
          eligible: value['eligible'] == true,
          alcoholInvolved: value['alcohol_involved'] == true,
          alcoholSource: alcoholSourceFrom(value['alcohol_source'] as String?),
          gateReason: gateReasonFrom(value['reason'] as String?),
          minimumAge: value['minimum_age'] as int?,
          requiresCrossBorder: value['requires_cross_border'] == true,
          iAcknowledged: false,
          theyAcknowledged: false,
          myVote: false,
          theirVote: false,
        ),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<DatePlan>> vote({
    required String planId,
    required String optionId,
    bool withdraw = false,
  }) async {
    final result = await _api.callFunction(
      'dates-vote',
      body: {'option_id': optionId, if (withdraw) 'withdraw': true},
    );
    return switch (result) {
      // THE VOTE RESPONSE IS NOT THE PLAN. It says what the server decided;
      // the surface re-reads, so what renders is the authoritative view rather
      // than a client-side patch of the previous one.
      Ok<Map<String, dynamic>>() => await view(planId: planId),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<DatePlan>> acknowledge({
    required String planId,
    required String optionId,
  }) async {
    final result = await _api.callFunction(
      'dates-option',
      body: {'option_id': optionId, 'acknowledge': true},
    );
    return switch (result) {
      Ok<Map<String, dynamic>>() => await view(planId: planId),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<void>> cancel({required String planId}) async {
    final result = await _api.callFunction(
      'dates-cancel',
      body: {'plan_id': planId},
    );
    return result.map((_) {});
  }

  @override
  Future<Result<List<VenueChoice>>> venues({
    String? areaId,
    DateType? dateType,
    String? category,
  }) async {
    final result = await _api.callFunction(
      'dates-venues',
      body: {
        // AN AREA AND A TYPE OR CATEGORY. There is no location field here and no
        // way to add one without changing this call site, which is the point
        // (rule 43).
        'area_id': ?areaId,
        if (dateType != null) 'date_type': dateTypeWire(dateType),
        'category': ?category,
      },
    );
    return switch (result) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        ((value['venues'] as List<dynamic>?) ?? const [])
            .cast<Map<String, dynamic>>()
            .map(_venue)
            .toList(growable: false),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<VenueAreas>> areas() async {
    final result = await _api.callFunction(
      'dates-venues',
      body: const {'areas_only': true},
    );
    return switch (result) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        VenueAreas(
          areas: ((value['areas'] as List<dynamic>?) ?? const [])
              .cast<Map<String, dynamic>>()
              .map(
                (a) => SearchArea(
                  id: a['area_id'] as String,
                  name: a['name'] as String,
                  jurisdiction: a['jurisdiction_code'] as String,
                ),
              )
              .toList(growable: false),
          requiresArea: value['requires_area'] == true,
          categories: ((value['categories'] as List<dynamic>?) ?? const [])
              .cast<String>(),
        ),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<VenueDetailsResult>> venueDetails({
    required String optionId,
    bool includePhoto = false,
  }) async {
    final result = await _api.callFunction(
      'dates-venue-details',
      body: {'option_id': optionId, if (includePhoto) 'include_photo': true},
    );
    return switch (result) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(_details(value)),
      // A TIMEOUT IS WORTH RETRYING and says so; everything else is unavailable.
      // Neither is a failed plan — the option keeps its gate and its votes.
      Failure<Map<String, dynamic>>(:final failure) => Result.ok(
        VenueDetailsResult(
          failure.code == 'venue_provider_timeout'
              ? VenueDetailsStatus.timeout
              : VenueDetailsStatus.unavailable,
        ),
      ),
    };
  }

  VenueDetailsResult _details(Map<String, dynamic> v) {
    if (v['status'] == 'stale') {
      return const VenueDetailsResult(VenueDetailsStatus.stale);
    }
    final d = v['details'] as Map<String, dynamic>?;
    if (d == null) return const VenueDetailsResult(VenueDetailsStatus.none);
    final p = d['photo'] as Map<String, dynamic>?;
    return VenueDetailsResult(
      VenueDetailsStatus.ok,
      VenueDetails(
        name: d['name'] as String?,
        address: d['address'] as String?,
        weekdayHours: (d['weekday_hours'] as List<dynamic>?)?.cast<String>(),
        priceBand: d['price_band'] as int?,
        currency: d['currency'] as String?,
        websiteUrl: d['website_url'] as String?,
        googleMapsUri: d['google_maps_uri'] as String?,
        photo: p == null
            ? null
            : VenuePhoto(
                uri: p['uri'] as String,
                authors: ((p['authors'] as List<dynamic>?) ?? const [])
                    .cast<Map<String, dynamic>>()
                    .map(
                      (a) => PhotoAuthor(
                        name: a['name'] as String,
                        uri: a['uri'] as String?,
                      ),
                    )
                    .toList(growable: false),
                googleMapsUri: p['google_maps_uri'] as String?,
              ),
      ),
    );
  }

  @override
  Future<Result<BookingStatus>> booking({required String planId}) async {
    final result = await _api.callFunction(
      'dates-booking',
      body: {'plan_id': planId},
    );
    return switch (result) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(_booking(value)),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<BookingStatus>> startHandoff({
    required String planId,
    required String optionId,
  }) async {
    final result = await _api.callFunction(
      'dates-booking',
      body: {'plan_id': planId, 'option_id': optionId, 'handoff': true},
    );
    return switch (result) {
      // THE HANDOFF RESPONSE IS NOT THE STATUS. It says what was recorded; the
      // surface re-reads so what renders is the authoritative answer.
      Ok<Map<String, dynamic>>() => await booking(planId: planId),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  BookingStatus _booking(Map<String, dynamic> v) => BookingStatus(
    state: bookingStateFrom(v['state'] as String?),
    provider: v['provider'] as String?,
    hasProviderReference: v['has_provider_reference'] == true,
    bookingUrl: v['booking_url'] as String?,
    websiteUrl: v['website_url'] as String?,
  );

  VenueChoice _venue(Map<String, dynamic> v) => VenueChoice(
    id: v['id'] as String,
    source: venueSourceFrom(v['source'] as String?),
    areaId: v['area_id'] as String?,
    name: v['name'] as String,
    address: v['address'] as String?,
    hours: v['hours'] as String?,
    currency: v['currency'] as String?,
    jurisdiction: v['jurisdiction'] as String?,
    servesAlcohol: v['serves_alcohol'] == true,
    category: v['category'] as String?,
    area: v['area'] as String?,
    priceBand: v['price_band'] as int?,
    websiteUrl: v['website_url'] as String?,
    bookingUrl: v['booking_url'] as String?,
    photoRef: v['photo_ref'] as String?,
  );

  DatePlan _planFromCurrent(Map<String, dynamic> p) {
    return DatePlan(
      id: p['plan_id'] as String,
      state: planStateFrom(p['state'] as String? ?? 'open'),
      selectedOptionId: p['selected_option_id'] as String?,
      options: const [],
    );
  }

  DatePlan _plan(Map<String, dynamic> value) {
    final p = (value['plan'] as Map<String, dynamic>?) ?? const {};
    return DatePlan(
      id: p['plan_id'] as String? ?? '',
      state: planStateFrom(p['state'] as String? ?? 'open'),
      selectedOptionId: p['selected_option_id'] as String?,
      options: ((value['options'] as List<dynamic>?) ?? const [])
          .cast<Map<String, dynamic>>()
          .map(_option)
          .toList(growable: false),
    );
  }

  DateOption _option(Map<String, dynamic> o) => DateOption(
    id: o['option_id'] as String,
    venue: DateVenue(
      name: o['venue_name'] as String? ?? '',
      address: o['venue_address'] as String?,
      hours: o['venue_hours'] as String?,
      currency: o['venue_currency'] as String?,
      jurisdiction: o['venue_jurisdiction'] as String?,
      source: venueSourceFrom(o['venue_source'] as String?),
    ),
    dateType: dateTypeFrom(o['date_type'] as String? ?? 'custom'),
    // PARSED TO LOCAL for rendering, because every date and time resolves in
    // each participant's own timezone (FDD A7). The wire value is UTC.
    when: o['proposed_at'] == null
        ? null
        : DateTime.parse(o['proposed_at'] as String).toLocal(),
    note: o['note'] as String?,
    proposedByMe: o['proposed_by_me'] == true,
    eligible: o['eligible'] == true,
    alcoholInvolved: o['alcohol_involved'] == true,
    alcoholSource: alcoholSourceFrom(o['alcohol_source'] as String?),
    gateReason: gateReasonFrom(o['gate_reason'] as String?),
    minimumAge: o['minimum_age'] as int?,
    requiresCrossBorder: o['requires_cross_border'] == true,
    iAcknowledged: o['i_acknowledged'] == true,
    theyAcknowledged: o['they_acknowledged'] == true,
    myVote: o['my_vote'] == true,
    theirVote: o['their_vote'] == true,
  );
}
