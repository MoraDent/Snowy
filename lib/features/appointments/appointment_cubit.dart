import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import 'appointment_repository.dart';

enum BookingPhase { loading, ready, saving, saved, unknown, denied, error }

class BookingState {
  const BookingState(
    this.phase, {
    this.items = const [],
    this.saved,
    this.message,
    this.needsReconcile = false,
    this.doctors = const [],
  });
  final List<BookingDoctor> doctors;
  final bool needsReconcile;
  final BookingPhase phase;
  final List<TrainingBooking> items;
  final TrainingBooking? saved;
  final String? message;
}

class AppointmentCubit extends Cubit<BookingState> {
  AppointmentCubit(this.repository, this.reference)
    : super(const BookingState(BookingPhase.loading)) {
    repository.trainingSession.addListener(_changed);
  }
  final AppointmentRepository repository;
  final String reference;
  int _generation = 0;
  bool _busy = false;
  List<BookingDoctor> _doctors = const [];
  String? _id;
  BookingInput? _pending;
  bool _current(int gen) => !isClosed && gen == _generation;
  void _changed() {
    _generation++;
    _doctors = const [];
    if (!isClosed)
      emit(
        BookingState(
          BookingPhase.denied,
          needsReconcile: _pending != null,
          message:
              'تغيّر سياق التدريب أو الصلاحية. البيانات محجوبة؛ استعد السياق الأصلي واستعلم عن النتيجة.',
        ),
      );
  }

  @override
  Future<void> close() {
    repository.trainingSession.removeListener(_changed);
    return super.close();
  }

  String _message(Object e) => e is BookingFailure
      ? switch (e.code) {
          'identity_unresolved' =>
            'هوية التدريب غير محسومة أو المريض غير متاح؛ ارجع لمسار التسجيل والمراجعة.',
          'doctor_conflict' ||
          'patient_conflict' ||
          'unassigned_legacy_conflict' =>
            'تعارض حجز محلي؛ لا يوجد تجاوز. راجع أجندة الطبيب.',
          'outside_schedule' =>
            'الوقت خارج جدول عمل الطبيب أو داخل إجازة/استراحة.',
          'doctor_unavailable' => 'اختار طبيبًا متاحًا في الفرع.',
          'scheduling_denied' => 'منحة الحجز أو سياق التدريب غير متاحين.',
          'training_overlap' =>
            'تداخل مع حجز محلي جديد. اختار وقتًا تاني؛ لا يوجد تجاوز للسعة التدريبية.',
          'invalid_booking' =>
            'راجع التاريخ والمدة: من دقيقة إلى ٤٨٠ دقيقة للتدريب فقط.',
          'operation_payload_mismatch' =>
            'معرّف العملية مرتبط بمدخلات مختلفة؛ لم يتم استبدال الحجز.',
          _ => 'الصلاحية أو الفرع غير متاحين للحجز التدريبي.',
        }
      : 'النتيجة غير مؤكدة. استعلم قبل أي إعادة إرسال.';
  Future<void> load() async {
    if (_busy) return;
    _busy = true;
    final gen = _generation;
    emit(const BookingState(BookingPhase.loading));
    try {
      await repository.checkPatient(reference);
      final source = repository;
      final doctors = source is DoctorSelectionSource
          ? await (source as DoctorSelectionSource).doctorsForBooking()
          : const <BookingDoctor>[];
      TrainingBooking? found;
      if (_id != null && _pending != null)
        found = await repository.reconcile(_id!, _pending!);
      final rows = await repository.bookings(reference);
      if (_current(gen)) {
        _doctors = List.unmodifiable(doctors);
        if (found == null) {
          _id = null;
          _pending = null;
        }
        emit(
          BookingState(
            found == null ? BookingPhase.ready : BookingPhase.saved,
            items: rows,
            doctors: _doctors,
            saved: found,
          ),
        );
      }
    } catch (e) {
      if (_current(gen))
        emit(
          BookingState(
            _pending != null ? BookingPhase.unknown : BookingPhase.denied,
            message: _message(e),
          ),
        );
    } finally {
      _busy = false;
    }
  }

  Future<void> submit(BookingInput input) async {
    if (_busy ||
        state.phase != BookingPhase.ready && state.phase != BookingPhase.error)
      return;
    _busy = true;
    final gen = _generation;
    _id ??= const Uuid().v4();
    _pending = input;
    emit(const BookingState(BookingPhase.saving));
    var applied = false;
    try {
      final saved = await repository.book(_id!, input);
      applied = true;
      final rows = await repository.bookings(reference);
      if (_current(gen))
        emit(
          BookingState(
            BookingPhase.saved,
            items: rows,
            saved: saved,
            doctors: _doctors,
          ),
        );
    } catch (e) {
      if (_current(gen)) {
        final known = e is BookingFailure && !applied;
        if (known) {
          _pending = null;
          _id = null;
        }
        emit(
          BookingState(
            known
                ? (const {
                        'scheduling_denied',
                        'training_access_denied',
                        'training_context_unavailable',
                        'identity_unresolved',
                        'branch_unavailable',
                      }.contains(e.code)
                      ? BookingPhase.denied
                      : BookingPhase.error)
                : BookingPhase.unknown,
            message: _message(e),
            doctors: _doctors,
          ),
        );
      }
    } finally {
      _busy = false;
    }
  }

  Future<List<int>> availableStarts(BookingInput selection) async {
    final source = repository;
    if (source is! BookingAvailabilitySource ||
        selection.reference != reference ||
        (state.phase != BookingPhase.ready &&
            state.phase != BookingPhase.error)) {
      throw const BookingFailure('scheduling_denied');
    }
    return (source as BookingAvailabilitySource).availableStarts(selection);
  }

  Future<void> newBooking() async {
    if (_busy || state.phase != BookingPhase.saved) return;
    _id = null;
    _pending = null;
    await load();
  }
}
