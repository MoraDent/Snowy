import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/registration/data/sqlite_registration_repository.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import 'package:snowy_clinic/features/training/domain/training_session.dart';
import 'package:snowy_clinic/features/scheduling/scheduling_repository.dart';
import 'package:snowy_clinic/features/scheduling/sqlite_scheduling_repository.dart';

void main() {
  sqfliteFfiInit();
  test(
    'M2.2 doctor appointment history/recovery across independent processes',
    () async {
      const path = String.fromEnvironment('M22_DB'),
          phase = String.fromEnvironment('M22_PHASE');
      if (!path.replaceAll('\\', '/').contains('/snowy_m22_restart_') ||
          !path.endsWith('synthetic.sqlite'))
        throw StateError('Only isolated synthetic verification files allowed');
      expect(await File(path).exists(), phase == 'read');
      final store = LocalDatabase(
        path: path,
        factory: databaseFactoryFfi,
        syntheticTraining: phase == 'write',
      );
      final session = TrainingSession('reception');
      final repo = SqliteSchedulingRepository(
        store,
        session,
        grants: SchedulingGrants(
          actorId: 'reception',
          branches: {'training-branch', 'training-branch-b'},
          book: true,
          agenda: true,
          manage: true,
          cancel: true,
          reschedule: true,
        ),
      );
      SchedulingCommand book(String id) => SchedulingCommand(
        id: id,
        action: 'book',
        branchId: 'training-branch',
        reference: 'SN-1005',
        doctorId: 'doctor-a',
        start: DateTime(2040, 1, 2, 9),
        minutes: 30,
      );
      final cancel = SchedulingCommand(
        id: 'process-cancel',
        action: 'cancel',
        branchId: 'training-branch',
        bookingId: 'process-booking',
        expectedRevision: 1,
        reason: 'إلغاء صناعي محفوظ',
      );
      try {
        if (phase == 'write') {
          final creator = SqliteRegistrationRepository(store);
          await creator.selectBranch((await creator.branches()).single);
          final f = TrainingEvidenceFixture.cases[1];
          final op = await creator.prepare(
            'process-identity-review',
            f.input,
            f.id,
          );
          await SqliteRegistrationRepository(store, actorId: 'reviewer').review(
            op.reviewId!,
            0,
            ReviewDecision.reviewed,
            ReviewReason.distinctSynthetic,
          );
          await creator.complete('process-identity-review');
          await repo.execute(book('process-booking'));
          await repo.execute(
            SchedulingCommand(
              id: 'process-move',
              action: 'reschedule',
              branchId: 'training-branch',
              bookingId: 'process-booking',
              doctorId: 'doctor-b',
              start: DateTime(2040, 1, 2, 10),
              minutes: 45,
              expectedRevision: 0,
              reason: 'نقل صناعي محفوظ',
            ),
          );
          await repo.execute(cancel);
          await repo.execute(
            SchedulingCommand(
              id: 'process-leave',
              action: 'exception',
              branchId: 'training-branch',
              doctorId: 'doctor-a',
              date: '2040-01-02',
              exceptionKind: 'leave',
              reason: 'إجازة صناعية محفوظة',
            ),
          );
        } else {
          expect((await repo.recover(cancel))!.operationId, 'process-cancel');
          await repo.execute(cancel);
          expect(
            (await repo.execute(book('new-transport-after-restart'))).bookingId,
            'process-booking',
          );
          final item = (await repo.patientBookings(
            'training-branch',
            'SN-1005',
          )).single;
          expect(item.status, 'cancelled');
          expect(item.doctorId, 'doctor-b');
          expect(item.startLocal, '2040-01-02T10:00');
          expect(item.minutes, 45);
          expect(item.revision, 2);
          expect((await repo.history('training-branch', item.id)).length, 3);
          expect(
            (await repo.schedule(
              'training-branch',
              'doctor-a',
            )).availability(DateTime(2040, 1, 2)),
            isEmpty,
          );
          final db = await store.database;
          expect(await db.getVersion(), 6);
          expect(
            (await db.query('training_bookings')).single['start_local'],
            '2040-01-02T09:00',
          );
          expect(
            (await db.query('training_bookings')).single['duration_minutes'],
            30,
          );
          expect((await db.query('booking_audit')).length, 1);
          expect((await db.query('scheduling_operations')).length, 4);
          expect((await db.query('booking_changes')).length, 2);
          expect(
            (await db.query('identity_reviews')).single['state'],
            'reviewed',
          );
          expect((await db.query('patients')).length, 5);
          expect((await db.query('visits')).length, 4);
          expect((await db.query('appointments')).length, 3);
          expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
          expect(
            (await db.rawQuery('PRAGMA integrity_check')).single.values.single,
            'ok',
          );
        }
      } finally {
        await store.close();
      }
    },
  );
}
