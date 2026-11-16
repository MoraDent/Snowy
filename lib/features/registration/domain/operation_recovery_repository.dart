import '../../patients/domain/patient_input.dart';
import 'registration_repository.dart';

enum ReviewRecoveryStatus { applied, notApplied, conflict }

class ReviewRecovery {
  const ReviewRecovery(this.status, this.current);
  final ReviewRecoveryStatus status;
  final RegistrationView current;
}

abstract class OperationRecoveryRepository {
  Future<RegistrationView?> recoverRegistration(
    String operationId,
    PatientInput input,
    String evidenceCase,
  );
  Future<ReviewRecovery> recoverReview(
    String requestId,
    int revision,
    ReviewDecision decision,
    ReviewReason reason,
  );
}
