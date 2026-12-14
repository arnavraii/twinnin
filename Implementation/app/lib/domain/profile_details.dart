/// CR-079 (owner, 2026-12-09): ABOUT YOU — the structured profile details, as the SERVER stores them.
///
/// The record is the server's row (`app.profile_details`): every value is optional and every value has its own
/// "show on profile" flag. Nothing here decides who sees what — the server serves another person ONLY what its owner
/// chose to show (`app.public_profile_details`). Gender identity itself lives on the profile (`profile-upsert`), and
/// "Interested in" is the existing matching preference (`preferences-update`); neither is duplicated here.
library;

import 'discovery.dart' show DiscoveryPreferences;

/// How a field is edited.
enum DetailKind { single, multi, text, height }

/// The Profile Details sections, in order (owner's field-classification brief, 2026-12-10). Essentials first; the rest
/// is "Add more about you". Sensitive fields sit together under Optional identity.
enum DetailGroup { essentials, relationship, lifestyle, background, identity }

/// One structured field: its stored key, its options (stored codes, never labels), whether it carries a
/// self-description, and its CLASSIFICATION. The classifications are independent and never conflated:
///
/// * [requiredToProvide] — an essential: counted by "Profile essentials" and required to SEND a request (0137;
///   CR-082 added height and lifestyle), never a Discover gate. Required to provide, never required to show.
/// * [requiredPublic] — shown on the story whenever it has a value; the server enforces it (0136), so no toggle.
/// * [sensitive] — OPTIONAL and PRIVATE by default; offered for display only on DEV, pending privacy review.
/// * [recommended] — optional, but worth encouraging. Never counted and never a warning.
///
/// Every structured field MAY be shown ([canShowPublicly]); none is matching-only ([matchingOnly]) — gender identity
/// and "Interested in" are the matching-only fields, and they live outside this list.
class DetailSpec {
  const DetailSpec(
    this.key,
    this.group,
    this.kind, {
    this.options = const [],
    this.selfDescribe = false,
    this.sensitive = false,
    this.recommended = false,
    this.requiredToProvide = false,
    this.requiredPublic = false,
    this.maxLength = 60,
  });

  final String key;
  final DetailGroup group;
  final DetailKind kind;
  final List<String> options;
  final bool selfDescribe;
  final bool sensitive;
  final bool recommended;
  final bool requiredToProvide;
  final bool requiredPublic;
  final int maxLength;

  bool get canShowPublicly => true;
  bool get matchingOnly => false;
  bool get countsTowardEssentials => requiredToProvide;

  String get publicKey => '${key == 'height_cm' ? 'height' : key}_public';
  String get selfKey => '${key}_self';

  /// "Prefer not to say / show" is an answer for the person, never a fact for others: it can never be shown.
  static bool isUnshowable(String? code) =>
      code == 'prefer_not_to_say' || code == 'prefer_not_to_show';
}

const _prefer = 'prefer_not_to_say';

