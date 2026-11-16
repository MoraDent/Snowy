import 'package:flutter_bloc/flutter_bloc.dart';
import '../domain/training_repository.dart';
import '../domain/training_session.dart';

enum TrainingStatus { loading, chooseBranch, ready, error }

class TrainingState {
  const TrainingState({
    this.status = TrainingStatus.loading,
    this.branches = const [],
    this.selected,
    this.error,
  });
  final TrainingStatus status;
  final List<TrainingBranch> branches;
  final TrainingBranch? selected;
  final String? error;
}

class TrainingCubit extends Cubit<TrainingState> {
  TrainingCubit(this.repository) : super(const TrainingState());
  final TrainingRepository repository;
  bool _busy = false;
  Future<void> load() async {
    if (_busy) return;
    _busy = true;
    emit(const TrainingState());
    try {
      final branches = await repository.branches();
      final selected = await repository.selectedBranch();
      if (!isClosed)
        emit(
          TrainingState(
            status: selected == null
                ? TrainingStatus.chooseBranch
                : TrainingStatus.ready,
            branches: List.unmodifiable(branches),
            selected: selected,
          ),
        );
    } catch (_) {
      if (!isClosed)
        emit(
          const TrainingState(
            status: TrainingStatus.error,
            error:
                'تعذّر فتح سياق التدريب. لم يتم حذف أو إعادة إنشاء البيانات.',
          ),
        );
    } finally {
      _busy = false;
    }
  }

  Future<void> select(TrainingBranch branch) async {
    if (_busy || state.status != TrainingStatus.chooseBranch) return;
    _busy = true;
    emit(TrainingState(branches: state.branches));
    try {
      await repository.selectBranch(branch);
      final selected = await repository.selectedBranch();
      if (selected == null) throw StateError('Selection was not persisted');
      if (!isClosed)
        emit(TrainingState(status: TrainingStatus.ready, selected: selected));
    } catch (_) {
      if (!isClosed)
        emit(
          const TrainingState(
            status: TrainingStatus.error,
            error: 'تعذّر حفظ اختيار الفرع. أعد المحاولة.',
          ),
        );
    } finally {
      _busy = false;
    }
  }
}

enum CandidateStatus { loading, ready, error, restricted }

class CandidateState {
  const CandidateState({
    this.status = CandidateStatus.loading,
    this.query = '',
    this.results = const [],
    this.selected,
  });
  final CandidateStatus status;
  final String query;
  final List<IdentityCandidate> results;
  final IdentityCandidate? selected;
}

class CandidateSearchCubit extends Cubit<CandidateState> {
  CandidateSearchCubit(this.repository) : super(const CandidateState()) {
    final source = repository;
    if (source is TrainingSessionSource) {
      _session = (source as TrainingSessionSource).trainingSession;
      _session!.addListener(_authorizationChanged);
    }
  }
  TrainingSession? _session;
  void _authorizationChanged() {
    _revision++;
    if (!isClosed)
      emit(
        CandidateState(status: CandidateStatus.restricted, query: state.query),
      );
  }

  @override
  Future<void> close() {
    _session?.removeListener(_authorizationChanged);
    return super.close();
  }

  final TrainingRepository repository;
  int _revision = 0;
  Future<void> search(String query) async {
    final revision = ++_revision;
    emit(CandidateState(query: query));
    try {
      final results = await repository.searchLocal(query);
      if (!isClosed && revision == _revision)
        emit(
          CandidateState(
            status: CandidateStatus.ready,
            query: query,
            results: List.unmodifiable(results),
          ),
        );
    } catch (_) {
      if (!isClosed && revision == _revision)
        emit(CandidateState(status: CandidateStatus.error, query: query));
    }
  }

  void choose(IdentityCandidate candidate) {
    if (state.status != CandidateStatus.ready ||
        !state.results.contains(candidate))
      return;
    emit(
      CandidateState(
        status: state.status,
        query: state.query,
        results: state.results,
        selected: candidate,
      ),
    );
  }
}
