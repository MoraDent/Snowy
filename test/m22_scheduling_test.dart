import 'package:snowy_clinic/features/scheduling/doctor_appointment_adapter.dart';
import 'package:snowy_clinic/features/appointments/appointment_repository.dart';
import 'package:snowy_clinic/features/appointments/appointment_cubit.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/registration/data/sqlite_registration_repository.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import 'package:snowy_clinic/features/appointments/sqlite_appointment_repository.dart';
import 'package:snowy_clinic/features/scheduling/scheduling_repository.dart';
import 'package:snowy_clinic/features/scheduling/sqlite_scheduling_repository.dart';
import 'package:snowy_clinic/features/scheduling/scheduling_cubit.dart';
import 'package:snowy_clinic/features/training/domain/training_session.dart';

SchedulingGrants allScheduleGrants(String actor) => SchedulingGrants(
  actorId: actor,
  branches: {'training-branch', 'training-branch-b'},
  agenda: true,
  book: true,
  manage: true,
  cancel: true,
  reschedule: true,
);

class LostSchedulingAck extends SqliteSchedulingRepository {
  LostSchedulingAck(super.store, super.trainingSession, {super.grants});
  int calls = 0;
  @override
  Future<SchedulingReceipt> execute(SchedulingCommand c) async {
    calls++;
    await super.execute(c);
    throw StateError('synthetic acknowledgement lost');
  }
}

class DelayedAgenda extends SqliteSchedulingRepository {
  DelayedAgenda(super.store, super.trainingSession, {super.grants});
  final ready = Completer<void>(), release = Completer<void>();
  @override
  Future<List<AgendaItem>> agenda(
    String branch,
    DateTime day,
    int days, {
    String? doctor,
  }) async {
    final result = await super.agenda(branch, day, days, doctor: doctor);
    ready.complete();
    await release.future;
    return result;
  }
}

class DeniedReadAfterBooking extends SqliteSchedulingRepository {
  DeniedReadAfterBooking(super.store, super.trainingSession, {super.grants});
  bool deny = false;
  @override
  Future<SchedulingReceipt> execute(SchedulingCommand c) async {
    final result = await super.execute(c);
    deny = true;
    return result;
  }

  @override
  Future<List<AgendaItem>> patientBookings(
    String branch,
    String reference,
  ) async {
    if (deny) throw const BookingFailure('scheduling_denied');
    return super.patientBookings(branch, reference);
  }
}

