/// dates.dart — M9-A. The date-plan contract, as the server defines it.
///
/// **NOTHING HERE DECIDES ANYTHING** (rule 6). There is no field by which this client
/// asserts that a plan is confirmed, that an option is eligible, or that two people agreed.
/// Each arrives from the server already decided, and the surfaces render what they are
/// given. A client that recomputed eligibility would be a second opinion about whether
/// somebody may lawfully be offered a drink, and the two would eventually disagree.
///
/// **`gateReason` is a CODE, never a sentence.** It is mapped to localised copy here, so
/// French is a translation of the product's own words rather than of the server's. It also
/// never says WHICH participant is too young: the surface is shown to both, and one of them
/// would otherwise learn the other's age from it.
library;

import 'result.dart';

enum DateType { dinner, coffee, drinks, movie, activity, outdoors, custom }

DateType dateTypeFrom(String raw) => switch (raw) {
  'dinner' => DateType.dinner,
  'coffee' => DateType.coffee,
  'drinks' => DateType.drinks,
  'movie' => DateType.movie,
  'activity' => DateType.activity,
  'outdoors' => DateType.outdoors,
  _ => DateType.custom,
};

String dateTypeWire(DateType t) => t.name;

/// Whether this type needs the person to answer the alcohol question.
///
/// MIRRORS `app.date_type_traits.requires_declaration`, and deliberately does not try to
/// be clever: the client asks where the server will require an answer, and the server
/// refuses if it does not get one. The client's copy of this is a convenience for asking
/// at the right moment, never the authority.
bool dateTypeNeedsAlcoholDeclaration(DateType t) => t == DateType.custom;

enum DatePlanState { open, confirmed, cancelled }

/// WHICH INPUT decided that an option involves alcohol. The client never computes this; it
/// renders what the server decided, and `venue` is the case where the person's own
/// declaration was overridden — which the surface says out loud rather than silently.
enum AlcoholSource { venue, dateType, declared, none }

AlcoholSource alcoholSourceFrom(String? raw) => switch (raw) {
  'venue' => AlcoholSource.venue,
  'date_type' => AlcoholSource.dateType,
  'declared' => AlcoholSource.declared,
  _ => AlcoholSource.none,
};

DatePlanState planStateFrom(String raw) => switch (raw) {
  'confirmed' => DatePlanState.confirmed,
  'cancelled' => DatePlanState.cancelled,
  _ => DatePlanState.open,
};

/// Why an option cannot be confirmed, as the server decided it.
enum GateReason {
  ok,

  /// One of the two is below the venue jurisdiction's minimum. DELIBERATELY NOT
  /// ATTRIBUTED — it does not say who, and the copy must not either.
  underMinimumAge,

  /// The venue's jurisdiction has no configured rule. The product fails closed rather
  /// than assuming a default, because assuming one would be inventing a legal position.
  noPolicy,

  unknown,
}

GateReason gateReasonFrom(String? raw) => switch (raw) {
  'ok' => GateReason.ok,
  'under_minimum_age' => GateReason.underMinimumAge,
  'no_policy' => GateReason.noPolicy,
  null => GateReason.ok,
  _ => GateReason.unknown,
};

/// WHERE A VENUE CAME FROM. A fixture is displayed from its own row; a provider venue is
/// displayed from [VenueDetails] fetched at render time, because we keep nothing of a
/// provider's content but its place ID.
enum VenueSource { devFixture, googlePlaces }

VenueSource venueSourceFrom(String? raw) =>
    raw == 'google_places' ? VenueSource.googlePlaces : VenueSource.devFixture;

class DateVenue {
  const DateVenue({
    required this.name,
    required this.address,
    required this.hours,
    required this.currency,
    required this.jurisdiction,
    this.source = VenueSource.devFixture,
  });

  /// Empty for a provider venue — its name is fetched, never stored.
  final String name;
  final VenueSource source;
  final String? address;

  /// Null is a REAL ANSWER, not missing data: plenty of venues publish no hours, and a
  /// surface that assumes they do renders an empty row or invents one.
  final String? hours;

  /// The VENUE's currency. Prices display in it and are never converted (FDD A5).
  final String? currency;
  final String? jurisdiction;
}

class DateOption {
  const DateOption({
    required this.id,
    required this.venue,
    required this.dateType,
    required this.when,
    required this.note,
    required this.proposedByMe,
    required this.eligible,
    required this.alcoholInvolved,
    required this.alcoholSource,
    required this.gateReason,
    required this.minimumAge,
    required this.requiresCrossBorder,
    required this.iAcknowledged,
    required this.theyAcknowledged,
    required this.myVote,
    required this.theirVote,
  });

  final String id;
  final DateVenue venue;
  final DateType dateType;
  final DateTime? when;
  final String? note;
  final bool proposedByMe;

  /// The SERVER's answer. Never recomputed here.
  final bool eligible;

