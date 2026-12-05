/// CHEMISTRY STORIES — the one canonical order of a profile story (TWINNIN_CHEMISTRY_STORIES_README §3.1).
///
///     Photo 1 → Question 1 → Photo 2 → Question 2 → Question 3 → Photo 3 → Photo 4 → (invitation)
///
/// The person controls WHICH photo fills each photo slot (their photo order) and WHICH answer fills each question slot
/// (their answer order); this function never reorders either and never changes the interleaving pattern. A missing
/// item's slot is SKIPPED and the rest reflow — nothing is drawn in its place.
///
/// EXTENSION RULE: photos beyond the fourth follow Photo 4, in order (photos never produce a run of text cards). There
/// are at most three answers (`app.set_profile_prompts`), so no question extends the sequence.
///
/// Used by Discover, the story editor and the preview, so all three show the same order.
library;

/// One slot of a story.
sealed class StoryItem<P, Q> {
  const StoryItem();
}

class StoryPhoto<P, Q> extends StoryItem<P, Q> {
  const StoryPhoto(this.photo, this.index);

  final P photo;

  /// 0-based position among the photos (0 is the hero, "Photo 1").
  final int index;
}

class StoryAnswer<P, Q> extends StoryItem<P, Q> {
  const StoryAnswer(this.answer, this.index);

  final Q answer;

  /// 0-based position among the answers ("Question 1" is 0).
  final int index;
}

/// The canonical sequence (README §3.1) of [photos] and [answers], each already in the person's own order.
List<StoryItem<P, Q>> storyOrder<P, Q>(List<P> photos, List<Q> answers) {
  StoryItem<P, Q>? photo(int i) =>
      i < photos.length ? StoryPhoto<P, Q>(photos[i], i) : null;
  StoryItem<P, Q>? answer(int i) =>
      i < answers.length ? StoryAnswer<P, Q>(answers[i], i) : null;
  return [
    for (final item in [
      photo(0),
      answer(0),
      photo(1),
      answer(1),
      answer(2),
      photo(2),
      photo(3),
    ])
      ?item,
    // Extension: further photos follow Photo 4.
    for (var i = 4; i < photos.length; i++) StoryPhoto<P, Q>(photos[i], i),
  ];
}
