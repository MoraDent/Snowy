import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../domain/employee_usage_store.dart';
import '../domain/employee_usage_timeline.dart';
import '../domain/training_repository.dart';
import '../domain/training_session.dart';

enum DailyTrainingProfile {
  reception('reception'),
  doctor(TrainingSession.salmaActor),
  search('observer'),
  financeManager('training-finance-manager'),
  doctorOmar(TrainingSession.omarActor);

  const DailyTrainingProfile(this.actorId);
  final String actorId;
}

class EmployeeUse {
  EmployeeUse(
    this.branch,
    this.profile, {
    required Object installation,
    DateTime? startedAt,
  }) : id = const Uuid().v4(),
       scope = TrainingSession.daily(
         profile.actorId,
         organizationId: branch.organizationId,
         branchId: branch.id,
         installation: installation,
       ) {
    _timeline = EmployeeUsageTimeline(
      sessionId: id,
      selectedProfileId: profile.actorId,
      scope: (
        organizationId: branch.organizationId,
        branchId: branch.id,
        installation: installation,
      ),
      startedAt: startedAt ?? DateTime.now(),
    );
  }

  final String id;
  late final EmployeeUsageTimeline _timeline;
  DateTime get startedAt => _timeline.startedAt.toLocal();
  final TrainingBranch branch;
  final DailyTrainingProfile profile;
  final TrainingSession scope;
}

enum StartupPhase {
  loading,
  chooseBranch,
  confirming,
  profiles,
  active,
  suspended,
  unavailable,
}

enum EmployeeExit { ended, switched }

class TrainingStartupState {
  const TrainingStartupState(
    this.phase, {
    this.branches = const [],
    this.branch,
    this.use,
    this.lastExit,
    this.storageUnavailable = false,
  });

  final StartupPhase phase;
  final List<TrainingBranch> branches;
  final TrainingBranch? branch;
  final EmployeeUse? use;
  final EmployeeExit? lastExit;
  final bool storageUnavailable;
}

/// Training usage lifecycle, independent of employee identity and grants.
class TrainingStartupCubit extends Cubit<TrainingStartupState> {
  TrainingStartupCubit({
    required this.installation,
    required this.loadBranches,
    required this.confirmBranch,
    this.usageStore,
    DateTime Function()? now,
    this.financeEnabled = false,
    this.omarEnabled = false,
  }) : _now = now ?? DateTime.now,
       super(const TrainingStartupState(StartupPhase.loading));

  static const idleLimit = Duration(minutes: 10);
  static const checkpointInterval = Duration(seconds: 60);
  final Object installation;
  final bool financeEnabled, omarEnabled;
  final Future<List<TrainingBranch>> Function() loadBranches;
  final Future<void> Function(TrainingBranch) confirmBranch;
  final EmployeeUsageStore? usageStore;
  final DateTime Function() _now;
  Timer? _timer;
  Timer? _checkpoints;
  Future<void> _pending = Future<void>.value();
  int _suspensionRevision = 0;
  bool _initializing = false;
  bool _resuming = false;
  bool _ending = false;
  bool _closing = false;
  bool _storageFailed = false;

  Future<void> initialize() async {
    if (_initializing || _closing || state.use != null) return;
    _initializing = true;
    emit(const TrainingStartupState(StartupPhase.loading));
    try {
      final branches = List<TrainingBranch>.unmodifiable(await loadBranches());
      if (_closing) return;
      final store = usageStore;
      if (branches.isNotEmpty && store != null) {
        await _pending;
        if (_closing) return;
        _storageFailed = false;
        if (!await _write(() => store.initialize(_now()))) return;
      }
      if (_closing) return;
      emit(
        TrainingStartupState(
          branches.isEmpty
              ? StartupPhase.unavailable
              : StartupPhase.chooseBranch,
          branches: branches,
        ),
      );
    } catch (_) {
      if (!_closing) emit(const TrainingStartupState(StartupPhase.unavailable));
    } finally {
      _initializing = false;
    }
  }

  Future<void> confirm(TrainingBranch branch) async {
    final branches = state.branches;
    if (_closing ||
        state.phase != StartupPhase.chooseBranch ||
        !branches.contains(branch)) {
      return;
    }
    emit(TrainingStartupState(StartupPhase.confirming, branches: branches));
    try {
      await confirmBranch(branch);
      if (_closing) return;
      final store = usageStore;
      if (store != null &&
          !await _write(() => store.confirmContext(branch, _now()))) {
        return;
      }
      if (!_closing) {
        emit(
          TrainingStartupState(
            StartupPhase.profiles,
            branches: branches,
            branch: branch,
          ),
        );
      }
    } catch (_) {
      if (!_closing) emit(const TrainingStartupState(StartupPhase.unavailable));
    }
  }

  void changeBranch() {
    if (state.phase != StartupPhase.profiles) return;
    emit(
      TrainingStartupState(StartupPhase.chooseBranch, branches: state.branches),
    );
  }

  Future<void> start(DailyTrainingProfile profile) async {
    final branch = state.branch;
    if (profile == DailyTrainingProfile.financeManager && !financeEnabled ||
        profile == DailyTrainingProfile.doctorOmar &&
            (!omarEnabled || branch?.id != TrainingSession.primaryBranch))
      return;
    if (_closing || state.phase != StartupPhase.profiles || branch == null)
      return;
    final use = EmployeeUse(
      branch,
      profile,
      installation: installation,
      startedAt: _now(),
    );
    if (usageStore != null) {
      final revision = _suspensionRevision;
      emit(
        TrainingStartupState(StartupPhase.confirming, branches: state.branches),
      );
      if (!await _record(use) || _closing) {
        use.scope.invalidateAuthorization();
        use.scope.dispose();
        return;
      }
      if (_suspensionRevision != revision) {
        use.scope.loseContext();
        use._timeline.suspend(_now(), idle: false);
        _updateUse(StartupPhase.suspended, use);
        await _record(use);
        return;
      }
    }
    _updateUse(StartupPhase.active, use);
    _startTimers();
  }

