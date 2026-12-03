import 'training_session.dart';

enum ProtectionLevel {
  normalAccess,
  protectedOperation,
  restrictedModule,
  criticalOperation,
}

enum TrainingOperation {
  agenda('scheduling.agenda', ProtectionLevel.normalAccess),
  schedule('scheduling.schedule', ProtectionLevel.normalAccess),
  book('scheduling.book', ProtectionLevel.normalAccess),
  rescheduleBookedTraining(
    'scheduling.rescheduleBookedTraining',
    ProtectionLevel.normalAccess,
  ),
  arrive('scheduling.arrive', ProtectionLevel.normalAccess),
  cancel(
    'scheduling.cancel',
    ProtectionLevel.protectedOperation,
    fixtureOnly: true,
  ),
  reschedule(
    'scheduling.reschedule',
    ProtectionLevel.protectedOperation,
    fixtureOnly: true,
  ),
  weeklyHours(
    'scheduling.weekly',
    ProtectionLevel.protectedOperation,
    fixtureOnly: true,
  ),
  exception(
    'scheduling.exception',
    ProtectionLevel.protectedOperation,
    fixtureOnly: true,
  ),
  bookingHistory(
    'scheduling.history',
    ProtectionLevel.restrictedModule,
    fixtureOnly: true,
  ),
  searchIdentity('identity.search', ProtectionLevel.normalAccess),
  createIdentity('identity.create', ProtectionLevel.normalAccess),
  bookThroughIdentity('identity.booking', ProtectionLevel.normalAccess),
  reviewIdentity(
    'identity.review',
    ProtectionLevel.protectedOperation,
    fixtureOnly: true,
  ),
  administrativeRead(
    'identity.administrative_read',
    ProtectionLevel.protectedOperation,
    fixtureOnly: true,
  ),
  registrationAudit(
    'identity.audit',
    ProtectionLevel.restrictedModule,
    fixtureOnly: true,
  ),
  finance('finance.open', ProtectionLevel.restrictedModule),
  sensitiveFinance(
    'finance.sensitive_operation',
    ProtectionLevel.criticalOperation,
  ),
  clinicalApprove('clinical.approve', ProtectionLevel.protectedOperation),
  clinicalCorrect('clinical.correct', ProtectionLevel.protectedOperation),
  recoverPin('security.recover_pin', ProtectionLevel.criticalOperation),
  bulkExport('data.bulk_export', ProtectionLevel.criticalOperation);

  const TrainingOperation(this.id, this.level, {this.fixtureOnly = false});
  final String id;
  final ProtectionLevel level;
  final bool fixtureOnly;

  static TrainingOperation? schedulingCommand(String action) =>
      switch (action) {
        'book' => book,
        'arrive' => arrive,
        'cancel' => cancel,
        'reschedule' => reschedule,
        'weekly' => weeklyHours,
        'exception' => exception,
        _ => null,
      };

  static TrainingOperation? scheduling(String action) => switch (action) {
    'agenda' => agenda,
    'schedule' => schedule,
    'history' => bookingHistory,
    _ => schedulingCommand(action),
  };

  static TrainingOperation? identity(String action) => switch (action) {
    'search' => searchIdentity,
    'create' => createIdentity,
    'appointment' => bookThroughIdentity,
    'review' => reviewIdentity,
    'administrative_read' => administrativeRead,
    'audit' => registrationAudit,
    _ => null,
  };
}

enum AuthorizationDenial {
  unknownOperation,
  invalidSession,
  unavailableContext,
  staleSession,
  outsideScope,
  missingPermission,
  protectedOperation,
}

/// Process-local training policy. Repositories still prove database eligibility
/// and resource ownership inside their existing transactions.
abstract final class TrainingAuthorization {
  static AuthorizationDenial? evaluate({
    required TrainingSession session,
    required TrainingOperation? operation,
    required String actorId,
    required String organizationId,
    required String branchId,
    required Object installation,
    required bool trainingConfigured,
    required int revision,
    required bool permitted,
  }) {
    if (operation == null) return AuthorizationDenial.unknownOperation;
    if (!session.valid || session.actorId != actorId) {
      return AuthorizationDenial.invalidSession;
    }
    if (!session.contextValid) return AuthorizationDenial.unavailableContext;
    if (session.revision != revision) return AuthorizationDenial.staleSession;
    if (organizationId != TrainingSession.trainingOrganization) {
      return AuthorizationDenial.outsideScope;
    }

    final scope = session.dailyScope;
    if (scope != null &&
        (!trainingConfigured ||
            !identical(scope.installation, installation) ||
            scope.organizationId != organizationId ||
            scope.branchId != branchId)) {
      return AuthorizationDenial.outsideScope;
    }
    if ((operation == TrainingOperation.arrive ||
            operation == TrainingOperation.rescheduleBookedTraining) &&
        scope == null) {
      return AuthorizationDenial.missingPermission;
    }
    if (operation.level != ProtectionLevel.normalAccess) {
      if (scope != null || !operation.fixtureOnly) {
        return AuthorizationDenial.protectedOperation;
      }
    }
    if (!permitted ||
        (scope != null && !_dailyAllows(actorId, branchId, operation))) {
      return AuthorizationDenial.missingPermission;
    }
    return null;
  }

  static bool _dailyAllows(
    String actorId,
    String branchId,
    TrainingOperation operation,
  ) {
    final reception = actorId == 'reception';
    final clinician = TrainingSession.assignedDoctorFor(actorId) != null;
    final primary = branchId == TrainingSession.primaryBranch;
    return switch (operation) {
      TrainingOperation.agenda ||
      TrainingOperation.schedule => reception || clinician,
      TrainingOperation.rescheduleBookedTraining ||
      TrainingOperation.arrive => reception,
      TrainingOperation.searchIdentity =>
        primary && (reception || actorId == 'observer'),
      TrainingOperation.createIdentity ||
      TrainingOperation.book ||
      TrainingOperation.bookThroughIdentity => primary && reception,
      _ => false,
    };
  }
}
