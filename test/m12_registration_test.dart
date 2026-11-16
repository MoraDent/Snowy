import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/patients/domain/patient_input.dart';
import 'package:snowy_clinic/features/patients/data/sqlite_patient_repository.dart';
import 'package:snowy_clinic/features/registration/data/sqlite_registration_repository.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import 'package:snowy_clinic/features/registration/cubit/registration_cubit.dart';

class LostAckRepository extends SqliteRegistrationRepository {
  LostAckRepository(super.store);
  @override
  Future<RegistrationView> complete(String id) async {
    await super.complete(id);
    throw StateError('synthetic lost acknowledgement');
  }
}

class DelayedRegistrationRepository extends SqliteRegistrationRepository {
  DelayedRegistrationRepository(super.store);
  final pending = Completer<void>();
  int calls = 0;
  @override
  Future<RegistrationView> prepare(
    String id,
    PatientInput input,
    String evidence,
  ) async {
    calls++;
    await pending.future;
    return super.prepare(id, input, evidence);
  }
}

void main() {
  sqfliteFfiInit();
  late Directory directory;
  late LocalDatabase store;
  late SqliteRegistrationRepository reception, reviewer, alternate;
  TrainingEvidenceFixture getFixture(String id) =>
      TrainingEvidenceFixture.cases.singleWhere((f) => f.id == id);
  Future<RegistrationView> prepare(String id, String fixture) {
    final f = getFixture(fixture);
    return reception.prepare(id, f.input, f.id);
  }

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('snowy_m12_');
    store = LocalDatabase(
      path: '${directory.path}/training.sqlite',
      factory: databaseFactoryFfi,
      syntheticTraining: true,
    );
    reception = SqliteRegistrationRepository(store);
    reviewer = SqliteRegistrationRepository(store, actorId: 'reviewer');
    alternate = SqliteRegistrationRepository(store, actorId: 'alternate');
    await reception.selectBranch((await reception.branches()).single);
  });
  tearDown(() async {
    await store.close();
    await directory.delete(recursive: true);
  });
  Future<int> patientCount() async =>
      (await (await store.database).query('patients')).length;

  test(
    'valid fixture registers locally with atomic provenance, counter and minimal audit',
    () async {
      final prepared = await prepare('valid', 'independent-new');
      expect(prepared.status, 'ready');
      expect(await patientCount(), 4);
      final result = await reception.complete(prepared.id);
      expect(result.status, 'committed');
      expect(result.resultReference, 'SN-1005');
      expect(result.proposed.phoneLastFour, '0001');
      expect(result.proposed.birthYear, 1991);
      final db = await store.database;
      expect(
        await db.query(
          'patient_context',
          where: 'provenance = ?',
          whereArgs: ['TRAINING_ORIGIN'],
        ),
        hasLength(1),
      );
      expect(await db.query('synthetic_patients'), hasLength(5));
      final audit = await reception.audit(result.id);
      expect(audit.map((e) => e.action), [
        'registration_prepared',
        'registration_committed',
      ]);
      final raw = (await db.query('registration_audit')).toString();
      expect(
        raw,
        isNot(contains(getFixture('independent-new').input.fullName)),
      );
      expect(raw, isNot(contains('01077770001')));
      expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      expect(
        (await db.rawQuery('PRAGMA integrity_check')).single.values.single,
        'ok',
      );
    },
  );
  test(
    'invalid fields never persist operations or allocate a file number',
    () async {
      for (final input in [
        const PatientInput(fullName: ' '),
        const PatientInput(fullName: 'اختبار', phone: 'wrong'),
        PatientInput(fullName: 'اختبار', dateOfBirth: DateTime(3000)),
      ]) {
        await expectLater(
          reception.prepare('bad', input, 'unconfigured'),
          throwsA(isA<PatientFailure>()),
        );
      }
      expect(await reception.operations(), isEmpty);
      expect(await patientCount(), 4);
      expect(
        (await (await store.database).query('counters')).single['value'],
        1004,
      );
    },
  );
  test(
    'concurrent same-operation submissions and completions produce exactly one patient',
    () async {
      final requests = await Future.wait(
        List.generate(8, (_) => prepare('same', 'independent-new')),
      );
      expect(requests.map((o) => o.id).toSet(), {'same'});
      final results = await Future.wait(
        List.generate(8, (_) => reception.complete('same')),
      );
      expect(results.map((o) => o.resultReference).toSet(), {'SN-1005'});
      expect(await patientCount(), 5);
      expect(
        (await reception.audit(
          'same',
        )).where((e) => e.action == 'registration_committed'),
        hasLength(1),
      );
    },
  );
  test(
    'new transport IDs for the identical fixture intent recover a single canonical operation',
    () async {
      final requests = await Future.wait(
        List.generate(8, (i) => prepare('transport-$i', 'independent-new')),
      );
      expect(requests.map((o) => o.id).toSet(), hasLength(1));
      for (final request in requests) {
        await reception.complete(request.id);
      }
      expect(await reception.operations(), hasLength(1));
      expect(await patientCount(), 5);
      final repeated = await prepare('after-restart-new-id', 'independent-new');
      expect(repeated.status, 'committed');
      expect(repeated.resultReference, 'SN-1005');
    },
  );
  test(
    'interrupted prepared operation survives a new connection and resumes with immutable payload',
    () async {
      await prepare('interrupted', 'independent-new');
      final path = store.path;
      await store.close();
      store = LocalDatabase(
        path: path,
        factory: databaseFactoryFfi,
      ); // no new seed/certification
      reception = SqliteRegistrationRepository(store);
      final resumed = (await reception.operations()).single;
      expect(resumed.id, 'interrupted');
      expect(resumed.status, 'ready');
      expect((await reception.selectedBranch())!.id, 'training-branch');
      expect((await reception.complete(resumed.id)).resultReference, 'SN-1005');
      await expectLater(
        reception.prepare(
          'interrupted',
          const PatientInput(fullName: 'تغيير غير مسموح'),
          'unconfigured',
        ),
        throwsA(isA<RegistrationFailure>()),
      );
      expect(await patientCount(), 5);
    },
  );
  test(
    'committed but unacknowledged outcome reconciles without another patient',
    () async {
      final cubit = RegistrationCubit(LostAckRepository(store));
      final f = getFixture('independent-new');
      await cubit.submit(f.input, f.id);
      expect(cubit.state.phase, RegistrationPhase.unknown);
      expect(await patientCount(), 5);
      await cubit.submit(f.input, f.id);
      expect(await patientCount(), 5);
      await cubit.load();
      expect(cubit.state.phase, RegistrationPhase.ready);
      expect(cubit.state.current!.status, 'committed');
      final id = cubit.state.current!.id;
      await store.close();
      expect((await reception.complete(id)).resultReference, 'SN-1005');
      expect(await patientCount(), 5);
      await cubit.close();
    },
  );
  test(
    'Cubit suppresses double clicks while preparation is interrupted',
    () async {
      final delayed = DelayedRegistrationRepository(store);
      final cubit = RegistrationCubit(delayed);
      final f = getFixture('independent-new');
      final first = cubit.submit(f.input, f.id);
      await cubit.submit(f.input, f.id);
      expect(delayed.calls, 1);
      expect(cubit.state.phase, RegistrationPhase.saving);
      delayed.pending.complete();
      await first;
      expect(cubit.state.current!.status, 'committed');
      await cubit.submit(f.input, f.id);
      expect(await patientCount(), 5);
      await cubit.close();
    },
  );
  test(
    'audit failure rolls back patient, counter, provenance and outcome together',
    () async {
      await prepare('atomic', 'independent-new');
      final db = await store.database;
      await db.execute(
        "CREATE TRIGGER fail_audit BEFORE INSERT ON registration_audit WHEN NEW.action = 'registration_committed' BEGIN SELECT RAISE(ABORT, 'synthetic audit failure'); END",
      );
      await expectLater(
        reception.complete('atomic'),
        throwsA(isA<DatabaseException>()),
      );
      expect(await patientCount(), 4);
      expect((await db.query('counters')).single['value'], 1004);
      expect((await reception.operations()).single.status, 'ready');
      expect(
        await db.query(
          'patient_context',
          where: 'provenance = ?',
          whereArgs: ['TRAINING_ORIGIN'],
        ),
        isEmpty,
      );
      await db.execute('DROP TRIGGER fail_audit');
      expect((await reception.complete('atomic')).resultReference, 'SN-1005');
    },
  );
  test('prepare audit failure leaves no partial durable request', () async {
    final db = await store.database;
    await db.execute(
      "CREATE TRIGGER fail_prepare BEFORE INSERT ON registration_audit BEGIN SELECT RAISE(ABORT, 'synthetic failure'); END",
    );
    await expectLater(
      prepare('no-partial', 'shared-phone'),
      throwsA(isA<DatabaseException>()),
    );
    expect(await db.query('registration_operations'), isEmpty);
    expect(await db.query('identity_reviews'), isEmpty);
  });
  test(
    'shared phone is only a candidate and unresolved review blocks ordinary registration',
    () async {
      final held = await prepare('duplicate', 'shared-phone');
      expect(held.status, 'held');
      expect(held.reviewState, 'pending');
      expect(held.candidates.map((c) => c.reference), contains('SN-1001'));
      expect(held.candidates.first.phoneLastFour, '0001');
      expect((await reception.complete(held.id)).status, 'held');
      expect(await patientCount(), 4);
      await expectLater(
        reception.review(
          held.reviewId!,
          0,
          ReviewDecision.reviewed,
          ReviewReason.distinctSynthetic,
        ),
        throwsA(isA<RegistrationFailure>()),
      );
      expect((await reviewer.reviewQueue()).single.reviewState, 'pending');
      expect(
        await (await store.database).query(
          'registration_audit',
          where: 'action = ?',
          whereArgs: ['denied'],
        ),
        hasLength(1),
      );
    },
  );
  test(
    'authorized alternate review does not confer create rights or auto-create a patient',
    () async {
      final held = await prepare('alternate', 'shared-phone');
      final reviewed = await alternate.review(
        held.reviewId!,
        held.revision,
        ReviewDecision.reviewed,
        ReviewReason.distinctSynthetic,
      );
      expect(reviewed.reviewState, 'reviewed');
      expect(await patientCount(), 4);
      await expectLater(
        alternate.complete(held.id),
        throwsA(isA<RegistrationFailure>()),
      );
      await expectLater(
        reviewer.prepare(
          'denied-create',
          getFixture('independent-new').input,
          'independent-new',
        ),
        throwsA(isA<RegistrationFailure>()),
      );
      expect((await reception.complete(held.id)).status, 'committed');
      expect(await patientCount(), 5);
      expect(
        (await reception.audit(
          held.id,
        )).any((e) => e.actor == 'alternate' && e.action == 'review_reviewed'),
        isTrue,
      );
    },
  );
  test(
    'rejected request remains blocked and decisions are durably auditable',
    () async {
      final held = await prepare('reject', 'shared-phone');
      await reviewer.review(
        held.reviewId!,
        0,
        ReviewDecision.rejected,
        ReviewReason.suspectedDuplicate,
      );
      await store.close();
      expect((await reception.complete(held.id)).status, 'held');
      expect(await patientCount(), 4);
      expect((await reviewer.reviewQueue()).single.reviewState, 'rejected');
      expect(
        (await reception.audit(held.id)).map((a) => a.action),
        contains('review_rejected'),
      );
    },
  );
  test(
    'reviewer-unavailable escalation allows only an equally authorized alternate',
    () async {
      final held = await prepare('escalate', 'shared-phone');
      await reviewer.review(
        held.reviewId!,
        0,
        ReviewDecision.escalated,
        ReviewReason.unavailableReviewer,
      );
      expect((await reception.complete(held.id)).status, 'held');
      await alternate.review(
        held.reviewId!,
        1,
        ReviewDecision.reviewed,
        ReviewReason.distinctSynthetic,
      );
      expect((await reception.complete(held.id)).status, 'committed');
    },
  );
  test(
    'review concurrency rejects stale decisions and changed candidate sets invalidate approval',
    () async {
      final held = await prepare('stale', 'shared-phone');
      await reviewer.review(
        held.reviewId!,
        0,
        ReviewDecision.reviewed,
        ReviewReason.distinctSynthetic,
      );
      await expectLater(
        alternate.review(
          held.reviewId!,
          0,
          ReviewDecision.rejected,
          ReviewReason.suspectedDuplicate,
        ),
        throwsA(isA<RegistrationFailure>()),
      );
      final extra = await SqlitePatientRepository(store).create(
        const PatientInput(fullName: 'مرشح صناعي آخر', phone: '01000000001'),
      );
      await (await store.database).insert('synthetic_patients', {
        'patient_id': extra.id,
      });
      final blocked = await reception.complete(held.id);
      expect(blocked.status, 'held');
      expect(blocked.reviewState, 'pending');
      expect(blocked.revision, 2);
      expect(blocked.candidates, hasLength(2));
    },
  );
  test(
    'dependent, modified, unknown and sensitive evidence cannot be cleared by routine review',
    () async {
      for (final fixtureId in ['dependent', 'sensitive']) {
        final held = await prepare(fixtureId, fixtureId);
        expect(held.reviewState, 'escalated');
        await expectLater(
          reviewer.review(
            held.reviewId!,
            0,
            ReviewDecision.reviewed,
            ReviewReason.distinctSynthetic,
          ),
          throwsA(isA<RegistrationFailure>()),
        );
        expect((await reception.complete(held.id)).status, 'held');
      }
      final modified = await reception.prepare(
        'modified',
        const PatientInput(fullName: 'مدخلات مختلفة'),
        'independent-new',
      );
      expect(modified.reviewState, 'escalated');
      expect(await patientCount(), 4);
    },
  );
  test(
    'new routes deny unknown actors, foreign contexts and untagged records',
    () async {
      final unknown = SqliteRegistrationRepository(
        store,
        actorId: 'made-up-admin',
      );
      await expectLater(
        unknown.searchLocal(''),
        throwsA(isA<RegistrationFailure>()),
      );
      await expectLater(
        unknown.reviewQueue(),
        throwsA(isA<RegistrationFailure>()),
      );
      final observer = SqliteRegistrationRepository(store, actorId: 'observer');
      await expectLater(
        observer.operations(),
        throwsA(isA<RegistrationFailure>()),
      );
      final private = await SqlitePatientRepository(store).create(
        const PatientInput(fullName: 'SYNTHETIC PRIVATE', phone: '01099999999'),
      );
      expect(await observer.searchLocal(private.fullName), isEmpty);
      final db = await store.database;
      await db.insert('organizations', {
        'id': 'foreign',
        'display_name': 'foreign synthetic',
        'is_training': 1,
      });
      await db.insert('branches', {
        'id': 'foreign-branch',
        'organization_id': 'foreign',
        'display_name': 'foreign',
      });
      await db.update('local_branch_context', {
        'organization_id': 'foreign',
        'branch_id': 'foreign-branch',
      });
      await expectLater(
        reception.operations(),
        throwsA(isA<RegistrationFailure>()),
      );
    },
  );
  test(
    'legacy full-data repository and all higher-risk actions are denied in runtime composition',
    () async {
      final denied = SqlitePatientRepository(store, allowLegacyAccess: false);
      for (final future in [
        denied.getPatients(),
        denied.getPatient('seed-patient-1'),
        denied.getVisits('seed-patient-1'),
        denied.getAppointments(),
        denied.create(const PatientInput(fullName: 'denied')),
        denied.update('seed-patient-1', const PatientInput(fullName: 'denied')),
      ]) {
        await expectLater(future, throwsA(isA<PatientFailure>()));
      }
      for (final action in UnsupportedIdentityAction.values) {
        await expectLater(
          reviewer.unsupported(action),
          throwsA(isA<RegistrationFailure>()),
        );
      }
      expect(await patientCount(), 4);
    },
  );
  test(
    'actual shared-form empty optional values retain the bound synthetic evidence case',
    () async {
      final f = getFixture('independent-new');
      final fromForm = PatientInput(
        fullName: f.input.fullName,
        phone: f.input.phone,
        dateOfBirth: f.input.dateOfBirth,
        address: '',
      );
      final operation = await reception.prepare('actual-form', fromForm, f.id);
      expect(operation.status, 'ready');
      expect((await reception.complete(operation.id)).status, 'committed');
    },
  );
  test(
    'disagreement cannot be cleared by routine alternate and a changed policy invalidates evidence',
    () async {
      final held = await prepare('disagree', 'shared-phone');
      await reviewer.review(
        held.reviewId!,
        0,
        ReviewDecision.escalated,
        ReviewReason.disagreement,
      );
      await expectLater(
        alternate.review(
          held.reviewId!,
          1,
          ReviewDecision.reviewed,
          ReviewReason.distinctSynthetic,
        ),
        throwsA(isA<RegistrationFailure>()),
      );
      expect((await reception.complete(held.id)).status, 'held');
      final ready = await prepare('policy', 'independent-new');
      await (await store.database).update(
        'registration_operations',
        {'policy_version': 'unconfigured-policy'},
        where: 'id = ?',
        whereArgs: [ready.id],
      );
      expect((await reception.complete(ready.id)).status, 'held');
      expect(await patientCount(), 4);
    },
  );
}
