/// M11-E E-2 / CR-044: a build REFUSES rather than falls back.
///
/// Offline — in-memory fixtures that accept the test code `000000` — is reachable from
/// NO build since CR-064 (2026-11-27). Every missing, half-present, malformed, secret,
/// DEV-for-beta, review-in-beta or production configuration throws. Positive control: a
/// valid DEV configuration still starts.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/config/environment.dart';

const _devUrl = 'https://xzscnstibtjcdgsygqlt.supabase.co';
const _betaUrl = 'https://abcdefghijklmnopqrst.supabase.co';
const _key = 'sb_publishable_abc123';

AppConfig _r({
  String url = '',
  String key = '',
  String target = '',
  bool release = false,
  String review = '',
}) => AppConfig.resolve(
  url: url,
  key: key,
  target: target,
  release: release,
  reviewToken: review,
);

Matcher _refuses(String fragment) => throwsA(
  isA<StateError>().having((e) => e.message, 'message', contains(fragment)),
);

String _jwt(String role) {
  String seg(Object o) =>
      base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  return '${seg({'alg': 'HS256'})}.${seg({'role': role})}.sig';
}

void main() {
  // RULE 58: this was the positive control "a debug build with nothing configured is offline". CR-064 (product
  // owner, 2026-11-27: "no demo ... like a production app will do") closed that last door, so the same input must
  // now REFUSE. The DEV positive controls below still prove a configured build starts.
  test(
    'CR-064: a debug build with nothing configured REFUSES (there is no offline demo)',
    () {
      expect(() => _r(), _refuses('no offline demo'));
    },
  );

  group('positive controls', () {
    test('a valid DEV configuration starts', () {
      expect(_r(url: _devUrl, key: _key).environment, AppEnvironment.dev);
      expect(
        _r(url: _devUrl, key: _key, target: 'dev', release: true).environment,
        AppEnvironment.dev,
      );
    });
    test('a publishable (anon) JWT is accepted', () {
      expect(
        _r(url: _devUrl, key: _jwt('anon')).environment,
        AppEnvironment.dev,
      );
    });
  });

  group('MISSING configuration never activates offline fixtures', () {
    test('a release build with nothing configured refuses', () {
      expect(() => _r(release: true), _refuses('000000'));
    });
    test('a beta build with nothing configured refuses', () {
      expect(() => _r(target: 'beta'), _refuses('Missing TWINNIN_API_URL'));
    });
    test(
      'a dev-target build with nothing configured refuses (a target means a backend)',
      () {
        expect(() => _r(target: 'dev'), _refuses('Missing'));
      },
    );
    test('half a configuration refuses in any mode', () {
      expect(() => _r(url: _devUrl), _refuses('TWINNIN_PUBLISHABLE_KEY'));
      expect(() => _r(key: _key), _refuses('TWINNIN_API_URL'));
    });
    test('a release build must say what it is for', () {
      expect(
        () => _r(url: _devUrl, key: _key, release: true),
        _refuses('TWINNIN_BUILD_TARGET'),
      );
    });
  });

  group('DEV credentials never reach a beta build', () {
    test('a beta build pointing at the DEV project refuses', () {
      expect(
        () => _r(url: _devUrl, key: _key, target: 'beta'),
        _refuses('DEV project'),
      );
    });
    test('a beta build pointing at a local server refuses', () {
      expect(
        () => _r(url: 'https://localhost:54321', key: _key, target: 'beta'),
        _refuses('DEV project'),
      );
    });
    test('a review session in a beta build refuses', () {
      expect(
        () => _r(url: _betaUrl, key: _key, target: 'beta', review: 'tok'),
        _refuses('review session'),
      );
    });
    test(
      'even a well-formed beta build is not authorized while CR-049 is a draft',
      () {
        expect(
          () => _r(url: _betaUrl, key: _key, target: 'beta'),
          _refuses('not authorized'),
        );
      },
    );
  });

  group('MALFORMED or forbidden configuration refuses', () {
    test('an unknown target', () {
      expect(
        () => _r(url: _devUrl, key: _key, target: 'staging'),
        _refuses('Malformed TWINNIN_BUILD_TARGET'),
      );
    });
    test('a production target, configured or not (rule 3)', () {
      expect(() => _r(target: 'production'), _refuses('not authorized'));
      expect(
        () => _r(url: _betaUrl, key: _key, target: 'production'),
        _refuses('not authorized'),
      );
    });
    test('a URL without https or a host', () {
      expect(
        () => _r(url: 'http://xzscnstibtjcdgsygqlt.supabase.co', key: _key),
        _refuses('Malformed TWINNIN_API_URL'),
      );
      expect(
        () => _r(url: 'not a url', key: _key),
        _refuses('Malformed TWINNIN_API_URL'),
      );
      expect(
        () => _r(
          url: 'http://localhost:54321',
          key: _key,
          target: 'dev',
          release: true,
        ),
        _refuses('Malformed TWINNIN_API_URL'),
      );
    });
    test('a secret key by prefix', () {
      expect(
        () => _r(url: _devUrl, key: 'sb_secret_abc'),
        _refuses('secret or service-role'),
      );
    });
    test('a service-role JWT, whose role is only visible once decoded', () {
      expect(
        () => _r(url: _devUrl, key: _jwt('service_role')),
        _refuses('secret or service-role'),
      );
    });
    test('a production-looking host (existing rule-3 guard still holds)', () {
      expect(
        () => _r(url: 'https://twinnin-prod.supabase.co', key: _key),
        _refuses('Production provisioning'),
      );
    });
  });
}
