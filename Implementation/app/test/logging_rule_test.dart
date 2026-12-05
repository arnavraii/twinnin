/// The logging rule, client side (rule 50).
///
/// Load-bearing rather than hygiene: **platform logs are stored outside
/// Canada**, so a logged game answer or prompt response is also an international
/// transfer of intimate personal data.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/observability/analytics.dart';

void main() {
  test('an opaque event is accepted', () {
    expect(
      () => AnalyticsEvent(
        'onboarding.step',
        properties: {'step': 'dateOfBirth', 'correlation_id': '0f2c…'},
      ),
      returnsNormally,
    );
  });

  test('denied field names throw in debug', () {
    // One per family the rule names, so a future edit to the deny list cannot
    // quietly drop a category.
    const forbidden = {
      'message': 'hey',
      'answer': 'the left one',
      'prompt': 'Would you rather…',
      'preferences': 'anything',
      'lat': 43.65,
      'dob': '2004-01-01',
      'email': 'a@b.invalid',
      'access_token': 'ey…',
      'photo_url': 'https://…',
      'biometric': 'template',
      'report': 'they said…',
      'age_band': '18_20',
    };

    for (final entry in forbidden.entries) {
      expect(
        () => AnalyticsEvent('test', properties: {entry.key: entry.value}),
        throwsStateError,
        reason: '"${entry.key}" reached telemetry.',
      );
    }
  });

  test('a suffixed denied name is caught too', () {
    // `user_email` and `prompt_text` are how this rule gets evaded by accident.
    expect(
      () => AnalyticsEvent('test', properties: {'user_email': 'a@b.invalid'}),
      throwsStateError,
    );
    expect(
      () => AnalyticsEvent('test', properties: {'candidate_latitude': 43.65}),
      throwsStateError,
    );
  });

  test('jurisdiction and locale are not personal data', () {
    // The segmentation M0 6.1 requires has to remain expressible, or the rule
    // would forbid the analytics the milestone asks for.
    expect(
      () => AnalyticsEvent(
        'discover.viewed',
        properties: {'jurisdiction': 'CA-ON', 'locale': 'fr-CA'},
      ),
      returnsNormally,
    );
  });
}
