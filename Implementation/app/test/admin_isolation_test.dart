/// admin_isolation_test.dart — M10-B. No privileged capability in the consumer binary.
///
/// Moderation and support live in a SEPARATE internal web tool (`Implementation/admin/`) that
/// calls `admin-moderation` with an operator session (product owner, 2026-11-18). The consumer
/// app must never learn that endpoint, the operator functions, or an operator role — the
/// cheapest way to grow an in-app admin role is to reach for one of these by name.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'no consumer source file names an admin endpoint, operator function or role',
    () {
      final forbidden = RegExp(
        r'(admin-moderation|operator_context|app\.operators|moderation_queue|review_report|'
        r'reopen_report|safety_lead|reports\.review|reports\.reopen|'
        // M10-C: the analytics and flag-management side of the same tool.
        r'admin-analytics|analytics_dashboard|flag_create|flag_set_state|flag_population|'
        r'product_lead|flags\.manage|analytics\.read|'
        // M10-D: the operator side of support. The consumer app calls `support-cases` (its own
        // requests) and never the queue, diagnostics or escalation.
        r'admin-support|support_queue|support_diagnostics|support_escalate|support_agent|'
        r'support\.escalations|support\.diagnostics)',
      );
      final offenders = <String>[];
      var scanned = 0;
      for (final f in Directory(
        'lib',
      ).listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        scanned++;
        if (forbidden.hasMatch(f.readAsStringSync())) offenders.add(f.path);
      }
      expect(
        scanned,
        greaterThan(50),
        reason: 'positive control: the scan actually read the app',
      );
      expect(offenders, isEmpty);
    },
  );
}
