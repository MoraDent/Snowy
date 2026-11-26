import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/registration/data/sqlite_registration_repository.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import 'package:snowy_clinic/features/appointments/sqlite_appointment_repository.dart';
import 'package:snowy_clinic/features/appointments/appointment_repository.dart';

void main() {
  sqfliteFfiInit();
  test(
    'M2.1 booking survives separate processes and repeated unknown-result intent',
    () async {
      const path = String.fromEnvironment('M21_DB'),
          phase = String.fromEnvironment('M21_PHASE');
      if (!path.replaceAll('\\', '/').contains('/snowy_m21_restart_') ||
          !path.endsWith('synthetic.sqlite'))
        throw StateError('Isolated synthetic path required');
      expect(await File(path).exists(), phase == 'read');
      final store = LocalDatabase(
        path: path,
        factory: databaseFactoryFfi,
        syntheticTraining: phase == 'write',
      );
      final access = SqliteRegistrationRepository(store);
      final repo = SqliteAppointmentRepository(
        access,
        allowLegacyBooking: true,
      );
      try {
        if (phase == 'write') {
          await access.selectBranch((await access.branches()).single);
          final f = TrainingEvidenceFixture.cases.first;
          await access.prepare('process-patient', f.input, f.id);
          await access.complete('process-patient');
          await repo.book(
            'process-booking',
            BookingInput(
              reference: 'SN-1005',
              branchId: 'training-branch',
              start: DateTime(2040, 1, 1, 9),
              minutes: 30,
            ),
          );
        } else {
          final input = BookingInput(
            reference: 'SN-1005',
            branchId: 'training-branch',
            start: DateTime(2040, 1, 1, 9),
            minutes: 30,
          );
          expect(
            (await repo.reconcile('process-booking', input))!.operationId,
            'process-booking',
          );
          expect(
            (await repo.book('new-after-restart', input)).operationId,
            'process-booking',
          );
          expect((await repo.bookings('SN-1005')).length, 1);
          final db = await store.database;
          expect((await db.query('booking_audit')).length, 1);
          expect((await db.query('patients')).length, 5);
          expect((await db.query('appointments')).length, 3);
          expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
        }
      } finally {
        await store.close();
      }
    },
  );
}
