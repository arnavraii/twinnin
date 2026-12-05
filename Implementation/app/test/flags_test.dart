/// flags_test.dart — M10-C. The client READS its server-assigned variants and decides nothing.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/api_transport.dart';
import 'package:twinnin/domain/flags.dart';
import 'package:twinnin/domain/result.dart';

void main() {
  test('reads its own variants and sends nothing', () async {
    final wire = _Wire(
      Result.ok({
        'flags': [
          {'key': 'discover.feed_copy', 'variant': 'warm', 'version': 2},
        ],
      }),
    );
    final r = await HttpFlagsClient(wire).mine();
    final flags = (r as Ok<FlagSet>).value;
    expect(flags.variant('discover.feed_copy', control: 'control'), 'warm');
    expect(wire.bodies, [
      <String, dynamic>{},
    ], reason: 'a client never tells the server which variant it has');
  });

  test('a flag the server did not send resolves to the CONTROL', () async {
    final r = await HttpFlagsClient(_Wire(Result.ok({'flags': []}))).mine();
    expect(
      (r as Ok<FlagSet>).value.variant('play.anything', control: 'control'),
      'control',
    );
    expect(FlagSet.none.variant('x.y', control: 'base'), 'base');
  });

  test(
    'a failed read is a failure the caller turns into the control — never a guess',
    () async {
      final r = await HttpFlagsClient(
        _Wire(
          Result.failure(
            const DomainFailure(kind: FailureKind.offline, code: 'offline'),
          ),
        ),
      ).mine();
      expect(r, isA<Failure<FlagSet>>());
    },
  );

  test(
    'the client never computes an assignment — no hash, bucket, weight or salt',
    () {
      final src = File('lib/domain/flags.dart')
          .readAsStringSync()
          .split('\n')
          .where(
            (l) =>
                !l.trimLeft().startsWith('///') &&
                !l.trimLeft().startsWith('//'),
          )
          .join('\n');
      expect(
        RegExp(
          r'(hash|bucket|weight|salt|percent|random|sha)',
          caseSensitive: false,
        ).hasMatch(src),
        isFalse,
      );
    },
  );

  test(
    'no protected surface reads a flag (eligibility, safety, consent, entitlement)',
    () {
      final offenders = <String>[];
      var scanned = 0;
      for (final f in Directory(
        'lib',
      ).listSync(recursive: true).whereType<File>()) {
        final p = f.path.replaceAll('\\', '/');
        if (!p.endsWith('.dart')) continue;
        if (!RegExp(
          r'(safety|eligib|consent|entitlement|onboarding|report|block|checkin|age_)',
        ).hasMatch(p)) {
          continue;
        }
        scanned++;
        if (RegExp(
          r'\b(FlagSet|FlagsClient|flags-view)\b',
        ).hasMatch(f.readAsStringSync())) {
          offenders.add(p);
        }
      }
      expect(
        scanned,
        greaterThan(5),
        reason: 'positive control: the scan found the protected files',
      );
      expect(offenders, isEmpty);
    },
  );

  // Firebase packages are not named here: tests/ci/firebase_allowlist.sh owns that list and
  // fails on any file that names a prohibited one — including this test, on its first draft.
  test(
    'no analytics or experiment vendor SDK is a dependency (C17 before dependency)',
    () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(
        RegExp(
          r'(amplitude|mixpanel|segment|posthog|'
          r'launchdarkly|statsig|optimizely|growthbook|split_io|appsflyer|adjust)',
          caseSensitive: false,
        ).hasMatch(pubspec),
        isFalse,
      );
    },
  );
}

class _Wire implements ApiTransport {
  _Wire(this.reply);
  final Result<Map<String, dynamic>> reply;
  final bodies = <Map<String, dynamic>>[];

  @override
  Future<Result<Map<String, dynamic>>> callFunction(
    String name, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) async {
    bodies.add(body ?? const {});
    return reply;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