  void activity() {
    final use = state.use;
    if (state.phase != StartupPhase.active || use == null) return;
    use._timeline.activity(_now());
    _armIdleTimer();
  }

  void _startTimers() {
    _armIdleTimer();
    if (usageStore == null) return;
    _checkpoints?.cancel();
    _checkpoints = Timer.periodic(checkpointInterval, (_) {
      final use = state.use;
      if (state.phase == StartupPhase.active &&
          use != null &&
          use._timeline.checkpoint(_now())) {
        unawaited(_record(use));
      }
    });
  }

  void _stopTimers() {
    _timer?.cancel();
    _checkpoints?.cancel();
  }

  void _armIdleTimer() {
    _timer?.cancel();
    _timer = Timer(idleLimit, () => suspend(idle: true));
  }

  void suspend({bool idle = false}) {
    if (!idle) _suspensionRevision++;
    final use = state.use;
    if (state.phase != StartupPhase.active || use == null) return;
    _stopTimers();
    use._timeline.suspend(_now(), idle: idle);
    use.scope.loseContext();
    _updateUse(StartupPhase.suspended, use);
    if (usageStore != null) unawaited(_record(use));
  }

  void requestShutdown() {
    _suspensionRevision++;
    final use = state.use;
    if (use == null || _ending) return;
    final previous = use._timeline.latestEvent;
    use._timeline.requestShutdown(_now());
    if (use._timeline.latestEvent != previous && usageStore != null) {
      unawaited(_record(use));
    }
    if (state.phase == StartupPhase.active) {
      _stopTimers();
      use.scope.loseContext();
      _updateUse(StartupPhase.suspended, use);
    }
  }

  Future<bool> finishForExit() async {
    requestShutdown();
    await _pending;
    if (_storageFailed || _closing) return false;
    if (state.use != null) {
      await _end(EmployeeExit.ended, applicationExit: true);
    }
    return !_storageFailed && state.use == null;
  }

  Future<bool> resume(
    DailyTrainingProfile profile, {
    required bool Function() foreground,
  }) async {
    final use = state.use;
    if (_closing ||
        _resuming ||
        _ending ||
        state.phase != StartupPhase.suspended ||
        use == null ||
        use.profile != profile ||
        !use.scope.valid) {
      return false;
    }
    _resuming = true;
    final revision = _suspensionRevision;
    try {
      await confirmBranch(use.branch);
      if (_closing ||
          !use.scope.valid ||
          revision != _suspensionRevision ||
          !foreground()) {
        return false;
      }
      use._timeline.resume(_now());
      if (usageStore != null) {
        if (!await _record(use) || _closing || !use.scope.valid) return false;
        if (revision != _suspensionRevision || !foreground()) {
          final previous = use._timeline.latestEvent;
          use._timeline.suspend(_now(), idle: false);
          if (use._timeline.latestEvent != previous) await _record(use);
          return false;
        }
      }
      use.scope.restoreOriginalContext();
      _updateUse(StartupPhase.active, use);
      _startTimers();
      return true;
    } on Exception {
      return false;
    } on StateError {
      return false;
    } finally {
      _resuming = false;
    }
  }

  Future<void> end(EmployeeExit reason) => _end(reason);

  Future<void> _end(EmployeeExit reason, {bool applicationExit = false}) async {
    final use = state.use;
    if (_closing ||
        (_resuming && !applicationExit) ||
        _ending ||
        use == null ||
        (state.phase != StartupPhase.active &&
            state.phase != StartupPhase.suspended)) {
      return;
    }
    _ending = true;
    _stopTimers();
    use._timeline.end(
      _now(),
      switched: reason == EmployeeExit.switched,
      applicationExit: applicationExit,
    );
    use.scope.invalidateAuthorization();
    if (usageStore != null) {
      _updateUse(StartupPhase.suspended, use);
      final saved = await _record(use);
      _ending = false;
      if (!saved || _closing) return;
    }
    _ending = false;
    emit(
      TrainingStartupState(
        StartupPhase.profiles,
        branches: state.branches,
        branch: use.branch,
        lastExit: reason,
      ),
    );
    use.scope.dispose();
  }

  void _updateUse(StartupPhase phase, EmployeeUse use) {
    emit(
      TrainingStartupState(
        phase,
        branches: state.branches,
        branch: use.branch,
        use: use,
      ),
    );
  }

  Future<bool> _record(EmployeeUse use) {
    final store = usageStore;
    if (store == null) return Future.value(true);
    final event = use._timeline.latestEvent;
    return _write(() => store.append(use._timeline, event));
  }

  Future<bool> _write(Future<void> Function() write) {
    final next = _pending.then((_) async {
      if (_storageFailed) return false;
      try {
        await write();
        return true;
      } catch (_) {
        _storageFailed = true;
        _stopTimers();
        final use = state.use;
        if (!_closing) {
          use?.scope.invalidateAuthorization();
          emit(
            const TrainingStartupState(
              StartupPhase.unavailable,
              storageUnavailable: true,
            ),
          );
          use?.scope.dispose();
        }
        return false;
      }
    });
    _pending = next.then((_) {});
    return next;
  }

  @override
  Future<void> close() async {
    _closing = true;
    _stopTimers();
    final use = state.use;
    use?.scope.invalidateAuthorization();
    use?.scope.dispose();
    await _pending;
    try {
      await usageStore?.close();
    } finally {
      await super.close();
    }
  }
}
