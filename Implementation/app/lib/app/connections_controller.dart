/// Connections and safety state (M8-A).
///
/// It holds what the server last said and nothing else. It does not decide
/// whether two people are connected, whether a block took effect, or whether a
/// call is permitted — all three are server answers (rule 6).
///
/// **The safety actions are never gated here.** There is no entitlement field in
/// this class and no branch that could consult one.
library;

import 'package:flutter/foundation.dart';

import '../domain/connections.dart';
import '../domain/result.dart';
import '../observability/analytics.dart';

class ConnectionsController extends ChangeNotifier {
  ConnectionsController({
    required ConnectionsClient client,
    required Analytics analytics,
  }) : _client = client,
       _analytics = analytics;

  final ConnectionsClient _client;
  final Analytics _analytics;

  Async<List<ConnectionSummary>> _connections = const Async.loading();
  bool _busy = false;

  Async<List<ConnectionSummary>> get connections => _connections;
  bool get busy => _busy;

  Future<void> load() async {
    _connections = const Async.loading();
    notifyListeners();

    final result = await _client.connections();
    _connections = switch (result) {
      Ok<List<ConnectionSummary>>(:final value) => Async.data(value),
      Failure<List<ConnectionSummary>>(:final failure) => Async.error(failure),
    };
    notifyListeners();
  }

  /// Blocks, then reloads.
  ///
  /// The list is RE-READ from the server rather than edited locally. A block
  /// ends the connection, closes its conversation and ends the match in one
  /// server transaction; a client that removed the row itself would be
  /// asserting an outcome it did not witness, and would show a stale list the
  /// moment any of those writes behaved differently from its guess (rule 6).
  Future<Result<BlockOutcome>> block({required String userId}) async {
    _busy = true;
    notifyListeners();

    final result = await _client.block(userId: userId);

    _busy = false;
    if (result is Ok<BlockOutcome>) {
      // The EVENT, never the pairing: who blocked whom is a safety record, and
      // analytics is not the place for it (rule 50).
      _analytics.record(AnalyticsEvent('safety.block_recorded'));
      await load();
    } else {
      notifyListeners();
    }
    return result;
  }

  /// CN-13. Unmatches, then reloads: the list is re-read, never edited locally (rule 6).
  Future<Result<void>> unmatch({required String userId}) async {
    _busy = true;
    notifyListeners();
    final result = await _client.unmatch(userId: userId);
    _busy = false;
    if (result is Ok<void>) {
      // The event only, never the pairing (rule 50).
      _analytics.record(AnalyticsEvent('connections.unmatch_recorded'));
      await load();
    } else {
      notifyListeners();
    }
    return result;
  }

  Future<Result<void>> report({
    required String userId,
    required ReportReason reason,
    String? narrative,
    String? conversationId,
    String? sessionId,
    bool alsoBlock = false,
  }) async {
    _busy = true;
    notifyListeners();

    final result = await _client.report(
      userId: userId,
      reason: reason,
      narrative: narrative,
      conversationId: conversationId,
      sessionId: sessionId,
      alsoBlock: alsoBlock,
    );

    _busy = false;
    if (result is Ok<void>) {
      // NO REASON AND NO SUBJECT. That a report was filed is useful; what it
      // said and who it was about are not analytics (rule 50).
      _analytics.record(AnalyticsEvent('safety.report_recorded'));
      if (alsoBlock) await load();
    }
    notifyListeners();
    return result;
  }
}
