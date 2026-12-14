/// Discovery and matching, client side.
///
/// **There is no latitude, longitude, cell index or distance in metres in this
/// file, and there must never be one** (rule 43). [Candidate] carries a
/// `distanceBand` — an i18n key such as `distance.under_5km` — because that is
/// all the server sends and all the UI may render. A `double distanceKm` here
/// would re-introduce precision the backend was built to never hold.
///
/// Nor is there a `jurisdictionCode`. The pair ceiling is the only thing derived
/// from a counterparty's jurisdiction that the client needs, and the code itself
/// would narrow someone's location far below the band we are careful to serve.
library;

import 'result.dart';

enum DiscoveryDecision {
  pass('pass'),
  like('like'),
  inviteToPlay('invite_to_play');

  const DiscoveryDecision(this.wire);
  final String wire;
}

/// The intensity ladder. The pair ceiling is the **stricter of the two** users'
/// jurisdictions and comfort settings (rule 11); the client never computes it.
enum IntensityLevel {
  icebreaker('icebreaker'),
  romantic('romantic'),
  flirty('flirty'),
  chemistry('chemistry'),

  /// Modelled, no content authored (M0 S4).
  spicy('spicy');

  const IntensityLevel(this.wire);
  final String wire;

  static IntensityLevel parse(String? raw) => values.firstWhere(
    (v) => v.wire == raw,
    // Fails closed to the floor: every new pairing starts at Icebreaker
    // (rule 15), so an unrecognised ceiling must not read as a permissive one.
    orElse: () => icebreaker,
  );
}

/// One of a candidate's interests, as the server labels it for THIS viewer (owner, 2026-12-04; M3 §2.9).
class CandidateInterest {
  const CandidateInterest({
    required this.code,
    required this.label,
    this.labelLocale = 'en',
    this.shared = false,
  });

  final String code;
  final String label;

  /// Which language [label] is actually in (an English label is never passed off as French — rule 9).
  final String labelLocale;

  /// The viewer chose this interest too. A fact about two selections — never turned into a score (rule 31).
  final bool shared;
}

/// One of a candidate's profile prompt answers (owner, 2026-12-04; 0126): the question as worded for THIS viewer and
/// the person's own words.
class CandidatePrompt {
  const CandidatePrompt({
    required this.question,
    required this.answer,
    this.questionLocale = 'en',
  });

  final String question;
  final String answer;

  /// Which language [question] is actually in (rule 9). The answer is the person's own words, never translated.
  final String questionLocale;
}

class Candidate {
  const Candidate({
    required this.id,
    required this.displayName,
    required this.age,
    required this.effectiveCeiling,
    this.bio,
    this.distanceBand,
    this.beyondPreference = false,
    this.interests = const [],
    this.prompts = const [],
    this.secretSpark = false,
    this.details = const {},
  });

  /// CR-079: ONLY the About You values this person chose to show, as the server serves them (stored codes, their own
  /// free text). Never a hidden value, a birth date or "Interested in" — the server never sends them.
  final Map<String, Object?> details;

  /// THAT they keep an approved Secret Spark — only that (0127). Drives a locked teaser; nothing about the image.
  final bool secretSpark;

  /// Their profile prompt answers, in their order (0-3).
  final List<CandidatePrompt> prompts;

  /// Their interests, shared ones first, as served (owner, 2026-12-04).
  final List<CandidateInterest> interests;

  final String id;
  final String displayName;

  /// Whole years, computed **server-side**. The birth date never reaches the
  /// client: it is a stronger identifier than the number anyone needs.
  final int age;

  final String? bio;

  /// An i18n key, or null. Null covers both "we do not know" and "they chose to
  /// hide it" (D-M5-10) — and the client is deliberately not told which, because
  /// distinguishing them would turn a privacy control into a visible signal.
  final String? distanceBand;

  /// **This person is further away than the distance you asked for** (CR-040).
  ///
  /// Separate from [distanceBand] on purpose: a candidate who hides their band
  /// has no band, and would otherwise be rendered as though they were next
  /// door. The server decides this; the client never infers it from the band.
  final bool beyondPreference;

  /// The PAIR ceiling, stricter of the two (rule 11). Never the viewer's own.
  final IntensityLevel effectiveCeiling;