  /// Whether this option involves buying or drinking alcohol at the venue — the exact
  /// scope of the rule being enforced, and no wider. Being somewhere licensed is not it.
  final bool alcoholInvolved;

  /// WHICH INPUT decided that. `venue` is the case where the person's own declaration was
  /// overridden, which the surface says out loud rather than silently.
  final AlcoholSource alcoholSource;

  final GateReason gateReason;
  final int? minimumAge;

  final bool requiresCrossBorder;
  final bool iAcknowledged;
  final bool theyAcknowledged;

  /// Votes are visible to both, by design (FDD B4): this is coordination, not a private
  /// consent decision, and deliberately unlike Keep Talking.
  final bool myVote;
  final bool theirVote;

  /// What still stands between this option and confirmation, for the surface to say.
  bool get awaitingMyAcknowledgement => requiresCrossBorder && !iAcknowledged;
  bool get awaitingTheirAcknowledgement =>
      requiresCrossBorder && !theyAcknowledged;
  bool get bothVoted => myVote && theirVote;
}

class DatePlan {
  const DatePlan({
    required this.id,
    required this.state,
    required this.selectedOptionId,
    required this.options,
  });

  final String id;
  final DatePlanState state;
  final String? selectedOptionId;
  final List<DateOption> options;

  DateOption? get selected {
    for (final o in options) {
      if (o.id == selectedOptionId) return o;
    }
    return null;
  }
}

/// A venue the person can choose from. M9-A serves DEV fixtures; M9-B replaces the source
/// without changing this shape — which is why the client never sees a provider's own model.
class VenueChoice {
  const VenueChoice({
    required this.id,
    required this.name,
    required this.address,
    required this.hours,
    required this.currency,
    required this.jurisdiction,
    required this.servesAlcohol,
    required this.category,
    required this.area,
    required this.priceBand,
    required this.websiteUrl,
    required this.bookingUrl,
    required this.photoRef,
    this.source = VenueSource.devFixture,
    this.areaId,
  });

  /// GOOGLE MODE: the Twinnin area this result was found in. Proposing the venue sends it,
  /// because the AREA — not Google — decides the venue's jurisdiction (M9-B.1).
  final String? areaId;

  /// A fixture's uuid, or a provider's place ID. Opaque either way; [source] says which.
  final String id;
  final VenueSource source;
  final String name;
  final String? address;
  final String? hours;
  final String? currency;
  final String? jurisdiction;

  /// Known to serve alcohol. FOR EXPLANATION ONLY — it lets the surface say that a
  /// declaration will be overridden here. The classification is the server's.
  final bool servesAlcohol;

  final String? category;

  /// The AREA this venue is in, by name. Never a position (rule 43).
  final String? area;

  /// 1–4, the venue's own band. Displayed WITH [currency] and never converted (FDD A5);
  /// there is deliberately no amount, because an amount with no currency beside it is how
  /// an in-app conversion gets invented.
  final int? priceBand;

  final String? websiteUrl;
  final String? bookingUrl;

  /// A PROVIDER REFERENCE, never image bytes. Provider photo terms restrict copying and
  /// caching; null is the normal case today and the surface must read well without one.
  final String? photoRef;
}

/// An area somebody can choose to search in. A NAME and a jurisdiction — not a point, not
/// a radius, not a cell. The product never asks where the person is (rules 43, 54).
class SearchArea {
  const SearchArea({
    required this.id,
    required this.name,
    required this.jurisdiction,
  });

  final String id;
  final String name;
  final String jurisdiction;
}

/// What the server says venue search needs from the person.
///
/// [requiresArea] is true with a real provider: there is no "anywhere" to send, because
/// the product does not know where the person is and will not ask (rule 43).
class VenueAreas {
  const VenueAreas({
    required this.areas,
    this.requiresArea = false,
    this.categories = const [],
  });

  final List<SearchArea> areas;
  final bool requiresArea;

  /// The categories the person chooses between, as server keys. Empty for fixtures,
  /// where the date type filters instead.
  final List<String> categories;
}

/// One photographer's credit. Google requires it wherever the photo is shown, linked to
/// their profile where a link exists.
class PhotoAuthor {
  const PhotoAuthor({required this.name, required this.uri});

  final String name;
  final String? uri;
}

/// A provider photo, as Google's own short-lived image URL. Never stored.
class VenuePhoto {
  const VenuePhoto({
    required this.uri,
    required this.authors,
    required this.googleMapsUri,
  });

  final String uri;
  final List<PhotoAuthor> authors;

  /// Where the person can see the source photo on Google Maps — a policy requirement.
  final String? googleMapsUri;
}

/// What came back when the surface asked for a provider venue's display.
enum VenueDetailsStatus {
  /// Nothing asked yet, or the venue is a fixture.
  none,
  loading,
  ok,

  /// The place no longer resolves. The option keeps its gate and votes.
  stale,

  /// Worth retrying.
  timeout,
  unavailable,
}

