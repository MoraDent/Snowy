import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/registration/data/sqlite_registration_repository.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import 'package:snowy_clinic/features/appointments/appointment_cubit.dart';
import 'package:snowy_clinic/features/appointments/appointment_repository.dart';
import 'package:snowy_clinic/features/scheduling/doctor_appointment_adapter.dart';
import 'package:snowy_clinic/features/scheduling/scheduling_repository.dart';
import '../tool/m22_physical_ack_probe.dart';

void main() {
  sqfliteFfiInit();
  test(
    'physical probe loses only acknowledgment; real production Cubit reconciles one durable booking',
    () async {
      final store = LocalDatabase(
        path: inMemoryDatabasePath,
        factory: databaseFactoryFfi,
        syntheticTraining: true,
      );
      addTearDown(store.close);
      final identity = SqliteRegistrationRepository(store);
      await identity.selectBranch((await identity.branches()).single);
      final fixture = TrainingEvidenceFixture.cases.first;
      await identity.prepare('probe-patient', fixture.input, fixture.id);
      final ref = (await identity.complete('probe-patient')).resultReference!;
      final repository = PhysicalAckProbeRepository(
        store,
        identity.trainingSession,
        grants: SchedulingGrants(
          actorId: 'reception',
          branches: {'training-branch'},
          book: true,
          agenda: true,
        ),
      );
      final adapter = DoctorAppointmentAdapter(repository, 'training-branch');
      final cubit = AppointmentCubit(adapter, ref);
      addTearDown(cubit.close);
      await cubit.load();
      final input = BookingInput(
        reference: ref,
        branchId: 'training-branch',
        doctorId: 'doctor-a',
        start: DateTime(2040, 1, 2, 9),
        minutes: 30,
      );
      await cubit.submit(input);
      expect(cubit.state.phase, BookingPhase.unknown);
      final db = await store.database;
      final original = (await db.query('training_bookings')).single;
      expect((await db.query('scheduling_operations')).length, 1);
      expect((await db.query('booking_audit')).length, 1);
      await cubit.submit(input);
      expect((await db.query('training_bookings')).single, original);
      await cubit.load();
      expect(cubit.state.phase, BookingPhase.saved);
      expect(cubit.state.saved!.operationId, original['operation_id']);
      final repeated = await adapter.book('probe-new-transport', input);
      expect(repeated.operationId, original['operation_id']);
      expect((await db.query('training_bookings')).single, original);
      expect((await db.query('booking_audit')).length, 1);
      expect((await db.query('scheduling_operations')).length, 1);
    },
  );
}
