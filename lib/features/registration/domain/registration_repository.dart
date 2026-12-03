import 'dart:convert';
import '../../patients/domain/patient_input.dart';
import '../../patients/domain/entities/patient.dart';
import '../../training/domain/training_repository.dart';
export '../../training/domain/training_repository.dart';

const trainingEvidencePolicyVersion = 'synthetic-fixtures-v1';

const manualSyntheticCase = 'manual-synthetic-confirmed';
const manualSyntheticPolicy = 'manual-synthetic-v1';

enum ReviewDecision { reviewed, rejected, escalated }

enum ReviewReason {
  distinctSynthetic,
  insufficientEvidence,
  suspectedDuplicate,
  unavailableReviewer,
  disagreement,
}

enum UnsupportedIdentityAction {
  identityLinking,
  emergencyLinking,
  identityCorrection,
}

class RegistrationFailure implements Exception {
  const RegistrationFailure(this.code);
  final String code;
  @override
  String toString() => 'RegistrationFailure($code)';
}

/// Canonical immutable payload binding; this is private operation input, not a
/// candidate/result contract. Evidence grants never come from counted fields.
String? _optional(String? value) =>
    value == null || value.trim().isEmpty ? null : value.trim();
String encodeRegistration(PatientInput input) => jsonEncode({
  'name': input.fullName.trim(),
  'phone': _optional(input.phone),
  'dob': input.dateOfBirth?.toIso8601String().substring(0, 10),
  'gender': input.gender?.name,
  'address': _optional(input.address),
  'archived': input.isArchived,
});
PatientInput decodeRegistration(String value) {
  final r = jsonDecode(value) as Map<String, dynamic>;
  return PatientInput(
    fullName: r['name'] as String,
    phone: r['phone'] as String?,
    dateOfBirth: r['dob'] == null ? null : DateTime.parse(r['dob'] as String),
    gender: r['gender'] == null
        ? null
        : PatientGender.values.byName(r['gender'] as String),
    address: r['address'] as String?,
    isArchived: r['archived'] as bool,
  );
}

class TrainingEvidenceFixture {
  const TrainingEvidenceFixture(
    this.id,
    this.label,
    this.input,
    this.sources, {
    this.sufficient = true,
    this.highRisk = false,
  });
  final String id, label;
  final PatientInput input;
  final List<String> sources;
  final bool sufficient, highRisk;
  static final cases = List<TrainingEvidenceFixture>.unmodifiable([
    TrainingEvidenceFixture(
      'independent-new',
      'أدلة مستقلة صناعية — سجل جديد',
      PatientInput(
        fullName: 'هنا مصطفى تدريب',
        phone: '01077770001',
        dateOfBirth: DateTime(1991, 4, 18),
      ),
      const ['SYN-DIRECTORY-A/NEW', 'SYN-ROSTER-B/NEW'],
    ),
    TrainingEvidenceFixture(
      'shared-phone',
      'شخص صناعي مختلف بهاتف مشترك — يحتاج مراجعة',
      PatientInput(
        fullName: 'سلمى تدريب',
        phone: '01000000001',
        dateOfBirth: DateTime(1995, 2, 10),
      ),
      const ['SYN-DIRECTORY-A/SHARED', 'SYN-ROSTER-B/SHARED'],
    ),
    const TrainingEvidenceFixture(
      'dependent',
      'أدلة صناعية غير مستقلة — إيقاف',
      const PatientInput(fullName: 'أدلة غير مستقلة تدريب'),
      const ['SYN-SOURCE/SAME', 'SYN-SOURCE/SAME'],
      sufficient: false,
    ),
    const TrainingEvidenceFixture(
      'sensitive',
      'حالة صناعية عالية الخطورة — غير مدعومة',
      const PatientInput(fullName: 'حالة حساسة تدريب'),
      const ['SYN-HIGH-RISK'],
      sufficient: false,
      highRisk: true,
    ),
  ]);
  static TrainingEvidenceFixture? resolve(String id, PatientInput input) {
    for (final fixture in cases) {
      if (fixture.id == id &&
          encodeRegistration(fixture.input) == encodeRegistration(input))
        return fixture;
    }
    return null;
  }
}

class RegistrationView {
  const RegistrationView({
    required this.id,
    required this.status,
    required this.requester,
    required this.branchId,
    required this.proposed,
    required this.candidates,
    this.reviewId,
    this.reviewState,
    this.reason,
    this.revision = 0,
    this.resultReference,
    this.evidenceSources = const [],
  });
  final String id, status, requester, branchId;
  final IdentityCandidate proposed;
  final List<IdentityCandidate> candidates;
  final String? reviewId, reviewState, reason, resultReference;
  final int revision;
  final List<String> evidenceSources;
}

class RegistrationAudit {
  const RegistrationAudit(this.action, this.actor, this.reason, this.at);
  final String action, actor, reason, at;
}

abstract class RegistrationRepository implements TrainingRepository {
  String get actorId;
  bool get canRegister;
  bool get canReview;
  Future<RegistrationView> prepare(
    String operationId,
    PatientInput input,
    String evidenceCase,
  );
  Future<RegistrationView> complete(String operationId);
  Future<List<RegistrationView>> operations();
  Future<List<RegistrationView>> reviewQueue();
  Future<RegistrationView> review(
    String requestId,
    int expectedRevision,
    ReviewDecision decision,
    ReviewReason reason,
  );
  Future<List<RegistrationAudit>> audit(String operationId);
  Future<void> unsupported(UnsupportedIdentityAction action);
}
