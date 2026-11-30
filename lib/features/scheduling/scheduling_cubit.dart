import 'package:flutter_bloc/flutter_bloc.dart';
import 'scheduling_repository.dart';

enum SchedulingPhase { loading, ready, saving, unknown, denied, error }

class SchedulingState {
  const SchedulingState(
    this.phase, {
    this.branches = const [],
    this.doctors = const [],
    this.items = const [],
    this.history = const [],
    this.closedDays = const {},
    this.schedule,
    this.message,
    this.operationId,
    this.pending = false,
    this.branch,
    this.doctor,
    this.editorDoctor,
    this.day,
    this.days = 1,
  });
  final SchedulingPhase phase;
  final List<SchedulingBranch> branches;
  final List<TrainingDoctor> doctors;
  final List<AgendaItem> items;
  final List<SchedulingHistory> history;
  final Set<String> closedDays;
  final DoctorSchedule? schedule;
  final String? message, operationId, branch, doctor, editorDoctor;
  final DateTime? day;
  final int days;
  final bool pending;
}

class SchedulingCubit extends Cubit<SchedulingState> {
  SchedulingCubit(
    this.repository, {
    bool startInWeek = false,
    this.showWeekClosures = false,
    String? initialBranch,
  }) : _branch = initialBranch,
       _days = startInWeek ? 7 : 1,
       super(const SchedulingState(SchedulingPhase.loading)) {
    repository.trainingSession.addListener(_changed);
  }
  final DoctorSchedulingRepository repository;
  final bool showWeekClosures;
  int _generation = 0;
  bool _busy = false;
  SchedulingCommand? _pending;
  String? _branch, _doctor, _editor, _historyBooking;
  DateTime _day = DateTime.now();
  int _days;
  DoctorSchedule? _cachedSchedule;
  List<SchedulingBranch> _branches = const [];
  List<TrainingDoctor> _doctors = const [];
  bool get locked => _busy || _pending != null;
  bool _current(int gen) => !isClosed && _generation == gen;
  void _changed() {
    _generation++;
    _cachedSchedule = null;
    _branches = const [];
    _doctors = const [];
    if (!isClosed)
      emit(
        SchedulingState(
          SchedulingPhase.denied,
          pending: _pending != null,
          message:
              'تم حجب الأجندة بعد تغيّر الجلسة أو السياق. استعد السياق الأصلي واستعلم قبل إعادة الإرسال.',
        ),
      );
  }

  @override
  Future<void> close() {
    repository.trainingSession.removeListener(_changed);
    return super.close();
  }

  static const _unknownMessage =
      'نتيجة العملية غير مؤكدة؛ استعلم عن نفس العملية قبل أي إعادة إرسال.';

  String _message(Object e) => e is BookingFailure
      ? switch (e.code) {
          'scheduling_denied' => 'صلاحية الجدولة أو نطاق الفرع غير متاحين.',
          'doctor_conflict' =>
            'تعارض مع موعد للطبيب في فرع محلي. لا يوجد تجاوز.',
          'patient_conflict' =>
            'تعارض موعد للمريض؛ المنع الحالي قاعدة تدريبية مؤقتة.',
          'unassigned_legacy_conflict' || 'legacy_appointment_unassigned' =>
            'حجز سابق بلا طبيب يحتاج مراجعة؛ لم تتم نسبته لطبيب تلقائيًا.',
          'outside_schedule' => 'الوقت خارج جدول الطبيب أو داخل إجازة/استراحة.',
          'doctor_unavailable' => 'الطبيب غير مرتبط بالفرع المختار.',
          'revision_conflict' =>
            'الحالة تغيّرت. حمّل الأجندة/الجدول وراجعها قبل إجراء جديد.',
          'state_restricted' =>
            'الحالة لا تسمح بالإجراء: لا إلغاء مباشر لوصل، ولا إعادة تنشيط لملغى.',
          'operation_payload_mismatch' =>
            'معرّف العملية مرتبط بطلب مختلف؛ لم تتم إعادة تطبيقه.',
          'invalid_intervals' =>
            'راجع الفترات: بداية قبل النهاية، داخل اليوم ومن غير تداخل.',
          'extra_requires_closed_day' =>
            'اليوم له جدول أسبوعي؛ استخدم تعديل ساعات اليوم بدل يوم إضافي.',
          'no_change' => 'القيم هي الحالة الحالية بالفعل؛ لم يُضف تغيير مكرر.',
          'identity_unresolved' =>
            'هوية المريض غير محسومة أو غير متاحة لهذا المسار.',
          _ => 'راجع المدخلات والسبب ونطاق الجدولة.',
        }
      : _unknownMessage;
  SchedulingState _state(
    SchedulingPhase phase, {
    List<AgendaItem> items = const [],
    List<SchedulingHistory> history = const [],
    Set<String> closedDays = const {},
    DoctorSchedule? schedule,
    String? message,
    String? operationId,
  }) => SchedulingState(
    phase,
    branches: _branches,
    doctors: _doctors,
    items: items,
    history: history,
    closedDays: closedDays,
    schedule: schedule ?? _cachedSchedule,
    message: message,
    operationId: operationId,
    pending: _pending != null,
    branch: _branch,
    doctor: _doctor,
    editorDoctor: _editor,
    day: _day,
    days: _days,
  );
  Future<SchedulingState> _data(
    int gen, {
    String? message,
    String? operationId,
  }) async {
    final branches = await repository.branches();
    final branch = _branch;
    List<TrainingDoctor> doctors = const [];
    List<AgendaItem> items = const [];
    List<SchedulingHistory> history = const [];
    Set<String> closedDays = const {};
    DoctorSchedule? schedule;
    if (branch != null) {
      doctors = await repository.doctors(branch);
      if (repository.grants.agenda) {
        items = await repository.agenda(branch, _day, _days, doctor: _doctor);
        if (showWeekClosures && _days == 7 && _current(gen)) {
          final schedules = await Future.wait([
            for (final doctor in doctors)
              if (_doctor == null || doctor.id == _doctor)
                repository.schedule(branch, doctor.id),
          ]);
          if (schedules.isNotEmpty) {
            closedDays = Set.unmodifiable({
              for (var offset = 0; offset < _days; offset++)
                if (schedules.every(
                  (schedule) => schedule
                      .availability(_day.add(Duration(days: offset)))
                      .isEmpty,
                ))
                  dayKey(_day.add(Duration(days: offset))),
            });
          }
        }
      }
      if (_editor != null)
        schedule = await repository.schedule(branch, _editor!);
      if (_historyBooking != null)
        history = await repository.history(branch, _historyBooking!);
    }
    if (!_current(gen)) throw StateError('Stale scheduling response');
    _cachedSchedule = schedule;
    _branches = List.unmodifiable(branches);
    _doctors = List.unmodifiable(doctors);
    return _state(
      SchedulingPhase.ready,
      items: items,
      history: history,
      closedDays: closedDays,
      schedule: schedule ?? _cachedSchedule,
      message: message,
      operationId: operationId,
    );
  }

