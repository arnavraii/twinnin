/// Discovery state.
///
/// Holds what the server last said and what the user is looking at. It computes
/// no eligibility, no distance and no ceiling — all three arrive from the
/// server, and a getter here that derived any of them would be the exact
/// duplication rule 6 exists to prevent.
library;

import 'package:flutter/foundation.dart';

import '../domain/discovery.dart';
import '../domain/profile.dart';
import '../domain/result.dart';
import '../observability/analytics.dart';

class DiscoveryController extends ChangeNotifier {
  DiscoveryController({
    required DiscoveryClient client,
    required Analytics analytics,
    Future<Result<List<ProfilePhoto>>> Function(String userId)? photos,
  }) : _client = client,
       _analytics = analytics,
       _photoSource = photos;

  final DiscoveryClient _client;
  final Analytics _analytics;

  /// The candidate's APPROVED photos, through the existing `media-list` endpoint — whose server rule
  /// (`app.servable_media`) serves another person's approved photos only, and only to an eligible viewer. The client
  /// decides nothing about who may be seen. Null where there is no server (fixture builds): the stand-in field shows.
  final Future<Result<List<ProfilePhoto>>> Function(String userId)?
  _photoSource;

  /// The CURRENT candidate's photos, and the NEXT one's (owner, 2026-12-04: prefetching, so the next profile opens
  /// at once). The links are short-lived bearer credentials (rule 47): held in memory for these two people only,
  /// dropped as the feed moves on, never written anywhere and never cached further ahead.
  String? _photosFor;
  List<ProfilePhoto>? _photos;
  String? _nextFor;
  List<ProfilePhoto>? _next;

  /// Null while loading (or with no server); empty when the person has no photo this viewer may see.
  List<ProfilePhoto>? photosOf(String candidateId) => candidateId == _photosFor
      ? _photos
      : candidateId == _nextFor
      ? _next
      : null;

  /// The candidate after the current one, if the feed has one — for prefetching only.
  Candidate? get upNext {
    final data = _feed;
    if (data is! AsyncData<List<Candidate>>) return null;
    return _cursor + 1 < data.value.length ? data.value[_cursor + 1] : null;
  }

  Future<List<ProfilePhoto>> _fetch(String id) async {
    final result = await _photoSource!(id);
    return switch (result) {
      Ok<List<ProfilePhoto>>(:final value) => ([
        ...value,
      ]..sort((a, b) => a.slot.compareTo(b.slot))),
      Failure<List<ProfilePhoto>>() => const [],
    };
  }

  Future<void> _loadPhotos() async {
    final source = _photoSource;
    final subject = current;
    if (source == null || subject == null) {
      _photosFor = subject?.id;
      _photos = null;
      _nextFor = null;
      _next = null;
      return;
    }
    if (_nextFor == subject.id && _next != null) {
      // Prefetched: the person on screen now was the one up next.
      _photosFor = subject.id;
      _photos = _next;
    } else {
      _photosFor = subject.id;
      _photos = null;
      final photos = await _fetch(subject.id);
      // The feed moved on while this was in flight.
      if (_photosFor != subject.id) return;
      _photos = photos;
    }
    _nextFor = null;
    _next = null;
    notifyListeners();

    final following = upNext;
    if (following == null) return;
    _nextFor = following.id;
    final ahead = await _fetch(following.id);
    if (_nextFor != following.id) return;
    _next = ahead;
    notifyListeners();
  }

  Async<List<Candidate>> _feed = const Async.loading();
  List<MatchSummary> _matches = const [];
  DiscoveryPreferences _prefs = const DiscoveryPreferences();
  int _cursor = 0;
  bool _busy = false;

  /// The match just created, if any. The UI shows the celebration while this is
  /// set and clears it on dismissal — a match is a moment, not a route.
  MatchSummary? _justMatched;

  Async<List<Candidate>> get feed => _feed;
  List<MatchSummary> get matches => _matches;

  /// The live matches, fetched. PlayTab needs the request rather than the cached
  /// list: a match that ended between app launch and an invitation would
  /// otherwise be offered, and the invitation would be refused by the server.
  Future<Result<List<MatchSummary>>> listMatches() => _client.matches();
  DiscoveryPreferences get preferences => _prefs;
  bool get busy => _busy;
  MatchSummary? get justMatched => _justMatched;

  /// 0137: the SERVER refused the last request because this person's profile essentials are not complete. Discover
  /// then explains rather than sending again; cleared once the profile is reopened (the server is asked again).
  bool _essentialsRefused = false;
  bool get essentialsRefused => _essentialsRefused;

  void clearEssentialsRefusal() {
    if (!_essentialsRefused) return;
    _essentialsRefused = false;
    notifyListeners();
  }

  Candidate? get current {
    final data = _feed;
    if (data is! AsyncData<List<Candidate>>) return null;
    return _cursor < data.value.length ? data.value[_cursor] : null;
  }

  bool get exhausted {
    final data = _feed;
    return data is AsyncData<List<Candidate>> && _cursor >= data.value.length;
  }

  Future<void> load() async {
    _feed = const Async.loading();
    notifyListeners();

    final result = await _client.feed();
    switch (result) {
      case Ok<List<Candidate>>(:final value):
        _feed = Async.data(value);
        _cursor = 0;
        _loadPhotos();
      case Failure<List<Candidate>>(:final failure):
        _feed = Async.error(failure);
    }
    notifyListeners();
  }

  Future<void> decide(DiscoveryDecision decision) async {
    final subject = current;
    if (subject == null || _busy) return;

    _busy = true;
    notifyListeners();

    final result = await _client.decide(
      subjectId: subject.id,
      decision: decision,
    );
    _busy = false;

    switch (result) {
      case Ok<DecisionOutcome>(:final value):
        // Which way the user swiped is a dating-preference payload and is not
        // recorded (rule 50). Only that a decision happened, and whether it
        // matched — which the server already holds in the audit ledger.
        _analytics.record(
          AnalyticsEvent(
            'discovery.decision',
            properties: {'matched': value.matched},
          ),
        );
        if (value.matched) {
          await refreshMatches();
          _justMatched = _matches
              .where((m) => m.counterpartyId == subject.id)
              .firstOrNull;
        }
        _cursor++;
        _loadPhotos();
      case Failure<DecisionOutcome>(:final failure):
        // The candidate stays. A decision that did not reach the server must
        // not look as if it did.
        if (failure.code == 'profile_essentials_incomplete') {
          _essentialsRefused = true;
        }
    }
    notifyListeners();
  }

  void dismissMatch() {
    _justMatched = null;
    notifyListeners();
  }

  Future<void> refreshMatches() async {
    final result = await _client.matches();
    if (result case Ok<List<MatchSummary>>(:final value)) {
      _matches = value;
    }
    notifyListeners();
  }

  Future<bool> savePreferences(DiscoveryPreferences prefs) async {
    _busy = true;
    notifyListeners();

    final result = await _client.updatePreferences(prefs);
    _busy = false;

    final ok = switch (result) {
      Ok<DiscoveryPreferences>(:final value) => () {
        _prefs = value;
        return true;
      }(),
      Failure<DiscoveryPreferences>() => false,
    };

    // Preferences changed, so the feed is stale.
    if (ok) await load();
    notifyListeners();
    return ok;
  }
}