/// Every structured field, in the order the editor lists it within its group.
const detailSpecs = <DetailSpec>[
  DetailSpec(
    'pronouns',
    DetailGroup.essentials,
    DetailKind.single,
    recommended: true,
    selfDescribe: true,
    options: [
      'he_him',
      'she_her',
      'they_them',
      'he_they',
      'she_they',
      'self_describe',
      'prefer_not_to_show',
    ],
  ),
  DetailSpec(
    'orientation',
    DetailGroup.identity,
    DetailKind.single,
    selfDescribe: true,
    sensitive: true,
    options: [
      'straight',
      'gay',
      'lesbian',
      'bisexual',
      'pansexual',
      'asexual',
      'queer',
      'self_describe',
      _prefer,
    ],
  ),
  DetailSpec(
    'intent',
    DetailGroup.essentials,
    DetailKind.single,
    requiredToProvide: true,
    requiredPublic: true,
    options: [
      'long_term',
      'short_term',
      'open_to_either',
      'friends_first',
      'not_sure',
    ],
  ),
  DetailSpec(
    'relationship_style',
    DetailGroup.relationship,
    DetailKind.single,
    sensitive: true,
    options: [
      'monogamous',
      'non_monogamous',
      'open_relationship',
      'polyamorous',
      'exploring',
      _prefer,
    ],
  ),
  DetailSpec(
    'children',
    DetailGroup.relationship,
    DetailKind.single,
    recommended: true,
    options: ['have', 'dont_have', _prefer],
  ),
  DetailSpec(
    'family_plans',
    DetailGroup.relationship,
    DetailKind.single,
    recommended: true,
    options: ['want', 'dont_want', 'open', 'unsure', _prefer],
  ),
  // CR-082 (owner, 2026-12-10): the LIFESTYLE section is mandatory to provide (never to show); "Prefer not to say"
  // is an answer.
  DetailSpec(
    'smoking',
    DetailGroup.lifestyle,
    DetailKind.single,
    requiredToProvide: true,
    options: [
      'never',
      'occasionally',
      'socially',
      'regularly',
      'trying_to_quit',
      _prefer,
    ],
  ),
  DetailSpec(
    'drinking',
    DetailGroup.lifestyle,
    DetailKind.single,
    requiredToProvide: true,
    options: [
      'never',
      'occasionally',
      'socially',
      'regularly',
      'sober',
      _prefer,
    ],
  ),
  DetailSpec(
    'cannabis',
    DetailGroup.lifestyle,
    DetailKind.single,
    requiredToProvide: true,
    options: ['never', 'occasionally', 'socially', 'regularly', _prefer],
  ),
  // CR-082: height is an ESSENTIAL to provide; whether it is shown stays the person's own switch (private by default).
  DetailSpec(
    'height_cm',
    DetailGroup.essentials,
    DetailKind.height,
    requiredToProvide: true,
  ),
  DetailSpec(
    'occupation',
    DetailGroup.background,
    DetailKind.text,
    recommended: true,
  ),
  DetailSpec(
    'education',
    DetailGroup.background,
    DetailKind.single,
    options: [
      'high_school',
      'college',
      'university',
      'graduate',
      'trade',
      'other',
      _prefer,
    ],
  ),
  DetailSpec(
    'religion',
    DetailGroup.identity,
    DetailKind.single,
    selfDescribe: true,
    sensitive: true,
    options: [
      'agnostic',
      'atheist',
      'buddhist',
      'christian',
      'hindu',
      'jewish',
      'muslim',
      'sikh',
      'spiritual',
      'self_describe',
      _prefer,
    ],
  ),
  DetailSpec(
    'ethnicity',
    DetailGroup.identity,
    DetailKind.multi,
    selfDescribe: true,
    sensitive: true,
    options: [
      'black',
      'east_asian',
      'south_asian',
      'southeast_asian',
      'hispanic_latino',
      'middle_eastern_north_african',
      'indigenous',
      'pacific_islander',
      'white',
      'self_describe',
      _prefer,
    ],
  ),
  DetailSpec('hometown', DetailGroup.background, DetailKind.text),
  DetailSpec(
    'languages',
    DetailGroup.background,
    DetailKind.multi,
    recommended: true,
    options: [
      'en',
      'fr',
      'es',
      'hi',
      'pa',
      'zh',
      'yue',
      'ar',
      'tl',
      'pt',
      'it',
      'de',
      'ur',
      'vi',
      'ko',
      'ja',
      'ru',
      'fa',
      'ta',
      'gu',
      'bn',
      'pl',
      'uk',
      'el',
      'tr',
      'he',
      'asl',
    ],
  ),
];

DetailSpec specFor(String key) => detailSpecs.firstWhere((s) => s.key == key);

/// The gender identities the server accepts (M0 10.1, plus the existing "prefer not to say").
const genderIdentities = [
  'woman',
  'man',
  'non_binary',
  'genderqueer',
  'genderfluid',
  'agender',
  'bigender',
  'two_spirit',
  'self_describe',
  'prefer_not_to_say',
];