  Future<void> load() async {
    if (_busy) return;
    _busy = true;
    final gen = _generation;
    emit(_state(SchedulingPhase.loading));
    try {
      String? message;
      String? operationId;
      final pending = _pending;
      if (pending != null) {
        final result = await repository.recover(pending);
        operationId = result?.operationId;
        message = result == null
            ? 'لم يُعثر على أثر محفوظ. لم يُعد إرسال الطلب؛ راجع الحالة قبل محاولة صريحة.'
            : 'تمت مطابقة العملية المحفوظة؛ لم يُرسل إجراء جديد.';
      }
      final result = await _data(
        gen,
        message: message,
        operationId: operationId,
      );
      if (_current(gen)) {
        _pending = null;
        emit(
          SchedulingState(
            result.phase,
            branches: result.branches,
            doctors: result.doctors,
            items: result.items,
            history: result.history,
            closedDays: result.closedDays,
            schedule: result.schedule,
            message: result.message,
            operationId: result.operationId,
            branch: result.branch,
            doctor: result.doctor,
            editorDoctor: result.editorDoctor,
            day: result.day,
            days: result.days,
          ),
        );
      }
    } catch (e) {
      if (_current(gen))
        emit(
          _state(
            _pending != null
                ? SchedulingPhase.unknown
                : e is BookingFailure && e.code == 'scheduling_denied'
                ? SchedulingPhase.denied
                : SchedulingPhase.error,
            message: _message(e),
          ),
        );
    } finally {
      _busy = false;
    }
  }

  Future<void> filter({
    required String? branch,
    String? doctor,
    DateTime? day,
    int? days,
  }) async {
    if (locked) return;
    _generation++;
    if (branch != _branch) {
      _cachedSchedule = null;
      _editor = null;
      _doctors = const [];
    }
    _historyBooking = null;
    _branch = branch;
    _doctor = doctor;
    _days = days ?? _days;
    if (day != null) _day = DateTime.utc(day.year, day.month, day.day);
    if (_days == 7) _day = _day.subtract(Duration(days: _day.weekday - 1));
    await load();
  }

  Future<void> editDoctor(String doctor) async {
    if (locked) return;
    _editor = doctor;
    _cachedSchedule = null;
    await load();
  }

  Future<void> showHistory(String booking) async {
    if (locked) return;
    _historyBooking = booking;
    await load();
  }

  /// Returns a confirmed rejection only if execution failed before saving.
  Future<BookingFailure?> execute(SchedulingCommand command) async {
    if (locked) return null;
    _busy = true;
    final gen = _generation;
    _pending = command;
    emit(_state(SchedulingPhase.saving));
    var applied = false;
    try {
      final receipt = await repository.execute(command);
      applied = true;
      final result = await _data(
        gen,
        message: 'العملية محفوظة محليًا — ليست قبولًا مركزيًا.',
        operationId: receipt.operationId,
      );
      if (_current(gen)) {
        _pending = null;
        emit(
          SchedulingState(
            result.phase,
            branches: result.branches,
            doctors: result.doctors,
            items: result.items,
            history: result.history,
            closedDays: result.closedDays,
            schedule: result.schedule,
            message: result.message,
            operationId: result.operationId,
            branch: result.branch,
            doctor: result.doctor,
            editorDoctor: result.editorDoctor,
            day: result.day,
            days: result.days,
          ),
        );
      }
    } catch (e) {
      if (_current(gen)) {
        final known = e is BookingFailure && !applied;
        if (known) _pending = null;
        emit(
          _state(
            known
                ? (e.code == 'scheduling_denied'
                      ? SchedulingPhase.denied
                      : SchedulingPhase.error)
                : SchedulingPhase.unknown,
            message: known ? _message(e) : _unknownMessage,
          ),
        );
        if (known) return e;
      }
    } finally {
      _busy = false;
    }
    return null;
  }
}
