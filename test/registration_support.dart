import 'dart:async';
import 'package:snowy_clinic/features/patients/domain/patient_input.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import 'm1_search_test.dart' show TrainingFake, fixtureBranch;

class RegistrationFake extends TrainingFake implements RegistrationRepository {
  RegistrationFake({this.actorId = 'reception'});
  @override
  final String actorId;
  int prepares = 0, completions = 0, decisions = 0;
  bool loseAck = false;
  Completer<void>? pending;
  final saved = <RegistrationView>[];
  @override
  bool get canRegister => actorId == 'reception';
  @override
  bool get canReview => actorId == 'reviewer';
  RegistrationView value({
    String id = 'memory-op',
    String status = 'held',
    String? reviewState = 'pending',
    int revision = 0,
    String? reason,
  }) => RegistrationView(
    id: id,
    status: status,
    requester: 'reception',
    branchId: fixtureBranch.id,
    proposed: const IdentityCandidate(
      name: 'سلمى تدريب',
      reference: 'طلب محلي',
      birthYear: 1995,
      phoneLastFour: '0001',
    ),
    candidates: status == 'held'
        ? [
            const IdentityCandidate(
              name: 'مرشح صناعي',
              reference: 'SN-1001',
              phoneLastFour: '0001',
            ),
          ]
        : [],
    reviewId: status == 'held' ? 'memory-review' : null,
    reviewState: reviewState,
    revision: revision,
    reason: reason,
    resultReference: status == 'committed' ? 'SN-1005' : null,
    evidenceSources: const ['SYN-SOURCE-A', 'SYN-SOURCE-B'],
  );
  @override
  Future<RegistrationView> prepare(
    String id,
    PatientInput input,
    String evidenceCase,
  ) async {
    if (!canRegister) throw const RegistrationFailure('denied');
    prepares++;
    if (pending != null) await pending!.future;
    final result = value(
      id: id,
      status:
          const {'independent-new', manualSyntheticCase}.contains(evidenceCase)
          ? 'ready'
          : 'held',
    );
    saved.add(result);
    return result;
  }

  @override
  Future<RegistrationView> complete(String operationId) async {
    completions++;
    final old = saved.singleWhere((o) => o.id == operationId);
    if (old.status == 'held') return old;
    final result = value(
      id: operationId,
      status: 'committed',
      reviewState: null,
    );
    saved[saved.indexOf(old)] = result;
    if (loseAck) throw StateError('synthetic unknown acknowledgement');
    return result;
  }

  @override
  Future<List<RegistrationView>> operations() async {
    if (!canRegister) throw const RegistrationFailure('denied');
    return List.of(saved);
  }

  @override
  Future<List<RegistrationView>> reviewQueue() async {
    if (!canReview) throw const RegistrationFailure('denied');
    return List.of(saved);
  }

  @override
  Future<RegistrationView> review(
    String id,
    int revision,
    ReviewDecision decision,
    ReviewReason reason,
  ) async {
    if (!canReview) throw const RegistrationFailure('denied');
    decisions++;
    final old = saved.singleWhere((o) => o.reviewId == id);
    final result = value(
      id: old.id,
      reviewState: decision.name,
      revision: revision + 1,
    );
    saved[saved.indexOf(old)] = result;
    return result;
  }

  @override
  Future<List<RegistrationAudit>> audit(String operationId) async => [
    const RegistrationAudit(
      'registration_committed',
      'reception',
      'local_not_central',
      '2026-11-16T00:00:00Z',
    ),
  ];
  @override
  Future<void> unsupported(UnsupportedIdentityAction action) async =>
      throw const RegistrationFailure('unsupported');
}
