import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/registration/data/sqlite_registration_repository.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import 'fixtures/v3_database.dart';

void main() {
  sqfliteFfiInit();
  for (final failure in [false, true]) {
    test(
      'independent v3 fixture: v4 migration ${failure ? 'rollback' : 'preservation and fail-closed runtime'}',
      () async {
        final directory = await Directory.systemTemp.createTemp(
          'snowy_v3_m12_',
        );
        final path = '${directory.path}/fixture.sqlite';
        final before = await v3Fixture(path, failV4: failure);
        final store = LocalDatabase(
          path: path,
          factory: databaseFactoryFfi,
          syntheticTraining: true,
        );
        addTearDown(() async {
          await store.close();
          await directory.delete(recursive: true);
        });
        Database db;
        if (failure) {
          await expectLater(store.database, throwsA(isA<DatabaseException>()));
          db = await databaseFactoryFfi.openDatabase(
            path,
            options: OpenDatabaseOptions(),
          );
          expect(await db.getVersion(), 3);
          expect(
            await db.rawQuery(
              "SELECT name FROM sqlite_master WHERE name IN ('training_runtime','synthetic_patients','registration_operations','registration_audit')",
            ),
            isEmpty,
          );
        } else {
          db = await store.database;
          expect(await db.getVersion(), LocalDatabase.version);
          expect(
            (await db.query('training_runtime')).single['synthetic_eligible'],
            0,
          );
          expect(await db.query('synthetic_patients'), isEmpty);
          await expectLater(
            SqliteRegistrationRepository(store).searchLocal(''),
            throwsA(isA<RegistrationFailure>()),
          );
          expect(await db.query('registration_operations'), isEmpty);
        }
        for (final entry in before.entries) {
          final order = entry.key == 'counters'
              ? 'name'
              : entry.key == 'local_branch_context'
              ? 'singleton'
              : entry.key == 'patient_context'
              ? 'patient_id'
              : 'id';
          expect(
            await db.query(entry.key, orderBy: order),
            entry.value,
            reason: entry.key,
          );
        }
        expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
        expect(
          (await db.rawQuery('PRAGMA integrity_check')).single.values.single,
          'ok',
        );
        if (failure) await db.close();
        await store.close();
        final backup = await databaseFactoryFfi.openDatabase(
          '$path.v3-backup',
          options: OpenDatabaseOptions(readOnly: true),
        );
        expect(await backup.getVersion(), 3);
        expect(
          await backup.query('patients', orderBy: 'id'),
          before['patients'],
        );
        await backup.close();
      },
    );
  }
}
