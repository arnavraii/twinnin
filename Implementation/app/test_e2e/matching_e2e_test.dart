/// The matching path, end to end, through the real client classes.
///
/// This is the sequence the M6 gate review set, in its order:
///
///   1. two synthetic DEV users
///   2. User A likes User B
///   3. confirm no match
///   4. User B likes User A
///   5. confirm exactly one match
///   6. both clients reference the SAME match id
///   7. both clients display the match
///   8. confirm `connected = false`
///   9. confirm the transactional audit evidence
///  10. repeat the requests and verify idempotency
///
/// **Nothing here is a fixture.** [HttpDomainClient] and [HttpDiscoveryClient]
/// are the classes the app runs; the requests cross a real socket to a real
/// gateway, a real auth service, the real function source and the real domain
/// SQL. The only thing this file knows that the app does not is the address of
/// the stack and the two seeded users.
///
/// It is NOT in `test/`, so `flutter test` does not pick it up. A test that
/// fails when a Docker stack is not running would make the ordinary suite
/// unreliable, and an unreliable suite gets ignored. Run it with
/// `tests/e2e/run.sh`.
///
/// **A pass here is not a hosted pass** (rule 60). The hosted platform adds
/// function placement, region pinning, its own gateway and its own role
/// mapping, none of which exist locally. `tests/hosted/` covers those.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/config/environment.dart';
import 'package:twinnin/domain/client.dart';
import 'package:twinnin/domain/discovery.dart';
import 'package:twinnin/domain/eligibility.dart';
import 'package:twinnin/domain/http_client.dart';
import 'package:twinnin/domain/result.dart';

/// One signed-in user, holding exactly what the app would hold.
class _User {
  _User(this.label, this.email, this.otp, this.id, AppConfig config)
    : clients = ApiClients.forConfig(config);

  final String label;
  final String email;
  final String otp;
  final String id;
  final ApiClients clients;

  DomainClient get domain => clients.domain;
  DiscoveryClient get discovery => clients.discovery;
}

String _env(String key) {
  final value = Platform.environment[key];
  if (value == null || value.isEmpty) {
    throw StateError(
      'Missing $key. Bring the stack up with tests/e2e/up.sh and seed it with '
      'tests/e2e/seed.sh, or run tests/e2e/run.sh which does both.',
    );
  }
  return value;
}

/// Reads the audit ledger directly.
///
/// Deliberately **out of band**, through psql rather than through the API: the
/// claim being checked is that the audit row was written in the same
/// transaction as the state change (rule 44), and asking the API whether it
/// wrote an audit row would be asking the thing under test to vouch for itself.
/// There is also no endpoint that serves the ledger, and there should not be.
List<String> _psqlArgv(String sql) {
  // Hosted takes precedence, so that the same test proves the same claims
  // against the DEV project without editing anything. A throwaway client
  // container is used rather than a local psql, because there is no psql on the
  // development machine and installing one is not a prerequisite for a test.
  final hosted = Platform.environment['E2E_DB_URL'];
  if (hosted != null && hosted.isNotEmpty) {
    return ['run', '--rm', '-i', 'postgres:15', 'psql', hosted, '-tAc', sql];
  }
  return [
    'exec',
    '-i',
    _env('E2E_PG_CONTAINER'),
    'psql',
    '-U',
    'postgres',
    '-tAc',
    sql,
  ];
}

Future<String> _auditQuery(String sql) async {
  final result = await Process.run('docker', _psqlArgv(sql));
  if (result.exitCode != 0) {
    throw StateError('audit query failed: ${result.stderr}');
  }
  return (result.stdout as String).trim();
}

