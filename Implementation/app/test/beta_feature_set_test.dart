/// M11-G decision 4 — the initial beta's feature set, on the client.
///
///   R-1  Calls OFF is the SERVER's word (`connections-list` → `calls_available`). The call action is absent when it
///        is false, and an older server that does not say reads as OFF (fail closed).
///   R-2  Every sample (non-provider) venue says so, in en-CA and fr-CA, wherever it is shown — and a real provider
///        listing never carries the label (positive control).
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:twinnin/config/environment.dart';
import 'package:twinnin/design/components/screen.dart';
import 'package:twinnin/design/surface.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/domain/api_transport.dart';
import 'package:twinnin/domain/connections.dart';
import 'package:twinnin/domain/dates.dart';
import 'package:twinnin/domain/http_client.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/connections/connections_tab.dart';
import 'package:twinnin/features/dates/venue_display.dart';
import 'package:twinnin/l10n/app_localizations.dart';

const _config = AppConfig(
  environment: AppEnvironment.dev,
  apiBaseUrl: 'https://project.supabase.co',
  publishableKey: 'anon-key',
);

Future<List<ConnectionSummary>> _list(Map<String, dynamic> response) async {
  final api = ApiTransport(
    config: _config,
    httpClient: MockClient(
      (_) async => http.Response(jsonEncode(response), 200),
    ),
  );
  api.adopt(const AuthSession(accessToken: 'access', userId: 'user-1'));
  final client = HttpConnectionsClient(api);
  final r = await client.connections();
  return (r as Ok<List<ConnectionSummary>>).value;
}

const _row = {
  'id': 'c1',
  'counterparty_id': 'u2',
  'display_name': 'Sam',
  'conversation_id': 'conv-1',
  'connected_at': '2026-11-20T12:00:00Z',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('R-1 calls OFF, on the server\'s word', () {
    test('calls_available=false: the call action is ABSENT', () async {
      final c = (await _list({
        'calls_available': false,
        'connections': [_row],
      })).single;
      expect(c.callsAvailable, isFalse);
      expect(callActionOffered(callsWired: true, connection: c), isFalse);
    });

    test('POSITIVE CONTROL: calls_available=true offers it', () async {
      final c = (await _list({
        'calls_available': true,
        'connections': [_row],
      })).single;
      expect(callActionOffered(callsWired: true, connection: c), isTrue);
    });

    test('a server that does not say reads as OFF (fail closed)', () async {
      final c = (await _list({
        'connections': [_row],
      })).single;
      expect(c.callsAvailable, isFalse);
      expect(callActionOffered(callsWired: true, connection: c), isFalse);
    });

    test(
      'still absent without a conversation, or where calling is not wired (unchanged rules)',
      () async {
        final c = (await _list({
          'calls_available': true,
          'connections': [_row],
        })).single;
        expect(callActionOffered(callsWired: false, connection: c), isFalse);
        final noConv = (await _list({
          'calls_available': true,
          'connections': [
            {..._row, 'conversation_id': null},
          ],
        })).single;
        expect(
          callActionOffered(callsWired: true, connection: noConv),
          isFalse,
        );
      },
    );
  });

  group('R-2 sample venues are labelled', () {
    DateOption option(VenueSource source) => DateOption(
      id: 'o1',
      venue: DateVenue(
        name: 'Dark Horse Espresso',
        address: '215 Spadina Ave',
        hours: null,
        currency: 'CAD',
        jurisdiction: 'CA-ON',
        source: source,
      ),
      dateType: DateType.coffee,
      when: DateTime(2026, 12, 1, 18),
      note: null,
      proposedByMe: true,
      eligible: true,
      alcoholInvolved: false,
      alcoholSource: AlcoholSource.none,
      gateReason: GateReason.ok,
      minimumAge: null,
      requiresCrossBorder: false,
      iAcknowledged: false,
      theyAcknowledged: false,
      myVote: false,
      theirVote: false,
    );

    test(
      'a fixture venue is a SAMPLE; a provider listing is not (positive control)',
      () {
        final l10n = lookupL10n(const Locale('en'));
        final fixture = VenueLines.of(
          l10n,
          option(VenueSource.devFixture),
          const VenueDetailsResult(VenueDetailsStatus.loading),
        );
        expect(fixture.sample, isTrue);
        final provider = VenueLines.of(
          l10n,
          option(VenueSource.googlePlaces),
          const VenueDetailsResult(VenueDetailsStatus.loading),
        );
        expect(provider.sample, isFalse);
      },
    );

    for (final (locale, words) in const [
      (Locale('en', 'CA'), 'Sample venue'),
      (Locale('fr', 'CA'), 'Lieu de démonstration'),
    ]) {
      testWidgets('$locale: the mark reads "$words", and fits at 200%', (
        t,
      ) async {
        t.view.physicalSize = const Size(1080, 2400);
        t.view.devicePixelRatio = 3;
        addTearDown(t.view.reset);
        t.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await t.pumpWidget(
          MaterialApp(
            theme: TwinninTheme.of(Brightness.light),
            locale: locale,
            localizationsDelegates: L10n.localizationsDelegates,
            supportedLocales: L10n.supportedLocales,
            home: const TwinninScreen(
              surfaceClass: SurfaceClass.workshop,
              child: SampleVenueMark(),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.textContaining(words), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }
  });
}
