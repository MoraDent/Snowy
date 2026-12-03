import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import '../../patients/domain/patient_input.dart';
import '../../training/domain/training_session.dart';
import '../domain/registration_repository.dart';
import '../domain/operation_recovery_repository.dart';

enum RegistrationPhase {
  idle,
  loading,
  saving,
  ready,
  unknown,
  error,
  restricted,
}

class RegistrationState {
  const RegistrationState({
    this.phase = RegistrationPhase.idle,
    this.operations = const [],
    this.current,
    this.error,
    this.auditEntries = const [],
  });
  final RegistrationPhase phase;
  final List<RegistrationView> operations;
  final RegistrationView? current;
  final String? error;
  final List<RegistrationAudit> auditEntries;
}

class RegistrationCubit extends Cubit<RegistrationState> {
  RegistrationCubit(this.repository, {this.manualSynthetic = false})
    : super(const RegistrationState()) {
    final source = repository;
    if (source is TrainingSessionSource) {
      _session = (source as TrainingSessionSource).trainingSession;
      _session!.addListener(_authorizationChanged);
    }
  }
  final RegistrationRepository repository;
  final bool manualSynthetic;
  TrainingSession? _session;
  int _generation = 0;
  bool _busy = false;
  String? _operationId;
  PatientInput? _pendingInput;
  String? _evidence;
  ({
    String requestId,
    int revision,
    ReviewDecision decision,
    ReviewReason reason,
  })?
  _pendingReview;
  bool get requiresReconciliation =>
      state.phase == RegistrationPhase.restricted &&
      (_busy || _operationId != null || _pendingReview != null);
  bool _current(int generation) => !isClosed && generation == _generation;
  void _authorizationChanged() {
    _generation++;
    if (!isClosed)
      emit(
        const RegistrationState(
          phase: RegistrationPhase.restricted,
          error:
              'تم حجب البيانات بعد تغيّر الصلاحية أو السياق. استعد السياق الأصلي ثم استعلم عن العمليات المحفوظة؛ لا تعيد الإرسال عشوائيًا.',
        ),
      );
  }

  @override
  Future<void> close() {
    _session?.removeListener(_authorizationChanged);
    return super.close();
  }

  String _message(Object error) => error is RegistrationFailure
      ? error.code
      : 'تعذّر تأكيد نتيجة العملية. استعلم عن نفس العملية قبل أي إعادة إرسال.';

  Future<void> load() async {
    if (_busy) return;
    final generation = _generation;
    _busy = true;
    emit(const RegistrationState(phase: RegistrationPhase.loading));
    try {
      final operations = repository.canReview
          ? await repository.reviewQueue()
          : await repository.operations();
      RegistrationView? found = operations
          .where((o) => o.id == _operationId)
          .firstOrNull;
      String? message;
      final recovery = repository;
      final review = _pendingReview;
      if (review != null) {
        if (recovery is OperationRecoveryRepository) {
          final result = await (recovery as OperationRecoveryRepository)
              .recoverReview(
                review.requestId,
                review.revision,
                review.decision,
                review.reason,
              );
          message = switch (result.status) {
            ReviewRecoveryStatus.applied =>
              'تم العثور على قرار المراجعة المحفوظ. لم يتم إرسال قرار جديد.',
            ReviewRecoveryStatus.notApplied =>
              'لم يُطبّق القرار السابق. راجع الحالة الحالية قبل أي قرار صريح جديد.',
            ReviewRecoveryStatus.conflict =>
              'القرار الحالي مختلف أو أحدث. لم تتم إعادة إرسال القرار السابق.',
          };
        } else {
          message =
              'تم تحديث سجل المراجعات. راجع الحالة الحالية قبل أي قرار جديد.';
        }
        _pendingReview = null;
      }
      final input = _pendingInput;
      final id = _operationId;
      if (id != null &&
          input != null &&
          _evidence != null &&
          recovery is OperationRecoveryRepository) {
        try {
          found = await (recovery as OperationRecoveryRepository)
              .recoverRegistration(id, input, _evidence!);
        } on RegistrationFailure catch (e) {
          if (e.code != 'operation_payload_mismatch') rethrow;
          message =
              'المعرّف مرتبط بمدخلات سابقة مختلفة. المعروض هو السجل المحفوظ؛ لم تُستبدل البيانات ولم يُنشأ مريض آخر.';
          _pendingInput = null;
        }
        if (found == null && message == null)
          message =
              'لم يتم العثور على عملية محفوظة مطابقة. المدخلات لم تُرسل مرة أخرى؛ أي محاولة صريحة تستخدم نفس المعرّف.';
      }
      if (id == null && !repository.canReview) {
        found = operations
            .where(
              (operation) =>
                  operation.status != 'committed' &&
                  !(manualSynthetic &&
                      operation.status == 'held' &&
                      operation.reason == 'evidence_unavailable'),
            )
            .firstOrNull;
        if (found != null)
          message =
              'تمت استعادة عملية غير مكتملة من التخزين. الاستئناف صريح بنفس المعرّف؛ لم يُنشأ مريض تلقائيًا.';
      }
      if (found != null) _operationId = found.id;
      if (_current(generation))
        emit(
          RegistrationState(
            phase: RegistrationPhase.ready,
            operations: List.unmodifiable(operations),
            current: found,
            error: message,
          ),
        );
    } catch (e) {
      if (_current(generation))
        emit(
          RegistrationState(
            phase: _operationId != null || _pendingReview != null
                ? RegistrationPhase.unknown
                : RegistrationPhase.error,
            error: _message(e),
          ),
        );
    } finally {
      _busy = false;
    }
  }

