/// flags.dart — M10-C. The experiment variants the SERVER assigned to this person.
///
/// **Assignment is server-side and stored nowhere** (0078): the client is told its own variant
/// per running flag and never computes one, never sees the weights, and never tells the server
/// which variant it "has". A flag the server did not send — not running, unknown, a failed read
/// — resolves to the CONTROL the caller names, so an outage looks like the unchanged product.
///
/// **A flag never decides a protected outcome**: eligibility, safety, consent and entitlement
/// are server policy (tests/ci/flags_never_decide.sh). A variant may change how something
/// looks or reads; it never changes whether someone may do it.
///
/// Today no flag exists, so every lookup returns the control (M10 scope: no experiment is
/// invented).
library;

import 'api_transport.dart';
import 'result.dart';

class FlagSet {
  const FlagSet(this._variants);

  static const FlagSet none = FlagSet({});

  final Map<String, String> _variants;

  /// The assigned variant for [key], or [control] when the server assigned none.
  String variant(String key, {required String control}) =>
      _variants[key] ?? control;
}

abstract class FlagsClient {
  Future<Result<FlagSet>> mine();
}

class HttpFlagsClient implements FlagsClient {
  HttpFlagsClient(this._api);

  final ApiTransport _api;

  @override
  Future<Result<FlagSet>> mine() async {
    final r = await _api.callFunction('flags-view', body: const {});
    return switch (r) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        FlagSet({
          for (final f in (value['flags'] as List? ?? const []))
            (f as Map<String, dynamic>)['key'] as String:
                f['variant'] as String,
        }),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }
}
