/// entitlements_test.dart — M10-A. The client READS entitlements and decides nothing.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/api_transport.dart';
import 'package:twinnin/domain/entitlements.dart';
import 'package:twinnin/domain/result.dart';

void main() {
  test('reads opaque keys and end dates, and sends nothing', () async {
    final wire = _Wire({
      'entitlements': [
        {'key': 'k1', 'ends_at': null},
        {'key': 'k2', 'ends_at': '2026-12-01T00:00:00Z'},
      ],
    });
    final r = await HttpEntitlementsClient(wire).mine();
    final list = (r as Ok<List<Entitlement>>).value;
    expect(list.map((e) => e.key), ['k1', 'k2']);
    expect(list.first.endsAt, isNull);
    expect(wire.bodies, [
      <String, dynamic>{},
    ], reason: 'a client never tells the server what it holds');
  });

  test(
    'today the server returns nothing, and that is a valid answer',
    () async {
      final r = await HttpEntitlementsClient(
        _Wire({'entitlements': []}),
      ).mine();
      expect((r as Ok<List<Entitlement>>).value, isEmpty);
    },
  );

  test(
    'the client has no "may I?" — no gating method and no price, SKU or store vocabulary',
    () {
      final src = File('lib/domain/entitlements.dart')
          .readAsStringSync()
          .split('\n')
          .where(
            (l) =>
                !l.trimLeft().startsWith('///') &&
                !l.trimLeft().startsWith('//'),
          )
          .join('\n');
      expect(
        RegExp(r'\b(allowed|canUse|isEntitled|hasAccess|gate)\b').hasMatch(src),
        isFalse,
      );
      expect(
        RegExp(
          r'(price|currency|sku|product|purchase|storeKit|billing)',
          caseSensitive: false,
        ).hasMatch(src),
        isFalse,
      );
    },
  );

  test('no client file imports a store-billing plugin', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(
      RegExp(
        r'(in_app_purchase|purchases_flutter|revenuecat|storekit)',
        caseSensitive: false,
      ).hasMatch(pubspec),
      isFalse,
      reason: 'storefront integration is a separate gate',
    );
  });
}

class _Wire implements ApiTransport {
  _Wire(this.reply);
  final Map<String, dynamic> reply;
  final bodies = <Map<String, dynamic>>[];

  @override
  Future<Result<Map<String, dynamic>>> callFunction(
    String name, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) async {
    bodies.add(body ?? const {});
    return Result.ok(reply);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
