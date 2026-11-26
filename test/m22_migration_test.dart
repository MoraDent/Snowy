import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/registration/data/sqlite_registration_repository.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import 'package:snowy_clinic/features/appointments/sqlite_appointment_repository.dart';
import 'package:snowy_clinic/features/appointments/appointment_repository.dart';
import 'fixtures/v5_database.dart';

class V5Adapter extends LocalDatabase {
  V5Adapter(this.old);
  final V5Snapshot old;
  @override
  Future<Database> get database => old.database;
}

void main() {
  sqfliteFfiInit();
  for (final fail in [false, true]) {
    test(
      'independent v5 -> v6 ${fail ? 'atomic rollback' : 'preserves original bookings and review records'}',
      () async {
        final dir = await Directory.systemTemp.createTemp('snowy_m22_v5_');
        final path = '${dir.path}/synthetic.sqlite';
        final old = V5Snapshot(
          path: path,
          factory: databaseFactoryFfi,
          syntheticTraining: true,
        );
        final adapter = V5Adapter(old);
        final access = SqliteRegistrationRepository(adapter);
        await access.selectBranch((await access.branches()).single);
        final f = TrainingEvidenceFixture.cases[1];
        final op = await access.prepare('v5-review', f.input, f.id);
        await SqliteRegistrationRepository(adapter, actorId: 'reviewer').review(
          op.reviewId!,
          0,
          ReviewDecision.reviewed,
          ReviewReason.distinctSynthetic,
        );
        final ref = (await access.complete('v5-review')).resultReference!;
        await SqliteAppointmentRepository(
          access,
          allowLegacyBooking: true,
        ).book(
          'v5-booking',
          BookingInput(
            reference: ref,
            branchId: 'training-branch',
            start: DateTime(2040, 1, 2, 9),
            minutes: 30,
          ),
        );
        final db = await old.database;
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
          'training_bookings',
          'booking_audit',
        ];
        final before = <String, List<Map<String, Object?>>>{};
        for (final t in tables) {
          before[t] = await db.query(t);
        }
        final branches = await db.query('branches');
        if (fail)
          await db.execute('CREATE TABLE booking_changes (sentinel TEXT)');
        await old.close();
        await File(path).copy('$path.backup');
        expect(
          await File(path).readAsBytes(),
          await File('$path.backup').readAsBytes(),
        );
        final verified = await databaseFactoryFfi.openDatabase(
          '$path.backup',
          options: OpenDatabaseOptions(readOnly: true),
        );
        expect(await verified.getVersion(), 5);
        expect(await verified.rawQuery('PRAGMA foreign_key_check'), isEmpty);
        await verified.close();
        final current = LocalDatabase(path: path, factory: databaseFactoryFfi);
        try {
          if (fail) {
            await expectLater(
              current.database,
              throwsA(isA<DatabaseException>()),
            );
            final raw = await databaseFactoryFfi.openDatabase(path);
            expect(await raw.getVersion(), 5);
            expect(
              await raw.rawQuery(
                "SELECT name FROM sqlite_master WHERE name IN ('training_doctors','training_booking_scope')",
              ),
              isEmpty,
            );
            for (final t in tables) {
              expect(await raw.query(t), before[t]);
            }
            expect(await raw.query('branches'), branches);
            await raw.close();
          } else {
            final next = await current.database;
            expect(await next.getVersion(), 6);
            for (final t in tables) {
              expect(await next.query(t), before[t]);
            }
            for (final b in branches) {
              expect(
                await next.query(
                  'branches',
                  where: 'id = ?',
                  whereArgs: [b['id']],
                ),
                [b],
              );
            }
            expect((await next.query('training_doctors')).length, 2);
            expect(await next.query('booking_doctors'), isEmpty);
            expect(await next.query('booking_changes'), isEmpty);
            expect(await next.query('scheduling_operations'), isEmpty);
            expect(await next.rawQuery('PRAGMA foreign_key_check'), isEmpty);
            expect(
              (await next.rawQuery(
                'PRAGMA integrity_check',
              )).single.values.single,
              'ok',
            );
            await current.close();
            expect(
              (await (await current.database).query('training_doctors')).length,
              2,
            );
            expect(
              await (await current.database).query('training_bookings'),
              before['training_bookings'],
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
