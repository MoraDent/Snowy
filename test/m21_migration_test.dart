import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/registration/data/sqlite_registration_repository.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import 'fixtures/v4_database.dart';

class V4Adapter extends LocalDatabase {
  V4Adapter(this.old);
  final V4Snapshot old;
  @override
  Future<Database> get database => old.database;
}

void main() {
  sqfliteFfiInit();
  for (final fail in [false, true]) {
    test(
      'independent baseline v4 -> v5 ${fail ? 'rollback' : 'preservation and second reopen'}',
      () async {
        final dir = await Directory.systemTemp.createTemp('snowy_m21_v4_');
        final path = '${dir.path}/synthetic.sqlite';
        final old = V4Snapshot(
          path: path,
          factory: databaseFactoryFfi,
          syntheticTraining: true,
        );
        final db = await old.database;
        final creator = SqliteRegistrationRepository(V4Adapter(old));
        await creator.selectBranch((await creator.branches()).single);
        final f = TrainingEvidenceFixture.cases[1];
        final held = await creator.prepare('legacy-review-op', f.input, f.id);
        final reviewer = SqliteRegistrationRepository(
          V4Adapter(old),
          actorId: 'reviewer',
        );
        await reviewer.review(
          held.reviewId!,
          0,
          ReviewDecision.reviewed,
          ReviewReason.distinctSynthetic,
        );
        await creator.complete('legacy-review-op');
        const tables = [
          'patients',
          'appointments',
          'visits',
          'counters',
          'patient_context',
          'registration_operations',
          'identity_reviews',
          'registration_audit',
          'synthetic_patients',
          'local_branch_context',
        ];
        final before = <String, List<Map<String, Object?>>>{};
        for (final table in tables) {
          before[table] = await db.query(table);
        }
        if (fail)
          await db.execute('CREATE TABLE booking_audit (sentinel TEXT)');
        await old.close();
        await File(path).copy('$path.backup');
        expect(
          await File(path).readAsBytes(),
          await File('$path.backup').readAsBytes(),
        );
        final backup = await databaseFactoryFfi.openDatabase(
          '$path.backup',
          options: OpenDatabaseOptions(readOnly: true),
        );
        expect(await backup.getVersion(), 4);
        expect(await backup.rawQuery('PRAGMA foreign_key_check'), isEmpty);
        await backup.close();
        final current = LocalDatabase(path: path, factory: databaseFactoryFfi);
        try {
          if (fail) {
            await expectLater(
              current.database,
              throwsA(isA<DatabaseException>()),
            );
            final raw = await databaseFactoryFfi.openDatabase(path);
            expect(await raw.getVersion(), 4);
            expect(
              await raw.rawQuery(
                "SELECT name FROM sqlite_master WHERE name = 'training_bookings'",
              ),
              isEmpty,
            );
            for (final table in tables) {
              expect(await raw.query(table), before[table]);
            }
            await raw.close();
          } else {
            final next = await current.database;
            expect(await next.getVersion(), LocalDatabase.version);
            for (final table in tables) {
              expect(await next.query(table), before[table]);
            }
            expect(await next.query('training_bookings'), isEmpty);
            expect(await next.rawQuery('PRAGMA foreign_key_check'), isEmpty);
            await current.close();
            expect(
              await (await current.database).query('patients'),
              before['patients'],
            );
          }
        } finally {
          await current.close();
          await old.close();
          await dir.delete(recursive: true);
        }
      },
    );
  }
}
