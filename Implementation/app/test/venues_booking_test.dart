/// venues_booking_test.dart — M9-B. External links, and the reservation claim.
///
/// TWO PROPERTIES THESE DEFEND:
///
///   1. **Only an https URL with no embedded credentials is ever launched.** The server
///      already refuses to store anything else, but what we STORE and what we LAUNCH are
///      different questions the moment a URL arrives from a provider response.
///   2. **"Reserved" requires evidence.** The sentence renders only on an authoritative
///      state carrying the provider's own reference — so a state set optimistically cannot
///      produce it.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/dates.dart';
import 'package:twinnin/domain/external_link.dart';

void main() {
  group('M9-B — what may be launched', () {
    test('an ordinary https link is accepted', () {
      final link = ExternalLink.parse('https://barraval.com/menu');
      expect(link, isNotNull);
      expect(link!.host, 'barraval.com');
    });

    test('every other scheme is refused', () {
      // EACH OF THESE DOES SOMETHING TO THE DEVICE rather than showing a page:
      // javascript executes, file reads storage, intent reaches another app's
      // internals, and http is a downgrade somebody else chose for the person.
      for (final hostile in [
        'javascript:alert(1)',
        'file:///etc/passwd',
        'intent://scan/#Intent;scheme=zxing;end',
        'http://example.com',
        'data:text/html,<script>alert(1)</script>',
        'tel:+15551234567',
        'market://details?id=com.example',
      ]) {
        expect(
          ExternalLink.parse(hostile),
          isNull,
          reason: '$hostile must never be launched',
        );
      }
    });

    test('credentials in the authority are refused', () {
      // THE CLASSIC DISGUISE: a browser renders this in a way that makes the
      // real host hard to see.
      expect(
        ExternalLink.parse('https://barraval.com@evil.example/menu'),
        isNull,
      );
      expect(ExternalLink.parse('https://user:pass@evil.example'), isNull);
    });

    test('empty, blank and malformed are refused', () {
      expect(ExternalLink.parse(null), isNull);
      expect(ExternalLink.parse(''), isNull);
      expect(ExternalLink.parse('   '), isNull);
      expect(ExternalLink.parse('https://'), isNull);
      expect(ExternalLink.parse('not a url at all'), isNull);
    });

    test('it does not try to judge whether a site is trustworthy', () {
      // DELIBERATELY ACCEPTED. Deciding which hosts are safe is not a judgement
      // a URL parser can make, and pretending otherwise would be worse than not
      // trying: the product names the host and lets the person decide.
      expect(
        ExternalLink.parse('https://some-unknown-site.example'),
        isNotNull,
      );
    });
  });

  group('M9-B — a reservation needs evidence', () {
    BookingStatus status(
      BookingState state, {
      bool reference = false,
      String? provider,
    }) => BookingStatus(
      state: state,
      provider: provider,
      hasProviderReference: reference,
      bookingUrl: null,
      websiteUrl: null,
    );

    test('`confirmed` WITHOUT a provider reference is not a reservation', () {
      // THE DEFENCE AGAINST OPTIMISM. A state can be set; evidence cannot be
      // invented. Both are required before the product says a table is held.
      expect(status(BookingState.confirmed).isReserved, isFalse);
    });

    test('`confirmed` WITH a provider reference is', () {
      expect(
        status(
          BookingState.confirmed,
          reference: true,
          provider: 'a_provider',
        ).isReserved,
        isTrue,
      );
    });

    test('no other state is a reservation, however it is dressed', () {
      for (final state in [
        BookingState.none,
        BookingState.handoffStarted,
        BookingState.failed,
        BookingState.unavailable,
      ]) {
        expect(
          status(state, reference: true, provider: 'a_provider').isReserved,
          isFalse,
          reason: '$state is not a reservation even with a reference attached',
        );
      }
    });

    test('a handoff is not a booking', () {
      // We know somebody left for a venue's own page. We do not know what came
      // of it, and the product must not imply otherwise.
      expect(status(BookingState.handoffStarted).isReserved, isFalse);
    });

    test(
      'the default is `none`, which is the honest answer for most plans',
      () {
        expect(bookingStateFrom(null), BookingState.none);
        expect(bookingStateFrom('something_unrecognised'), BookingState.none);
      },
    );
  });

  group('M9-B — the app is given a real launcher', () {
    test('the production date flow is constructed with UrlLauncherLinks', () {
      // A SOURCE CHECK, deliberately. Every widget test injects its own launcher, which is
      // exactly how the production path shipped with none: links silently became the
      // fallback, and only a device showed it. This reads the one construction site.
      final source = File(
        'lib/features/connections/connections_tab.dart',
      ).readAsStringSync();
      final flow = source.indexOf('DatePlanFlow(');
      expect(flow, isNonNegative);
      // The construction site: from `DatePlanFlow(` to the next widget in the file.
      final end = source.indexOf('Widget', flow + 1);
      final call = source.substring(flow, end < 0 ? source.length : end);
      expect(call, contains('launcher: const UrlLauncherLinks()'));
    });
  });
}