void main() {
  final config = AppConfig(
    environment: AppEnvironment.dev,
    apiBaseUrl: _env('TWINNIN_API_URL'),
    publishableKey: _env('TWINNIN_PUBLISHABLE_KEY'),
  );

  late _User alice;
  late _User bob;

  setUpAll(() {
    // The guard that refuses a production-looking target runs before anything
    // else, because this test writes.
    config.assertNotProduction();

    alice = _User(
      'A',
      _env('E2E_A_EMAIL'),
      _env('E2E_A_OTP'),
      _env('E2E_A_ID'),
      config,
    );
    bob = _User(
      'B',
      _env('E2E_B_EMAIL'),
      _env('E2E_B_OTP'),
      _env('E2E_B_ID'),
      config,
    );
  });

  tearDownAll(() {
    alice.clients.transport.close();
    bob.clients.transport.close();
  });

  // --------------------------------------------------------------- 1
  test('1 — two synthetic users sign in through the real auth path', () async {
    for (final user in [alice, bob]) {
      expect(
        user.email.endsWith('.invalid'),
        isTrue,
        reason: 'DEV holds synthetic data only (rule 59).',
      );

      // The client's own verification method, against a one-time code the auth
      // service actually issued. No hand-minted token.
      final status = await user.domain.confirmAccountVerificationCode(
        contact: user.email,
        code: user.otp,
      );

      expect(
        status,
        isA<Ok<EligibilityStatus>>(),
        reason: 'user ${user.label} could not complete verification',
      );
      expect(user.clients.transport.isAuthenticated, isTrue);

      final value = (status as Ok<EligibilityStatus>).value;

      // The five concepts arrive as five separate facts (rule 64). Concept 2
      // being satisfied did not establish concept 1 — both were read from the
      // server, and photo and identity verification report as named
      // unimplemented capabilities rather than as false.
      expect(value.accountVerified, isTrue);
      expect(value.ageEligibility, AgeEligibilityState.eligible);
      expect(value.photoVerification, isA<CapabilityUnavailable>());
      expect(value.identityVerification, isA<CapabilityUnavailable>());
    }
  });

  // --------------------------------------------------------------- 2 and 3
  test('2, 3 — A likes B, and no match is created', () async {
    final feed = await alice.discovery.feed();
    expect(feed, isA<Ok<List<Candidate>>>());
    final candidates = (feed as Ok<List<Candidate>>).value;

    final target = candidates.firstWhere(
      (c) => c.id == bob.id,
      orElse: () => throw StateError('B was not in A\'s feed'),
    );

    // What the server sent, before anything is decided: a band key and no
    // coordinate, no cell index and no distance in metres (rule 43). The
    // candidate type has no field that could carry one, so this asserts the
    // value rather than the absence.
    expect(target.distanceBand, isNotNull);
    expect(
      target.distanceBand,
      startsWith('distance.'),
      reason: 'an i18n key, never a rendered string (rule 9)',
    );
    expect(target.effectiveCeiling, isNot(IntensityLevel.spicy));

    final outcome = await alice.discovery.decide(
      subjectId: bob.id,
      decision: DiscoveryDecision.like,
    );

    expect(outcome, isA<Ok<DecisionOutcome>>());
    final decision = (outcome as Ok<DecisionOutcome>).value;

    expect(decision.matched, isFalse, reason: 'a one-sided like is not a match');
    expect(decision.matchId, isNull);

    // And nothing was created server-side either, not merely nothing reported.
    final rows = await _auditQuery(
      "select count(*) from app.matches where ended_at is null",
    );
    expect(rows, '0');
  });

  // --------------------------------------------------------------- 4 and 5
  test('4, 5 — B likes A, and exactly one match exists', () async {
    final outcome = await bob.discovery.decide(
      subjectId: alice.id,
      decision: DiscoveryDecision.like,
    );

    expect(outcome, isA<Ok<DecisionOutcome>>());
    final decision = (outcome as Ok<DecisionOutcome>).value;

    expect(decision.matched, isTrue);
    expect(decision.matchId, isNotNull);
    expect(decision.effectiveCeiling, isNotNull);

    // One row for the PAIR, not one per side. The ordered-pair invariant is
    // what makes that structural rather than conventional.
    final rows = await _auditQuery(
      "select count(*) from app.matches where ended_at is null",
    );
    expect(rows, '1', reason: 'a mutual like creates exactly one canonical match');

    final ordered = await _auditQuery(
      'select count(*) from app.matches where user_lo < user_hi',
    );
    expect(ordered, '1', reason: 'the pair is stored in canonical order');
  });

  // --------------------------------------------------------------- 6, 7, 8
  test('6, 7, 8 — both clients see the same match, and it is not a connection',
      () async {
    final aMatches = await alice.discovery.matches();
    final bMatches = await bob.discovery.matches();

    expect(aMatches, isA<Ok<List<MatchSummary>>>());
    expect(bMatches, isA<Ok<List<MatchSummary>>>());

    final a = (aMatches as Ok<List<MatchSummary>>).value;
    final b = (bMatches as Ok<List<MatchSummary>>).value;

    // 7 — both clients have something to display, each describing the other.
    expect(a, hasLength(1));
    expect(b, hasLength(1));
    expect(a.single.counterpartyId, bob.id);
    expect(b.single.counterpartyId, alice.id);
    expect(a.single.displayName, isNotEmpty);
    expect(b.single.displayName, isNotEmpty);

    // 6 — the same id, from two independently authenticated sessions.
    expect(
      a.single.id,
      b.single.id,
      reason: 'both users must reference one match, not a copy each',
    );

    // 8 — CN-03. A match grants play, not chat.
    expect(a.single.connected, isFalse);
    expect(b.single.connected, isFalse);

    // The pair ceiling is the stricter of the two and is identical on both
    // sides, because the server derived it once (rule 11).
    expect(a.single.effectiveCeiling, b.single.effectiveCeiling);

    // Still no coordinate anywhere in the payload either side sees.
    for (final m in [a.single, b.single]) {
      if (m.distanceBand != null) {
        expect(m.distanceBand, startsWith('distance.'));
      }
    }
  });

  // --------------------------------------------------------------- 9
  test('9 — the audit row was written in the same transaction', () async {
    final matchId = await _auditQuery(
      'select id::text from app.matches where ended_at is null limit 1',
    );
    expect(matchId, isNotEmpty);

    // The audit row exists, names the match, and names the policy that
    // produced the decision (rule 45).
    final audited = await _auditQuery(
      "select count(*) from audit.events "
      "where subject_id = '$matchId' and policy_id is not null",
    );
    expect(
      audited,
      '1',
      reason:
          'an audited event is a durable row naming its policy version, not a '
          'log line (rule 44 / rule 45)',
    );

    // Same transaction, demonstrated rather than asserted: the audit row and
    // the match row carry the same transaction id. If the audit write had been
    // a second statement in a second transaction, these would differ.
    final sameTx = await _auditQuery(
      "select (m.xmin = e.xmin) from app.matches m "
      "join audit.events e on e.subject_id = m.id::text "
      "where m.id = '$matchId' limit 1",
    );
    expect(
      sameTx,
      't',
      reason: 'the audit write and the state change must share a transaction',
    );

    // Append-only: the ledger refuses an update even to the service role.
    final update = await Process.run(
      'docker',
      _psqlArgv(
        "update audit.events set subject_id = 'tampered' "
        "where subject_id = '$matchId'",
      ),
    );
    expect(
      update.exitCode,
      isNot(0),
      reason: 'the audit ledger must refuse an update (rule 44)',
    );
  });

  // --------------------------------------------------------------- 10
  test('10 — repeating the decisions is inert', () async {
    final before = await _auditQuery(
      'select count(*) from app.matches where ended_at is null',
    );
    final auditBefore = await _auditQuery('select count(*) from audit.events');

    // The same decisions again, from both sides, twice each.
    for (var i = 0; i < 2; i++) {
      final a = await alice.discovery.decide(
        subjectId: bob.id,
        decision: DiscoveryDecision.like,
      );
      final b = await bob.discovery.decide(
        subjectId: alice.id,
        decision: DiscoveryDecision.like,
      );
      expect(a, isA<Ok<DecisionOutcome>>());
      expect(b, isA<Ok<DecisionOutcome>>());

      // A repeat still reports the match, and reports the same one.
      expect((a as Ok<DecisionOutcome>).value.matched, isTrue);
      expect((b as Ok<DecisionOutcome>).value.matched, isTrue);
    }

    final after = await _auditQuery(
      'select count(*) from app.matches where ended_at is null',
    );
    expect(after, before, reason: 'a repeated decision must not create a match');
    expect(after, '1');

    // Idempotency is about state, not about silence: the counters and the
    // ledger may record that a request happened. What must not change is the
    // authoritative outcome.
    final auditAfter = await _auditQuery('select count(*) from audit.events');
    expect(
      int.parse(auditAfter) >= int.parse(auditBefore),
      isTrue,
      reason: 'the ledger is append-only',
    );

    // And both clients still see one match with the same id.
    final aMatches = (await alice.discovery.matches()) as Ok<List<MatchSummary>>;
    final bMatches = (await bob.discovery.matches()) as Ok<List<MatchSummary>>;
    expect(aMatches.value, hasLength(1));
    expect(bMatches.value, hasLength(1));
    expect(aMatches.value.single.id, bMatches.value.single.id);
  });

  // --------------------------------------------------------------- the boundary
  test('the client cannot write a protected table with the key it holds',
      () async {
    // Rule 42's control is that no client write path exists. This checks the
    // defence in depth behind it, over the wire, with the key the app actually
    // ships — because "there is no write path" is a claim about code, and this
    // is the claim about the deployment.
    final response = await HttpClient()
        .postUrl(Uri.parse('${config.apiBaseUrl}/rest/v1/matches'))
        .then((req) {
          req.headers.set('apikey', config.publishableKey);
          req.headers.set('authorization',
              'Bearer ${alice.clients.transport.session!.accessToken}');
          req.headers.set('content-type', 'application/json');
          req.add(utf8.encode(jsonEncode({
            'user_lo': alice.id,
            'user_hi': bob.id,
          })));
          return req.close();
        });

    expect(
      response.statusCode,
      greaterThanOrEqualTo(400),
      reason:
          'an authenticated client must not be able to insert into app.matches',
    );
    await response.drain<void>();
  });
}
