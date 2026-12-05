/// safety_resources.dart — M9-D. M0 C10: crisis lines, support and emergency routing, by
/// jurisdiction.
///
/// **POLICY DATA, NOT UI.** Every name and number here arrives from the server
/// (`policy.safety_resources`, 0073) for the jurisdiction the SERVER resolved — the person's
/// own, and for a confirmed date the venue's. The client compiles in no resource, no number
/// and no jurisdiction rule (rule 7).
///
/// **OFFLINE IS A REQUIREMENT, NOT A NICETY** (M1 SF-06/07): the last list served is kept on
/// the device by a [ResourceStore], so emergency numbers still show without a connection.
library;

import 'api_transport.dart';
import 'external_link.dart';
import 'result.dart';

enum ResourceType {
  emergency,
  crisis,
  sexualViolence,
  support,
  policeNonEmergency,
}

ResourceType? resourceTypeFrom(String? raw) => switch (raw) {
  'emergency' => ResourceType.emergency,
  'crisis' => ResourceType.crisis,
  'sexual_violence' => ResourceType.sexualViolence,
  'support' => ResourceType.support,
  'police_non_emergency' => ResourceType.policeNonEmergency,
  _ => null,
};

/// Digits only: a resource number can only ever be dialled or texted, never become a URL.
final _digits = RegExp(r'^[0-9]{3,15}$');

class SafetyResource {
  const SafetyResource({
    required this.key,
    required this.version,
    required this.type,
    required this.nameEn,
    required this.nameFr,
    required this.phone,
    required this.sms,
    required this.url,
  });

  /// Null for anything that does not parse as a resource: an unknown type, or a number that
  /// is not digits. A row the client cannot safely act on is not shown.
  static SafetyResource? fromJson(Map<String, dynamic> j) {
    final type = resourceTypeFrom(j['type'] as String?);
    if (type == null) return null;
    String? digits(Object? v) => v is String && _digits.hasMatch(v) ? v : null;
    final r = SafetyResource(
      key: j['key'] as String,
      version: (j['version'] as num).toInt(),
      type: type,
      nameEn: j['name_en'] as String,
      nameFr: j['name_fr'] as String?,
      phone: digits(j['phone']),
      sms: digits(j['sms']),
      url: ExternalLink.parse(j['url'] as String?),
    );
    return r.phone == null && r.sms == null && r.url == null ? null : r;
  }

  final String key;
  final int version;
  final ResourceType type;
  final String nameEn;

  /// The organisation's own French name, or null — never translated by us (rule 9).
  final String? nameFr;
  final String? phone;
  final String? sms;
  final ExternalLink? url;

  /// The official name for a language; the English official name where no French one
  /// exists, rather than a translation of our own.
  String name(String languageCode) =>
      languageCode == 'fr' && nameFr != null ? nameFr! : nameEn;

  Map<String, dynamic> toJson() => {
    'key': key,
    'version': version,
    'type': switch (type) {
      ResourceType.emergency => 'emergency',
      ResourceType.crisis => 'crisis',
      ResourceType.sexualViolence => 'sexual_violence',
      ResourceType.support => 'support',
      ResourceType.policeNonEmergency => 'police_non_emergency',
    },
    'name_en': nameEn,
    'name_fr': nameFr,
    'phone': phone,
    'sms': sms,
    'url': url?.uri.toString(),
  };
}

/// One jurisdiction's list, named in both languages by policy.
class ResourceGroup {
  const ResourceGroup({
    required this.jurisdiction,
    required this.nameEn,
    required this.nameFr,
    required this.resources,
  });

  static ResourceGroup? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    return ResourceGroup(
      jurisdiction: raw['jurisdiction'] as String,
      nameEn: raw['name_en'] as String,
      nameFr: raw['name_fr'] as String,
      resources: [
        for (final r in (raw['resources'] as List? ?? const []))
          ?SafetyResource.fromJson(r as Map<String, dynamic>),
      ],
    );
  }

  final String jurisdiction;
  final String nameEn;
  final String nameFr;
  final List<SafetyResource> resources;

  String name(String languageCode) => languageCode == 'fr' ? nameFr : nameEn;

  Map<String, dynamic> toJson() => {
    'jurisdiction': jurisdiction,
    'name_en': nameEn,
    'name_fr': nameFr,
    'resources': [for (final r in resources) r.toJson()],
  };
}

class SafetyResources {
  const SafetyResources({required this.home, required this.date});

  static SafetyResources fromJson(Map<String, dynamic> j) => SafetyResources(
    home: ResourceGroup.fromJson(j['home']),
    date: ResourceGroup.fromJson(j['date']),
  );

  /// Where the person lives.
  final ResourceGroup? home;

  /// Where a confirmed date is, when that is somewhere else (M0 9.4).
  final ResourceGroup? date;

  bool get isEmpty =>
      (home?.resources.isEmpty ?? true) && (date?.resources.isEmpty ?? true);

  Map<String, dynamic> toJson() => {
    'home': home?.toJson(),
    'date': date?.toJson(),
  };
}

abstract class SafetyResourcesClient {
  Future<Result<SafetyResources>> load({String? planId});
}

class HttpSafetyResourcesClient implements SafetyResourcesClient {
  HttpSafetyResourcesClient(this._api);

  final ApiTransport _api;

  @override
  Future<Result<SafetyResources>> load({String? planId}) async {
    final r = await _api.callFunction(
      'safety-resources',
      body: {'plan_id': ?planId},
    );
    return switch (r) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        SafetyResources.fromJson(value),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }
}

/// The last list served, kept on the device.
class SavedResources {
  const SavedResources(this.resources, this.savedAt);
  final SafetyResources resources;
  final DateTime savedAt;
}

abstract class ResourceStore {
  Future<SavedResources?> read(String scope);
  Future<void> write(String scope, SafetyResources resources, DateTime at);
}

/// Dials, texts or opens — and refuses anything that is not digits or a checked https link.
abstract class ResourceLauncher {
  Future<bool> dial(String digits);
  Future<bool> text(String digits);
  Future<bool> open(ExternalLink link);
}
