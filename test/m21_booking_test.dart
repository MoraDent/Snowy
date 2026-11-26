import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/registration/data/sqlite_registration_repository.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import 'package:snowy_clinic/features/appointments/appointment_repository.dart';
import 'package:snowy_clinic/features/appointments/sqlite_appointment_repository.dart';
import 'package:snowy_clinic/features/appointments/appointment_cubit.dart';

class LostBookingAck extends SqliteAppointmentRepository {
  LostBookingAck(super.access) : super(allowLegacyBooking: true);
  int calls = 0;
  @override
  Future<TrainingBooking> book(String id, BookingInput input) async {
    calls++;
    await super.book(id, input);
    throw StateError('synthetic lost acknowledgement');
  }
}

void main() {
  sqfliteFfiInit();
  late Directory dir;
  late LocalDatabase store;
  late SqliteRegistrationRepository access;
  late SqliteAppointmentRepository repo;
  late String ref;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('snowy_m21_');
    store = LocalDatabase(
      path: '${dir.path}/synthetic.sqlite',
      factory: databaseFactoryFfi,
      syntheticTraining: true,
    );
    access = SqliteRegistrationRepository(store);
    await access.selectBranch((await access.branches()).single);
    final f = TrainingEvidenceFixture.cases.first;
    await access.prepare('patient-op', f.input, f.id);
    ref = (await access.complete('patient-op')).resultReference!;
    repo = SqliteAppointmentRepository(access, allowLegacyBooking: true);
  });
  tearDown(() async {
    await store.close();
    await dir.delete(recursive: true);
  });
  BookingInput input({
    String? reference,
    String branch = 'training-branch',
    int hour = 9,
    int minute = 0,
    int minutes = 30,
    int year = 2040,
  }) => BookingInput(
    reference: reference ?? ref,
    branchId: branch,
    start: DateTime(year, 1, 3, hour, minute),
    minutes: minutes,
  );
  Matcher fails(String code) =>
      throwsA(isA<BookingFailure>().having((e) => e.code, 'code', code));
  test(
    'valid booking and audit persist across repository and SQLite restart without clinical effects',
    () async {
      final db = await store.database;
      final visits = await db.query('visits'),
          old = await db.query('appointments'),
          counter = await db.query('counters');
      final saved = await repo.book('one', input());
      expect(saved.startLocal, '2040-01-03T09:00');
      expect(saved.reference, ref);
      await store.close();
      store = LocalDatabase(
        path: '${dir.path}/synthetic.sqlite',
        factory: databaseFactoryFfi,
      );
      repo = SqliteAppointmentRepository(
        SqliteRegistrationRepository(store),
        allowLegacyBooking: true,
      );
      expect((await repo.bookings(ref)).single.operationId, 'one');
      expect((await repo.reconcile('one', input()))!.operationId, 'one');
      final reopened = await store.database;
      expect(await reopened.query('visits'), visits);
      expect(await reopened.query('appointments'), old);
      expect(await reopened.query('counters'), counter);
      expect(
        (await reopened.query('booking_audit')).single['reason_code'],
        'single_local_training_lane_v1',
      );
      expect(await reopened.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      expect(
        (await reopened.rawQuery(
          'PRAGMA integrity_check',
        )).single.values.single,
        'ok',
      );
    },
  );
  for (final mins in [0, -1, 481]) {
    test('reject invalid duration $mins with no write', () async {
      await expectLater(
        repo.book('invalid', input(minutes: mins)),
        fails('invalid_booking'),
      );
      expect(await (await store.database).query('training_bookings'), isEmpty);
    });
  }
  test('reject invalid date and branch', () async {
    await expectLater(
      repo.book('date', input(year: 1900)),
      fails('invalid_booking'),
    );
    await expectLater(
      repo.book('branch', input(branch: 'other')),
      fails('branch_unavailable'),
    );
    await expectLater(repo.book('', input()), fails('invalid_operation'));
  });
  test('legacy UNKNOWN, missing and changed identity cannot book', () async {
    for (final reference in ['SN-1001', 'missing']) {
      await expectLater(
        repo.book(reference, input(reference: reference)),
        fails('identity_unresolved'),
      );
    }
    await (await store.database).update(
      'patients',
      {'full_name': 'تعديل صناعي'},
      where: 'file_number = ?',
      whereArgs: [ref],
    );
    await expectLater(
      repo.book('changed', input()),
      fails('identity_unresolved'),
    );
  });
  test('archived identity cannot book', () async {
    await (await store.database).update(
      'patients',
      {'is_archived': 1},
      where: 'file_number = ?',
      whereArgs: [ref],
    );
    await expectLater(
      repo.book('archive', input()),
      fails('identity_unresolved'),
    );
  });
  for (final actor in [
    'admin-reader',
    'reviewer',
    'observer',
    'untrusted',
    'unknown',
  ]) {
    test('default deny independent appointment capability: $actor', () async {
      final denied = SqliteAppointmentRepository(
        SqliteRegistrationRepository(store, actorId: actor),
      );
      expect(denied.canBook, isFalse);
      await expectLater(
        denied.book('deny', input()),
        fails('training_access_denied'),
      );
      await expectLater(denied.bookings(ref), fails('training_access_denied'));
    });
  }
  test(
    'lost branch context blocks reads/writes and clears active state',
    () async {
      final cubit = AppointmentCubit(repo, ref);
      await cubit.load();
      await cubit.submit(input());
      expect(cubit.state.saved, isNotNull);
      access.trainingSession.loseContext();
      expect(cubit.state.saved, isNull);
      expect(cubit.state.items, isEmpty);
      await expectLater(
        repo.bookings(ref),
        fails('training_context_unavailable'),
      );
      access.trainingSession.restoreOriginalContext();
      await cubit.load();
      expect(cubit.state.items.length, 1);
      await cubit.close();
    },
  );
  test(
    'same ID replay, canonical restart-intent replay and conflict',
    () async {
      await repo.book('id', input());
      expect((await repo.book('id', input())).operationId, 'id');
      expect((await repo.book('new-transport', input())).operationId, 'id');
      await expectLater(
        repo.book('id', input(hour: 10)),
        fails('operation_payload_mismatch'),
      );
      expect((await (await store.database).query('booking_audit')).length, 1);
    },
  );
  test(
    'overlap containment and boundary handling under single training lane',
    () async {
      await repo.book('first', input());
      for (final candidate in [
        input(minute: 15),
        input(hour: 8, minute: 45),
        input(hour: 8, minutes: 120),
      ]) {
        await expectLater(
          repo.book('overlap', candidate),
          fails('training_overlap'),
        );
      }
      await repo.book('adjacent', input(minute: 30));
      expect((await repo.bookings(ref)).length, 2);
    },
  );
  test('concurrent identical operations create one booking/audit', () async {
    final results = await Future.wait(
      List.generate(8, (i) => repo.book('transport-$i', input())),
    );
    expect(results.map((e) => e.operationId).toSet().length, 1);
    expect((await (await store.database).query('booking_audit')).length, 1);
  });
  test('concurrent competing intervals permit exactly one', () async {
    Future<bool> attempt(String id, BookingInput data) async {
      try {
        await repo.book(id, data);
        return true;
      } on BookingFailure catch (e) {
        expect(e.code, 'training_overlap');
        return false;
      }
    }

    final results = await Future.wait([
      attempt('a', input()),
      attempt('b', input(minute: 10)),
    ]);
    expect(results.where((r) => r).length, 1);
  });
  test(
    'audit failure rolls back booking and permits explicit same-ID retry',
    () async {
      final db = await store.database;
      await db.execute(
        "CREATE TRIGGER fail_booking_audit BEFORE INSERT ON booking_audit BEGIN SELECT RAISE(ABORT, 'synthetic failure'); END",
      );
      await expectLater(
        repo.book('audit-fail', input()),
        throwsA(isA<DatabaseException>()),
      );
      expect(await db.query('training_bookings'), isEmpty);
      expect(await repo.reconcile('audit-fail', input()), isNull);
      await db.execute('DROP TRIGGER fail_booking_audit');
      await repo.book('audit-fail', input());
    },
  );
  test(
    'unknown result blocks blind retry then reconciles without another write',
    () async {
      final lost = LostBookingAck(access);
      final cubit = AppointmentCubit(lost, ref);
      await cubit.load();
      await Future.wait([cubit.submit(input()), cubit.submit(input())]);
      expect(cubit.state.phase, BookingPhase.unknown);
      await cubit.submit(input());
      expect(lost.calls, 1);
      await cubit.load();
      expect(cubit.state.phase, BookingPhase.saved);
      expect(lost.calls, 1);
      expect((await repo.bookings(ref)).length, 1);
      await cubit.close();
    },
  );
  test(
    'single lane spans different eligible patients without assigning legacy branch provenance',
    () async {
      final f = TrainingEvidenceFixture.cases[1];
      final held = await access.prepare('second-patient', f.input, f.id);
      await SqliteRegistrationRepository(store, actorId: 'reviewer').review(
        held.reviewId!,
        0,
        ReviewDecision.reviewed,
        ReviewReason.distinctSynthetic,
      );
      final other = (await access.complete('second-patient')).resultReference!;
      await repo.book('one-patient', input());
      await expectLater(
        repo.book('other-patient', input(reference: other)),
        fails('training_overlap'),
      );
      expect(
        (await (await store.database).query(
          'patient_context',
          where: "provenance = 'UNKNOWN'",
        )).length,
        4,
      );
    },
  );
  test('external stored branch loss fails closed during submission', () async {
    final cubit = AppointmentCubit(repo, ref);
    await cubit.load();
    await (await store.database).delete('local_branch_context');
    await cubit.submit(input());
    expect(cubit.state.phase, BookingPhase.denied);
    expect(cubit.state.saved, isNull);
    expect(cubit.state.items, isEmpty);
    await cubit.close();
  });
}
