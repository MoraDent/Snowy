import '../appointments/appointment_repository.dart';
import '../training/domain/training_session.dart';
import 'scheduling_repository.dart';

class DoctorBookingResultUnknown implements Exception {
  DoctorBookingResultUnknown(this.cause);
  final Object cause;
  @override
  String toString() =>
      'Doctor booking committed; reconciliation read failed: $cause';
}

class DoctorAppointmentAdapter
    implements
        AppointmentRepository,
        DoctorSelectionSource,
        BookingAvailabilitySource {
  DoctorAppointmentAdapter(this.scheduling, this.branch);
  final DoctorSchedulingRepository scheduling;
  final String branch;
  @override
  TrainingSession get trainingSession => scheduling.trainingSession;
  @override
  bool get canBook =>
      scheduling.grants.book &&
      scheduling.grants.branches.contains(branch) &&
      scheduling.grants.actorId == trainingSession.actorId &&
      trainingSession.valid &&
      trainingSession.contextValid;
  SchedulingCommand _command(String id, BookingInput input) {
    if (input.branchId != branch)
      throw const BookingFailure('branch_unavailable');
    return SchedulingCommand(
      id: id,
      action: 'book',
      branchId: branch,
      reference: input.reference,
      doctorId: input.doctorId,
      start: input.start,
      minutes: input.minutes,
    );
  }

  @override
  Future<void> checkPatient(String reference) =>
      scheduling.checkPatient(branch, reference);
  @override
  Future<List<BookingDoctor>> doctorsForBooking() async => List.unmodifiable(
    (await scheduling.doctors(branch)).map((d) => BookingDoctor(d.id, d.name)),
  );
  @override
  Future<List<int>> availableStarts(BookingInput selection) async {
    if (selection.branchId != branch) {
      throw const BookingFailure('branch_unavailable');
    }
    return scheduling.availableStarts(selection);
  }

  TrainingBooking _booking(AgendaItem a) => TrainingBooking(
    operationId: a.id,
    reference: a.reference,
    branchId: a.branchId,
    startLocal: a.startLocal,
    minutes: a.minutes,
    doctorName: a.doctorName,
    status: a.status,
  );
  @override
  Future<List<TrainingBooking>> bookings(String reference) async =>
      List<TrainingBooking>.unmodifiable(
        (await scheduling.patientBookings(branch, reference)).map(_booking),
      );
  @override
  Future<TrainingBooking> book(String id, BookingInput input) async {
    final receipt = await scheduling.execute(_command(id, input));
    try {
      return _booking(
        (await scheduling.patientBookings(
          branch,
          input.reference,
        )).singleWhere((a) => a.id == receipt.bookingId),
      );
    } catch (error) {
      throw DoctorBookingResultUnknown(error);
    }
  }

  @override
  Future<TrainingBooking?> reconcile(String id, BookingInput input) async {
    final receipt = await scheduling.recover(_command(id, input));
    if (receipt == null) return null;
    return _booking(
      (await scheduling.patientBookings(
        branch,
        input.reference,
      )).singleWhere((a) => a.id == receipt.bookingId),
    );
  }
}
