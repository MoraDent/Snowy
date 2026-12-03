import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../../registration/domain/registration_repository.dart';

// Data-layer identity binding only. Callers MUST authorize scope before use.
Future<({bool resolved, String? operationId})> resolvedSyntheticIdentity(
  DatabaseExecutor txn,
  Object? patientId,
) async {
  const organization = 'training-org', branch = 'training-branch';
  final operations = await txn.query(
    'registration_operations',
    where:
        "patient_id = ? AND status = 'committed' AND organization_id = ? AND branch_id = ?",
    whereArgs: [patientId, organization, branch],
  );
  var resolved = false;
  String? operationId;
  if (operations.length == 1) {
    final operation = operations.single;
    operationId = operation['id'] as String;
    final input = decodeRegistration(operation['input_json'] as String);
    final fixture = TrainingEvidenceFixture.resolve(
      operation['evidence_case'] as String,
      input,
    );
    final origin = await txn.query(
      'patient_context',
      columns: ['patient_id'],
      where:
          "patient_id = ? AND organization_id = ? AND origin_branch_id = ? AND provenance = 'TRAINING_ORIGIN'",
      whereArgs: [patientId, organization, branch],
    );
    // Identity edits must not silently inherit a previous fixture decision.
    final bound = await txn.rawQuery(
      '''SELECT id FROM patients WHERE id = ?
          AND full_name = ? AND phone IS ? AND date_of_birth IS ? AND gender IS ? AND address IS ? AND is_archived = ?''',
      [
        patientId,
        input.fullName.trim(),
        input.phone,
        input.dateOfBirth?.toIso8601String().substring(0, 10),
        input.gender?.name,
        input.address,
        input.isArchived ? 1 : 0,
      ],
    );
    final reviews = await txn.query(
      'identity_reviews',
      columns: ['state', 'decision_code'],
      where: 'operation_id = ?',
      whereArgs: [operationId],
    );
    resolved =
        ((operation['policy_version'] == manualSyntheticPolicy &&
                operation['evidence_case'] == manualSyntheticCase &&
                reviews.isEmpty) ||
            (operation['policy_version'] == trainingEvidencePolicyVersion &&
                fixture != null &&
                fixture.sufficient &&
                !fixture.highRisk)) &&
        origin.isNotEmpty &&
        bound.isNotEmpty &&
        (reviews.isEmpty ||
            (reviews.single['state'] == 'reviewed' &&
                reviews.single['decision_code'] ==
                    ReviewReason.distinctSynthetic.name));
  }
  return (resolved: resolved, operationId: operationId);
}

Future<String> resolvedSyntheticReference(
  DatabaseExecutor txn,
  String reference,
) async {
  final rows = await txn.rawQuery(
    'SELECT p.id FROM patients p JOIN synthetic_patients s ON s.patient_id = p.id WHERE p.file_number = ? AND p.is_archived = 0',
    [reference],
  );
  if (rows.length != 1 ||
      !(await resolvedSyntheticIdentity(txn, rows.single['id'])).resolved)
    throw const RegistrationFailure('identity_unresolved');
  return rows.single['id'] as String;
}
