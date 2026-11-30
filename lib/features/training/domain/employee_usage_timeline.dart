/// Device scope is process-local until a training installation ID is approved.
typedef EmployeeUsageScope = ({
  String organizationId,
  String branchId,
  Object installation,
});

enum EmployeeUsageEventKind {
  started,
  idleSuspended,
  backgroundSuspended,
  resumed,
  activityCheckpoint,
  ended,
  switched,
  applicationExit,
  shutdownRequested,
  interruptionDetected,
}

typedef EmployeeUsageEvent = ({
  int sequence,
  EmployeeUsageEventKind kind,
  DateTime observedAt,
  DateTime lastConfirmedActivityAt,
});

/// An append-only timeline for one selected synthetic profile. It represents
/// observed use, and does not carry identity proof or grant access.
class EmployeeUsageTimeline {
  EmployeeUsageTimeline({
    required this.sessionId,
    required this.selectedProfileId,
    required this.scope,
    required DateTime startedAt,
  }) : startedAt = startedAt.toUtc(),
       _lastConfirmedActivityAt = startedAt.toUtc(),
       _latestObservationAt = startedAt.toUtc() {
    _append(EmployeeUsageEventKind.started, startedAt);
  }

  final String sessionId;
  final String selectedProfileId;
  final EmployeeUsageScope scope;
  final DateTime startedAt;

  final List<EmployeeUsageEvent> _events = [];
  DateTime _lastConfirmedActivityAt;
  DateTime _latestObservationAt;
  DateTime? _endedAt;
  bool _active = true;
  bool _interrupted = false;
  bool _clockMovedBack = false;

  List<EmployeeUsageEvent> get events => List.unmodifiable(_events);
  EmployeeUsageEvent get latestEvent => _events.last;
  DateTime get lastConfirmedActivityAt => _lastConfirmedActivityAt;
  DateTime? get endedAt => _endedAt;

  /// Elapsed session time includes suspension. If either boundary is unknown
  /// or the wall clock moved backwards, no duration can be confirmed.
  Duration? get elapsedSessionTime {
    final end = _endedAt;
    if (_clockMovedBack || end == null) return null;
    return end.difference(startedAt);
  }

  /// Input observations establish instants. No policy for measuring confirmed
  /// active intervals has been adopted yet.
  Duration? get confirmedActivityTime => null;

  void activity(DateTime observedAt) {
    if (!_active) return;
    _lastConfirmedActivityAt = _observe(observedAt);
  }

  void suspend(DateTime observedAt, {required bool idle}) {
    if (!_active) return;
    _active = false;
    _append(
      idle
          ? EmployeeUsageEventKind.idleSuspended
          : EmployeeUsageEventKind.backgroundSuspended,
      observedAt,
    );
  }

  void resume(DateTime observedAt) {
    if (_active || _endedAt != null || _interrupted) return;
    _active = true;
    activity(observedAt);
    _append(EmployeeUsageEventKind.resumed, observedAt);
  }

  bool checkpoint(DateTime observedAt) {
    if (!_active ||
        _events.last.lastConfirmedActivityAt == _lastConfirmedActivityAt) {
      return false;
    }
    _append(EmployeeUsageEventKind.activityCheckpoint, observedAt);
    return true;
  }

  void end(
    DateTime observedAt, {
    required bool switched,
    bool applicationExit = false,
  }) {
    if (_endedAt != null || _interrupted) return;
    _active = false;
    _endedAt = observedAt.toUtc();
    _append(
      applicationExit
          ? EmployeeUsageEventKind.applicationExit
          : switched
          ? EmployeeUsageEventKind.switched
          : EmployeeUsageEventKind.ended,
      observedAt,
    );
  }

  /// Flutter can receive a cancellable close request. That is an observation,
  /// independent of whether the process actually shuts down.
  void requestShutdown(DateTime observedAt) {
    if (_endedAt != null ||
        _interrupted ||
        _events.last.kind == EmployeeUsageEventKind.shutdownRequested) {
      return;
    }
    _active = false;
    _append(EmployeeUsageEventKind.shutdownRequested, observedAt);
  }

  /// Recovery can append an observation to a scoped incomplete timeline.
  /// The discovery time never becomes the time of crash or exit.
  bool detectInterruption(
    EmployeeUsageScope currentScope,
    DateTime detectedAt,
  ) {
    if (currentScope != scope || _endedAt != null || _interrupted) return false;
    _active = false;
    _interrupted = true;
    _append(EmployeeUsageEventKind.interruptionDetected, detectedAt);
    return true;
  }

  DateTime _observe(DateTime observedAt) {
    final utc = observedAt.toUtc();
    if (utc.isBefore(_latestObservationAt)) _clockMovedBack = true;
    _latestObservationAt = utc;
    return utc;
  }

  void _append(EmployeeUsageEventKind kind, DateTime observedAt) {
    _events.add((
      sequence: _events.length + 1,
      kind: kind,
      observedAt: _observe(observedAt),
      lastConfirmedActivityAt: _lastConfirmedActivityAt,
    ));
  }
}
