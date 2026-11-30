import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:snowy_clinic/features/training/cubit/training_startup_cubit.dart';
import 'package:snowy_clinic/features/training/data/sqlite_employee_usage_store.dart';
import 'package:snowy_clinic/features/training/domain/employee_usage_store.dart';
import 'package:snowy_clinic/features/training/domain/employee_usage_timeline.dart';
import 'package:snowy_clinic/features/training/domain/training_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

const primary = TrainingBranch(
  organizationId: 'training-org',
  id: 'training-branch',
  organizationName: 'Synthetic',
  name: 'Synthetic',
);
const secondary = TrainingBranch(
  organizationId: 'training-org',
  id: 'training-branch-b',
  organizationName: 'Synthetic',
  name: 'Synthetic',
);
const foreign = TrainingBranch(
  organizationId: 'foreign-training-organization',
  id: 'training-branch',
  organizationName: 'Synthetic',
  name: 'Synthetic',
);
final begin = DateTime.parse('2026-11-27T23:58:00+02:00');
DateTime minute(int n) => begin.add(Duration(minutes: n));

EmployeeUsageTimeline session(
  Object installation, [
  TrainingBranch branch = primary,
]) {
  return EmployeeUsageTimeline(
    sessionId: const Uuid().v4(),
    selectedProfileId: DailyTrainingProfile.reception.actorId,
    scope: (
      organizationId: branch.organizationId,
      branchId: branch.id,
      installation: installation,
    ),
    startedAt: begin,
  );
}

Future<List<Map<String, Object?>>> storedEvents(String path) async {
  final db = await databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
  );
  try {
    return await db.query(
      'training_usage_events',
      orderBy: 'stream_id, sequence',
    );
  } finally {
    await db.close();
  }
}

class ProbeStore implements EmployeeUsageStore {
  final events = <EmployeeUsageEvent>[];
  bool fail = false;

  @override
  Future<void> initialize(DateTime observedAt) async {}

  @override
  Future<void> confirmContext(
    TrainingBranch branch,
    DateTime observedAt,
  ) async {}

  @override
  Future<void> append(
    EmployeeUsageTimeline timeline,
    EmployeeUsageEvent event,
  ) async {
    if (fail) throw const FileSystemException('Synthetic write failure');
    events.add(event);
  }

  @override
  Future<void> close() async {}
}

