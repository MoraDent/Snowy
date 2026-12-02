part of 'clinical_store.dart';

enum AdministrativeState { unavailable, ready, closed, failed }

Future<void> _createClosureTable(Database db) async {
  await db.execute('''CREATE TABLE administrative_closures(
    booking TEXT PRIMARY KEY NOT NULL REFERENCES encounters(booking),
    employee TEXT NOT NULL, at TEXT NOT NULL)''');
  for (final operation in ['UPDATE', 'DELETE']) {
    await db.execute(
      "CREATE TRIGGER closure_no_$operation BEFORE $operation ON administrative_closures BEGIN SELECT RAISE(ABORT,'Immutable administrative closure'); END",
    );
  }
}

extension TrainingClosure on ClinicalTrainingStore {
  Future<AdministrativeState> administrativeState(
    TrainingSession session,
    String branch,
    String booking,
    String patientReference,
  ) => _closure(session, branch, booking, patientReference, commit: false);
  Future<AdministrativeState> closeAdministratively(
    TrainingSession session,
    String branch,
    String booking,
    String patientReference,
  ) => _closure(session, branch, booking, patientReference, commit: true);

  Future<AdministrativeState> _closure(
    TrainingSession session,
    String branch,
    String booking,
    String patientReference, {
    required bool commit,
  }) async {
    final revision = session.revision;
    void check() {
      if (!session.valid ||
          !session.contextValid ||
          session.revision != revision ||
          session.actorId != 'reception' ||
          session.organizationId != TrainingSession.trainingOrganization ||
          session.branchId != branch ||
          !identical(session.dailyScope?.installation, installation))
        throw StateError('Administrative closure denied');
    }

    check();
    final db = await installation.database;
    final source = await db.rawQuery(
      """SELECT b.patient_id FROM training_bookings b JOIN synthetic_patients p ON p.patient_id=b.patient_id
      JOIN local_branch_context ctx ON ctx.branch_id=b.branch_id AND ctx.organization_id=b.organization_id AND ctx.is_training=1
      JOIN booking_changes c ON c.booking_id=b.operation_id AND c.revision=(SELECT MAX(revision) FROM booking_changes WHERE booking_id=b.operation_id)
      WHERE b.operation_id=? AND b.patient_reference=? AND b.branch_id=? AND b.organization_id=? AND c.status='arrived'
      AND EXISTS(SELECT 1 FROM training_runtime WHERE singleton=1 AND synthetic_eligible=1)""",
      [booking, patientReference, branch, session.organizationId],
    );
    if (source.length != 1) throw StateError('Scoped arrival required');
    final sidecar = await (_opening ??= _open());
    final result = await sidecar.transaction((tx) async {
      check();
      final record = await tx.rawQuery(
        '''SELECT a.booking AS closed FROM encounters e LEFT JOIN administrative_closures a ON a.booking=e.booking
        WHERE e.booking=? AND e.patient=? AND e.branch=? AND e.organization=? AND e.completed IS NOT NULL''',
        [booking, source.single['patient_id'], branch, session.organizationId],
      );
      if (record.isEmpty) {
        if (commit) throw StateError('Clinical completion required');
        return AdministrativeState.unavailable;
      }
      if (record.single['closed'] != null) return AdministrativeState.closed;
      if (!commit) return AdministrativeState.ready;
      await tx.insert('administrative_closures', {
        'booking': booking,
        'employee': session.actorId,
        'at': DateTime.now().toUtc().toIso8601String(),
      });
      check();
      return AdministrativeState.closed;
    });
    check();
    return result;
  }
}