/// "Interested in": the matching categories (empty = everyone, the engine's own convention). "Non-binary people" is
/// the engine's `unspecified` category — everyone whose identity is neither woman nor man.
const interestedInOptions = ['women', 'men', 'unspecified'];

/// The person's own details: the server's row as a map of its stored keys (absent = not set), so a save sends back
/// exactly the shape the server validates. Immutable; [withValue] returns a changed copy.
class ProfileDetails {
  const ProfileDetails([this.values = const {}]);

  factory ProfileDetails.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return const ProfileDetails();
    final v = <String, Object?>{};
    json.forEach((k, value) {
      if (value == null) return;
      v[k] = value is List ? List<String>.from(value) : value;
    });
    return ProfileDetails(v);
  }

  final Map<String, Object?> values;

  Object? operator [](String key) => values[key];
  bool isPublic(String publicKey) => values[publicKey] == true;

  // Each reader answers only for its own shape: asking a single choice for a list (or a list for text) is "not set",
  // never a crash.
  String? text(String key) =>
      values[key] is String ? values[key] as String : null;
  List<String> list(String key) =>
      values[key] is List ? List<String>.from(values[key] as List) : const [];
  int? number(String key) => values[key] is int ? values[key] as int : null;

  bool get intentSet => values['intent'] != null;

  ProfileDetails withValues(Map<String, Object?> changes) {
    final next = Map<String, Object?>.of(values);
    changes.forEach((k, v) {
      if (v == null ||
          (v is List && v.isEmpty) ||
          (v is String && v.trim().isEmpty)) {
        next.remove(k);
      } else {
        next[k] = v;
      }
    });
    return ProfileDetails(next);
  }

  Map<String, Object?> toJson() => {
    for (final e in values.entries)
      if (e.key != 'user_id' && e.key != 'updated_at') e.key: e.value,
  };
}

/// What `profile-details` serves the person about themselves.
class OwnDetails {
  const OwnDetails({
    required this.details,
    required this.interestedIn,
    this.age,
    this.preferences,
  });

  final ProfileDetails details;

  /// The person's STORED age range, maximum distance and hide-distance (Profile Experience redesign, 2026-12-10). Null
  /// where the server holds no preferences row or did not say — Dating Preferences then shows nothing as a value.
  final DiscoveryPreferences? preferences;

  /// Empty means everyone.
  final List<String> interestedIn;

  /// The SERVER's whole years, from the declared date of birth. The date itself never leaves the server.
  final int? age;
}

/// The PROFILE ESSENTIALS (owner's field-classification brief, 2026-12-10): what every profile needs to PROVIDE. Which
/// of them are PUBLIC is a separate fact: the name, the age (whole years — the date of birth never leaves the server),
/// the approximate location (only as the approved coarse band) and "Looking for" are always shown; gender identity and
/// "Interested in" are matching-only (gender identity may be shown by the person's choice; "Interested in" never).
///
/// CR-082 (owner, 2026-12-10) adds HEIGHT and the three LIFESTYLE answers: required to provide, each shown only by the
/// person's own switch (private by default); "Prefer not to say" is an answer.
///
/// They are required to SEND a request (0137), never to stay in Discover (policy v3). Photos, questions and interests
/// have their own minimums and counters (CR-075) and are never counted again here.
enum Essential {
  displayName,
  age,
  gender,
  interestedIn,
  lookingFor,
  location,
  height,
  smoking,
  drinking,
  cannabis,
}

extension EssentialVisibility on Essential {
  /// Shown on the story whenever it exists; the person has no switch for it.
  bool get alwaysPublic => switch (this) {
    Essential.displayName ||
    Essential.age ||
    Essential.lookingFor ||
    Essential.location => true,
    Essential.gender ||
    Essential.interestedIn ||
    Essential.height ||
    Essential.smoking ||
    Essential.drinking ||
    Essential.cannabis => false,
  };

  /// Used to decide who sees whom, and private by default (gender) or always ("Interested in"). Height and lifestyle
  /// are NOT matching inputs: they are shown or not by the person's own switch.
  bool get matchingOnly =>
      this == Essential.gender || this == Essential.interestedIn;
}