void main() {
  late Directory directory;
  late String path;
  late Object installation;
  late List<TrainingBranch> eligible;
  late SqliteEmployeeUsageStore store;

  SqliteEmployeeUsageStore openStore(String file, Object token) =>
      SqliteEmployeeUsageStore(
        installation: token,
        resolvePath: () async => file,
        eligibleBranches: () async => eligible,
        factory: databaseFactoryFfi,
      );

  setUp(() async {
    sqfliteFfiInit();
    directory = await Directory.systemTemp.createTemp('snowy-m33-test-');
    path = p.join(directory.path, 'sessions.sqlite');
    installation = Object();
    eligible = [primary, secondary];
    store = openStore(path, installation);
  });

  tearDown(() async {
    await store.close();
    await directory.delete(recursive: true);
  });

  test(
    'restart appends one recovery event and preserves last activity',
    () async {
      await store.initialize(begin);
      await store.confirmContext(primary, begin);
      final use = session(installation);
      await store.append(use, use.latestEvent);
      use.activity(minute(1));
      expect(use.checkpoint(minute(2)), isTrue);
      await store.append(use, use.latestEvent);
      final before = await storedEvents(path);
      await store.close();

      installation = Object();
      store = openStore(path, installation);
      await store.initialize(minute(50));
      await store.initialize(minute(51));
      final after = await storedEvents(path);
      expect(
        after.where((row) => row['event_type'] == 'started'),
        hasLength(1),
      );
      final recovered = after.singleWhere(
        (row) => row['event_type'] == 'interruptionDetected',
      );
      expect(recovered['session_id'], use.sessionId);
      expect(recovered['status'], 'interrupted');
      expect(recovered['ended_at_utc'], isNull);
      expect(recovered['observed_at_utc'], minute(50).toIso8601String());
      expect(recovered['last_activity_at_utc'], minute(1).toIso8601String());
      expect(
        after.where((row) => row['event_id'] != recovered['event_id']),
        orderedEquals(before.map((row) => equals(row))),
      );
    },
  );

  test(
    'confirmed context, suspension, resume, switch and normal exit persist',
    () async {
      await store.initialize(begin);
      await store.confirmContext(primary, begin);
      final first = session(installation);
      await store.append(first, first.latestEvent);
      first.activity(minute(1));
      first.suspend(minute(11), idle: true);
      await store.append(first, first.latestEvent);
      first.resume(minute(12));
      await store.append(first, first.latestEvent);
      first.end(minute(14), switched: true);
      await store.append(first, first.latestEvent);
      await store.confirmContext(secondary, minute(15));
      final second = session(installation, secondary);
      await store.append(second, second.latestEvent);
      second.end(minute(20), switched: false, applicationExit: true);
      await store.append(second, second.latestEvent);
      await store.close();
      store = openStore(path, Object());
      await store.initialize(minute(60));

      final rows = await storedEvents(path);
      expect(
        rows.where((row) => row['event_type'] == 'contextConfirmed'),
        hasLength(2),
      );
      expect(rows.where((row) => row['status'] == 'interrupted'), isEmpty);
      final idle = rows.singleWhere(
        (row) => row['event_type'] == 'idleSuspended',
      );
      expect(idle['last_activity_at_utc'], minute(1).toIso8601String());
      final exit = rows.singleWhere(
        (row) => row['event_type'] == 'applicationExit',
      );
      expect(exit['status'], 'ended');
      expect(exit['ended_at_utc'], minute(20).toIso8601String());
      expect(exit['branch_id'], secondary.id);
    },
  );

  test('parallel writes serialize and replays are immutable', () async {
    await store.initialize(begin);
    await store.confirmContext(primary, begin);
    final first = session(installation);
    final second = session(installation);
    final event = first.latestEvent;
    await Future.wait([store.append(first, event), store.append(first, event)]);
    await expectLater(
      store.append(second, second.latestEvent),
      throwsStateError,
    );
    await expectLater(store.confirmContext(secondary, begin), throwsStateError);
    await expectLater(
      store.append(first, (
        sequence: event.sequence,
        kind: event.kind,
        observedAt: minute(1),
        lastConfirmedActivityAt: event.lastConfirmedActivityAt,
      )),
      throwsStateError,
    );
    final competitor = openStore(path, Object());
    addTearDown(competitor.close);
    await expectLater(competitor.initialize(begin), throwsStateError);
    final db = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    try {
      await expectLater(
        db.delete('training_usage_events'),
        throwsA(isA<DatabaseException>()),
      );
      await expectLater(
        db.update('training_usage_events', {'status': 'ended'}),
        throwsA(isA<DatabaseException>()),
      );
    } finally {
      await db.close();
    }
    final rows = await storedEvents(path);
    expect(rows.where((row) => row['event_type'] == 'started'), hasLength(1));
  });

  test(
    'zone-offset changes preserve UTC order across branch midnight',
    () async {
      await store.initialize(begin);
      await store.confirmContext(primary, begin);
      final use = session(installation);
      await store.append(use, use.latestEvent);
      // It is now 00:05 in the original +02:00 branch timezone, though the
      // supplied observation is expressed with the device's new -05:00 offset.
      final changedZone = DateTime.parse('2026-11-27T17:05:00-05:00');
      use.activity(changedZone);
      use.end(changedZone, switched: false);
      await store.append(use, use.latestEvent);
      final rows = await storedEvents(path);
      final start = rows.singleWhere((row) => row['event_type'] == 'started');
      final end = rows.singleWhere((row) => row['event_type'] == 'ended');
      expect(start['observed_at_utc'], '2026-11-27T21:58:00.000Z');
      expect(end['ended_at_utc'], '2026-11-27T22:05:00.000Z');
      expect(end['session_id'], start['session_id']);
      expect(use.elapsedSessionTime, const Duration(minutes: 7));
    },
  );

  test('unauthorized organization, branch and device writes fail', () async {
    await store.initialize(begin);
    await store.confirmContext(primary, begin);
    for (final bad in [
      session(installation, secondary),
      session(installation, foreign),
      session(Object()),
    ]) {
      await expectLater(store.append(bad, bad.latestEvent), throwsStateError);
    }
    await expectLater(store.confirmContext(foreign, begin), throwsStateError);
    expect(await storedEvents(path), hasLength(1));
  });

  test(
    'refuses a copied database with another installation companion',
    () async {
      await store.initialize(begin);
      await store.confirmContext(primary, begin);
      final duplicate = p.join(directory.path, 'foreign.sqlite');
      final secondStore = openStore(duplicate, Object());
      await secondStore.initialize(begin);
      await secondStore.close();
      await store.close();
      await File(path).copy(duplicate);
      await expectLater(secondStore.initialize(begin), throwsStateError);
    },
  );

  test(
    'failed transaction leaves no event and an exact retry commits once',
    () async {
      await store.initialize(begin);
      await store.confirmContext(primary, begin);
      final fixture = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      try {
        await fixture.execute('''
        CREATE TRIGGER fixture_fail_start BEFORE INSERT ON training_usage_events
        WHEN NEW.event_type = 'started'
        BEGIN SELECT RAISE(ABORT, 'fixture transaction failure'); END
      ''');
        final use = session(installation);
        final event = use.latestEvent;
        await expectLater(
          store.append(use, event),
          throwsA(isA<DatabaseException>()),
        );
        expect(await storedEvents(path), hasLength(1));
        await fixture.execute('DROP TRIGGER fixture_fail_start');
        await store.append(use, event);
        await store.append(use, event);
        expect(await storedEvents(path), hasLength(2));
      } finally {
        await fixture.close();
      }
    },
  );

  test(
    'corrupt training store is rejected and original bytes survive',
    () async {
      await store.initialize(begin);
      await store.close();
      final fixture = File(path);
      final bytes = List<int>.filled(512, 24);
      await fixture.writeAsBytes(bytes, flush: true);
      await expectLater(store.initialize(minute(1)), throwsA(anything));
      expect(await fixture.readAsBytes(), orderedEquals(bytes));
    },
  );

  testWidgets(
    'checkpoints are throttled and clock rollback does not affect idle',
    (tester) async {
      var now = begin;
      final probe = ProbeStore();
      final cubit = TrainingStartupCubit(
        installation: installation,
        loadBranches: () async => [primary],
        confirmBranch: (_) async {},
        usageStore: probe,
        now: () => now,
      );
      await cubit.initialize();
      await cubit.confirm(primary);
      await cubit.start(DailyTrainingProfile.reception);
      await tester.pump(const Duration(seconds: 60));
      expect(probe.events, hasLength(1));
      now = minute(-20);
      for (var i = 0; i < 250; i++) {
        cubit.activity();
      }
      await tester.pump(const Duration(seconds: 59));
      expect(probe.events, hasLength(1));
      await tester.pump(const Duration(seconds: 1));
      expect(probe.events.last.kind, EmployeeUsageEventKind.activityCheckpoint);
      expect(probe.events.last.lastConfirmedActivityAt, now);
      await tester.pump(const Duration(minutes: 9));
      expect(cubit.state.phase, StartupPhase.suspended);
      expect(probe.events.map((event) => event.kind), [
        EmployeeUsageEventKind.started,
        EmployeeUsageEventKind.activityCheckpoint,
        EmployeeUsageEventKind.idleSuspended,
      ]);
      await cubit.close();
    },
  );

  test(
    'failed start never enables training and failed end removes the scope',
    () async {
      final probe = ProbeStore()..fail = true;
      final cubit = TrainingStartupCubit(
        installation: installation,
        loadBranches: () async => [primary],
        confirmBranch: (_) async {},
        usageStore: probe,
      );
      addTearDown(cubit.close);
      await cubit.initialize();
      await cubit.confirm(primary);
      await cubit.start(DailyTrainingProfile.reception);
      expect(cubit.state.phase, StartupPhase.unavailable);
      expect(cubit.state.storageUnavailable, isTrue);
      expect(cubit.state.use, isNull);
      probe.fail = false;
      await cubit.initialize();
      await cubit.confirm(primary);
      await cubit.start(DailyTrainingProfile.reception);
      final original = cubit.state.use!;
      expect(original.scope.administrativeRead, isFalse);
      probe.fail = true;
      await cubit.end(EmployeeExit.ended);
      expect(cubit.state.phase, StartupPhase.unavailable);
      expect(original.scope.valid, isFalse);
    },
  );

  test('empty Training Gate cannot create or read a session store', () async {
    eligible = [];
    await expectLater(store.initialize(begin), throwsStateError);
    expect(await File(path).exists(), isFalse);
  });
}
