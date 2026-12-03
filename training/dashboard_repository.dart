part of 'clinical_store.dart';

extension TrainingDashboardQueries on ClinicalTrainingStore {
  Future<Map<String, int>> activitySummary(
    TrainingSession s, {
    DateTime? day,
  }) async {
    final rev = s.revision;
    final assignedDoctor = TrainingSession.assignedDoctorFor(s.actorId);
    final clinician = assignedDoctor != null;
    final doctor = assignedDoctor ?? '';
    void check() {
      if (s.revision != rev ||
          !s.valid ||
          !s.contextValid ||
          !identical(s.dailyScope?.installation, installation) ||
          s.organizationId != TrainingSession.trainingOrganization ||
          (!clinician && s.actorId != 'reception'))
        throw StateError('Dashboard denied');
    }

    check();
    final now = (day ?? DateTime.now()).toLocal();
    final start = DateTime(now.year, now.month, now.day);
    final stop = DateTime(now.year, now.month, now.day + 1);
    final scope = [s.organizationId, s.branchId];
    final main = await installation.database;
    final clinical = await (_opening ??= _open());
    final stats = await main.transaction((tx) async {
      if ((await tx.rawQuery(
        '''SELECT 1 FROM local_branch_context c JOIN training_runtime r ON r.singleton=1
        WHERE c.singleton=1 AND c.organization_id=? AND c.branch_id=? AND c.is_training=1 AND r.synthetic_eligible=1''',
        scope,
      )).isEmpty)
        throw StateError('Branch not selected');
      final booked = await tx.rawQuery(
        """SELECT b.operation_id,COALESCE(c.status,'booked') AS status,COALESCE(c.start_local,b.start_local) AS scheduled
        FROM training_bookings b JOIN synthetic_patients sp ON sp.patient_id=b.patient_id
        LEFT JOIN booking_doctors a ON a.booking_id=b.operation_id
        LEFT JOIN booking_changes c ON c.booking_id=b.operation_id AND c.revision=(SELECT MAX(revision) FROM booking_changes WHERE booking_id=b.operation_id)
        WHERE b.organization_id=? AND b.branch_id=? AND COALESCE(c.status,'booked')!='cancelled'
        AND (?=0 OR COALESCE(c.doctor_id,a.doctor_id)=?)""",
        [...scope, clinician ? 1 : 0, doctor],
      );
      final result = <String, int>{};
      bool today(Object? value) {
        final at = DateTime.parse(value as String).toLocal();
        return !at.isBefore(start) && at.isBefore(stop);
      }

      result['appointments'] = booked
          .where((r) => today(r['scheduled']))
          .length;
      final cases = await clinical.query(
        'encounters',
        columns: ['booking', 'completed'],
        where: 'organization=? AND branch=? AND (?=0 OR doctor=?)',
        whereArgs: [...scope, clinician ? 1 : 0, doctor],
      );
      final started = cases.map((r) => r['booking']).toSet();
      result['waiting'] = booked
          .where(
            (r) =>
                r['status'] == 'arrived' &&
                !started.contains(r['operation_id']),
          )
          .length;
      if (clinician) {
        result['active'] = cases.where((r) => r['completed'] == null).length;
        result['completed'] = cases
            .where((r) => r['completed'] != null && today(r['completed']))
            .length;
        result['pending'] =
            (await clinical.rawQuery(
                  """SELECT COUNT(*) AS n FROM plan_items i JOIN encounters e ON e.booking=i.origin
          WHERE e.organization=? AND e.branch=? AND e.doctor=? AND i.status IN ('planned','ongoing')""",
                  [...scope, doctor],
                )).single['n']
                as int;
      } else {
        result['registered'] =
            (await tx.rawQuery(
                  """SELECT COUNT(*) AS n FROM registration_operations WHERE organization_id=? AND branch_id=? AND status='committed' AND updated_at>=? AND updated_at<?""",
                  [
                    ...scope,
                    start.toUtc().toIso8601String(),
                    stop.toUtc().toIso8601String(),
                  ],
                )).single['n']
                as int;
      }
      return result;
    }, exclusive: false);
    check();
    return stats;
  }
}
