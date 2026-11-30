import 'dart:async';

/// Time and sequence must come from the registered authority's transaction.
/// A client timestamp or an arbitrary operation ID is not proof of either.
typedef VerificationTime = ({String epoch, Duration elapsed});
typedef VerificationResult = ({bool matched, VerificationTime completedAt});

class AttemptState {
  const AttemptState({
    required this.authorityTime,
    required this.lastSequence,
    required this.consecutiveFailures,
    this.lockedUntil,
  });

  final VerificationTime authorityTime;
  final int lastSequence;
  final int consecutiveFailures;
  final Duration? lockedUntil;
}

enum AttemptDisposition {
  invalidAuthorityState,
  replay,
  denied,
  locked,
  matched,
}

/// A replacement is committed together with the audit event before any
/// response is used. A null replacement never modifies the ledger.
typedef AttemptDecision = ({
  AttemptDisposition disposition,
  AttemptState? replacement,
});

abstract final class VerificationAttempts {
  static const failureLimit = 5;
  static const lockDuration = Duration(minutes: 5);

  /// Policy for a single authenticated authority ledger entry. The verdict is
  /// from a future approved verifier inside the same serialized boundary.
  static Future<AttemptDecision> record({
    required AttemptState? state,
    required VerificationTime time,
    required int sequence,
    required FutureOr<VerificationResult> Function() verify,
  }) async {
    if (state == null ||
        time.epoch.isEmpty ||
        state.authorityTime.epoch != time.epoch ||
        state.authorityTime.elapsed.isNegative ||
        time.elapsed < state.authorityTime.elapsed ||
        state.lastSequence < 0 ||
        state.consecutiveFailures < 0 ||
        state.consecutiveFailures > failureLimit ||
        (state.consecutiveFailures == failureLimit) !=
            (state.lockedUntil != null)) {
      return (
        disposition: AttemptDisposition.invalidAuthorityState,
        replacement: null,
      );
    }
    if (sequence <= state.lastSequence) {
      return (disposition: AttemptDisposition.replay, replacement: null);
    }
    if (sequence != state.lastSequence + 1) {
      return (
        disposition: AttemptDisposition.invalidAuthorityState,
        replacement: null,
      );
    }

    final deadline = state.lockedUntil;
    if (deadline != null &&
        (deadline <= state.authorityTime.elapsed ||
            deadline > state.authorityTime.elapsed + lockDuration)) {
      return (
        disposition: AttemptDisposition.invalidAuthorityState,
        replacement: null,
      );
    }
    if (deadline != null && time.elapsed < deadline) {
      return (
        disposition: AttemptDisposition.locked,
        replacement: AttemptState(
          authorityTime: time,
          lastSequence: sequence,
          consecutiveFailures: failureLimit,
          lockedUntil: deadline,
        ),
      );
    }

    final priorFailures = deadline == null ? state.consecutiveFailures : 0;
    final result = await verify();
    final completedAt = result.completedAt;
    if (completedAt.epoch != time.epoch || completedAt.elapsed < time.elapsed) {
      return (
        disposition: AttemptDisposition.invalidAuthorityState,
        replacement: null,
      );
    }
    final failures = result.matched ? 0 : priorFailures + 1;
    final lock = failures == failureLimit;
    return (
      disposition: switch ((result.matched, lock)) {
        (true, _) => AttemptDisposition.matched,
        (_, true) => AttemptDisposition.locked,
        _ => AttemptDisposition.denied,
      },
      replacement: AttemptState(
        authorityTime: completedAt,
        lastSequence: sequence,
        consecutiveFailures: failures,
        lockedUntil: lock ? completedAt.elapsed + lockDuration : null,
      ),
    );
  }
}
