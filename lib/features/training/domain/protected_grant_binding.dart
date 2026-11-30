import 'training_authorization.dart';
import 'training_session.dart';
import 'verification_attempts.dart';

enum VerificationCredential { administrative, clinical }

enum VerificationMode { online, branchLocal, isolated }

typedef ProtectedGrantScope = ({
  TrainingSession session,
  int sessionRevision,
  String organization,
  String branch,
  String device,
  TrainingOperation operation,
  String resource,
});

/// Scope and lifetime checks for an authority-verified grant. Constructing
/// metadata does not establish verification. No current route or repository
/// accepts this type as proof of identity.
class ProtectedGrantBinding {
  const ProtectedGrantBinding({
    required this.authorityId,
    required this.verifiedPrincipal,
    required this.credential,
    required this.credentialRevision,
    required this.scope,
    required this.issuedAt,
    required this.lastAuthorizedActivity,
    required this.expiresAt,
  });

  static const administrativeIdleLimit = Duration(minutes: 5);

  final String authorityId;
  final String verifiedPrincipal;
  final VerificationCredential credential;
  final int credentialRevision;
  final ProtectedGrantScope scope;
  final VerificationTime issuedAt;
  final Duration lastAuthorizedActivity;
  final Duration expiresAt;

  bool matches({
    required ProtectedGrantScope request,
    required String activeAuthorityId,
    required VerificationTime time,
    required VerificationMode mode,
    required int currentCredentialRevision,
    required bool revoked,
    required bool consumed,
  }) {
    final session = request.session;
    final elapsed = time.elapsed;
    if (mode == VerificationMode.isolated ||
        revoked ||
        consumed ||
        authorityId.isEmpty ||
        authorityId != activeAuthorityId ||
        verifiedPrincipal.isEmpty ||
        credentialRevision < 0 ||
        credentialRevision != currentCredentialRevision ||
        request.device.isEmpty ||
        request.resource.isEmpty ||
        request != scope ||
        session.dailyScope == null ||
        !session.valid ||
        !session.contextValid ||
        session.revision != request.sessionRevision ||
        session.organizationId != request.organization ||
        session.branchId != request.branch ||
        time.epoch.isEmpty ||
        time.epoch != issuedAt.epoch ||
        issuedAt.elapsed.isNegative ||
        lastAuthorizedActivity < issuedAt.elapsed ||
        elapsed < lastAuthorizedActivity ||
        elapsed >= expiresAt) {
      return false;
    }

    return switch (credential) {
      VerificationCredential.administrative =>
        elapsed - lastAuthorizedActivity < administrativeIdleLimit &&
            _adminOperation(request.operation),
      VerificationCredential.clinical => switch (request.operation) {
        TrainingOperation.clinicalApprove ||
        TrainingOperation.clinicalCorrect => true,
        _ => false,
      },
    };
  }

  static bool _adminOperation(TrainingOperation operation) =>
      switch (operation) {
        TrainingOperation.cancel ||
        TrainingOperation.reschedule ||
        TrainingOperation.weeklyHours ||
        TrainingOperation.exception ||
        TrainingOperation.bookingHistory ||
        TrainingOperation.reviewIdentity ||
        TrainingOperation.administrativeRead ||
        TrainingOperation.registrationAudit ||
        TrainingOperation.finance ||
        TrainingOperation.sensitiveFinance => true,
        _ => false,
      };
}
