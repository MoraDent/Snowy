/// Deliberately limited identity projection. No Patient, phone, visits or DOB.
class IdentityCandidate {
  const IdentityCandidate({
    required this.name,
    required this.reference,
    this.birthYear,
    this.phoneLastFour,
  });
  final String name;
  final String reference;
  final int? birthYear;
  final String? phoneLastFour;
}

class TrainingBranch {
  const TrainingBranch({
    required this.organizationId,
    required this.id,
    required this.organizationName,
    required this.name,
  });
  final String organizationId, id, organizationName, name;
}

abstract class TrainingRepository {
  Future<List<TrainingBranch>> branches();
  Future<TrainingBranch?> selectedBranch();
  Future<void> selectBranch(TrainingBranch branch);

  /// Current installation only, including unclassified legacy records.
  /// This is neither organization-wide matching nor proof of branch access.
  Future<List<IdentityCandidate>> searchLocal(String query);
}
