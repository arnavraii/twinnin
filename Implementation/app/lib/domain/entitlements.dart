/// entitlements.dart — M10-A. What the SERVER says the person holds. Nothing more.
///
/// **The client never decides entitlement** (rule 6, TDD B1): there is no method here that
/// answers "may I?", and no write path. Whether a capability is allowed is decided where the
/// capability is served. This model exists so a later surface can SHOW the server's answer.
///
/// **No SKU, package or price** lives on the client either (M10-A): an entitlement is an opaque
/// key and an optional end date.
library;

import 'api_transport.dart';
import 'result.dart';

class Entitlement {
  const Entitlement({required this.key, required this.endsAt});

  final String key;

  /// Null when it has no end.
  final DateTime? endsAt;
}

abstract class EntitlementsClient {
  Future<Result<List<Entitlement>>> mine();
}

class HttpEntitlementsClient implements EntitlementsClient {
  HttpEntitlementsClient(this._api);

  final ApiTransport _api;

  @override
  Future<Result<List<Entitlement>>> mine() async {
    final r = await _api.callFunction('entitlements-view', body: const {});
    return switch (r) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok([
        for (final e in (value['entitlements'] as List? ?? const []))
          Entitlement(
            key: (e as Map<String, dynamic>)['key'] as String,
            endsAt: e['ends_at'] == null
                ? null
                : DateTime.parse(e['ends_at'] as String).toLocal(),
          ),
      ]),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }
}
