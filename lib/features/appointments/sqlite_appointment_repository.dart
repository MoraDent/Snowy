import 'booking_storage.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../registration/data/sqlite_registration_repository.dart';
import '../registration/domain/registration_repository.dart';
import '../training/domain/training_session.dart';
import 'appointment_repository.dart';

class SqliteAppointmentRepository implements AppointmentRepository {
  SqliteAppointmentRepository(this.access, {this.allowLegacyBooking = false});
  final bool allowLegacyBooking;
  final SqliteRegistrationRepository access;
  @override
  TrainingSession get trainingSession => access.trainingSession;
  @override
  bool get canBook => allowLegacyBooking && access.canBookAppointments;
  Future<void> _check(DatabaseExecutor txn, int epoch) async {
    try {
      await access.authorizeBooking(txn, epoch);
    } on RegistrationFailure catch (e) {
      throw BookingFailure(e.code);
    }
  }

  Future<String> _patient(DatabaseExecutor txn, String reference) async {
    try {
      return await access.resolveBookingIdentity(txn, reference);
    } on RegistrationFailure catch (e) {
      throw BookingFailure(e.code);
    }
  }

  TrainingBooking _dto(Map<String, Object?> r) => TrainingBooking(
    operationId: r['operation_id'] as String,
    reference: r['patient_reference'] as String,
    branchId: r['branch_id'] as String,
    startLocal: r['start_local'] as String,
    minutes: r['duration_minutes'] as int,
  );
  T _current<T>(T value, int epoch, {bool written = false}) {
    if (trainingSession.revision != epoch || !canBook) {
      if (written)
        throw StateError(
          'Booking result requires reconciliation after context change',
        );
      throw const BookingFailure('training_access_denied');
    }
    return value;
  }

  void _same(Map<String, Object?> row, BookingInput input) {
    if (row['patient_reference'] != input.reference ||
        row['branch_id'] != input.branchId ||
        row['start_tick'] != input.tick ||
        row['duration_minutes'] != input.minutes ||
        row['actor_id'] != access.actorId)
      throw const BookingFailure('operation_payload_mismatch');
  }

  @override
  Future<void> checkPatient(String reference) async {
    final epoch = trainingSession.revision;
    final db = await access.store.database;
    await db.transaction((txn) async {
      await _check(txn, epoch);
      await _patient(txn, reference);
      await _check(txn, epoch);
    });
  }

  @override
  Future<TrainingBooking> book(String operationId, BookingInput input) async {
    final epoch = trainingSession.revision;
    final db = await access.store.database;
    final result = await db.transaction((txn) async {
      await _check(txn, epoch);
      if (!allowLegacyBooking) throw const BookingFailure('doctor_required');
      input.validate();
      if (operationId.trim().isEmpty || operationId.length > 128)
        throw const BookingFailure('invalid_operation');
      if (input.branchId != SqliteRegistrationRepository.branch)
        throw const BookingFailure('branch_unavailable');
      final patient = await _patient(txn, input.reference);
      final existing = await txn.query(
        'training_bookings',
        where: 'operation_id = ?',
        whereArgs: [operationId],
      );
      if (existing.isNotEmpty) {
        _same(existing.single, input);
        await _check(txn, epoch);
        return _dto(existing.single);
      }
      final canonical = await txn.query(
        'training_bookings',
        where:
            'branch_id = ? AND patient_id = ? AND start_tick = ? AND duration_minutes = ?',
        whereArgs: [input.branchId, patient, input.tick, input.minutes],
      );
      if (canonical.isNotEmpty) {
        _same(canonical.single, input);
        await _check(txn, epoch);
        return _dto(canonical.single);
      }
      final overlap = await txn.query(
        'training_bookings',
        columns: ['operation_id'],
        where: 'branch_id = ? AND start_tick < ? AND end_tick > ?',
        whereArgs: [input.branchId, input.tick + input.minutes, input.tick],
        limit: 1,
      );
      if (overlap.isNotEmpty) throw const BookingFailure('training_overlap');
      final row = await insertTrainingBooking(
        txn,
        operationId,
        input,
        patient,
        access.actorId,
        'single_local_training_lane_v1',
      );
      await _check(txn, epoch);
      return _dto(row);
    });
    return _current(result, epoch, written: true);
  }

  @override
  Future<TrainingBooking?> reconcile(
    String operationId,
    BookingInput input,
  ) async {
    final epoch = trainingSession.revision;
    final db = await access.store.database;
    final result = await db.transaction((txn) async {
      await _check(txn, epoch);
      input.validate();
      await _patient(txn, input.reference);
      final rows = await txn.query(
        'training_bookings',
        where: 'operation_id = ?',
        whereArgs: [operationId],
      );
      final matches = rows.isNotEmpty
          ? rows
          : await txn.query(
              'training_bookings',
              where:
                  'patient_reference = ? AND branch_id = ? AND start_tick = ? AND duration_minutes = ?',
              whereArgs: [
                input.reference,
                input.branchId,
                input.tick,
                input.minutes,
              ],
            );
      if (matches.isEmpty) {
        await _check(txn, epoch);
        return null;
      }
      _same(matches.single, input);
      await _check(txn, epoch);
      return _dto(matches.single);
    });
    return _current(result, epoch);
  }

  @override
  Future<List<TrainingBooking>> bookings(String reference) async {
    final epoch = trainingSession.revision;
    final db = await access.store.database;
    final result = await db.transaction((txn) async {
      await _check(txn, epoch);
      final patient = await _patient(txn, reference);
      final rows = await txn.query(
        'training_bookings',
        where: 'patient_id = ? AND branch_id = ?',
        whereArgs: [patient, SqliteRegistrationRepository.branch],
        orderBy: 'start_tick',
      );
      await _check(txn, epoch);
      return List<TrainingBooking>.unmodifiable(rows.map(_dto));
    });
    return _current(result, epoch);
  }
}
