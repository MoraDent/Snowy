import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'foundation_agenda_history_profile_test.dart' show seedAgenda;

const indexSql =
    'CREATE INDEX experiment_revision_tick ON booking_changes(start_tick, booking_id)';

String measure(List<int> samples) {
  samples.sort();
  int percentile(double p) => samples[(p * samples.length).ceil() - 1];
  return 'n=${samples.length} p50_us=${percentile(.50)} '
      'p95_us=${percentile(.95)} p99_us=${percentile(.99)} max_us=${samples.last}';
}

Future<void> appendRevision(Database db, int booking) =>
    db.transaction((tx) async {
      final id = 'load-$booking';
      final operation = 'cost-$booking';
      await tx.rawInsert(
        '''
    INSERT INTO scheduling_operations
    SELECT ?,action,payload,actor_id,organization_id,branch_id,reason,
           before_json,after_json,result_json,created_at
    FROM scheduling_operations WHERE id = ?
  ''',
        [operation, '$id-r12'],
      );
      await tx.rawInsert(
        '''
    INSERT INTO booking_changes
    SELECT ?,booking_id,revision+1,doctor_id,start_local,start_tick,
           duration_minutes,status
    FROM booking_changes WHERE operation_id = ?
  ''',
        [operation, '$id-r12'],
      );
    });

Future<void> moveRevision(Database db, int booking) =>
    db.transaction((tx) async {
      // Diagnostic update only. The application appends an immutable revision.
      expect(
        await tx.rawUpdate(
          '''
    UPDATE booking_changes
    SET start_tick = start_tick + 15,
        start_local = strftime('%Y-%m-%dT%H:%M', start_local, '+15 minutes')
    WHERE operation_id = ?
  ''',
          ['cost-$booking'],
        ),
        1,
      );
    });

void main() {
  sqfliteFfiInit();
  test(
    'disposable v6 snapshots measure index build, write cost and integrity',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'snowy_index_cost_',
      );
      addTearDown(() => directory.delete(recursive: true));
      final path = '${directory.path}/source.sqlite';
      final source = LocalDatabase(
        path: path,
        factory: databaseFactoryFfi,
        syntheticTraining: true,
      );
      await seedAgenda(await source.database);
      await source.close();
      final original = File(path);
      final baseBytes = await original.length();
      final sizes = <int>[];
      final builds = <int>[];
      final writes = <bool, (List<int>, List<int>)>{};
      List<Map<String, Object?>>? previousOutput;
      for (var round = 0; round < 6; round++) {
        final indexed = round.isOdd;
        final copy = await original.copy(
          '${directory.path}/sample-$round.sqlite',
        );
        final db = await databaseFactoryFfi.openDatabase(
          copy.path,
          options: OpenDatabaseOptions(
            onConfigure: (db) => db.execute('PRAGMA foreign_keys=ON'),
          ),
        );
        try {
          expect(await db.getVersion(), LocalDatabase.version);
          if (indexed) {
            final clock = Stopwatch()..start();
            await db.transaction((tx) => tx.execute(indexSql));
            builds.add(clock.elapsedMicroseconds);
            sizes.add(await copy.length() - baseBytes);
          }
          final (inserts, updates) = writes.putIfAbsent(
            indexed,
            () => (<int>[], <int>[]),
          );
          for (var i = 0; i < 110; i++) {
            final addClock = Stopwatch()..start();
            await appendRevision(db, i);
            final addTime = addClock.elapsedMicroseconds;
            final updateClock = Stopwatch()..start();
            await moveRevision(db, i);
            if (i >= 10) {
              inserts.add(addTime);
              updates.add(updateClock.elapsedMicroseconds);
            }
          }
          final current = await db.query(
            'booking_changes',
            where: 'revision = 13',
            orderBy: 'booking_id',
          );
          expect(current, hasLength(110));
          if (previousOutput case final rows?) expect(current, rows);
          previousOutput = current;
          expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
          expect(
            (await db.rawQuery('PRAGMA integrity_check')).single.values.single,
            'ok',
          );
        } finally {
          await db.close();
        }
      }
      stdout.writeln(
        'base_bytes=$baseBytes extra_bytes=$sizes build_time ${measure(builds)}',
      );
      for (final entry in writes.entries) {
        stdout.writeln(
          'indexed=${entry.key} append ${measure(entry.value.$1)}',
        );
        stdout.writeln(
          'indexed=${entry.key} update ${measure(entry.value.$2)}',
        );
      }
    },
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
