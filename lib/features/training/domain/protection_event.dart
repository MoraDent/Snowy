import 'training_authorization.dart';

enum ProtectionEventKind {
  authorizationRequested,
  authorizationGranted,
  authorizationDenied,
  verificationFailed,
  temporaryLockout,
  grantExpired,
  grantRevoked,
  protectedOperationResult,
  recoveryRequested,
  recoveryCompleted,
  recoveryDenied,
}

/// Allowlisted context for the future append-only security audit adapter.
/// Verification inputs, secret material and medical payloads have no field.
class ProtectionEvent {
  const ProtectionEvent({
    required this.kind,
    required this.operation,
    required this.requestId,
    required this.organizationId,
    required this.branchId,
    required this.deviceId,
    required this.occurredAtUtc,
    this.sessionId,
    this.selectedProfileId,
    this.verifiedActorId,
    this.denial,
  });

  final ProtectionEventKind kind;
  final TrainingOperation operation;
  final String requestId;
  final String organizationId;
  final String branchId;
  final String deviceId;
  final DateTime occurredAtUtc;
  final String? sessionId;
  final String? selectedProfileId;
  final String? verifiedActorId;
  final AuthorizationDenial? denial;
}

abstract interface class ProtectionEventSink {
  Future<void> append(ProtectionEvent event);
}