/// A provider venue's display, fetched at render time and held only while the surface is
/// open. Nothing here is written anywhere.
class VenueDetails {
  const VenueDetails({
    required this.name,
    required this.address,
    required this.weekdayHours,
    required this.priceBand,
    required this.currency,
    required this.websiteUrl,
    required this.googleMapsUri,
    required this.photo,
  });

  final String? name;
  final String? address;

  /// Google's own localised lines, MONDAY FIRST. Null when the venue publishes none.
  final List<String>? weekdayHours;

  final int? priceBand;

  /// OURS, from policy data for the venue's jurisdiction — never the provider's.
  final String? currency;
  final String? websiteUrl;
  final String? googleMapsUri;
  final VenuePhoto? photo;

  /// The hours line for the weekday of [when], in the venue's own published words.
  String? hoursOn(DateTime? when) {
    final lines = weekdayHours;
    if (lines == null || lines.length != 7 || when == null) return null;
    return lines[when.weekday - 1];
  }
}

/// What the server says about a booking. Deliberately NOT part of [DatePlan]: a confirmed
/// plan means two people agreed and says nothing about a reservation (FDD 5.12, FDD 7).
enum BookingState { none, handoffStarted, confirmed, failed, unavailable }

BookingState bookingStateFrom(String? raw) => switch (raw) {
  'handoff_started' => BookingState.handoffStarted,
  'confirmed' => BookingState.confirmed,
  'failed' => BookingState.failed,
  'unavailable' => BookingState.unavailable,
  _ => BookingState.none,
};

class BookingStatus {
  const BookingStatus({
    required this.state,
    required this.provider,
    required this.hasProviderReference,
    required this.bookingUrl,
    required this.websiteUrl,
  });

  final BookingState state;
  final String? provider;

  /// WHETHER a provider reference exists, never what it is. A client needs to know a
  /// booking is real, not what a third party calls it.
  final bool hasProviderReference;

  final String? bookingUrl;
  final String? websiteUrl;

  /// THE ONLY CONDITION UNDER WHICH THE PRODUCT MAY SAY A TABLE IS HELD. Both halves are
  /// required: the state AND the provider's own reference for it.
  bool get isReserved =>
      state == BookingState.confirmed && hasProviderReference;
}

/// The answer to a details request: a status, and details when there are some.
class VenueDetailsResult {
  const VenueDetailsResult(this.status, [this.details]);

  final VenueDetailsStatus status;
  final VenueDetails? details;
}

abstract class DatesClient {
  /// The connection's current plan, or null. Null is a state, not an error: most
  /// connections have no date planned most of the time.
  Future<Result<DatePlan?>> current({required String conversationId});

  Future<Result<DatePlan>> open({required String conversationId});

  Future<Result<DatePlan>> view({required String planId});

  /// [involvesAlcohol] is the STRUCTURED DECLARATION, required for types the server
  /// cannot classify (`custom`) and ignored where the type or the venue already decides.
  /// It can only raise the classification, never lower one.
  ///
  /// [source] says whether [venueId] is a fixture's uuid or a provider's place ID. For a
  /// provider venue the server reads where it is and what it is FROM THE PROVIDER; nothing
  /// the client says about it is an input.
  Future<Result<DateOption>> propose({
    required String planId,
    required String venueId,
    required DateType dateType,
    required DateTime when,
    String? note,
    bool? involvesAlcohol,
    VenueSource source = VenueSource.devFixture,
    String? areaId,
  });

  /// The plan id travels with the option id DELIBERATELY. The server's vote response says
  /// what it decided, not what the whole plan now looks like, so the client re-reads — and
  /// a client that remembered "the last plan I looked at" to do that would be holding
  /// hidden state that is wrong the moment two surfaces exist.
  Future<Result<DatePlan>> vote({
    required String planId,
    required String optionId,
    bool withdraw = false,
  });

  /// Records THIS person's acknowledgement of the cross-border notice, and nobody else's.
  Future<Result<DatePlan>> acknowledge({
    required String planId,
    required String optionId,
  });

  Future<Result<void>> cancel({required String planId});

  /// Venue search. Takes an AREA and a date type or category — never a location of any
  /// kind.
  Future<Result<List<VenueChoice>>> venues({
    String? areaId,
    DateType? dateType,
    String? category,
  });

  Future<Result<VenueAreas>> areas();

  /// A provider venue's display for one OPTION, fetched now and never stored. Asked by
  /// option rather than place ID, so the server only ever fetches venues on plans the
  /// caller is part of.
  Future<Result<VenueDetailsResult>> venueDetails({
    required String optionId,
    bool includePhoto = false,
  });

  Future<Result<BookingStatus>> booking({required String planId});

  /// Records that the person left for a venue's own site. NOT a reservation.
  Future<Result<BookingStatus>> startHandoff({
    required String planId,
    required String optionId,
  });
}
