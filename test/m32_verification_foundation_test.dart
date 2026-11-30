import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:snowy_clinic/features/training/domain/protected_grant_binding.dart';
import 'package:snowy_clinic/features/training/domain/training_authorization.dart';
import 'package:snowy_clinic/features/training/domain/training_session.dart';
import 'package:snowy_clinic/features/training/domain/verification_attempts.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _epoch = 'fixture-authority-epoch';

VerificationTime _time(int seconds, {String epoch = _epoch}) =>
    (epoch: epoch, elapsed: Duration(seconds: seconds));

void main() {
  test(
    'missing, rolled back, corrupt and reordered ledger state stays closed',
    () async {
      var calls = 0;
      VerificationResult fixtureVerification() {
        calls++;
        return (matched: true, completedAt: _time(16));
      }

      final state = AttemptState(
        authorityTime: _time(15),
        lastSequence: 5,
        consecutiveFailures: 5,
        lockedUntil: const Duration(seconds: 315),
      );
      for (final (entry, time, sequence) in [
        (null, _time(16), 6),
        (state, _time(14), 6),
        (state, _time(900, epoch: 'another-boot'), 6),
        (state, _time(16), 7),
        (
          AttemptState(
            authorityTime: _time(15),
            lastSequence: 5,
            consecutiveFailures: 5,
            lockedUntil: const Duration(seconds: 14),
          ),
          _time(16),
          6,
        ),
      ]) {
        final result = await VerificationAttempts.record(
          state: entry,
          time: time,
          sequence: sequence,
          verify: fixtureVerification,
        );
        expect(result.disposition, AttemptDisposition.invalidAuthorityState);
        expect(result.replacement, isNull);
      }
      final replay = await VerificationAttempts.record(
        state: state,
        time: _time(16),
        sequence: 5,
        verify: fixtureVerification,
      );
      expect(replay.disposition, AttemptDisposition.replay);
      expect(replay.replacement, isNull);
      expect(calls, 0);
    },
  );

  test(
    'five serialized failures persist across reopening an isolated ledger',
    () async {
      sqfliteFfiInit();
      final dir = await Directory.systemTemp.createTemp(
        'snowy_attempt_fixture_',
      );
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}/verification-fixture.sqlite';
      var db = await databaseFactoryFfi.openDatabase(path);
      addTearDown(() => db.close());
      // Test-only ledger. No Snowy migrations or patient database are involved.
      await db.execute(
        'CREATE TABLE fixture_state (seq INTEGER, failures INTEGER, tick INTEGER, deadline INTEGER)',
      );
      await db.execute(
        'CREATE TABLE fixture_audit (seq INTEGER PRIMARY KEY, decision TEXT NOT NULL)',
      );
      await db.insert('fixture_state', {'seq': 0, 'failures': 0, 'tick': 0});
      var verificationCalls = 0;

      Future<AttemptDecision> submit(
        int tick, {
        int? sequence,
        bool match = false,
      }) => db.transaction((tx) async {
        final row = (await tx.query('fixture_state')).single;
        final lastSequence = row['seq'] as int;
        final deadline = row['deadline'] as int?;
        final result = await VerificationAttempts.record(
          state: AttemptState(
            authorityTime: _time(row['tick'] as int),
            lastSequence: lastSequence,
            consecutiveFailures: row['failures'] as int,
            lockedUntil: deadline == null ? null : Duration(seconds: deadline),
          ),
          time: _time(tick),
          sequence: sequence ?? lastSequence + 1,
          verify: () {
            verificationCalls++;
            return (matched: match, completedAt: _time(tick));
          },
        );
        if (result.replacement case final next?) {
          await tx.update('fixture_state', {
            'seq': next.lastSequence,
            'failures': next.consecutiveFailures,
            'tick': next.authorityTime.elapsed.inSeconds,
            'deadline': next.lockedUntil?.inSeconds,
          });
          await tx.insert('fixture_audit', {
            'seq': next.lastSequence,
            'decision': result.disposition.name,
          });
        }
        return result;
      });

      final decisions = await Future.wait(List.generate(5, (_) => submit(10)));
      expect(
        decisions.where((d) => d.disposition == AttemptDisposition.denied),
        hasLength(4),
      );
      expect(
        decisions.where((d) => d.disposition == AttemptDisposition.locked),
        hasLength(1),
      );
      expect(verificationCalls, 5);

      await db.close();
      db = await databaseFactoryFfi.openDatabase(path);
      final locked = await submit(309, match: true);
      expect(locked.disposition, AttemptDisposition.locked);
      expect(locked.replacement?.lockedUntil, const Duration(seconds: 310));
      final replay = await submit(310, sequence: 5, match: true);
      expect(replay.disposition, AttemptDisposition.replay);
      expect(verificationCalls, 5);
      final expired = await submit(310, match: true);
      expect(expired.disposition, AttemptDisposition.matched);
      expect(expired.replacement?.consecutiveFailures, 0);
      expect(expired.replacement?.lockedUntil, isNull);
      expect(await db.query('fixture_audit'), hasLength(7));
    },
  );

  test('lock starts when the fifth verification completes', () async {
    final state = AttemptState(
      authorityTime: _time(10),
      lastSequence: 4,
      consecutiveFailures: 4,
    );
    final decision = await VerificationAttempts.record(
      state: state,
      time: _time(12),
      sequence: 5,
      verify: () => (matched: false, completedAt: _time(18)),
    );
    expect(decision.replacement?.lockedUntil, const Duration(seconds: 318));
    final changedEpoch = await VerificationAttempts.record(
      state: state,
      time: _time(12),
      sequence: 5,
      verify: () => (matched: true, completedAt: _time(18, epoch: 'new-epoch')),
    );
    expect(changedEpoch.disposition, AttemptDisposition.invalidAuthorityState);
    expect(changedEpoch.replacement, isNull);
  });

  group('protected grant binding without a running verifier', () {
    late TrainingSession session;
    late ProtectedGrantScope scope;

    setUp(() {
      session = TrainingSession.daily(
        'synthetic-reception',
        organizationId: TrainingSession.trainingOrganization,
        branchId: TrainingSession.primaryBranch,
        installation: Object(),
      );
      scope = (
        session: session,
        sessionRevision: session.revision,
        organization: session.organizationId,
        branch: session.branchId,
        device: 'fixture-device',
        operation: TrainingOperation.finance,
        resource: 'fixture-module',
      );
    });
    tearDown(() => session.dispose());

    ProtectedGrantBinding binding(
      VerificationCredential credential, {
      ProtectedGrantScope? target,
    }) => ProtectedGrantBinding(
      authorityId: 'fixture-authority',
      verifiedPrincipal: 'fixture-verified-principal',
      credential: credential,
      credentialRevision: 3,
      scope: target ?? scope,
      issuedAt: _time(10),
      lastAuthorizedActivity: const Duration(seconds: 20),
      expiresAt: const Duration(seconds: 400),
    );

    bool matches(
      ProtectedGrantBinding value, {
      ProtectedGrantScope? request,
      int tick = 25,
      String epoch = _epoch,
      String authority = 'fixture-authority',
      int credentialRevision = 3,
      bool revoked = false,
      bool consumed = false,
      VerificationMode mode = VerificationMode.online,
    }) => value.matches(
      request: request ?? scope,
      activeAuthorityId: authority,
      time: _time(tick, epoch: epoch),
      mode: mode,
      currentCredentialRevision: credentialRevision,
      revoked: revoked,
      consumed: consumed,
    );

    test(
      'branch-local authority works; isolated, idle and expired grants fail',
      () {
        final grant = binding(VerificationCredential.administrative);
        expect(matches(grant, mode: VerificationMode.branchLocal), isTrue);
        expect(matches(grant, mode: VerificationMode.isolated), isFalse);
        expect(matches(grant, tick: 319), isTrue);
        expect(matches(grant, tick: 320), isFalse);
        expect(matches(grant, tick: 400), isFalse);
        expect(matches(grant, tick: 19), isFalse);
        expect(matches(grant, authority: 'other-authority'), isFalse);
        expect(matches(grant, epoch: 'other-generation'), isFalse);
        expect(matches(grant, credentialRevision: 4), isFalse);
        expect(matches(grant, revoked: true), isFalse);
        expect(matches(grant, consumed: true), isFalse);
      },
    );

    test(
      'module access cannot substitute for clinical or sensitive finance access',
      () {
        final admin = binding(VerificationCredential.administrative);
        final clinician = binding(VerificationCredential.clinical);
        expect(matches(clinician), isFalse);
        final clinicalScope = (
          session: session,
          sessionRevision: scope.sessionRevision,
          organization: scope.organization,
          branch: scope.branch,
          device: scope.device,
          operation: TrainingOperation.clinicalApprove,
          resource: 'fixture-clinical-resource',
        );
        expect(
          matches(
            binding(
              VerificationCredential.administrative,
              target: clinicalScope,
            ),
            request: clinicalScope,
          ),
          isFalse,
        );
        final clinical = binding(
          VerificationCredential.clinical,
          target: clinicalScope,
        );
        expect(matches(clinical, request: clinicalScope), isTrue);
        expect(
          matches(clinical, request: clinicalScope, consumed: true),
          isFalse,
        );
        expect(matches(clinical, request: clinicalScope, tick: 400), isFalse);
        final sensitive = (
          session: session,
          sessionRevision: scope.sessionRevision,
          organization: scope.organization,
          branch: scope.branch,
          device: scope.device,
          operation: TrainingOperation.sensitiveFinance,
          resource: scope.resource,
        );
        expect(matches(admin, request: sensitive), isFalse);
      },
    );

    test('branch, device, resource and actual session must remain bound', () {
      final grant = binding(VerificationCredential.administrative);
      final replacement = TrainingSession.daily(
        session.actorId,
        organizationId: session.organizationId,
        branchId: session.branchId,
        installation: Object(),
      );
      addTearDown(replacement.dispose);
      ProtectedGrantScope candidate({
        String? branch,
        String? device,
        String? resource,
        TrainingSession? employee,
      }) => (
        session: employee ?? session,
        sessionRevision: scope.sessionRevision,
        organization: scope.organization,
        branch: branch ?? scope.branch,
        device: device ?? scope.device,
        operation: scope.operation,
        resource: resource ?? scope.resource,
      );
      expect(matches(grant, request: candidate(branch: 'branch-b')), isFalse);
      expect(
        matches(grant, request: candidate(device: 'other-device')),
        isFalse,
      );
      expect(
        matches(grant, request: candidate(resource: 'other-resource')),
        isFalse,
      );
      expect(
        matches(grant, request: candidate(employee: replacement)),
        isFalse,
      );
      session.loseContext();
      expect(matches(grant), isFalse);
      session.restoreOriginalContext();
      expect(matches(grant), isFalse);
      session.invalidateAuthorization();
      expect(matches(grant), isFalse);
    });
  });
}
