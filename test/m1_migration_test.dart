import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/patients/data/sqlite_patient_repository.dart';
import 'package:snowy_clinic/features/patients/domain/patient_input.dart';
import 'package:snowy_clinic/features/training/data/sqlite_training_repository.dart';
import 'fixtures/historical_database.dart';

void main() {
  sqfliteFfiInit();
  late Directory directory;
  late LocalDatabase store;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('snowy_m11_');
    store = LocalDatabase(
      path: '${directory.path}/fixture.sqlite',
      factory: databaseFactoryFfi,
      syntheticTraining: true,
    );
  });
  tearDown(() async {
    await store.close();
    await directory.delete(recursive: true);
  });

  test(
    'fresh v3 creates additive schema, unknown seed origins and no implicit selection',
    () async {
      final db = await store.database;
      expect(await db.getVersion(), LocalDatabase.version);
      expect(await db.query('patients'), hasLength(4));
      expect(await db.query('visits'), hasLength(4));
      expect(await db.query('appointments'), hasLength(3));
      expect(await db.query('local_branch_context'), isEmpty);
      expect(await db.query('organizations'), hasLength(1));
      expect(await db.query('branches'), hasLength(2));
      expect(
        (await db.query('patient_context')).every(
          (r) =>
              r['provenance'] == 'UNKNOWN' &&
              r['organization_id'] == null &&
              r['origin_branch_id'] == null,
        ),
        isTrue,
      );
      final training = SqliteTrainingRepository(store);
      await expectLater(training.searchLocal(''), throwsStateError);
      await training.selectBranch(
        (await training.branches()).singleWhere(
          (b) => b.id == 'training-branch',
        ),
      );
      expect(
        (await db.query(
          'patient_context',
        )).every((r) => r['origin_branch_id'] == null),
        isTrue,
      );
      await store.close();
      expect((await training.selectedBranch())!.id, 'training-branch');
      expect(await (await store.database).query('patients'), hasLength(4));
    },
  );

  for (final version in [1, 2]) {
    test(
      'independent v$version fixture upgrades to v3 preserving every legacy value and counter',
      () async {
        final before = await historicalFixture(store.path!, version);
        final db = await store.database;
        expect(await db.getVersion(), LocalDatabase.version);
        for (final entry in before.entries) {
          expect(
            await db.query(
              entry.key,
              orderBy: entry.key == 'counters' ? 'name' : 'id',
            ),
            entry.value,
            reason: entry.key,
          );
        }
        expect(
          (await db.rawQuery(
            "SELECT name FROM sqlite_master WHERE type = 'index' AND name IN ('patients_name', 'patient_context_origin')",
          )),
          hasLength(2),
        );
        final training = SqliteTrainingRepository(store);
        await training.selectBranch((await training.branches()).single);
        final contexts = await db.query('patient_context');
        expect(contexts, hasLength(2));
        expect(
          contexts.every(
            (r) =>
                r['provenance'] == 'UNKNOWN' &&
                r['organization_id'] == null &&
                r['origin_branch_id'] == null,
          ),
          isTrue,
        );
        final repo = SqlitePatientRepository(store);
        final created = await repo.create(
          const PatientInput(fullName: 'مريض تدريب جديد'),
        );
        expect(created.fileNumber, 'SN-8701');
        final origin = (await db.query(
          'patient_context',
          where: 'patient_id = ?',
          whereArgs: [created.id],
        )).single;
        expect(origin['provenance'], 'TRAINING_ORIGIN');
        expect(origin['origin_branch_id'], 'training-branch');
        expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
        expect(
          (await db.rawQuery('PRAGMA integrity_check')).single.values.single,
          'ok',
        );
        await store.close();
        expect(await repo.getPatients(), hasLength(3));
        expect(
          (await repo.getPatient('legacy/non-uuid'))!.phone,
          '٠١٠ (١٢٣٤)-٥٦٧٨',
        );
        expect(await repo.getVisits('legacy/non-uuid'), hasLength(1));
        expect(await repo.getAppointments(), hasLength(1));
        final backup = await databaseFactoryFfi.openDatabase(
          '${store.path!}.pre-upgrade',
          options: OpenDatabaseOptions(readOnly: true),
        );
        expect(await backup.getVersion(), version);
        expect(
          await backup.query('patients', orderBy: 'id'),
          before['patients'],
        );
        await backup.close();
      },
    );
    test(
      'v$version mid-migration failure atomically rolls back schema, version and data',
      () async {
        final before = await historicalFixture(
          store.path!,
          version,
          failMigration: true,
        );
        await expectLater(store.database, throwsA(isA<DatabaseException>()));
        final raw = await databaseFactoryFfi.openDatabase(
          store.path!,
          options: OpenDatabaseOptions(),
        );
        expect(await raw.getVersion(), version);
        expect(
          await raw.rawQuery(
            "SELECT name FROM sqlite_master WHERE name IN ('organizations', 'local_branch_context', 'patient_context')",
          ),
          isEmpty,
        );
        expect(
          await raw.rawQuery(
            "SELECT name FROM sqlite_master WHERE name = 'patients_name'",
          ),
          hasLength(version == 1 ? 0 : 1),
        );
        for (final entry in before.entries) {
          expect(
            await raw.query(
              entry.key,
              orderBy: entry.key == 'counters' ? 'name' : 'id',
            ),
            entry.value,
          );
        }
        expect(
          (await raw.rawQuery('PRAGMA integrity_check')).single.values.single,
          'ok',
        );
        await raw.close();
      },
    );
  }

  test(
    'new relationships reject missing, mismatched and falsely attributed legacy provenance',
    () async {
      final db = await store.database;
      for (final row in [
        {'patient_id': 'missing', 'provenance': 'UNKNOWN', 'recorded_at': 'x'},
        {
          'patient_id': 'seed-patient-1',
          'organization_id': 'training-org',
          'origin_branch_id': 'training-branch',
          'provenance': 'UNKNOWN',
          'recorded_at': 'x',
        },
        {
          'patient_id': 'seed-patient-1',
          'organization_id': 'training-org',
          'origin_branch_id': 'missing',
          'provenance': 'TRAINING_ORIGIN',
          'recorded_at': 'x',
        },
      ]) {
        await expectLater(
          db.update(
            'patient_context',
            row,
            where: 'patient_id = ?',
            whereArgs: ['seed-patient-1'],
          ),
          throwsA(isA<DatabaseException>()),
        );
      }
      await db.insert('organizations', {
        'id': 'other',
        'display_name': 'other training',
        'is_training': 1,
      });
      await expectLater(
        db.insert('local_branch_context', {
          'singleton': 1,
          'branch_id': 'training-branch',
          'organization_id': 'other',
          'is_training': 1,
        }),
        throwsA(isA<DatabaseException>()),
      );
      await expectLater(
        db.delete('patients', where: 'id = ?', whereArgs: ['seed-patient-1']),
        throwsA(isA<DatabaseException>()),
      );
      final repo = SqlitePatientRepository(store);
      final before = (await db.query('counters')).single['value'];
      await db.execute(
        "CREATE TRIGGER fail_origin BEFORE INSERT ON patient_context BEGIN SELECT RAISE(ABORT, 'synthetic origin failure'); END",
      );
      await expectLater(
        repo.create(const PatientInput(fullName: 'فشل ذري')),
        throwsA(isA<DatabaseException>()),
      );
      expect(await db.query('patients'), hasLength(4));
      expect((await db.query('counters')).single['value'], before);
    },
  );
}