void main() {
  sqfliteFfiInit();
  late Directory dir;
  late LocalDatabase store;
  late SqliteRegistrationRepository identity;
  late TrainingSession session;
  late SqliteSchedulingRepository repo;
  late String reference;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('snowy_m22_');
    store = LocalDatabase(
      path: '${dir.path}/synthetic.sqlite',
      factory: databaseFactoryFfi,
      syntheticTraining: true,
    );
    identity = SqliteRegistrationRepository(store);
    session = identity.trainingSession;
    await identity.selectBranch((await identity.branches()).single);
    final f = TrainingEvidenceFixture.cases.first;
    await identity.prepare('identity-one', f.input, f.id);
    reference = (await identity.complete('identity-one')).resultReference!;
    repo = SqliteSchedulingRepository(
      store,
      session,
      grants: allScheduleGrants('reception'),
    );
  });
  tearDown(() async {
    await store.close();
    await dir.delete(recursive: true);
  });
  DateTime when({int day = 2, int hour = 9, int minute = 0}) =>
      DateTime(2040, 1, day, hour, minute);
  test(
    '45-minute starts use ISO weekdays, breaks, close and conflicts',
    () async {
      final adapter = DoctorAppointmentAdapter(repo, 'training-branch');
      Future<List<int>> slots(int day) => adapter.availableStarts(
        BookingInput(
          reference: reference,
          branchId: 'training-branch',
          doctorId: 'doctor-b',
          start: DateTime(2026, 12, day),
          minutes: 45,
        ),
      );
      expect(await slots(4), isEmpty);
      expect(await slots(5), isEmpty);
      expect(await slots(6), containsAll([540, 675, 780, 975]));
      expect(await slots(6), isNot(contains(anyOf(690, 720, 990))));
      await repo.execute(
        SchedulingCommand(
          id: 'sunday-existing',
          action: 'book',
          branchId: 'training-branch',
          doctorId: 'doctor-a',
          reference: reference,
          start: DateTime(2026, 12, 6, 9),
          minutes: 45,
        ),
      );
      expect(await slots(6), isNot(contains(anyOf(540, 555, 570))));
      expect(await slots(6), contains(585));
      await expectLater(
        adapter.availableStarts(
          BookingInput(
            reference: reference,
            branchId: 'training-branch-b',
            doctorId: 'doctor-b',
            start: DateTime(2026, 12, 6),
            minutes: 45,
          ),
        ),
        throwsA(
          isA<BookingFailure>().having(
            (e) => e.code,
            'code',
            'branch_unavailable',
          ),
        ),
      );
    },
  );

  test('daily reception records same-branch arrival exactly once', () async {
    const branch = TrainingSession.primaryBranch;
    SqliteSchedulingRepository desk(String actor, String selectedBranch) =>
        SqliteSchedulingRepository(
          store,
          TrainingSession.daily(
            actor,
            organizationId: TrainingSession.trainingOrganization,
            branchId: selectedBranch,
            installation: store,
          ),
          grants: SchedulingGrants(
            actorId: actor,
            branches: {branch, selectedBranch},
            arrive: true,
          ),
        );
    final reception = desk('reception', branch);
    final command = SchedulingCommand(
      id: 'arrival',
      action: 'arrive',
      branchId: branch,
      bookingId: 'patient-appointment',
    );
    await repo.execute(
      SchedulingCommand(
        id: 'patient-appointment',
        action: 'book',
        branchId: branch,
        reference: reference,
        doctorId: 'doctor-a',
        start: when(),
        minutes: 30,
      ),
    );
    for (final denied in [
      desk('observer', branch),
      desk('reception', 'training-branch-b'),
      repo,
    ]) {
      await expectLater(
        denied.execute(command),
        throwsA(isA<BookingFailure>()),
      );
    }
    await reception.execute(command);
    await reception.execute(command);
    final item = (await repo.agenda(branch, when(), 1)).single;
    expect(item.status, 'arrived');
    expect(item.revision, 1);
    final history = await repo.history(branch, item.id);
    final event = history.singleWhere((e) => e.action == 'arrive');
    expect(event.before['status'], 'booked');
    expect(event.after['status'], 'arrived');
    expect(event.actor, 'reception');
    await expectLater(
      reception.execute(
        SchedulingCommand(
          id: 'again',
          action: 'arrive',
          branchId: branch,
          bookingId: item.id,
          expectedRevision: item.revision,
        ),
      ),
      throwsA(isA<BookingFailure>()),
    );
  });
  SchedulingCommand book(
    String id, {
    String? ref,
    String doctor = 'doctor-a',
    String branch = 'training-branch',
    int day = 2,
    int hour = 9,
    int minute = 0,
    int minutes = 30,
  }) => SchedulingCommand(
    id: id,
    action: 'book',
    branchId: branch,
    doctorId: doctor,
    reference: ref ?? reference,
    start: when(day: day, hour: hour, minute: minute),
    minutes: minutes,
  );
  SchedulingCommand change(
    String id,
    String action, {
    String booking = 'booking',
    String branch = 'training-branch',
    String doctor = 'doctor-a',
    int revision = 0,
    int hour = 10,
    int day = 2,
    int minute = 0,
    String reason = 'سبب إداري صناعي',
  }) => SchedulingCommand(
    id: id,
    action: action,
    branchId: branch,
    bookingId: booking,
    doctorId: action == 'reschedule' ? doctor : null,
    start: action == 'reschedule'
        ? when(day: day, hour: hour, minute: minute)
        : null,
    minutes: action == 'reschedule' ? 30 : null,
    expectedRevision: revision,
    reason: reason,
  );
  SchedulingCommand exception(
    String id,
    String kind, {
    String date = '2040-01-02',
    List<WorkInterval> ranges = const [],
    int revision = 0,
  }) => SchedulingCommand(
    id: id,
    action: 'exception',
    branchId: 'training-branch',
    doctorId: 'doctor-a',
    date: date,
    exceptionKind: kind,
    intervals: ranges,
    expectedRevision: revision,
    reason: 'استثناء صناعي',
  );
  Matcher fails(String code) =>
      throwsA(isA<BookingFailure>().having((e) => e.code, 'code', code));
  Future<String> secondPatient() async {
    final f = TrainingEvidenceFixture.cases[1];
    final op = await identity.prepare('identity-two', f.input, f.id);
    await SqliteRegistrationRepository(store, actorId: 'reviewer').review(
      op.reviewId!,
      0,
      ReviewDecision.reviewed,
      ReviewReason.distinctSynthetic,
    );
    return (await identity.complete('identity-two')).resultReference!;
  }

  Future<AgendaItem> current({String branch = 'training-branch'}) async =>
      (await repo.agenda(branch, when(), 1)).single;

  test(
    'weekly multi-interval availability and closed day/break boundaries',
    () async {
      final s = await repo.schedule('training-branch', 'doctor-a');
      expect(s.availability(when()).map((r) => r.toList()), [
        [540, 720],
        [780, 1020],
      ]);
      expect(s.availability(when(day: 6)), isEmpty);
      await expectLater(
        repo.execute(book('break', hour: 12)),
        fails('outside_schedule'),
      );
      await expectLater(
        repo.execute(book('span-break', hour: 11, minute: 30, minutes: 120)),
        fails('outside_schedule'),
      );
      await repo.execute(book('booking'));
      expect((await current()).doctorId, 'doctor-a');
    },
  );
  test(
    'leave flags existing booking without cancelling or touching original',
    () async {
      await repo.execute(book('booking'));
      final original = await (await store.database).query('training_bookings');
      await repo.execute(exception('leave', 'leave'));
      expect((await current()).status, 'booked');
      expect((await current()).scheduleConflict, isTrue);
      expect(await (await store.database).query('training_bookings'), original);
      await expectLater(
        repo.execute(book('during-leave', hour: 10)),
        fails('outside_schedule'),
      );
      await repo.execute(exception('leave', 'leave'));
      expect(
        (await (await store.database).query('scheduling_operations')).length,
        2,
      );
    },
  );
  test('extra working day and hour override with explicit revisions', () async {
    await expectLater(
      repo.execute(book('friday', day: 6)),
      fails('outside_schedule'),
    );
    await repo.execute(
      exception(
        'extra',
        'extra',
        date: '2040-01-06',
        ranges: [const WorkInterval(600, 720)],
      ),
    );
    await repo.execute(book('friday-valid', day: 6, hour: 10));
    await expectLater(
      repo.execute(
        exception(
          'wrong-extra',
          'extra',
          ranges: [const WorkInterval(600, 720)],
        ),
      ),
      fails('extra_requires_closed_day'),
    );
    await repo.execute(
      exception('override', 'override', ranges: [const WorkInterval(840, 960)]),
    );
    await expectLater(repo.execute(book('morning')), fails('outside_schedule'));
    await repo.execute(book('afternoon', hour: 14));
  });
  test(
    'inherit restores weekly schedule and exception history remains',
    () async {
      await repo.execute(exception('leave', 'leave'));
      await repo.execute(exception('inherit', 'inherit', revision: 1));
      expect(
        (await repo.schedule(
          'training-branch',
          'doctor-a',
        )).availability(when()).length,
        2,
      );
      expect(
        (await (await store.database).query(
          'doctor_exceptions',
        )).single['revision'],
        2,
      );
      expect(
        (await (await store.database).query('scheduling_operations')).length,
        2,
      );
    },
  );
  test(
    'weekly editing normalizes adjacent intervals and rejects overlaps',
    () async {
      SchedulingCommand command(
        String id,
        List<WorkInterval> ranges,
        int revision,
      ) => SchedulingCommand(
        id: id,
        action: 'weekly',
        branchId: 'training-branch',
        doctorId: 'doctor-a',
        weekday: 1,
        intervals: ranges,
        expectedRevision: revision,
        reason: 'جدول صناعي',
      );
      await repo.execute(
        command('weekly', [
          const WorkInterval(540, 600),
          const WorkInterval(600, 720),
          const WorkInterval(780, 900),
        ], 1),
      );
      final profile = await repo.schedule('training-branch', 'doctor-a');
      expect(profile.weekly[1]!.ranges.map((e) => e.toList()), [
        [540, 720],
        [780, 900],
      ]);
      await expectLater(
        repo.execute(
          command('bad', [
            const WorkInterval(500, 700),
            const WorkInterval(600, 800),
          ], 2),
        ),
        fails('invalid_intervals'),
      );
      await expectLater(
        repo.execute(command('stale', [const WorkInterval(500, 700)], 1)),
        fails('revision_conflict'),
      );
    },
  );
  test('doctor membership, explicit selection and identity gate', () async {
    await expectLater(
      repo.execute(
        book('wrong-doc', doctor: 'doctor-b', branch: 'training-branch-b'),
      ),
      fails('doctor_unavailable'),
    );
    await expectLater(
      repo.execute(book('legacy', ref: 'SN-1001')),
      fails('identity_unresolved'),
    );
    await expectLater(
      repo.execute(
        SchedulingCommand(
          id: 'missing',
          action: 'book',
          branchId: 'training-branch',
          reference: reference,
          start: when(),
          minutes: 30,
        ),
      ),
      fails('doctor_unavailable'),
    );
  });
  test(
    'same doctor conflicts across branches but distinct doctors can run concurrently',
    () async {
      final other = await secondPatient();
      await repo.execute(book('one'));
      await expectLater(
        repo.execute(book('cross', ref: other, branch: 'training-branch-b')),
        fails('doctor_conflict'),
      );
      await repo.execute(book('other-doctor', ref: other, doctor: 'doctor-b'));
      expect((await repo.agenda('training-branch', when(), 1)).length, 2);
      await repo.execute(
        book('cross-later', branch: 'training-branch-b', hour: 10),
      );
      expect(
        (await repo.agenda(
          'training-branch-b',
          when(),
          7,
          doctor: 'doctor-a',
        )).single.id,
        'cross-later',
      );
    },
  );
  test(
    'conservative patient overlap is separate from doctor conflict',
    () async {
      await repo.execute(book('one'));
      await expectLater(
        repo.execute(book('patient-overlap', doctor: 'doctor-b', minute: 10)),
        fails('patient_conflict'),
      );
    },
  );
  test(
    'M2.1 original rows remain unassigned and normal doctorless writes deny',
    () async {
      final legacy = SqliteAppointmentRepository(identity);
      await expectLater(
        legacy.book('disabled', book('x').bookingInput),
        fails('doctor_required'),
      );
      await SqliteAppointmentRepository(
        identity,
        allowLegacyBooking: true,
      ).book('old-v5', book('x').bookingInput);
      expect((await current()).doctorId, isNull);
      await expectLater(
        repo.execute(book('conflict', hour: 9, minute: 10)),
        fails('unassigned_legacy_conflict'),
      );
      await repo.execute(
        change(
          'assign-explicitly',
          'reschedule',
          booking: 'old-v5',
          doctor: 'doctor-b',
        ),
      );
      expect((await current()).doctorId, 'doctor-b');
      expect(await (await store.database).query('booking_doctors'), isEmpty);
      expect(
        (await (await store.database).query(
          'training_bookings',
        )).single['start_local'],
        '2040-01-02T09:00',
      );
    },
  );
  test(
    'agenda follows the latest effective window and doctor after two moves',
    () async {
      const branch = 'training-branch';
      await repo.execute(book('booking'));
      await repo.execute(
        change('later', 'reschedule', day: 9, doctor: 'doctor-b'),
      );
      expect(await repo.agenda(branch, when(), 7), isEmpty);
      expect(
        (await repo.agenda(
          branch,
          when(day: 9),
          1,
          doctor: 'doctor-b',
        )).single.id,
        'booking',
      );
      await repo.execute(change('return', 'reschedule', day: 2, revision: 1));
      expect(await repo.agenda(branch, when(day: 9), 1), isEmpty);
      expect(await repo.agenda(branch, when(), 1, doctor: 'doctor-b'), isEmpty);
      expect((await repo.agenda(branch, when(), 1)).single.revision, 2);
    },
  );
  for (final actor in ['reception', 'training-clinician', 'training-manager']) {
    test('role title alone grants nothing: $actor', () async {
      final denied = SqliteSchedulingRepository(store, TrainingSession(actor));
      await expectLater(denied.branches(), fails('scheduling_denied'));
      await expectLater(
        denied.execute(book('denied')),
        fails('scheduling_denied'),
      );
    });
  }
  test(
    'cancel and reschedule capabilities are independent and actor-bound',
    () async {
      await repo.execute(book('booking'));
      final moveOnly = SqliteSchedulingRepository(
        store,
        TrainingSession('training-clinician'),
        grants: SchedulingGrants(
          actorId: 'training-clinician',
          branches: {'training-branch'},
          reschedule: true,
        ),
      );
      await expectLater(
        moveOnly.execute(change('no-cancel', 'cancel')),
        fails('scheduling_denied'),
      );
      await moveOnly.execute(change('move', 'reschedule'));
      final cancelOnly = SqliteSchedulingRepository(
        store,
        TrainingSession('training-manager'),
        grants: SchedulingGrants(
          actorId: 'training-manager',
          branches: {'training-branch'},
          cancel: true,
        ),
      );
      await expectLater(
        cancelOnly.execute(change('no-move', 'reschedule', revision: 1)),
        fails('scheduling_denied'),
      );
      await cancelOnly.execute(change('cancel', 'cancel', revision: 1));
      final mismatched = SqliteSchedulingRepository(
        store,
        TrainingSession('wrong'),
        grants: allScheduleGrants('reception'),
      );
      await expectLater(
        mismatched.agenda('training-branch', when(), 1),
        fails('scheduling_denied'),
      );
    },
  );
  test('scope, reason and revision checks leave no partial history', () async {
    await repo.execute(book('booking'));
    await expectLater(
      repo.execute(change('reason', 'cancel', reason: ' ')),
      fails('invalid_command'),
    );
    await expectLater(
      repo.execute(change('branch', 'cancel', branch: 'unapproved')),
      fails('scheduling_denied'),
    );
    await expectLater(
      repo.execute(change('revision', 'cancel', revision: 1)),
      fails('revision_conflict'),
    );
    expect((await repo.history('training-branch', 'booking')).length, 1);
  });
  test(
    'cancel preserves original, audit old/new, visits, counters and financial boundary',
    () async {
      await repo.execute(book('booking'));
      final db = await store.database;
      final original = await db.query('training_bookings'),
          visits = await db.query('visits'),
          appointments = await db.query('appointments'),
          counters = await db.query('counters');
      await repo.execute(change('cancel', 'cancel'));
      expect((await current()).status, 'cancelled');
      expect(await db.query('training_bookings'), original);
      expect(await db.query('visits'), visits);
      expect(await db.query('appointments'), appointments);
      expect(await db.query('counters'), counters);
      final entry = (await repo.history('training-branch', 'booking')).last;
      expect(entry.before['status'], 'booked');
      expect(entry.after['status'], 'cancelled');
      expect(DateTime.parse(entry.time).isUtc, isTrue);
      expect(entry.actor, 'reception');
      await expectLater(
        repo.execute(change('reactivate', 'reschedule', revision: 1)),
        fails('state_restricted'),
      );
      await repo.execute(change('cancel', 'cancel'));
      expect((await repo.history('training-branch', 'booking')).length, 2);
    },
  );
  test(
    'Arrived is protected without introducing an arrival workflow',
    () async {
      await repo.execute(book('booking'));
      final db = await store.database;
      final before = (await current()).snapshot();
      final after = {...before, 'status': 'arrived', 'revision': 1};
      await db.transaction((tx) async {
        await tx.insert('scheduling_operations', {
          'id': 'arrived-fixture',
          'action': 'synthetic_arrival_fixture',
          'payload': '{}',
          'actor_id': 'synthetic-fixture',
          'organization_id': 'training-org',
          'branch_id': 'training-branch',
          'reason': 'fixture only, no arrival API',
          'before_json': jsonEncode(before),
          'after_json': jsonEncode(after),
          'result_json': '{"booking_id":"booking"}',
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
        await tx.insert('booking_changes', {
          'operation_id': 'arrived-fixture',
          'booking_id': 'booking',
          'revision': 1,
          'doctor_id': 'doctor-a',
          'start_local': '2040-01-02T09:00',
          'start_tick': book('x').bookingInput.tick,
          'duration_minutes': 30,
          'status': 'arrived',
        });
      });
      await expectLater(
        repo.execute(change('cancel-arrived', 'cancel', revision: 1)),
        fails('state_restricted'),
      );
      await expectLater(
        repo.execute(change('move-arrived', 'reschedule', revision: 1)),
        fails('state_restricted'),
      );
      expect((await current()).status, 'arrived');
    },
  );
  test(
    'reschedule revalidates availability, preserves original and append-only history',
    () async {
      await repo.execute(book('booking'));
      final base = await (await store.database).query('training_bookings');
      await expectLater(
        repo.execute(change('bad-hours', 'reschedule', hour: 12)),
        fails('outside_schedule'),
      );
      await repo.execute(change('move', 'reschedule'));
      await repo.execute(change('move', 'reschedule'));
      expect((await current()).startLocal, '2040-01-02T10:00');
      expect((await current()).revision, 1);
      expect(await (await store.database).query('training_bookings'), base);
      final history = await repo.history('training-branch', 'booking');
      expect(history.last.before['start'], '2040-01-02T09:00');
      expect(history.last.after['start'], '2040-01-02T10:00');
      await expectLater(
        repo.execute(change('new-stale', 'reschedule', hour: 11)),
        fails('revision_conflict'),
      );
      await expectLater(
        repo.execute(change('same-values', 'reschedule', revision: 1)),
        fails('no_change'),
      );
    },
  );
  test(
    'conflicting reschedule leaves no audit and a new attempt is rechecked',
    () async {
      final other = await secondPatient();
      await repo.execute(book('booking'));
      await repo.execute(
        book('blocking', ref: other, branch: 'training-branch-b', hour: 10),
      );
      final db = await store.database;
      final originals = await db.query('training_bookings');
      final conflict = change('conflicting-attempt', 'reschedule');
      await expectLater(repo.execute(conflict), fails('doctor_conflict'));
      expect(await repo.recover(conflict), isNull);
      expect((await current()).revision, 0);
      expect(await db.query('booking_changes'), isEmpty);
      expect(await repo.history('training-branch', 'booking'), hasLength(1));

      final retry = change('corrected-attempt', 'reschedule', hour: 11);
      final reader = SqliteSchedulingRepository(
        store,
        TrainingSession('reception'),
        grants: SchedulingGrants(
          actorId: 'reception',
          branches: {'training-branch'},
          agenda: true,
        ),
      );
      await expectLater(reader.execute(retry), fails('scheduling_denied'));
      expect(await repo.recover(retry), isNull);

      final receipt = await repo.execute(retry);
      expect(receipt.bookingId, 'booking');
      expect((await current()).startLocal, '2040-01-02T11:00');
      expect(await db.query('training_bookings'), originals);
      final history = await repo.history('training-branch', 'booking');
      expect(history.map((event) => event.operationId), ['booking', retry.id]);
      expect(history.last.before['revision'], 0);
      expect(history.last.after['revision'], 1);
      expect(history.last.after['branch'], 'training-branch');
      expect(history.last.after['doctor'], 'doctor-a');
    },
  );

  test(
    'concurrent canonical requests and durable aliases reject conflicting payloads',
    () async {
      final receipts = await Future.wait(
        List.generate(6, (i) => repo.execute(book('request-$i'))),
      );
      expect(receipts.map((e) => e.bookingId).toSet().length, 1);
      expect(
        (await (await store.database).query('training_bookings')).length,
        1,
      );
      expect(
        (await (await store.database).query('scheduling_operations')).length,
        1,
      );
      await expectLater(
        repo.execute(book('request-5', hour: 10)),
        fails('operation_payload_mismatch'),
      );
    },
  );
  test(
    'concurrent cross-branch conflict permits only one doctor booking',
    () async {
      Future<bool> attempt(SchedulingCommand c) async {
        try {
          await repo.execute(c);
          return true;
        } on BookingFailure catch (e) {
          expect(e.code, 'doctor_conflict');
          return false;
        }
      }

      final results = await Future.wait([
        attempt(book('a')),
        attempt(book('b', branch: 'training-branch-b')),
      ]);
      expect(results.where((r) => r).length, 1);
    },
  );
  test('concurrent cancellation/reschedule use optimistic revision', () async {
    await repo.execute(book('booking'));
    Future<bool> attempt(SchedulingCommand c) async {
      try {
        await repo.execute(c);
        return true;
      } on BookingFailure catch (e) {
        expect(['revision_conflict', 'state_restricted'], contains(e.code));
        return false;
      }
    }

    final results = await Future.wait([
      attempt(change('cancel', 'cancel')),
      attempt(change('move', 'reschedule')),
    ]);
    expect(results.where((r) => r).length, 1);
    expect((await repo.history('training-branch', 'booking')).length, 2);
  });
  test(
    'audit failure rolls back original booking and doctor association',
    () async {
      final db = await store.database;
      await db.execute(
        "CREATE TRIGGER fail_schedule BEFORE INSERT ON scheduling_operations BEGIN SELECT RAISE(ABORT, 'synthetic audit failure'); END",
      );
      await expectLater(
        repo.execute(book('fail')),
        throwsA(isA<DatabaseException>()),
      );
      expect(await db.query('training_bookings'), isEmpty);
      expect(await db.query('booking_doctors'), isEmpty);
      expect(await db.query('booking_audit'), isEmpty);
      expect(await repo.recover(book('fail')), isNull);
    },
  );
  test(
    'unknown acknowledgement blocks repeat/context change and reconciles read-only',
    () async {
      await repo.execute(book('booking'));
      final lost = LostSchedulingAck(
        store,
        session,
        grants: allScheduleGrants('reception'),
      );
      final cubit = SchedulingCubit(lost);
      await cubit.load();
      await cubit.filter(branch: 'training-branch', day: when());
      await cubit.execute(change('cancel', 'cancel'));
      expect(cubit.state.phase, SchedulingPhase.unknown);
      await cubit.execute(change('cancel', 'cancel'));
      await cubit.filter(branch: 'training-branch-b');
      expect(cubit.state.branch, 'training-branch');
      expect(lost.calls, 1);
      await cubit.load();
      expect(cubit.state.phase, SchedulingPhase.ready);
      expect(cubit.state.items.single.status, 'cancelled');
      expect(lost.calls, 1);
      await cubit.close();
    },
  );
  test(
    'stale agenda reply and context revocation clear protected state',
    () async {
      await repo.execute(book('booking'));
      final delayed = DelayedAgenda(
        store,
        session,
        grants: allScheduleGrants('reception'),
      );
      final cubit = SchedulingCubit(delayed);
      await cubit.load();
      final loading = cubit.filter(branch: 'training-branch', day: when());
      await delayed.ready.future;
      session.loseContext();
      expect(cubit.state.items, isEmpty);
      delayed.release.complete();
      await loading;
      expect(cubit.state.phase, SchedulingPhase.denied);
      expect(cubit.state.items, isEmpty);
      await cubit.close();
    },
  );
  test(
    'minimum-disclosure agenda/history and local restart persistence',
    () async {
      final request = book('booking');
      await repo.execute(request);
      await repo.execute(change('move', 'reschedule'));
      final entry = (await current()).snapshot();
      expect(entry.keys.toSet(), {
        'id',
        'reference',
        'branch',
        'doctor',
        'start',
        'minutes',
        'status',
        'revision',
      });
      final db = await store.database;
      await db.update(
        'scheduling_operations',
        {
          'before_json':
              '{"phone":"00000000000","balance":42,"reference":{"phone":"00000000000"}}',
        },
        where: 'id = ?',
        whereArgs: ['booking'],
      );
      expect(
        (await repo.history('training-branch', 'booking')).first.before,
        isEmpty,
      );
      await store.close();
      store = LocalDatabase(
        path: '${dir.path}/synthetic.sqlite',
        factory: databaseFactoryFfi,
      );
      repo = SqliteSchedulingRepository(
        store,
        TrainingSession('reception'),
        grants: allScheduleGrants('reception'),
      );
      expect((await repo.recover(request))!.bookingId, 'booking');
      expect((await current()).startLocal, '2040-01-02T10:00');
      expect((await repo.execute(book('new-transport'))).bookingId, 'booking');
      expect((await current()).revision, 1);
      expect(
        await (await store.database).rawQuery('PRAGMA foreign_key_check'),
        isEmpty,
      );
    },
  );
  test('overdue remains booked: no automatic No-show or attendance', () async {
    final command = SchedulingCommand(
      id: 'past',
      action: 'book',
      branchId: 'training-branch',
      reference: reference,
      doctorId: 'doctor-a',
      start: DateTime(2020, 1, 6, 9),
      minutes: 30,
    );
    await repo.execute(command);
    expect(
      (await repo.agenda(
        'training-branch',
        DateTime(2020, 1, 6),
        1,
      )).single.status,
      'booked',
    );
    expect(await (await store.database).query('booking_changes'), isEmpty);
  });
  test(
    'post-commit typed read denial remains unknown until reconciliation',
    () async {
      final service = DeniedReadAfterBooking(
        store,
        session,
        grants: allScheduleGrants('reception'),
      );
      final adapter = DoctorAppointmentAdapter(service, 'training-branch');
      final cubit = AppointmentCubit(adapter, reference);
      await cubit.load();
      final input = BookingInput(
        reference: reference,
        branchId: 'training-branch',
        doctorId: 'doctor-a',
        start: when(),
        minutes: 30,
      );
      await cubit.submit(input);
      expect(cubit.state.phase, BookingPhase.unknown);
      await cubit.submit(input);
      expect(
        (await (await store.database).query('training_bookings')).length,
        1,
      );
      service.deny = false;
      await cubit.load();
      expect(cubit.state.phase, BookingPhase.saved);
      expect(
        (await (await store.database).query('scheduling_operations')).length,
        1,
      );
      await cubit.close();
    },
  );
}
