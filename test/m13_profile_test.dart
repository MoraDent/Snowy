import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/registration/data/sqlite_registration_repository.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import 'package:snowy_clinic/features/patients/data/sqlite_patient_repository.dart';
import 'package:snowy_clinic/features/patients/domain/patient_input.dart';
import 'package:snowy_clinic/features/administrative_profile/domain/administrative_profile_repository.dart';
import 'package:snowy_clinic/features/administrative_profile/cubit/administrative_profile_cubit.dart';

class ControlledAdministrativeReads implements AdministrativeProfileRepository {
  @override
  bool get canReadAdministrativeProfile => true;
  final calls = <String, Completer<AdministrativeReadResult>>{};
  @override
  Future<AdministrativeReadResult> readAdministrativeProfile(
    String reference,
  ) => (calls[reference] = Completer<AdministrativeReadResult>()).future;
}

void main() {
  sqfliteFfiInit();
  late Directory directory;
  late LocalDatabase store;
  late SqliteRegistrationRepository creator, reader;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('snowy_m13_');
    store = LocalDatabase(
      path: '${directory.path}/synthetic.sqlite',
      factory: databaseFactoryFfi,
      syntheticTraining: true,
    );
    creator = SqliteRegistrationRepository(store);
    reader = SqliteRegistrationRepository(store, actorId: 'admin-reader');
    await creator.selectBranch((await creator.branches()).single);
  });
  tearDown(() async {
    await store.close();
    await directory.delete(recursive: true);
  });
  Future<String> register({
    String fixtureId = 'independent-new',
    String operationId = 'profile-op',
  }) async {
    final f = TrainingEvidenceFixture.cases.singleWhere(
      (f) => f.id == fixtureId,
    );
    final op = await creator.prepare(operationId, f.input, f.id);
    if (op.reviewId != null)
      await SqliteRegistrationRepository(store, actorId: 'reviewer').review(
        op.reviewId!,
        op.revision,
        ReviewDecision.reviewed,
        ReviewReason.distinctSynthetic,
      );
    return (await creator.complete(op.id)).resultReference!;
  }

  test(
    'administrative profile DTO has exactly four allowlisted data fields',
    () async {
      final text = await File(
        'lib/features/administrative_profile/domain/administrative_profile_repository.dart',
      ).readAsString();
      final body = text
          .split('class AdministrativeProfile {')[1]
          .split('enum AdministrativeReadStatus')[0];
      final fields = RegExp(
        r'final\s+([\w?]+)\s+(\w+)\s*;',
      ).allMatches(body).map((m) => '${m[1]} ${m[2]}').toList();
      expect(fields, [
        'String name',
        'String reference',
        'int? birthYear',
        'String? phoneLastFour',
      ]);
    },
  );
  test(
    'authorized read returns minimal stored demographics and auditable separate grant',
    () async {
      final reference = await register();
      final result = await reader.readAdministrativeProfile(reference);
      expect(result.status, AdministrativeReadStatus.ready);
      expect(result.profile!.name, 'هنا مصطفى تدريب');
      expect(result.profile!.reference, 'SN-1005');
      expect(result.profile!.birthYear, 1991);
      expect(result.profile!.phoneLastFour, '0001');
      final db = await store.database;
      expect(await db.getVersion(), LocalDatabase.version);
      expect(
        (await db.query(
          'registration_audit',
          where: 'action = ?',
          whereArgs: ['administrative_profile_read'],
        )).single['actor_id'],
        'admin-reader',
      );
      expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
    },
  );
  test(
    'default, registration, review, alternate, search and unknown actors deny reads before disclosing existence',
    () async {
      final reference = await register();
      for (final actor in [
        'reception',
        'reviewer',
        'alternate',
        'observer',
        'untrusted',
        'made-up-admin',
      ]) {
        final repo = SqliteRegistrationRepository(store, actorId: actor);
        expect(repo.canReadAdministrativeProfile, false);
        for (final target in [reference, 'missing']) {
          final result = await repo.readAdministrativeProfile(target);
          expect(
            result.status,
            AdministrativeReadStatus.permissionDenied,
            reason: actor,
          );
          expect(result.profile, isNull);
        }
      }
      expect(
        SqliteRegistrationRepository(store).canReadAdministrativeProfile,
        false,
      );
    },
  );
  test(
    'read grant never confers registration, routine review or legacy full-data rights',
    () async {
      expect(reader.canRegister, false);
      expect(reader.canReview, false);
      await expectLater(
        reader.operations(),
        throwsA(isA<RegistrationFailure>()),
      );
      await expectLater(
        reader.reviewQueue(),
        throwsA(isA<RegistrationFailure>()),
      );
      final f = TrainingEvidenceFixture.cases.first;
      await expectLater(
        reader.prepare('denied', f.input, f.id),
        throwsA(isA<RegistrationFailure>()),
      );
      final legacy = SqlitePatientRepository(store, allowLegacyAccess: false);
      await expectLater(
        legacy.getPatient('seed-patient-1'),
        throwsA(isA<PatientFailure>()),
      );
      await expectLater(
        legacy.getVisits('seed-patient-1'),
        throwsA(isA<PatientFailure>()),
      );
    },
  );
  test(
    'unknown seed identity and missing or untagged records return no profile data',
    () async {
      final unresolved = await reader.readAdministrativeProfile('SN-1001');
      expect(unresolved.status, AdministrativeReadStatus.identityUnresolved);
      expect(unresolved.profile, isNull);
      final private = await SqlitePatientRepository(
        store,
      ).create(const PatientInput(fullName: 'سجل صناعي خارج النطاق'));
      for (final ref in ['missing', private.fileNumber, "' OR 1=1 --"]) {
        final result = await reader.readAdministrativeProfile(ref);
        expect(result.status, AdministrativeReadStatus.notFound);
        expect(result.profile, isNull);
      }
    },
  );
  test(
    'selecting a candidate does not resolve its persisted identity',
    () async {
      final candidate = (await reader.searchLocal('SN-1001')).single;
      expect(
        (await reader.readAdministrativeProfile(candidate.reference)).status,
        AdministrativeReadStatus.identityUnresolved,
      );
      expect(
        (await (await store.database).query(
          'patient_context',
          where: 'patient_id = ?',
          whereArgs: ['seed-patient-1'],
        )).single['provenance'],
        'UNKNOWN',
      );
    },
  );
  test(
    'duplicate review approval alone grants neither a profile nor clinical access',
    () async {
      final f = TrainingEvidenceFixture.cases.singleWhere(
        (f) => f.id == 'shared-phone',
      );
      final held = await creator.prepare('held', f.input, f.id);
      final reviewer = SqliteRegistrationRepository(store, actorId: 'reviewer');
      await reviewer.review(
        held.reviewId!,
        0,
        ReviewDecision.reviewed,
        ReviewReason.distinctSynthetic,
      );
      expect(
        (await reader.readAdministrativeProfile('SN-1001')).status,
        AdministrativeReadStatus.identityUnresolved,
      );
      expect(
        (await reader.readAdministrativeProfile(held.id)).status,
        AdministrativeReadStatus.notFound,
      );
      final committed = await creator.complete(held.id);
      expect(
        (await reader.readAdministrativeProfile(
          committed.resultReference!,
        )).status,
        AdministrativeReadStatus.ready,
      );
      expect(
        (await reviewer.readAdministrativeProfile(
          committed.resultReference!,
        )).status,
        AdministrativeReadStatus.permissionDenied,
      );
    },
  );
  test(
    'administrative read cannot expose linked clinical content or full phone',
    () async {
      final reference = await register();
      final db = await store.database;
      final patientId = (await db.query(
        'patients',
        columns: ['id'],
        where: 'file_number = ?',
        whereArgs: [reference],
      )).single['id'];
      await db.insert('visits', {
        'id': 'secret-visit',
        'patient_id': patientId,
        'date': '2026-01-01',
        'title': 'SYNTHETIC PRIVATE CLINICAL NOTE',
        'created_at': 'x',
        'updated_at': 'x',
      });
      final dto = (await reader.readAdministrativeProfile(reference)).profile!;
      expect(dto.phoneLastFour, '0001');
      expect(dto.name, isNot(contains('PRIVATE')));
      expect(dto.phoneLastFour, isNot('01077770001'));
    },
  );
  for (final changed in ['identity', 'policy', 'origin', 'review']) {
    test(
      'changed $changed binding cannot inherit old synthetic identity clearance',
      () async {
        final reference = await register(
          fixtureId: changed == 'review' ? 'shared-phone' : 'independent-new',
        );
        final db = await store.database;
        final patientId = (await db.query(
          'patients',
          columns: ['id'],
          where: 'file_number = ?',
          whereArgs: [reference],
        )).single['id'];
        switch (changed) {
          case 'identity':
            await db.update(
              'patients',
              {'full_name': 'تغيير هوية صناعي'},
              where: 'id = ?',
              whereArgs: [patientId],
            );
          case 'policy':
            await db.update(
              'registration_operations',
              {'policy_version': 'unconfigured'},
              where: 'id = ?',
              whereArgs: ['profile-op'],
            );
          case 'origin':
            await db.update(
              'patient_context',
              {
                'provenance': 'UNKNOWN',
                'organization_id': null,
                'origin_branch_id': null,
              },
              where: 'patient_id = ?',
              whereArgs: [patientId],
            );
          case 'review':
            await db.update(
              'identity_reviews',
              {'state': 'escalated'},
              where: 'operation_id = ?',
              whereArgs: ['profile-op'],
            );
        }
        final result = await reader.readAdministrativeProfile(reference);
        expect(result.status, AdministrativeReadStatus.identityUnresolved);
        expect(result.profile, isNull);
      },
    );
  }
  test(
    'foreign branch or ineligible dataset cannot disclose an administrative profile',
    () async {
      final reference = await register();
      final db = await store.database;
      await db.insert('organizations', {
        'id': 'foreign',
        'display_name': 'foreign fixture',
        'is_training': 1,
      });
      await db.insert('branches', {
        'id': 'foreign',
        'organization_id': 'foreign',
        'display_name': 'foreign fixture',
      });
      await db.update('local_branch_context', {
        'organization_id': 'foreign',
        'branch_id': 'foreign',
      });
      expect(
        (await reader.readAdministrativeProfile(reference)).status,
        AdministrativeReadStatus.contextUnavailable,
      );
      await db.update('local_branch_context', {
        'organization_id': 'training-org',
        'branch_id': 'training-branch',
      });
      await db.update('training_runtime', {'synthetic_eligible': 0});
      expect(
        (await reader.readAdministrativeProfile(reference)).status,
        AdministrativeReadStatus.permissionDenied,
      );
    },
  );
  test(
    'mandatory read-audit failure prevents returning protected data',
    () async {
      final reference = await register();
      await (await store.database).execute(
        "CREATE TRIGGER fail_profile_audit BEFORE INSERT ON registration_audit WHEN NEW.action = 'administrative_profile_read' BEGIN SELECT RAISE(ABORT, 'synthetic failure'); END",
      );
      final cubit = AdministrativeProfileCubit(reader);
      await cubit.load(reference);
      expect(cubit.state.phase, AdministrativeProfilePhase.error);
      expect(cubit.state.profile, isNull);
      await cubit.close();
    },
  );
  test(
    'profile data, original identity and access audit survive a new database connection',
    () async {
      final reference = await register();
      final first = (await reader.readAdministrativeProfile(
        reference,
      )).profile!;
      final path = store.path;
      await store.close();
      store = LocalDatabase(path: path, factory: databaseFactoryFfi);
      reader = SqliteRegistrationRepository(store, actorId: 'admin-reader');
      final second = (await reader.readAdministrativeProfile(
        reference,
      )).profile!;
      expect(
        [second.name, second.reference, second.birthYear, second.phoneLastFour],
        [first.name, first.reference, first.birthYear, first.phoneLastFour],
      );
      expect(
        (await (await store.database).query(
          'registration_audit',
          where: 'action = ?',
          whereArgs: ['administrative_profile_read'],
        )),
        hasLength(2),
      );
    },
  );
  test(
    'Cubit clears stale profile data for loading, denial/error and out-of-order responses',
    () async {
      final repo = ControlledAdministrativeReads();
      final cubit = AdministrativeProfileCubit(repo);
      const profile = AdministrativeProfile(
        name: 'اسم صناعي',
        reference: 'SN-1005',
        phoneLastFour: '0001',
      );
      final first = cubit.load('first');
      repo.calls['first']!.complete(
        const AdministrativeReadResult.ready(profile),
      );
      await first;
      expect(cubit.state.profile, profile);
      final older = cubit.load('older');
      expect(cubit.state.profile, isNull);
      final newer = cubit.load('newer');
      repo.calls['newer']!.complete(
        const AdministrativeReadResult.permissionDenied(),
      );
      await newer;
      repo.calls['older']!.complete(
        const AdministrativeReadResult.ready(profile),
      );
      await older;
      expect(cubit.state.phase, AdministrativeProfilePhase.permissionDenied);
      expect(cubit.state.profile, isNull);
      final failure = cubit.load('failure');
      repo.calls['failure']!.completeError(StateError('synthetic failure'));
      await failure;
      expect(cubit.state.phase, AdministrativeProfilePhase.error);
      expect(cubit.state.profile, isNull);
      final closing = cubit.load('closing');
      await cubit.close();
      repo.calls['closing']!.complete(
        const AdministrativeReadResult.ready(profile),
      );
      await closing;
    },
  );
}