  void startAnother() {
    if (_busy ||
        !repository.canRegister ||
        state.phase != RegistrationPhase.ready ||
        !const {'committed', 'held'}.contains(state.current?.status))
      return;
    _operationId = null;
    _pendingInput = null;
    _evidence = null;
    emit(
      RegistrationState(
        phase: RegistrationPhase.ready,
        operations: state.operations,
      ),
    );
  }

  Future<void> submit(PatientInput input, String evidence) async {
    if (_busy ||
        state.phase == RegistrationPhase.unknown ||
        state.phase == RegistrationPhase.restricted ||
        state.current != null)
      return;
    try {
      input.validate();
    } catch (_) {
      emit(
        RegistrationState(
          phase: RegistrationPhase.error,
          operations: state.operations,
          error: 'راجع بيانات المريض المدخلة',
        ),
      );
      return;
    }
    _operationId ??= const Uuid().v4();
    _pendingInput = input;
    _evidence = evidence;
    final generation = _generation;
    _busy = true;
    emit(
      RegistrationState(
        phase: RegistrationPhase.saving,
        operations: state.operations,
      ),
    );
    try {
      var result = await repository.prepare(_operationId!, input, evidence);
      _operationId = result.id;
      if (result.status == 'ready')
        result = await repository.complete(result.id);
      final operations = await repository.operations();
      if (_current(generation))
        emit(
          RegistrationState(
            phase: RegistrationPhase.ready,
            current: result,
            operations: List.unmodifiable(operations),
          ),
        );
    } catch (e) {
      if (_current(generation))
        emit(
          RegistrationState(
            phase: RegistrationPhase.unknown,
            error: _message(e),
          ),
        );
    } finally {
      _busy = false;
    }
  }

  Future<void> resume(RegistrationView operation) async {
    if (_busy ||
        state.phase == RegistrationPhase.unknown ||
        state.phase == RegistrationPhase.restricted)
      return;
    _operationId = operation.id;
    final generation = _generation;
    _busy = true;
    emit(
      RegistrationState(
        phase: RegistrationPhase.saving,
        operations: state.operations,
        current: operation,
      ),
    );
    try {
      final result = await repository.complete(operation.id);
      final operations = await repository.operations();
      if (_current(generation))
        emit(
          RegistrationState(
            phase: RegistrationPhase.ready,
            current: result,
            operations: List.unmodifiable(operations),
          ),
        );
    } catch (e) {
      if (_current(generation))
        emit(
          RegistrationState(
            phase: RegistrationPhase.unknown,
            error: _message(e),
          ),
        );
    } finally {
      _busy = false;
    }
  }

  Future<void> loadAudit(String operationId) async {
    if (_busy ||
        state.phase == RegistrationPhase.restricted ||
        state.phase == RegistrationPhase.unknown)
      return;
    final generation = _generation;
    _busy = true;
    try {
      final entries = await repository.audit(operationId);
      if (_current(generation))
        emit(
          RegistrationState(
            phase: state.phase,
            operations: state.operations,
            current: state.current,
            auditEntries: List.unmodifiable(entries),
          ),
        );
    } catch (e) {
      if (_current(generation))
        emit(RegistrationState(phase: state.phase, error: _message(e)));
    } finally {
      _busy = false;
    }
  }

  Future<void> decide(
    RegistrationView request,
    ReviewDecision decision,
    ReviewReason reason,
  ) async {
    if (_busy ||
        state.phase == RegistrationPhase.unknown ||
        state.phase == RegistrationPhase.restricted ||
        request.reviewId == null)
      return;
    _pendingReview = (
      requestId: request.reviewId!,
      revision: request.revision,
      decision: decision,
      reason: reason,
    );
    final generation = _generation;
    _busy = true;
    emit(
      RegistrationState(
        phase: RegistrationPhase.saving,
        operations: state.operations,
      ),
    );
    try {
      await repository.review(
        request.reviewId!,
        request.revision,
        decision,
        reason,
      );
      final queue = await repository.reviewQueue();
      _pendingReview = null;
      if (_current(generation))
        emit(
          RegistrationState(
            phase: RegistrationPhase.ready,
            operations: List.unmodifiable(queue),
          ),
        );
    } catch (e) {
      if (_current(generation))
        emit(
          RegistrationState(
            phase: RegistrationPhase.unknown,
            error: _message(e),
          ),
        );
    } finally {
      _busy = false;
    }
  }
}
