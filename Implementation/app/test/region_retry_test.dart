/// CR-053 (approved 2026-11-19): a `503 region_not_pinned` is retried ONLY on an
/// endpoint that is safe to send twice, a bounded number of times, and the
/// refusal itself still fails closed — the client never learns to treat an
/// out-of-region execution as success.
///
/// Every "must not retry" case has a paired positive control (rule 74): the
/// same fake, the same refusal, on an allowed endpoint, DOES retry — so a
/// transport that never retried anything could not pass this file.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:twinnin/config/environment.dart';
import 'package:twinnin/domain/api_transport.dart';
import 'package:twinnin/domain/result.dart';

class _Fake extends http.BaseClient {
  _Fake(this.responses);

  /// Served in order; the last one repeats.
  final List<http.Response> responses;
  final List<String> paths = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    paths.add(request.url.path);
    final r = responses[(paths.length - 1).clamp(0, responses.length - 1)];
    return http.StreamedResponse(Stream.value(r.bodyBytes), r.statusCode);
  }
}

http.Response _region() =>
    http.Response(jsonEncode({'error': 'region_not_pinned'}), 503);
http.Response _ok() => http.Response(jsonEncode({'ok': true}), 200);

({ApiTransport api, _Fake fake, List<Duration> pauses}) _build(
  List<http.Response> responses,
) {
  final fake = _Fake(responses);
  final pauses = <Duration>[];
  final api = ApiTransport(
    config: AppConfig(
      environment: AppEnvironment.dev,
      apiBaseUrl: 'https://example.invalid',
      publishableKey: 'test-key',
    ),
    httpClient: fake,
    pause: (d) async => pauses.add(d),
  );
  api.adopt(const AuthSession(accessToken: 'access', userId: 'user-1'));
  return (api: api, fake: fake, pauses: pauses);
}

DomainFailure? _failure(Result<Map<String, dynamic>> r) => switch (r) {
  Failure(:final failure) => failure,
  Ok() => null,
};

String? _code(Result<Map<String, dynamic>> r) => _failure(r)?.code;

void main() {
  test(
    'an allowed endpoint is retried after a region refusal, and succeeds',
    () async {
      final t = _build([_region(), _ok()]);
      final r = await t.api.callFunction('games-answer', body: {'x': 1});
      expect(r.isOk, isTrue);
      expect(t.fake.paths, hasLength(2));
      expect(t.pauses, hasLength(1));
    },
  );

  test('the retry is bounded and the refusal still fails closed', () async {
    final t = _build([_region()]);
    final r = await t.api.callFunction('games-round', body: {'x': 1});
    expect(r.isOk, isFalse);
    expect(_code(r), 'region_not_pinned');
    expect(_failure(r)!.kind, FailureKind.unavailable);
    expect(t.fake.paths, hasLength(1 + regionRetryLimit));
  });

  test(
    'a non-repeatable endpoint is NEVER retried (paired with the control above)',
    () async {
      for (final name in [
        'calls-start',
        'calls-accept',
        'dates-vote',
        'discovery-decide',
        'games-invite',
        'games-keep-talking',
        'safety-report',
        'safety-block',
        'profile-upsert',
        'dates-venues',
      ]) {
        final t = _build([_region(), _ok()]);
        final r = await t.api.callFunction(name, body: {'x': 1});
        expect(r.isOk, isFalse, reason: name);
        expect(_code(r), 'region_not_pinned', reason: name);
        expect(t.fake.paths, hasLength(1), reason: name);
        expect(t.pauses, isEmpty, reason: name);
      }
    },
  );

  test(
    'only the exact refusal is retried — another 503 is answered as it came',
    () async {
      final t = _build([
        http.Response(jsonEncode({'error': 'unavailable'}), 503),
        _ok(),
      ]);
      final r = await t.api.callFunction('games-answer', body: {'x': 1});
      expect(r.isOk, isFalse);
      expect(t.fake.paths, hasLength(1));
    },
  );

  test(
    'the allowed list is pinned: growing it is a reviewed claim about the server',
    () {
      expect(regionRetrySafeEndpoints, {
        'age-eligibility-status',
        'calls-incoming',
        'calls-status',
        'chat-header',
        'chat-messages',
        'chemistry-summary',
        'connections-list',
        'dates-view',
        'discovery-feed',
        'entitlements-view',
        'flags-view',
        'games-reveal',
        'games-state',
        'interests-list',
        'matches-list',
        'media-list',
        'profile-readiness',
        'restriction-status',
        'safety-resources',
        'games-round',
        'games-answer',
        'games-ready',
        'chat-send',
      });
      expect(regionRetryLimit, 2);
    },
  );
}
