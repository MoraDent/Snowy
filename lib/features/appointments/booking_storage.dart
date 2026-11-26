import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'appointment_repository.dart';

// Shared atomic base-booking persistence. Caller authorizes and checks conflicts.
Future<Map<String, Object?>> insertTrainingBooking(
  DatabaseExecutor txn,
  String id,
  BookingInput input,
  String patient,
  String actor,
  String reason,
) async {
  final stamp = DateTime.now().toUtc().toIso8601String();
  final row = <String, Object?>{
    'operation_id': id,
    'patient_id': patient,
    'patient_reference': input.reference,
    'organization_id': 'training-org',
    'branch_id': input.branchId,
    'start_local': input.key,
    'duration_minutes': input.minutes,
    'start_tick': input.tick,
    'end_tick': input.tick + input.minutes,
    'actor_id': actor,
    'created_at': stamp,
  };
  await txn.insert('training_bookings', row);
  await txn.insert('booking_audit', {
    'id': 'booking:$id',
    'operation_id': id,
    'actor_id': actor,
    'organization_id': 'training-org',
    'branch_id': input.branchId,
    'action': 'appointment_booked',
    'reason_code': reason,
    'created_at': stamp,
  });
  return row;
}
