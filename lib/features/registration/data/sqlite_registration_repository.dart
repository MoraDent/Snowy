import '../../training/data/synthetic_identity.dart';
import 'dart:convert';
import 'package:uuid/uuid.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../../../core/number_normalization.dart';
import '../../../data/local_database.dart';
import '../../patients/domain/patient_input.dart';
import '../../training/data/sqlite_training_repository.dart';
import '../domain/registration_repository.dart';
import '../domain/operation_recovery_repository.dart';
import '../../training/domain/training_session.dart';
import '../../training/domain/training_authorization.dart';
import '../../administrative_profile/domain/administrative_profile_repository.dart';

class SqliteRegistrationRepository
    implements
        RegistrationRepository,
        AdministrativeProfileRepository,
        TrainingSessionSource,
        OperationRecoveryRepository {
  SqliteRegistrationRepository(
    this.store, {
    this.actorId = 'reception',
    TrainingSession? session,
    this.allowAuditRead = true,
    this.isolatedReception = false,
  }) : trainingSession = session ?? TrainingSession(actorId);
  @override
  final TrainingSession trainingSession;
  final LocalDatabase store;
  final bool allowAuditRead;
  final bool isolatedReception;
  bool get _manualAllowed =>
      isolatedReception &&
      canRegister &&
      store.syntheticTraining &&
      trainingSession.dailyScope != null;
  bool _ordinaryInput(PatientInput input) => !TrainingEvidenceFixture.cases.any(
    (f) =>
        (!f.sufficient || f.highRisk) &&
        f.input.fullName.trim() == input.fullName.trim(),
  );
  @override
  final String actorId;
  static const organization = TrainingSession.trainingOrganization,
      branch = TrainingSession.primaryBranch;
  static const actors = [
    'reception',
    'reviewer',
    'alternate',
    'observer',
    'admin-reader',
    'untrusted',
  ];
  @override
  bool get canRegister =>
      actorId == 'reception' &&
      trainingSession.valid &&
      trainingSession.contextValid &&
      trainingSession.actorId == actorId;
  @override
  bool get canReview =>
      (actorId == 'reviewer' || actorId == 'alternate') &&
      trainingSession.valid &&
      trainingSession.contextValid &&
      trainingSession.actorId == actorId;
  @override
  bool get canReadAdministrativeProfile =>
      actorId == 'admin-reader' && trainingSession.administrativeRead;
  bool get _canSearch =>
      canReadAdministrativeProfile ||
      canRegister ||
      canReview ||
      actorId == 'observer';
  String get _now => DateTime.now().toUtc().toIso8601String();
  String get _id => const Uuid().v4();
  SqliteTrainingRepository get _local => SqliteTrainingRepository(store);

  Future<void> _audit(
    DatabaseExecutor db,
    String action,
    String reason, {
    String? operation,
    String? eventId,
  }) => db
      .insert('registration_audit', {
        'id': eventId ?? _id,
        'operation_id': operation,
        'actor_id': actorId,
        'organization_id': organization,
        'branch_id': branch,
        'action': action,
        'reason_code': reason,
        'created_at': _now,
      })
      .then((_) {});

  Future<void> _validate(
    DatabaseExecutor db,
    String action, {
    bool selection = true,
  }) async {
    final revision = trainingSession.revision;
    _requireScope(action, revision);
    if (!await _eligible(db)) {
      throw const RegistrationFailure('training_access_denied');
    }
    if (selection) {
      final rows = await db.query(
        'local_branch_context',
        where:
            'singleton = 1 AND organization_id = ? AND branch_id = ? AND is_training = 1',
        whereArgs: [organization, branch],
      );
      if (rows.isEmpty) {
        throw const RegistrationFailure('training_context_unavailable');
      }
    }
    _requireScope(action, revision);
  }

  Future<bool> _eligible(DatabaseExecutor db) async => (await db.query(
    'training_runtime',
    columns: ['singleton'],
    where: 'singleton = 1 AND synthetic_eligible = 1',
  )).isNotEmpty;

  void _requireScope(String action, int revision) {
    final operation = TrainingOperation.identity(action);
    final permitted = switch (operation) {
      TrainingOperation.createIdentity => canRegister,
      TrainingOperation.bookThroughIdentity => canBookAppointments,
      TrainingOperation.reviewIdentity => canReview,
      TrainingOperation.administrativeRead => canReadAdministrativeProfile,
      TrainingOperation.searchIdentity => _canSearch,
      TrainingOperation.registrationAudit =>
        allowAuditRead && (canReview || canRegister),
      _ => false,
    };
    final denial = TrainingAuthorization.evaluate(
      session: trainingSession,
      operation: operation,
      actorId: actorId,
      organizationId: organization,
      branchId: branch,
      installation: store,
      trainingConfigured: store.syntheticTraining,
      revision: revision,
      permitted: permitted,
    );
    switch (denial) {
      case null:
        return;
      case AuthorizationDenial.unavailableContext:
        throw const RegistrationFailure('training_context_unavailable');
      case AuthorizationDenial.staleSession:
        throw const RegistrationFailure('training_context_changed');
      default:
        throw const RegistrationFailure('training_access_denied');
    }
  }

  Future<Database> _access(String action, {bool selection = true}) async {
    final scope = trainingSession.dailyScope;
    if (scope != null &&
        (!identical(scope.installation, store) || !store.syntheticTraining)) {
      throw const RegistrationFailure('training_access_denied');
    }
    final db = await store.database;
    try {
      await _validate(db, action, selection: selection);
    } on RegistrationFailure {
      if (await _eligible(db)) await _audit(db, 'denied', action);
      rethrow;
    }
    return db;
  }

  @override
  Future<List<TrainingBranch>> branches() async {
    await _access('search', selection: false);
    return (await _local.branches())
        .where((b) => b.id == branch && b.organizationId == organization)
        .toList();
  }

  @override
  Future<TrainingBranch?> selectedBranch() async {
    await _access('search', selection: false);
    final selected = await _local.selectedBranch();
    if (selected != null &&
        (selected.id != branch || selected.organizationId != organization))
      throw const RegistrationFailure('training_context_unavailable');
    return selected;
  }

  @override
  Future<void> selectBranch(TrainingBranch value) async {
    await _access('search', selection: false);
    if (value.id != branch || value.organizationId != organization) {
      trainingSession.loseContext();
      throw const RegistrationFailure('training_scope_denied');
    }
    await _local.selectBranch(value);
  }

  @override
  Future<List<IdentityCandidate>> searchLocal(String query) async {
    final epoch = trainingSession.revision;
    final db = await _access('search');
    final result = await _local.projectLocal(db, query, syntheticOnly: true);
    await _validate(db, 'search');
    _sameSession(epoch);
    return result;
  }

  Future<List<IdentityCandidate>> _matches(
    DatabaseExecutor db,
    PatientInput input,
  ) async {
    // Reuse existing local name/phone search, not a new similarity threshold.
    // Any result is a potential match/hold, never evidence of sameness.
    final matches = <String, IdentityCandidate>{};
    for (final term in [
      input.fullName.trim(),
      if ((input.phone?.trim() ?? '').isNotEmpty) input.phone!.trim(),
    ]) {
      for (final result in await _local.projectLocal(
        db,
        term,
        syntheticOnly: true,
      )) {
        matches[result.reference] = result;
      }
    }
    return List.unmodifiable(
      matches.values.toList()
        ..sort((a, b) => a.reference.compareTo(b.reference)),
    );
  }

  String _references(List<IdentityCandidate> candidates) =>
      jsonEncode(candidates.map((c) => c.reference).toList());
  Future<Map<String, Object?>> _operation(
    DatabaseExecutor db,
    String id, {
    bool owner = false,
  }) async {
    final rows = await db.query(
      'registration_operations',
      where: 'id = ? AND organization_id = ? AND branch_id = ?',
      whereArgs: [id, organization, branch],
    );
    if (rows.length != 1 || (owner && rows.single['requester_id'] != actorId))
      throw const RegistrationFailure('operation_unavailable');
    return rows.single;
  }

  Future<RegistrationView> _view(
    DatabaseExecutor db,
    Map<String, Object?> op,
  ) async {
    final input = decodeRegistration(op['input_json'] as String);
    final rows = await db.query(
      'identity_reviews',
      where: 'operation_id = ?',
      whereArgs: [op['id']],
    );
    final request = rows.firstOrNull;
    final refs = request == null
        ? <String>[]
        : (jsonDecode(request['candidate_refs_json'] as String) as List)
              .cast<String>();
    final candidates = <IdentityCandidate>[];
    for (final ref in refs) {
      candidates.addAll(
        (await _local.projectLocal(
          db,
          ref,
          syntheticOnly: true,
        )).where((c) => c.reference == ref),
      );
    }
    String? reference;
    if (op['patient_id'] != null) {
      final saved = await db.query(
        'patients',
        columns: ['file_number'],
        where: 'id = ?',
        whereArgs: [op['patient_id']],
      );
      reference = saved.single['file_number'] as String;
    }
    final phone = normalizePhone(input.phone ?? '');
    return RegistrationView(
      id: op['id'] as String,
      status: op['status'] as String,
      requester: op['requester_id'] as String,
      branchId: op['branch_id'] as String,
      proposed: IdentityCandidate(
        name: input.fullName,
        reference: reference ?? 'طلب محلي',
        birthYear: input.dateOfBirth?.year,
        phoneLastFour: phone.length >= 4
            ? phone.substring(phone.length - 4)
            : null,
      ),
      candidates: List.unmodifiable(candidates),
      reviewId: request?['id'] as String?,
      reviewState: request?['state'] as String?,
      reason: request?['reason_code'] as String?,
      revision: request?['revision'] as int? ?? 0,
      resultReference: reference,
      evidenceSources: request == null
          ? const []
          : List.unmodifiable(
              (jsonDecode(request['evidence_json'] as String) as List)
                  .cast<String>(),
            ),
    );
  }

  @override
  Future<RegistrationView> prepare(
    String operationId,
    PatientInput input,
    String evidenceCase,
  ) async {
    final epoch = trainingSession.revision;
    final db = await _access('create');
    input.validate();
    if (evidenceCase == manualSyntheticCase && !_manualAllowed)
      throw const RegistrationFailure('training_access_denied');
    if (operationId.isEmpty ||
        operationId.length > 100 ||
        evidenceCase.length > 100)
      throw const RegistrationFailure('invalid_operation');
    return db.transaction((txn) async {
      Future<RegistrationView> checked(Map<String, Object?> op) async {
        final result = await _view(txn, op);
        await _validate(txn, 'create');
        _sameSession(epoch);
        return result;
      }

      await _validate(txn, 'create');
      final existing = await txn.query(
        'registration_operations',
        where: 'id = ?',
        whereArgs: [operationId],
      );
      if (existing.isNotEmpty) {
        final op = await _operation(txn, operationId, owner: true);
        if (op['input_json'] != encodeRegistration(input) ||
            op['evidence_case'] != evidenceCase)
          throw const RegistrationFailure('operation_payload_mismatch');
        await _validate(txn, canReview ? 'review' : 'create');
        return checked(op);
      }
      final equivalent = await txn.query(
        'registration_operations',
        where:
            'organization_id = ? AND branch_id = ? AND input_json = ? AND evidence_case = ?',
        whereArgs: [
          organization,
          branch,
          encodeRegistration(input),
          evidenceCase,
        ],
      );
      if (equivalent.isNotEmpty) {
        final canonical = await _operation(
          txn,
          equivalent.single['id'] as String,
          owner: true,
        );
        await _validate(txn, canReview ? 'review' : 'create');
        return checked(canonical);
      }
      final candidates = await _matches(txn, input);
      final evidence = TrainingEvidenceFixture.resolve(evidenceCase, input);
      final manual = evidenceCase == manualSyntheticCase;
      final eligible = manual
          ? _ordinaryInput(input)
          : evidence != null && evidence.sufficient && !evidence.highRisk;
      final held = candidates.isNotEmpty || !eligible;
      await txn.insert('registration_operations', {
        'id': operationId,
        'requester_id': actorId,
        'organization_id': organization,
        'branch_id': branch,
        'input_json': encodeRegistration(input),
        'evidence_case': evidenceCase,
        'policy_version': manual
            ? manualSyntheticPolicy
            : trainingEvidencePolicyVersion,
        'status': held ? 'held' : 'ready',
        'created_at': _now,
        'updated_at': _now,
      });
      if (held) {
        await txn.insert('identity_reviews', {
          'id': _id,
          'operation_id': operationId,
          'state': eligible ? 'pending' : 'escalated',
          'reason_code': eligible
              ? 'local_candidates'
              : (evidence?.highRisk == true
                    ? 'higher_risk_unsupported'
                    : 'evidence_unavailable'),
          'evidence_json': jsonEncode(evidence?.sources ?? <String>[]),
          'candidate_refs_json': _references(candidates),
          'updated_at': _now,
        });
      }
      await _audit(
        txn,
        held ? 'registration_held' : 'registration_prepared',
        manual ? manualSyntheticCase : 'synthetic_only',
        operation: operationId,
      );
      await _validate(txn, canReview ? 'review' : 'create');
      return checked(await _operation(txn, operationId, owner: true));
    });
  }

  @override
  Future<RegistrationView> complete(String operationId) async {
    final epoch = trainingSession.revision;
    final db = await _access('create');
    return db.transaction((txn) async {
      Future<RegistrationView> checked(Map<String, Object?> op) async {
        final result = await _view(txn, op);
        await _validate(txn, 'create');
        _sameSession(epoch);
        return result;
      }

      await _validate(txn, 'create');
      final op = await _operation(txn, operationId, owner: true);
      final manual = op['evidence_case'] == manualSyntheticCase;
      if (manual && !_manualAllowed)
        throw const RegistrationFailure('training_access_denied');
      if (op['status'] == 'committed') return checked(op);
      final input = decodeRegistration(op['input_json'] as String);
      final evidence = TrainingEvidenceFixture.resolve(
        op['evidence_case'] as String,
        input,
      );
      final candidates = await _matches(txn, input);
      final requests = await txn.query(
        'identity_reviews',
        where: 'operation_id = ?',
        whereArgs: [operationId],
      );
      final review = requests.firstOrNull;
      final eligible = manual
          ? op['policy_version'] == manualSyntheticPolicy &&
                _ordinaryInput(input) &&
                review == null
          : evidence != null &&
                evidence.sufficient &&
                !evidence.highRisk &&
                op['policy_version'] == trainingEvidencePolicyVersion;
      final sameCandidates =
          review != null &&
          review['candidate_refs_json'] == _references(candidates);
      final reviewed =
          sameCandidates &&
          review['state'] == 'reviewed' &&
          review['decision_code'] == ReviewReason.distinctSynthetic.name;
      if (!eligible ||
          (review != null && !reviewed) ||
          (candidates.isNotEmpty && !reviewed)) {
        if (review == null) {
          await txn.insert('identity_reviews', {
            'id': _id,
            'operation_id': operationId,
            'state': eligible ? 'pending' : 'escalated',
            'reason_code': 'recheck_required',
            'evidence_json': jsonEncode(evidence?.sources ?? <String>[]),
            'candidate_refs_json': _references(candidates),
            'updated_at': _now,
          });
        } else if (!sameCandidates && review['state'] != 'rejected') {
          await txn.update(
            'identity_reviews',
            {
              'state': eligible ? 'pending' : 'escalated',
              'reason_code': 'candidate_set_changed',
              'candidate_refs_json': _references(candidates),
              'revision': (review['revision'] as int) + 1,
              'reviewer_id': null,
              'decision_code': null,
              'updated_at': _now,
            },
            where: 'id = ?',
            whereArgs: [review['id']],
          );
        }
        await txn.update(
          'registration_operations',
          {'status': 'held', 'updated_at': _now},
          where: 'id = ?',
          whereArgs: [operationId],
        );
        await _audit(
          txn,
          'registration_blocked',
          'review_or_evidence_required',
          operation: operationId,
        );
        await _validate(txn, canReview ? 'review' : 'create');
        return checked(await _operation(txn, operationId, owner: true));
      }
      await txn.rawUpdate(
        'UPDATE counters SET value = value + 1 WHERE name = ?',
        ['patient_file'],
      );
      final number =
          (await txn.query(
                'counters',
                columns: ['value'],
                where: 'name = ?',
                whereArgs: ['patient_file'],
              )).single['value']
              as int;
      final patientId = _id;
      await txn.insert('patients', {
        'id': patientId,
        'file_number': 'SN-$number',
        'full_name': input.fullName.trim(),
        'phone': input.phone,
        'date_of_birth': input.dateOfBirth?.toIso8601String().substring(0, 10),
        'gender': input.gender?.name,
        'address': input.address,
        'is_archived': input.isArchived ? 1 : 0,
        'created_at': _now,
        'updated_at': _now,
      });
      await txn.insert('patient_context', {
        'patient_id': patientId,
        'organization_id': organization,
        'origin_branch_id': branch,
        'provenance': 'TRAINING_ORIGIN',
        'recorded_at': _now,
      });
      await txn.insert('synthetic_patients', {'patient_id': patientId});
      await txn.update(
        'registration_operations',
        {'status': 'committed', 'patient_id': patientId, 'updated_at': _now},
        where: 'id = ?',
        whereArgs: [operationId],
      );
      await _audit(
        txn,
        'registration_committed',
        'local_not_central',
        operation: operationId,
      );
      await _validate(txn, canReview ? 'review' : 'create');
      return checked(await _operation(txn, operationId, owner: true));
    });
  }

  @override
  Future<List<RegistrationView>> operations() async {
    final epoch = trainingSession.revision;
    final db = await _access('create');
    final rows = await db.query(
      'registration_operations',
      where: 'requester_id = ? AND organization_id = ? AND branch_id = ?',
      whereArgs: [actorId, organization, branch],
      orderBy: 'created_at DESC, id',
    );
    final result = await Future.wait(rows.map((r) => _view(db, r)));
    _sameSession(epoch);
    return result;
  }

  @override
  Future<List<RegistrationView>> reviewQueue() async {
    final epoch = trainingSession.revision;
    final db = await _access('review');
    final rows = await db.rawQuery(
      '''SELECT o.* FROM registration_operations o JOIN identity_reviews r ON r.operation_id = o.id
      WHERE o.organization_id = ? AND o.branch_id = ? ORDER BY o.created_at, o.id''',
      [organization, branch],
    );
    final result = await Future.wait(rows.map((r) => _view(db, r)));
    _sameSession(epoch);
    return result;
  }

  @override
  Future<RegistrationView> review(
    String requestId,
    int expectedRevision,
    ReviewDecision decision,
    ReviewReason reason,
  ) async {
    final epoch = trainingSession.revision;
    final db = await _access('review');
    return db.transaction((txn) async {
      Future<RegistrationView> checked(Map<String, Object?> op) async {
        final result = await _view(txn, op);
        await _validate(txn, 'review');
        _sameSession(epoch);
        return result;
      }

      await _validate(txn, 'review');
      final rows = await txn.query(
        'identity_reviews',
        where: 'id = ?',
        whereArgs: [requestId],
      );
      if (rows.length != 1)
        throw const RegistrationFailure('review_unavailable');
      final review = rows.single;
      final op = await _operation(txn, review['operation_id'] as String);
      final commandId = 'review:$requestId:$expectedRevision';
      final applied = await txn.query(
        'registration_audit',
        where: 'id = ?',
        whereArgs: [commandId],
      );
      if (applied.isNotEmpty) {
        final event = applied.single;
        if (event['actor_id'] != actorId ||
            event['action'] != 'review_${decision.name}' ||
            event['reason_code'] != reason.name ||
            event['operation_id'] != op['id'])
          throw const RegistrationFailure('review_payload_mismatch');
        await _validate(txn, 'review');
        return checked(op);
      }
      // Historical v4 decisions have random audit IDs; their exact stored
      // revision/actor/outcome can acknowledge a replay without rewriting them.
      if (review['revision'] == expectedRevision + 1 &&
          review['reviewer_id'] == actorId &&
          review['state'] == decision.name &&
          review['decision_code'] == reason.name) {
        await _validate(txn, 'review');
        return checked(op);
      }
      if (review['revision'] == expectedRevision &&
          review['state'] == decision.name &&
          review['decision_code'] == reason.name) {
        await _validate(txn, 'review');
        return checked(op);
      }
      if (op['status'] == 'committed' ||
          review['state'] == 'rejected' ||
          review['revision'] != expectedRevision)
        throw const RegistrationFailure('review_conflict');
      final input = decodeRegistration(op['input_json'] as String);
      final fixture = TrainingEvidenceFixture.resolve(
        op['evidence_case'] as String,
        input,
      );
      final candidates = await _matches(txn, input);
      if (decision == ReviewDecision.reviewed &&
          (reason != ReviewReason.distinctSynthetic ||
              review['reason_code'] == ReviewReason.disagreement.name ||
              fixture == null ||
              !fixture.sufficient ||
              fixture.highRisk ||
              op['policy_version'] != trainingEvidencePolicyVersion ||
              actorId == op['requester_id'] ||
              review['candidate_refs_json'] != _references(candidates)))
        throw const RegistrationFailure('review_not_sufficient');
      await txn.update(
        'identity_reviews',
        {
          'state': decision.name,
          'reason_code': reason.name,
          'reviewer_id': actorId,
          'decision_code': reason.name,
          'revision': expectedRevision + 1,
          'updated_at': _now,
        },
        where: 'id = ?',
        whereArgs: [requestId],
      );
      await _audit(
        txn,
        'review_${decision.name}',
        reason.name,
        operation: op['id'] as String,
        eventId: commandId,
      );
      await _validate(txn, canReview ? 'review' : 'create');
      return checked(op);
    });
  }

  @override
  Future<List<RegistrationAudit>> audit(String operationId) async {
    final epoch = trainingSession.revision;
    final db = await _access('audit');
    await _operation(db, operationId, owner: !canReview);
    final result =
        (await db.query(
              'registration_audit',
              where: 'operation_id = ?',
              whereArgs: [operationId],
              orderBy: 'created_at, rowid',
            ))
            .map(
              (r) => RegistrationAudit(
                r['action'] as String,
                r['actor_id'] as String,
                r['reason_code'] as String,
                r['created_at'] as String,
              ),
            )
            .toList();
    _sameSession(epoch);
    return result;
  }

  @override
  Future<void> unsupported(UnsupportedIdentityAction action) async {
    final db = await _access('search');
    await _audit(db, 'unsupported', action.name);
    throw const RegistrationFailure('higher_risk_unsupported');
  }

  @override
  Future<AdministrativeReadResult> readAdministrativeProfile(
    String reference,
  ) async {
    final epoch = trainingSession.revision;
    Database db;
    try {
      db = await _access('administrative_read');
    } on RegistrationFailure catch (failure) {
      return failure.code == 'training_context_unavailable'
          ? const AdministrativeReadResult.contextUnavailable()
          : const AdministrativeReadResult.permissionDenied();
    }
    final result = await db.transaction((txn) async {
      try {
        await _validate(txn, 'administrative_read');
      } on RegistrationFailure catch (failure) {
        await _audit(
          txn,
          'administrative_read_denied',
          'context_or_capability',
        );
        return failure.code == 'training_context_unavailable'
            ? const AdministrativeReadResult.contextUnavailable()
            : const AdministrativeReadResult.permissionDenied();
      }
      // Do not load a Patient or inaccessible record's identifying columns.
      final rows = await txn.rawQuery(
        '''SELECT p.id FROM patients p
        JOIN synthetic_patients s ON s.patient_id = p.id WHERE p.file_number = ?''',
        [reference],
      );
      if (rows.isEmpty) {
        await _audit(txn, 'administrative_read_unavailable', 'not_found');
        return const AdministrativeReadResult.notFound();
      }
      final patientId = rows.single['id'];
      final identity = await resolvedSyntheticIdentity(txn, patientId);
      final resolved = identity.resolved;
      final operationId = identity.operationId;
      if (!resolved) {
        await _audit(
          txn,
          'administrative_read_unresolved',
          'synthetic_identity_unresolved',
          operation: operationId,
        );
        return const AdministrativeReadResult.identityUnresolved();
      }
      final candidates = await _local.projectLocal(
        txn,
        reference,
        syntheticOnly: true,
      );
      final candidate = candidates.singleWhere((c) => c.reference == reference);
      // A mandatory read-audit failure prevents disclosure to the caller.
      await _audit(
        txn,
        'administrative_profile_read',
        'training_only',
        operation: operationId,
      );
      return AdministrativeReadResult.ready(
        AdministrativeProfile(
          name: candidate.name,
          reference: candidate.reference,
          birthYear: candidate.birthYear,
          phoneLastFour: candidate.phoneLastFour,
        ),
      );
    });
    if (epoch != trainingSession.revision ||
        !trainingSession.valid ||
        !canReadAdministrativeProfile) {
      return trainingSession.contextValid
          ? const AdministrativeReadResult.permissionDenied()
          : const AdministrativeReadResult.contextUnavailable();
    }
    return result;
  }

  bool get canBookAppointments =>
      actorId == 'reception' &&
      trainingSession.actorId == actorId &&
      trainingSession.valid &&
      trainingSession.contextValid;
  Future<void> authorizeBooking(DatabaseExecutor txn, int epoch) async {
    await _validate(txn, 'appointment');
    _sameSession(epoch);
  }

  Future<String> resolveBookingIdentity(
    DatabaseExecutor txn,
    String reference,
  ) async {
    await _validate(txn, 'appointment');
    final rows = await txn.rawQuery(
      'SELECT p.id FROM patients p JOIN synthetic_patients s ON s.patient_id = p.id WHERE p.file_number = ? AND p.is_archived = 0',
      [reference],
    );
    if (rows.length != 1 ||
        !(await resolvedSyntheticIdentity(txn, rows.single['id'])).resolved)
      throw const RegistrationFailure('identity_unresolved');
    return rows.single['id'] as String;
  }

  void _sameSession(int epoch) {
    if (epoch != trainingSession.revision ||
        !trainingSession.valid ||
        !trainingSession.contextValid)
      throw const RegistrationFailure('training_context_changed');
  }

  @override
  Future<RegistrationView?> recoverRegistration(
    String operationId,
    PatientInput input,
    String evidenceCase,
  ) async {
    final epoch = trainingSession.revision;
    final db = await _access('create');
    final rows = await db.query(
      'registration_operations',
      where:
          'id = ? OR (organization_id = ? AND branch_id = ? AND requester_id = ? AND input_json = ? AND evidence_case = ?)',
      whereArgs: [
        operationId,
        organization,
        branch,
        actorId,
        encodeRegistration(input),
        evidenceCase,
      ],
    );
    if (rows.isEmpty) {
      _sameSession(epoch);
      return null;
    }
    final row = rows.firstWhere(
      (r) => r['id'] == operationId,
      orElse: () => rows.first,
    );
    final op = await _operation(db, row['id'] as String, owner: true);
    if (op['input_json'] != encodeRegistration(input) ||
        op['evidence_case'] != evidenceCase)
      throw const RegistrationFailure('operation_payload_mismatch');
    final result = await _view(db, op);
    _sameSession(epoch);
    return result;
  }

  @override
  Future<ReviewRecovery> recoverReview(
    String requestId,
    int revision,
    ReviewDecision decision,
    ReviewReason reason,
  ) async {
    final epoch = trainingSession.revision;
    final db = await _access('review');
    final rows = await db.query(
      'identity_reviews',
      where: 'id = ?',
      whereArgs: [requestId],
    );
    if (rows.length != 1) throw const RegistrationFailure('review_unavailable');
    final row = rows.single;
    final op = await _operation(db, row['operation_id'] as String);
    final events = await db.query(
      'registration_audit',
      where: 'id = ?',
      whereArgs: ['review:$requestId:$revision'],
    );
    final exactEvent =
        events.isNotEmpty &&
        events.single['actor_id'] == actorId &&
        events.single['action'] == 'review_${decision.name}' &&
        events.single['reason_code'] == reason.name &&
        events.single['operation_id'] == op['id'];
    final historical =
        row['revision'] == revision + 1 &&
        row['reviewer_id'] == actorId &&
        row['state'] == decision.name &&
        row['decision_code'] == reason.name;
    final status = exactEvent || historical
        ? ReviewRecoveryStatus.applied
        : events.isEmpty && row['revision'] == revision
        ? ReviewRecoveryStatus.notApplied
        : ReviewRecoveryStatus.conflict;
    final view = await _view(db, op);
    _sameSession(epoch);
    return ReviewRecovery(status, view);
  }
}