  factory Candidate.fromJson(Map<String, dynamic> json) => Candidate(
    id: json['id'] as String,
    displayName: json['display_name'] as String? ?? '',
    age: json['age'] as int? ?? 0,
    bio: json['bio'] as String?,
    distanceBand: json['distance_band'] as String?,
    beyondPreference: json['beyond_preference'] as bool? ?? false,
    effectiveCeiling: IntensityLevel.parse(
      json['effective_ceiling'] as String?,
    ),
    interests: [
      for (final i in (json['interests'] as List<dynamic>? ?? const []))
        if (i is Map<String, dynamic> &&
            i['code'] is String &&
            i['label'] is String)
          CandidateInterest(
            code: i['code'] as String,
            label: i['label'] as String,
            labelLocale: i['label_locale'] as String? ?? 'en',
            shared: i['shared'] == true,
          ),
    ],
    secretSpark: json['secret_spark'] == true,
    details: json['details'] is Map<String, dynamic>
        ? Map<String, Object?>.from(json['details'] as Map<String, dynamic>)
        : const {},
    prompts: [
      for (final p in (json['prompts'] as List<dynamic>? ?? const []))
        if (p is Map<String, dynamic> &&
            p['question'] is String &&
            p['answer'] is String)
          CandidatePrompt(
            question: p['question'] as String,
            answer: p['answer'] as String,
            questionLocale: p['question_locale'] as String? ?? 'en',
          ),
    ],
  );
}

/// The outcome of a decision.
///
/// Deliberately constant in shape: a decline, an ineligible subject, a subject
/// in a closed jurisdiction and a subject that does not exist all arrive here as
/// `matched: false` with no match id (TDD E2). There is no field that could
/// distinguish them, which is what keeps the client from accidentally surfacing
/// the difference.
class DecisionOutcome {
  const DecisionOutcome({
    required this.matched,
    this.matchId,
    this.effectiveCeiling,
  });

  final bool matched;
  final String? matchId;
  final IntensityLevel? effectiveCeiling;

  factory DecisionOutcome.fromJson(Map<String, dynamic> json) =>
      DecisionOutcome(
        matched: json['matched'] == true,
        matchId: json['match_id'] as String?,
        effectiveCeiling: json['effective_ceiling'] == null
            ? null
            : IntensityLevel.parse(json['effective_ceiling'] as String),
      );
}

/// A matched pair.
///
/// **A match is not a connection** (CN-03, FDD B3). [connected] is reported
/// separately and is false throughout M6: a match grants play, not chat, calls
/// or date plans. The connections list renders the difference rather than
/// hiding it — the visual difference states the capability difference.
class MatchSummary {
  const MatchSummary({
    required this.id,
    required this.counterpartyId,
    required this.displayName,
    required this.matchedAt,
    required this.effectiveCeiling,
    required this.connected,
    this.distanceBand,
  });

  final String id;
  final String counterpartyId;
  final String displayName;
  final DateTime matchedAt;
  final String? distanceBand;
  final IntensityLevel effectiveCeiling;
  final bool connected;

  factory MatchSummary.fromJson(Map<String, dynamic> json) => MatchSummary(
    id: json['id'] as String,
    counterpartyId: json['counterparty_id'] as String? ?? '',
    displayName: json['display_name'] as String? ?? '',
    matchedAt:
        DateTime.tryParse(json['matched_at'] as String? ?? '') ??
        DateTime.now(),
    distanceBand: json['distance_band'] as String?,
    effectiveCeiling: IntensityLevel.parse(
      json['effective_ceiling'] as String?,
    ),
    connected: json['connected'] == true,
  );
}

/// Discovery preferences, including the D-M5-10 control.
class DiscoveryPreferences {
  const DiscoveryPreferences({
    this.ageMin = 18,
    this.ageMax = 99,
    this.maxDistanceKm = 25,
    this.hideDistance = false,
  });

  /// Never below 18. The server refuses rather than clamping, and so does the
  /// control that sets it.
  final int ageMin;
  final int ageMax;
  final int maxDistanceKm;

  /// D-M5-10. Suppresses the band shown to **others**. It does not remove the
  /// user from distance-filtered results, and the copy beside the control says
  /// so — a privacy control whose cost is unclear is one people avoid.
  final bool hideDistance;

  DiscoveryPreferences copyWith({
    int? ageMin,
    int? ageMax,
    int? maxDistanceKm,
    bool? hideDistance,
  }) => DiscoveryPreferences(
    ageMin: ageMin ?? this.ageMin,
    ageMax: ageMax ?? this.ageMax,
    maxDistanceKm: maxDistanceKm ?? this.maxDistanceKm,
    hideDistance: hideDistance ?? this.hideDistance,
  );
}

/// The discovery half of the domain boundary.
abstract interface class DiscoveryClient {
  Future<Result<List<Candidate>>> feed({int limit});

  Future<Result<DecisionOutcome>> decide({
    required String subjectId,
    required DiscoveryDecision decision,
  });

  Future<Result<List<MatchSummary>>> matches();

  Future<Result<DiscoveryPreferences>> updatePreferences(
    DiscoveryPreferences preferences,
  );
}
