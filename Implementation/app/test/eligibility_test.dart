/// Tests for the client half of the CR-027 contract.
///
/// The ones that matter are the ones that would catch the mistakes the CR
/// explicitly forbids: a rolled-up `verified`, an unimplemented capability
/// rendering as a negative, age eligibility implying identity, and an
/// unavailable platform signal being read as a negative signal.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/client.dart';
import 'package:twinnin/domain/eligibility.dart';
import 'package:twinnin/domain/result.dart';

void main() {
  group('the five concepts stay apart (FDD G2, rule 64)', () {
    test('an unimplemented capability is unavailable, not false', () {
      const status = EligibilityStatus.unknown();

      // The distinction the type exists for. `Capability.unavailable` says "we
      // do not offer this"; a bare `false` would say "this person failed it",
      // and in a dating product that is a misleading trust signal.
      expect(status.photoVerification, isA<CapabilityUnavailable>());
      expect(status.identityVerification, isA<CapabilityUnavailable>());
      expect(status.photoVerification, isNot(isA<CapabilityKnown>()));
    });

    test('the server shape parses into named independent fields', () {
      // Exactly what `age-eligibility-status` returns, including its deliberate
      // absence of a `verified` key.
      final status = EligibilityStatus.fromJson({
        'age_eligibility': {
          'state': 'eligible',
          'can_interact': true,
          'additional_verification_required': false,
        },
        'account_verification': {'verified': false},
        'photo_verification': {
          'available': false,
          'reason': 'not_implemented_in_mvp',
        },
        'identity_verification': {
          'available': false,
          'reason': 'not_implemented_in_mvp',
        },
      });

      // Age eligible while the account is NOT verified: the concepts are
      // independent in both directions, and this is the direction that a
      // rolled-up boolean would silently collapse.
      expect(status.canInteract, isTrue);
      expect(status.accountVerified, isFalse);

      // Age eligibility NEVER establishes identity.
      expect(status.identityVerification, isA<CapabilityUnavailable>());
    });

    test('an unrecognised state fails closed', () {
      expect(
        AgeEligibilityState.parse('eligible_ish'),
        AgeEligibilityState.unknown,
      );
      expect(AgeEligibilityState.parse(null), AgeEligibilityState.unknown);

      final status = EligibilityStatus.fromJson({
        'age_eligibility': {'state': 'something_new'},
      });
      expect(
        status.canInteract,
        isFalse,
        reason:
            'A state we do not recognise is not a reason to let someone in.',
      );
    });

    test('the gate reads age eligibility and nothing else', () {
      for (final state in AgeEligibilityState.values) {
        final status = EligibilityStatus(
          ageEligibility: state,
          // Account verified and every capability known-true, which under a
          // rolled-up model would read as "fully verified".
          accountVerified: true,
          photoVerification: const Capability.known(true),
          identityVerification: const Capability.known(true),
        );
        expect(
          status.canInteract,
          state == AgeEligibilityState.eligible,
          reason: 'Only `eligible` opens the gate (rule 63).',
        );
      }
    });
  });

  group('platform age signals are policy inputs (rule 66)', () {
    test('the client cannot assert that its signal is trusted', () {
      const signal = PlatformAgeSignal(
        source: AgeSignalSource.googlePlayAgeSignals,
        availability: AgeSignalAvailability.available,
        band: '18_20',
      );

      // There is no `trusted` field to send. Trust is derived server-side, and
      // the wire format is what proves the client has no way to claim it.
      expect(signal.toJson().keys, isNot(contains('trusted')));
      expect(signal.toJson()['source'], 'google_play_age_signals');
    });

    test('the model carries a band, never an age', () {
      // Both platforms return a RANGE. Having no `age` field is what makes the
      // forbidden implementation — equality between a declared DOB and a
      // platform age value — unexpressible.
      const signal = PlatformAgeSignal(
        source: AgeSignalSource.appleDeclaredAgeRange,
        availability: AgeSignalAvailability.available,
        band: '18_20',
      );
      expect(signal.toJson().keys, isNot(contains('age')));
      expect(signal.toJson().keys, contains('band'));
    });
  });

  group('the fixture client mirrors the server\'s ordered logic', () {
    test('a trusted sub-minimum signal hard-blocks a declared adult', () async {
      final client = FixtureDomainClient();
      final result = await client.submitAgeEligibility(
        declaredDateOfBirth: DateTime(2004, 1, 1), // declared ~22
        signal: const PlatformAgeSignal(
          source: AgeSignalSource.googlePlayAgeSignals,
          availability: AgeSignalAvailability.available,
          band: 'under_18',
        ),
      );
      expect(
        (result as Ok<EligibilityStatus>).value.ageEligibility,
        AgeEligibilityState.ineligible,
        reason: 'CR-027 decision D: the hard block is checked FIRST.',
      );
    });

    test('an unavailable signal is not a negative signal', () async {
      final client = FixtureDomainClient();
      await client.confirmAccountVerificationCode(
        contact: 'a@b.invalid',
        code: '000000',
      );

      final result = await client.submitAgeEligibility(
        declaredDateOfBirth: DateTime(2004, 1, 1),
        signal: const PlatformAgeSignal(
          source: AgeSignalSource.googlePlayAgeSignals,
          availability: AgeSignalAvailability.unavailable,
        ),
      );
      expect(
        (result as Ok<EligibilityStatus>).value.ageEligibility,
        AgeEligibilityState.eligible,
        reason:
            'An OS that declined to answer must not block an eligible adult.',
      );
    });

    test(
      'a band at or above the minimum does not contradict a higher declared age',
      () async {
        // The third of the product owner's three examples, and the one that proves
        // this is not equality: declared ~22 and a band of 18–20 disagree, and
        // that is deliberately NOT a block.
        final client = FixtureDomainClient();
        await client.confirmAccountVerificationCode(
          contact: 'a@b.invalid',
          code: '000000',
        );

        final result = await client.submitAgeEligibility(
          declaredDateOfBirth: DateTime(2004, 1, 1),
          signal: const PlatformAgeSignal(
            source: AgeSignalSource.appleDeclaredAgeRange,
            availability: AgeSignalAvailability.available,
            band: '18_20',
          ),
        );
        expect(
          (result as Ok<EligibilityStatus>).value.ageEligibility,
          AgeEligibilityState.eligible,
        );
      },
    );
  });
}
