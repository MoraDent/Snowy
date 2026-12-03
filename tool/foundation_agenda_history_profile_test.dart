import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/registration/data/sqlite_registration_repository.dart';
import 'package:snowy_clinic/features/scheduling/sqlite_scheduling_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../test/m22_scheduling_test.dart' show allScheduleGrants;

const primary = 'training-branch';
const secondary = 'training-branch-b';
const organization = 'training-org';
const totalBookings = 6000;
const revisions = 12;
final week = DateTime.utc(2040, 1, 2);

Future<void> seedAgenda(Database db) async {
  for (final doctor in ['doctor-b', 'doctor-c']) {
    if (doctor == 'doctor-c') {
      await db.insert('training_doctors', {
        'id': doctor,
        'name': 'Synthetic doctor C',
        'is_training': 1,
      });
    }
    for (final branch in [primary, secondary]) {
      await db.insert('doctor_branches', {
        'doctor_id': doctor,
        'branch_id': branch,
        'organization_id': organization,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  for (var first = 0; first < totalBookings; first += 100) {
    await db.transaction((tx) async {
      final batch = tx.batch();
      for (var id = first; id < first + 100; id++) {
        final branch = id.isEven ? primary : secondary;
        const doctors = ['doctor-a', 'doctor-b', 'doctor-c'];
        final doctor = doctors[(id ~/ 2) % doctors.length];
        final slot = id ~/ 2;
        final crowded = id < 240;
        final start = week.add(
          Duration(
            days: crowded ? slot ~/ 24 : 14 + slot,
            hours: 9,
            minutes: crowded ? (slot % 24) * 15 : 0,
          ),
        );
        final tick = start.millisecondsSinceEpoch ~/ 60000;
        final text = start.toIso8601String().substring(0, 16);
        final booking = 'load-$id';
        batch.insert('training_bookings', {
          'operation_id': booking,
          'patient_id': 'seed-patient-1',
          'patient_reference': 'SN-1001',
          'organization_id': organization,
          'branch_id': branch,
          'start_local': text,
          'duration_minutes': 15,
          'start_tick': tick,
          'end_tick': tick + 15,
          'actor_id': 'reception',
          'created_at': '2040-01-01T00:00:00Z',
        });
        batch.insert('booking_doctors', {
          'booking_id': booking,
          'doctor_id': doctor,
          'branch_id': branch,
          'organization_id': organization,
        });
        for (var revision = 1; revision <= revisions; revision++) {
          final operation = '$booking-r$revision';
          // Half of the crowded cases have an obsolete out-of-window move.
          // A small subset of older bookings also has an obsolete in-window move.
          final revisedStart = revision == revisions
              ? start
              : crowded && slot.isEven
              ? start.add(const Duration(days: 10))
              : !crowded && revision == 1 && slot % 50 == 0
              ? week.add(const Duration(hours: 9))
              : start;
          batch.insert('scheduling_operations', {
            'id': operation,
            'action': 'reschedule',
            'payload': '{}',
            'actor_id': 'reception',
            'organization_id': organization,
            'branch_id': branch,
            'reason': 'synthetic fixture',
            'before_json': '{}',
            'after_json': '{}',
            'result_json': '{}',
            'created_at': '2040-01-01T00:00:00Z',
          });
          batch.insert('booking_changes', {
            'operation_id': operation,
            'booking_id': booking,
            'revision': revision,
            'doctor_id': doctor,
            'start_local': revisedStart.toIso8601String().substring(0, 16),
            'start_tick': revisedStart.millisecondsSinceEpoch ~/ 60000,
            'duration_minutes': 15,
            'status': crowded && slot % 20 == 0 ? 'cancelled' : 'booked',
          });
        }
      }
      await batch.commit(noResult: true);
    });
  }
}

void main() {
  sqfliteFfiInit();
  test(
    'crowded agenda with two branches, three doctors each and 72000 revisions',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'snowy_agenda_history_',
      );
      final store = LocalDatabase(
        path: '${directory.path}/fixture.sqlite',
        factory: databaseFactoryFfi,
        syntheticTraining: true,
      );
      addTearDown(() async {
        await store.close();
        await directory.delete(recursive: true);
      });
      final identity = SqliteRegistrationRepository(store);
      await identity.selectBranch((await identity.branches()).single);
      final repository = SqliteSchedulingRepository(
        store,
        identity.trainingSession,
        grants: allScheduleGrants('reception'),
      );
      final db = await store.database;
      await seedAgenda(db);
      expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      final from = week.millisecondsSinceEpoch ~/ 60000;

      for (final indexed in [false, true, false]) {
        if (indexed) {
          await db.execute(
            'CREATE INDEX experiment_revision_tick ON booking_changes(start_tick, booking_id)',
          );
        } else {
          await db.execute('DROP INDEX IF EXISTS experiment_revision_tick');
        }
        final plan = await db.rawQuery(
          '''EXPLAIN QUERY PLAN
        SELECT operation_id FROM training_bookings WHERE branch_id = ? AND start_tick > ? AND start_tick < ?
        UNION SELECT booking_id FROM booking_changes WHERE start_tick > ? AND start_tick < ?''',
          [primary, from - 480, from + 10080, from - 480, from + 10080],
        );
        stdout.writeln(
          'indexed=$indexed ${plan.map((row) => row['detail']).join(' / ')}',
        );
        for (final (branch, days, doctor, visible) in [
          (primary, 7, null, 120),
          (secondary, 7, null, 120),
          (primary, 7, 'doctor-b', 40),
          (secondary, 1, 'doctor-b', 8),
        ]) {
          final samples = <int>[];
          for (var iteration = 0; iteration < 55; iteration++) {
            final watch = Stopwatch()..start();
            final rows = await repository.agenda(
              branch,
              week,
              days,
              doctor: doctor,
            );
            watch.stop();
            expect(rows, hasLength(visible));
            expect(
              rows.every(
                (row) =>
                    row.branchId == branch &&
                    row.revision == revisions &&
                    (doctor == null || row.doctorId == doctor),
              ),
              isTrue,
            );
            expect(
              rows.where((row) => row.status == 'cancelled').length,
              doctor == null ? 6 : (days == 1 ? 0 : 2),
            );
            if (iteration >= 5) samples.add(watch.elapsedMicroseconds);
          }
          samples.sort();
          stdout.writeln(
            'indexed=$indexed branch=$branch days=$days doctor=${doctor ?? 'all'} rows=$visible p50_us=${samples[24]} p95_us=${samples[47]} max_us=${samples.last}',
          );
        }
      }
    },
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
