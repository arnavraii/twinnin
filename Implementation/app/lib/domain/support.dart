/// support.dart — M10-D. The person's own help requests (M1 AC-13, Help & support).
///
/// **Never gated** — not on age eligibility, an entitlement or a restriction: a person who
/// cannot use anything else can still reach a human (`account.support` is a protected
/// capability). The server decides everything; this model only carries what it says.
///
/// What the person sees of a case is deliberately small: a **coarse status** (in progress,
/// needs your reply, resolved) — never the internal routing — and messages that are either
/// theirs or **from Twinnin support**, never an operator's name or an internal note.
library;

import 'api_transport.dart';
import 'result.dart';

/// The category keys the server accepts. The key is sent; the label is localised (rule 35's
/// "a key, not a label" — a translation change can never change what was asked).
enum SupportCategory {
  accountAccess('account_access'),
  dataRights('data_rights'),
  technical('technical'),
  safety('safety'),
  other('other');

  const SupportCategory(this.key);
  final String key;

  static SupportCategory? fromKey(String? k) =>
      values.where((c) => c.key == k).firstOrNull;
}

enum SupportStatus {
  inProgress,
  needsReply,
  resolved;

  static SupportStatus fromKey(String? k) => switch (k) {
    'needs_reply' => needsReply,
    'resolved' => resolved,
    _ => inProgress,
  };
}

class SupportCaseSummary {
  const SupportCaseSummary({
    required this.id,
    required this.category,
    required this.status,
    required this.updatedAt,
  });

  final String id;
  final SupportCategory? category;
  final SupportStatus status;
  final DateTime updatedAt;
}

class SupportMessage {
  const SupportMessage({
    required this.fromSupport,
    required this.body,
    required this.at,
  });

  final bool fromSupport;
  final String body;
  final DateTime at;
}

class SupportThread {
  const SupportThread({
    required this.status,
    required this.category,
    required this.messages,
  });

  final SupportStatus status;
  final SupportCategory? category;
  final List<SupportMessage> messages;
}

abstract class SupportClient {
  Future<Result<List<SupportCaseSummary>>> mine();
  Future<Result<SupportThread>> thread(String caseId);
  Future<Result<String>> open(SupportCategory category, String body);
  Future<Result<void>> reply(String caseId, String body);
}

class HttpSupportClient implements SupportClient {
  HttpSupportClient(this._api);

  final ApiTransport _api;

  Future<Result<Map<String, dynamic>>> _call(Map<String, dynamic> body) =>
      _api.callFunction('support-cases', body: body);

  @override
  Future<Result<List<SupportCaseSummary>>> mine() async => switch (await _call(
    const {'action': 'list'},
  )) {
    Ok<Map<String, dynamic>>(:final value) => Result.ok([
      for (final c in (value['cases'] as List? ?? const []))
        SupportCaseSummary(
          id: (c as Map<String, dynamic>)['case_id'] as String,
          category: SupportCategory.fromKey(c['category'] as String?),
          status: SupportStatus.fromKey(c['status'] as String?),
          updatedAt: DateTime.parse(c['updated_at'] as String).toLocal(),
        ),
    ]),
    Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
  };

  @override
  Future<Result<SupportThread>> thread(
    String caseId,
  ) async => switch (await _call({'action': 'view', 'case_id': caseId})) {
    Ok<Map<String, dynamic>>(:final value) => Result.ok(
      SupportThread(
        status: SupportStatus.fromKey(value['status'] as String?),
        category: SupportCategory.fromKey(value['category'] as String?),
        messages: [
          for (final m in (value['messages'] as List? ?? const []))
            SupportMessage(
              fromSupport: (m as Map<String, dynamic>)['from_support'] == true,
              body: m['body'] as String,
              at: DateTime.parse(m['at'] as String).toLocal(),
            ),
        ],
      ),
    ),
    Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
  };

  @override
  Future<Result<String>> open(SupportCategory category, String body) async =>
      switch (await _call({
        'action': 'open',
        'category': category.key,
        'body': body,
      })) {
        Ok<Map<String, dynamic>>(:final value) => Result.ok(
          value['case_id'] as String,
        ),
        Failure<Map<String, dynamic>>(:final failure) => Result.failure(
          failure,
        ),
      };

  @override
  Future<Result<void>> reply(String caseId, String body) async =>
      switch (await _call({
        'action': 'reply',
        'case_id': caseId,
        'body': body,
      })) {
        Ok<Map<String, dynamic>>() => const Result.ok(null),
        Failure<Map<String, dynamic>>(:final failure) => Result.failure(
          failure,
        ),
      };
}
