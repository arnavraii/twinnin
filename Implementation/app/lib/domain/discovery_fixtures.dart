/// Synthetic discovery fixtures.
///
/// Rule 59: no real personal information. Names are obviously fictional and
/// nothing here is addressable. The fixture mirrors the server's *observable
/// behaviour* — it is not a second implementation of the matching rule, and
/// where the two could disagree, the server is right.
///
/// One behaviour it copies deliberately: a decision against a subject it does
/// not know returns `matched: false`, exactly as a decline does. Making the
/// fixture leak a distinguishable error would let a UI get written against a
/// shape the real server never produces.
library;

import 'discovery.dart';
import 'result.dart';

class FixtureDiscoveryClient implements DiscoveryClient {
  FixtureDiscoveryClient();

  static const _latency = Duration(milliseconds: 350);

  /// Synthetic candidates. Note what is NOT here: no coordinate, no distance in
  /// kilometres, no jurisdiction code. Only band keys, because that is all the
  /// server sends.
  final List<Candidate> _pool = [
    const Candidate(
      id: 'f1000000-0000-4000-8000-000000000001',
      displayName: 'Rae',
      age: 29,
      bio: 'Maps the city by its coffee. Will lose at cards gracefully.',
      distanceBand: 'distance.under_5km',
      effectiveCeiling: IntensityLevel.flirty,
    ),
    const Candidate(
      id: 'f1000000-0000-4000-8000-000000000002',
      displayName: 'Noor',
      age: 34,
      bio: 'Reads the last page first. Sorry.',
      distanceBand: 'distance.5_10km',
      effectiveCeiling: IntensityLevel.romantic,
    ),
    const Candidate(
      id: 'f1000000-0000-4000-8000-000000000003',
      displayName: 'Jo',
      age: 27,
      bio: 'Runs slowly, on purpose, for a long time.',
      // Null band: this candidate has hidden their distance (D-M5-10). The UI
      // must render it identically to "unknown" — there is a fixture for it
      // precisely so that path is exercised in review.
      distanceBand: null,
      effectiveCeiling: IntensityLevel.icebreaker,
    ),
    const Candidate(
      id: 'f1000000-0000-4000-8000-000000000004',
      displayName: 'Sam',
      age: 31,
      bio: null,
      distanceBand: 'distance.10_25km',
      effectiveCeiling: IntensityLevel.flirty,
    ),
  ];

  final Set<String> _decided = {};
  final List<MatchSummary> _matches = [];

  /// Which synthetic candidates like the user back. Noor and Sam do; the others
  /// do not, so both outcomes are reachable in review without editing code.
  static const _reciprocates = {
    'f1000000-0000-4000-8000-000000000002',
    'f1000000-0000-4000-8000-000000000004',
  };

  DiscoveryPreferences _prefs = const DiscoveryPreferences();

  @override
  Future<Result<List<Candidate>>> feed({int limit = 20}) async {
    await Future<void>.delayed(_latency);
    return Result.ok(
      _pool.where((c) => !_decided.contains(c.id)).take(limit).toList(),
    );
  }

  @override
  Future<Result<DecisionOutcome>> decide({
    required String subjectId,
    required DiscoveryDecision decision,
  }) async {
    await Future<void>.delayed(_latency);
    _decided.add(subjectId);

    final candidate = _pool.where((c) => c.id == subjectId).firstOrNull;

    // A pass never matches, and an unknown subject returns the same shape as a
    // decline rather than an error (TDD E2).
    if (candidate == null ||
        decision == DiscoveryDecision.pass ||
        !_reciprocates.contains(subjectId)) {
      return const Result.ok(DecisionOutcome(matched: false));
    }

    final match = MatchSummary(
      id: 'm${_matches.length + 1}',
      counterpartyId: candidate.id,
      displayName: candidate.displayName,
      matchedAt: DateTime.now(),
      distanceBand: candidate.distanceBand,
      effectiveCeiling: candidate.effectiveCeiling,
      // A match is never a connection in M6 (CN-03).
      connected: false,
    );
    _matches.insert(0, match);

    return Result.ok(
      DecisionOutcome(
        matched: true,
        matchId: match.id,
        effectiveCeiling: candidate.effectiveCeiling,
      ),
    );
  }

  @override
  Future<Result<List<MatchSummary>>> matches() async {
    await Future<void>.delayed(_latency);
    return Result.ok(List.unmodifiable(_matches));
  }

  @override
  Future<Result<DiscoveryPreferences>> updatePreferences(
    DiscoveryPreferences preferences,
  ) async {
    await Future<void>.delayed(_latency);
    if (preferences.ageMin < 18) {
      // Refused, not clamped — the same posture as the server.
      return const Result.failure(
        DomainFailure(kind: FailureKind.rejected, code: 'age_min_below_floor'),
      );
    }
    _prefs = preferences;
    return Result.ok(_prefs);
  }

  DiscoveryPreferences get preferences => _prefs;
}
