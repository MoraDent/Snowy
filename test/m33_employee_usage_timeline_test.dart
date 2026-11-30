import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:snowy_clinic/features/training/cubit/training_startup_cubit.dart';
import 'package:snowy_clinic/features/training/domain/employee_usage_timeline.dart';
import 'package:snowy_clinic/features/training/domain/training_repository.dart';

final _installation = Object();
final EmployeeUsageScope _scope = (
  organizationId: 'training-org',
  branchId: 'training-branch',
  installation: _installation,
);

final _start = DateTime.parse('2026-11-27T23:58:00+02:00');

EmployeeUsageTimeline _timeline() => EmployeeUsageTimeline(
  sessionId: 'synthetic-use',
  selectedProfileId: 'reception',
  scope: _scope,
  startedAt: _start,
);

DateTime _minute(int afterStart) => _start.add(Duration(minutes: afterStart));

void main() {
  test('keeps the same ID across suspension, resume and midnight', () {
    final timeline = _timeline()
      ..activity(_minute(1))
      ..suspend(_minute(11), idle: true)
      ..activity(_minute(12))
      ..resume(_minute(15))
      ..activity(_minute(16))
      ..end(_minute(20), switched: true);

    expect(timeline.sessionId, 'synthetic-use');
    expect(timeline.selectedProfileId, 'reception');
    expect(timeline.events.map((event) => event.sequence), [1, 2, 3, 4]);
    expect(timeline.events.map((event) => event.kind), [
      EmployeeUsageEventKind.started,
      EmployeeUsageEventKind.idleSuspended,
      EmployeeUsageEventKind.resumed,
      EmployeeUsageEventKind.switched,
    ]);
    expect(timeline.events[1].lastConfirmedActivityAt, _minute(1));
    expect(timeline.events[2].lastConfirmedActivityAt, _minute(15));
    expect(timeline.lastConfirmedActivityAt, _minute(16));
    expect(timeline.endedAt, _minute(20));
    expect(timeline.elapsedSessionTime, const Duration(minutes: 20));
    expect(timeline.confirmedActivityTime, isNull);
    expect(timeline.events.every((event) => event.observedAt.isUtc), isTrue);
    expect(() => timeline.events.clear(), throwsUnsupportedError);
  });

  test('crash recovery rejects other scopes and leaves the end unknown', () {
    final timeline = _timeline()..activity(_minute(3));
    final foreignScopes = <EmployeeUsageScope>[
      (
        organizationId: 'another-org',
        branchId: _scope.branchId,
        installation: _scope.installation,
      ),
      (
        organizationId: _scope.organizationId,
        branchId: 'another-branch',
        installation: _scope.installation,
      ),
      (
        organizationId: _scope.organizationId,
        branchId: _scope.branchId,
        installation: Object(),
      ),
    ];
    for (final foreignScope in foreignScopes) {
      expect(timeline.detectInterruption(foreignScope, _minute(50)), isFalse);
    }
    expect(timeline.events, hasLength(1));
    expect(timeline.detectInterruption(_scope, _minute(50)), isTrue);
    expect(timeline.detectInterruption(_scope, _minute(51)), isFalse);
    timeline
      ..resume(_minute(52))
      ..end(_minute(53), switched: false);
    expect(timeline.events, hasLength(2));
    expect(
      timeline.events.last.kind,
      EmployeeUsageEventKind.interruptionDetected,
    );
    expect(timeline.events.last.observedAt, _minute(50));
    expect(timeline.lastConfirmedActivityAt, _minute(3));
    expect(timeline.endedAt, isNull);
    expect(timeline.elapsedSessionTime, isNull);
  });

  test('close request can be cancelled and does not invent an end', () {
    final timeline = _timeline()
      ..activity(_minute(1))
      ..suspend(_minute(2), idle: false)
      ..requestShutdown(_minute(3))
      ..requestShutdown(_minute(4));

    expect(timeline.endedAt, isNull);
    expect(timeline.lastConfirmedActivityAt, _minute(1));
    expect(timeline.events.map((event) => event.kind), [
      EmployeeUsageEventKind.started,
      EmployeeUsageEventKind.backgroundSuspended,
      EmployeeUsageEventKind.shutdownRequested,
    ]);
    timeline
      ..resume(_minute(5))
      ..end(_minute(6), switched: false);
    expect(timeline.events.last.kind, EmployeeUsageEventKind.ended);
    expect(timeline.endedAt, _minute(6));
    expect(timeline.detectInterruption(_scope, _minute(7)), isFalse);
  });

  test('wall clock rollback keeps append order and invalidates duration', () {
    final timeline = _timeline()
      ..activity(_minute(5))
      ..activity(_minute(4))
      ..end(_minute(9), switched: false);

    expect(timeline.lastConfirmedActivityAt, _minute(4));
    expect(timeline.endedAt, _minute(9));
    expect(timeline.elapsedSessionTime, isNull);
    expect(timeline.events.last.sequence, 2);
  });

  test(
    'close request keeps access suspended during pending reconfirmation',
    () async {
      const branch = TrainingBranch(
        organizationId: 'training-org',
        id: 'training-branch',
        organizationName: 'Synthetic',
        name: 'Synthetic',
      );
      final pending = Completer<void>();
      var confirmations = 0;
      final startup = TrainingStartupCubit(
        installation: _installation,
        loadBranches: () async => [branch],
        confirmBranch: (_) async {
          if (++confirmations == 2) await pending.future;
        },
        now: () => _minute(confirmations),
      );
      addTearDown(startup.close);
      await startup.initialize();
      await startup.confirm(branch);
      startup.start(DailyTrainingProfile.reception);
      final use = startup.state.use!;
      startup.suspend();
      final resumed = startup.resume(
        DailyTrainingProfile.reception,
        foreground: () => true,
      );
      startup.requestShutdown();
      pending.complete();

      expect(await resumed, isFalse);
      expect(use.scope.contextValid, isFalse);
      expect(startup.state.phase, StartupPhase.suspended);
      expect(
        await startup.resume(
          DailyTrainingProfile.reception,
          foreground: () => true,
        ),
        isTrue,
      );
      expect(startup.state.use, same(use));
      expect(use.scope.administrativeRead, isFalse);
      startup.end(EmployeeExit.switched);
      startup.start(DailyTrainingProfile.doctor);
      expect(startup.state.use!.id, isNot(use.id));
      expect(use.scope.valid, isFalse);
    },
  );
}
