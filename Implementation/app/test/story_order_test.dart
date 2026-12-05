/// story_order_test.dart — the canonical Chemistry Story order (README §3.1) and its skip/extension rules.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/story.dart';

String _label(StoryItem<String, String> i) => switch (i) {
  StoryPhoto(:final photo) => photo,
  StoryAnswer(:final answer) => answer,
};

void main() {
  test('4 photos + 3 answers: P1 Q1 P2 Q2 Q3 P3 P4', () {
    expect(
      storyOrder(['P1', 'P2', 'P3', 'P4'], ['Q1', 'Q2', 'Q3']).map(_label),
      ['P1', 'Q1', 'P2', 'Q2', 'Q3', 'P3', 'P4'],
    );
  });

  test('the person\'s own order fills the slots; the pattern never moves', () {
    expect(storyOrder(['B', 'A', 'D', 'C'], ['y', 'x', 'z']).map(_label), [
      'B',
      'y',
      'A',
      'x',
      'z',
      'D',
      'C',
    ]);
  });

  test(
    'missing items are SKIPPED and the rest reflow — nothing stands in for them',
    () {
      expect(storyOrder(['P1', 'P2'], ['Q1']).map(_label), ['P1', 'Q1', 'P2']);
      expect(storyOrder(['P1'], <String>[]).map(_label), ['P1']);
      expect(storyOrder(<String>[], ['Q1', 'Q2']).map(_label), ['Q1', 'Q2']);
      expect(storyOrder(['P1', 'P2', 'P3'], <String>[]).map(_label), [
        'P1',
        'P2',
        'P3',
      ]);
    },
  );

  test('EXTENSION: photos 5 and 6 follow Photo 4', () {
    expect(
      storyOrder(
        ['P1', 'P2', 'P3', 'P4', 'P5', 'P6'],
        ['Q1', 'Q2', 'Q3'],
      ).map(_label),
      ['P1', 'Q1', 'P2', 'Q2', 'Q3', 'P3', 'P4', 'P5', 'P6'],
    );
  });
}
