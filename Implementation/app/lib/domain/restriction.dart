/// restriction.dart — M11-A (CR-047). The person's OWN account restriction, as the server
/// states it (M1 SF-09), and their appeal.
///
/// **The server decides everything** (rule 6): whether there is a restriction, its kind and
/// category, when it ends, and what it refuses — every refusal is made server-side whatever this
/// client shows. This model only carries the notice.
///
/// **Never carried, because never sent:** the internal rationale, the operator, the report, the
/// reporter, or how many reports there were.
library;

import 'package:flutter/foundation.dart' show Listenable;

import 'api_transport.dart';
import 'result.dart';

enum RestrictionKind {
  temporary,
  suspension,
  permanent;

  static RestrictionKind fromKey(String? k) => switch (k) {
    'temporary_restriction' => temporary,
    'suspension' => suspension,
    _ => permanent,
  };
}

enum AppealState {
  none,
  open,
  decided;

  static AppealState fromKey(String? k) => switch (k) {
    'open' => open,
    'decided' => decided,
    _ => none,
  };
}

class Restriction {
  const Restriction({
    required this.kind,
    required this.category,
    required this.until,
    required this.appeal,
  });

  final RestrictionKind kind;

  /// The server's category key; the label is localised.
  final String category;

  /// Null only for a permanent restriction.
  final DateTime? until;
  final AppealState appeal;
}

abstract class RestrictionClient {
  /// The person's active restriction, or null when there is none.
  Future<Result<Restriction?>> status();
  Future<Result<void>> appeal(String body);

  /// Fires when any call is refused as `account_restricted` (M11-A follow-up).
  Listenable get refusals;
}

class HttpRestrictionClient implements RestrictionClient {
  HttpRestrictionClient(this._api);

  final ApiTransport _api;

  @override
  Listenable get refusals => _api.restrictedRefusals;

  @override
  Future<Result<Restriction?>> status() async => switch (await _api
      .callFunction('restriction-status', body: const {'action': 'status'})) {
    Ok<Map<String, dynamic>>(:final value) => Result.ok(
      switch (value['restriction']) {
        final Map<String, dynamic> r => Restriction(
          kind: RestrictionKind.fromKey(r['kind'] as String?),
          category: r['category'] as String? ?? 'other_policy',
          until: r['expires_at'] == null
              ? null
              : DateTime.parse(r['expires_at'] as String).toLocal(),
          appeal: AppealState.fromKey(r['appeal'] as String?),
        ),
        _ => null,
      },
    ),
    Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
  };

  @override
  Future<Result<void>> appeal(String body) async => switch (await _api
      .callFunction(
        'restriction-status',
        body: {'action': 'appeal', 'body': body},
      )) {
    Ok<Map<String, dynamic>>() => const Result.ok(null),
    Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
  };
}
