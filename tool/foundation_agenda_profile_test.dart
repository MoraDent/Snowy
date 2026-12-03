import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/registration/data/sqlite_registration_repository.dart';
import 'package:snowy_clinic/features/scheduling/sqlite_scheduling_repository.dart';
import '../test/m22_scheduling_test.dart' show allScheduleGrants;

void main() {
  sqfliteFfiInit();
  for (final count in [1000, 10000]) {
    test('repository-only weekly agenda with $count bookings', () async {
      final dir = await Directory.systemTemp.createTemp(
        'snowy_agenda_profile_',
      );
      final store = LocalDatabase(
        path: '${dir.path}/fixture.sqlite',
        factory: databaseFactoryFfi,
        syntheticTraining: true,
      );
      addTearDown(() async {
        await store.close();
        await dir.delete(recursive: true);
      });
      final identity = SqliteRegistrationRepository(store);
      await identity.selectBranch((await identity.branches()).single);
      final repo = SqliteSchedulingRepository(
        store,
        identity.trainingSession,
        grants: allScheduleGrants('reception'),
      );
      final db = await store.database;
      final first = DateTime.utc(2040, 1, 2, 9);
      await db.transaction((tx) async {
        final batch = tx.batch();
        for (var i = 0; i < count; i++) {
          final start = first.add(Duration(days: i));
          final tick = start.millisecondsSinceEpoch ~/ 60000;
          batch.insert('training_bookings', {
            'operation_id': 'profile-$i',
            'patient_id': 'seed-patient-1',
            'patient_reference': 'SN-1001',
            'organization_id': 'training-org',
            'branch_id': 'training-branch',
            'start_local': start.toIso8601String().substring(0, 16),
            'duration_minutes': 30,
            'start_tick': tick,
            'end_tick': tick + 30,
            'actor_id': 'reception',
            'created_at': '2040-01-01',
          });
          batch.insert('booking_doctors', {
            'booking_id': 'profile-$i',
            'doctor_id': 'doctor-a',
            'branch_id': 'training-branch',
            'organization_id': 'training-org',
          });
        }
        await batch.commit(noResult: true);
      });
      final from = first.millisecondsSinceEpoch ~/ 60000;
      final plan = await db.rawQuery(
        '''EXPLAIN QUERY PLAN
        SELECT operation_id FROM training_bookings WHERE branch_id = ? AND start_tick > ? AND start_tick < ?
        UNION SELECT booking_id FROM booking_changes WHERE start_tick > ? AND start_tick < ?''',
        ['training-branch', from - 480, from + 10080, from - 480, from + 10080],
      );
      stdout.writeln(plan.map((row) => row['detail']).join(' / '));
      final samples = <int>[];
      for (var i = 0; i < 55; i++) {
        final watch = Stopwatch()..start();
        final items = await repo.agenda('training-branch', first, 7);
        watch.stop();
        expect(items.map((e) => e.id), [
          for (var n = 0; n < 7; n++) 'profile-$n',
        ]);
        if (i >= 5) samples.add(watch.elapsedMicroseconds);
      }
      samples.sort();
      stdout.writeln(
        'bookings=$count samples=50 visible=7 p50_us=${samples[24]} p95_us=${samples[47]}',
      );
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}
