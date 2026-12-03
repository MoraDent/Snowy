import '../training/domain/training_session.dart';

class BookingInput {
  static const minMinutes = 1;
  static const maxMinutes = 480;

  const BookingInput({
    required this.reference,
    required this.branchId,
    required this.start,
    required this.minutes,
    this.doctorId,
  });
  final String? doctorId;
  final String reference, branchId;
  final DateTime start;
  final int minutes;
  // Floating branch wall time; UTC container supports arithmetic, not an instant.
  DateTime get wall => DateTime.utc(
    start.year,
    start.month,
    start.day,
    start.hour,
    start.minute,
  );
  String get key => wall.toIso8601String().substring(0, 16);
  int get tick => wall.millisecondsSinceEpoch ~/ 60000;
  void validate() {
    if (reference.trim().isEmpty ||
        branchId.isEmpty ||
        start.year < 2020 ||
        start.year > 2100 ||
        start.second != 0 ||
        start.millisecond != 0 ||
        start.microsecond != 0 ||
        minutes < minMinutes ||
        minutes > maxMinutes)
      throw const BookingFailure('invalid_booking');
  }
}

class TrainingBooking {
  const TrainingBooking({
    required this.operationId,
    required this.reference,
    required this.branchId,
    required this.startLocal,
    required this.minutes,
    this.doctorName,
    this.status = 'booked',
  });
  final String? doctorName;
  final String status;
  final String operationId, reference, branchId, startLocal;
  final int minutes;
}

class BookingFailure implements Exception {
  const BookingFailure(this.code);
  final String code;
}

abstract class AppointmentRepository implements TrainingSessionSource {
  bool get canBook;
  Future<void> checkPatient(String reference);
  Future<TrainingBooking> book(String operationId, BookingInput input);
  Future<TrainingBooking?> reconcile(String operationId, BookingInput input);
  Future<List<TrainingBooking>> bookings(String reference);
}

class BookingDoctor {
  const BookingDoctor(this.id, this.name);
  final String id, name;
}

abstract class BookingAvailabilitySource {
  Future<List<int>> availableStarts(BookingInput selection);
}

abstract class DoctorSelectionSource {
  Future<List<BookingDoctor>> doctorsForBooking();
}
