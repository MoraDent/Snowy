import 'dart:convert';
import '../appointments/appointment_repository.dart';
import '../training/domain/training_session.dart';
export '../appointments/appointment_repository.dart' show BookingFailure;

class SchedulingGrants {
  SchedulingGrants({
    this.actorId = '',
    Set<String> branches = const {},
    this.agenda = false,
    this.book = false,
    this.arrive = false,
    this.manage = false,
    this.cancel = false,
    this.reschedule = false,
    this.readHistory = true,
  }) : branches = Set.unmodifiable(branches);
  final String actorId;
  final Set<String> branches;
  final bool agenda, book, arrive, manage, cancel, reschedule, readHistory;
  bool allows(String action) => switch (action) {
    'book' => book,
    'arrive' => arrive,
    'weekly' || 'exception' => manage,
    'cancel' => cancel,
    'reschedule' => reschedule,
    'agenda' || 'schedule' => agenda || manage,
    'history' => readHistory && (agenda || manage),
    _ => false,
  };
}

class SchedulingBranch {
  const SchedulingBranch(this.id, this.name);
  final String id, name;
}

class TrainingDoctor {
  const TrainingDoctor(this.id, this.name);
  final String id, name;
}

class WorkInterval {
  const WorkInterval(this.start, this.end);
  final int start, end;
  List<int> toList() => [start, end];
}

List<WorkInterval> normalizeIntervals(List<WorkInterval> input) {
  final sorted = [...input]..sort((a, b) => a.start.compareTo(b.start));
  final result = <WorkInterval>[];
  for (final i in sorted) {
    if (i.start < 0 || i.end > 1440 || i.start >= i.end)
      throw const BookingFailure('invalid_intervals');
    if (result.isNotEmpty && i.start < result.last.end)
      throw const BookingFailure('invalid_intervals');
    if (result.isNotEmpty && i.start == result.last.end) {
      final last = result.removeLast();
      result.add(WorkInterval(last.start, i.end));
    } else {
      result.add(i);
    }
  }
  return List.unmodifiable(result);
}

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
List<WorkInterval> decodeIntervals(String raw) => (jsonDecode(raw) as List)
    .map((e) => WorkInterval(e[0] as int, e[1] as int))
    .toList();
String encodeIntervals(List<WorkInterval> ranges) =>
    jsonEncode(ranges.map((e) => e.toList()).toList());

class WorkingPattern {
  const WorkingPattern(this.ranges, this.revision, {this.kind = 'weekly'});
  final List<WorkInterval> ranges;
  final int revision;
  final String kind;
}

class DoctorSchedule {
  DoctorSchedule(this.weekly, this.exceptions);
  final Map<int, WorkingPattern> weekly;
  final Map<String, WorkingPattern> exceptions;
  List<WorkInterval> availability(DateTime day) {
    final specific = exceptions[dayKey(day)];
    if (specific != null && specific.kind != 'inherit')
      return specific.kind == 'leave' ? const [] : specific.ranges;
    return weekly[day.weekday]?.ranges ?? const [];
  }
}

class AgendaItem {
  const AgendaItem({
    required this.id,
    required this.reference,
    required this.branchId,
    required this.startLocal,
    required this.minutes,
    required this.status,
    required this.revision,
    this.doctorId,
    this.doctorName,
    this.scheduleConflict = false,
  });
  final String id, reference, branchId, startLocal, status;
  final String? doctorId, doctorName;
  final int minutes, revision;
  final bool scheduleConflict;
  DateTime get start => DateTime.parse(startLocal);
  Map<String, Object?> snapshot() => {
    'id': id,
    'reference': reference,
    'branch': branchId,
    'doctor': doctorId,
    'start': startLocal,
    'minutes': minutes,
    'status': status,
    'revision': revision,
  };
}

class SchedulingCommand {
  SchedulingCommand({
    required this.id,
    required this.action,
    required this.branchId,
    this.bookingId,
    this.reference,
    this.doctorId,
    this.start,
    this.minutes,
    this.expectedRevision = 0,
    this.weekday,
    this.date,
    this.exceptionKind,
    this.reason = 'تدريب: حجز محلي',
    List<WorkInterval> intervals = const [],
  }) : intervals = List.unmodifiable(intervals);
  final String id, action, branchId, reason;
  final String? bookingId, reference, doctorId, date, exceptionKind;
  final DateTime? start;
  final int? minutes, weekday;
  final int expectedRevision;
  final List<WorkInterval> intervals;
  BookingInput get bookingInput => BookingInput(
    reference: reference ?? '',
    branchId: branchId,
    start: start ?? DateTime(1900),
    minutes: minutes ?? 0,
  );
  String get payload => jsonEncode({
    'action': action,
    'branch': branchId,
    'booking': bookingId,
    'reference': reference,
    'doctor': doctorId,
    'start': start == null ? null : bookingInput.key,
    'minutes': minutes,
    'expected': expectedRevision,
    'weekday': weekday,
    'date': date,
    'kind': exceptionKind,
    'reason': reason.trim(),
    'intervals': normalizeIntervals(intervals).map((e) => e.toList()).toList(),
  });
}

class SchedulingReceipt {
  const SchedulingReceipt(this.operationId, {this.bookingId});
  final String operationId;
  final String? bookingId;
}

class SchedulingHistory {
  const SchedulingHistory({
    required this.operationId,
    required this.action,
    required this.actor,
    required this.time,
    required this.reason,
    required this.before,
    required this.after,
  });
  final String operationId, action, actor, time, reason;
  final Map<String, Object?> before, after;
}

abstract class DoctorSchedulingRepository implements TrainingSessionSource {
  SchedulingGrants get grants;
  Future<List<SchedulingBranch>> branches();
  Future<List<TrainingDoctor>> doctors(String branch);
  Future<DoctorSchedule> schedule(String branch, String doctor);
  Future<List<int>> availableStarts(BookingInput selection);
  Future<void> checkPatient(String branch, String reference);
  Future<List<AgendaItem>> agenda(
    String branch,
    DateTime first,
    int days, {
    String? doctor,
  });
  Future<List<AgendaItem>> patientBookings(String branch, String reference);
  Future<List<SchedulingHistory>> history(String branch, String booking);
  Future<SchedulingReceipt> execute(SchedulingCommand command);
  Future<SchedulingReceipt?> recover(SchedulingCommand command);
}
