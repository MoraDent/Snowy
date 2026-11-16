import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/registration/data/sqlite_registration_repository.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import 'package:snowy_clinic/features/registration/domain/operation_recovery_repository.dart';
import 'package:snowy_clinic/features/registration/cubit/registration_cubit.dart';
import 'package:snowy_clinic/features/administrative_profile/domain/administrative_profile_repository.dart';
import 'package:snowy_clinic/features/administrative_profile/cubit/administrative_profile_cubit.dart';
import 'package:snowy_clinic/features/training/cubit/training_cubit.dart';
import 'package:snowy_clinic/features/training/domain/training_session.dart';
import 'registration_support.dart';

class PendingProfile
    implements AdministrativeProfileRepository, TrainingSessionSource {
  @override
  final trainingSession = TrainingSession('admin-reader');
  @override
  bool get canReadAdministrativeProfile => trainingSession.administrativeRead;
  final pending = Completer<AdministrativeReadResult>();
  @override
  Future<AdministrativeReadResult> readAdministrativeProfile(String ref) =>
      pending.future;
}

class PendingSearch extends RegistrationFake implements TrainingSessionSource {
  @override
  final trainingSession = TrainingSession('reception');
  final response = Completer<List<IdentityCandidate>>();
  @override
  Future<List<IdentityCandidate>> searchLocal(String query) => response.future;
}

class LostReviewAck extends SqliteRegistrationRepository {
  LostReviewAck(super.store) : super(actorId: 'reviewer');
  int decisions = 0;
  @override
  Future<RegistrationView> review(
    String id,
    int revision,
    ReviewDecision decision,
    ReviewReason reason,
  ) async {
    decisions++;
    await super.review(id, revision, decision, reason);
    throw StateError('synthetic lost review acknowledgement');
  }
}

void main() {
  sqfliteFfiInit();
  late Directory directory;
  late LocalDatabase store;
  late SqliteRegistrationRepository creator, reader, reviewer;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('snowy_m14_');
    store = LocalDatabase(
      path: '${directory.path}/synthetic.sqlite',
      factory: databaseFactoryFfi,
      syntheticTraining: true,
    );
    creator = SqliteRegistrationRepository(store);
    reader = SqliteRegistrationRepository(store, actorId: 'admin-reader');
    reviewer = SqliteRegistrationRepository(store, actorId: 'reviewer');
    await creator.selectBranch((await creator.branches()).single);
  });
  tearDown(() async {
    await store.close();
    await directory.delete(recursive: true);
  });
  Future<RegistrationView> prepare(String id, String fixtureId) {
    final f = TrainingEvidenceFixture.cases.singleWhere(
      (f) => f.id == fixtureId,
    );
    return creator.prepare(id, f.input, f.id);
  }

  Future<String> register() async {
    await prepare('registered', 'independent-new');
    return (await creator.complete('registered')).resultReference!;
  }

  test(
    'revoking profile access clears an active Cubit immediately and every later read denies',
    () async {
      final ref = await register();
      final cubit = AdministrativeProfileCubit(reader);
      await cubit.load(ref);
      expect(cubit.state.profile, isNotNull);
      reader.trainingSession.revokeAdministrativeRead();
      expect(cubit.state.profile, isNull);
      expect(cubit.state.phase, AdministrativeProfilePhase.permissionDenied);
      expect(
        (await reader.readAdministrativeProfile(ref)).status,
        AdministrativeReadStatus.permissionDenied,
      );
      await cubit.load(ref);
      expect(cubit.state.profile, isNull);
      await cubit.close();
    },
  );
  test(
    'late profile response cannot repopulate data after revocation or context loss',
    () async {
      for (final revoke in [true, false]) {
        final repo = PendingProfile();
        final cubit = AdministrativeProfileCubit(repo);
        final loading = cubit.load('SN-1005');
        if (revoke) {
          repo.trainingSession.revokeAdministrativeRead();
        } else {
          repo.trainingSession.loseContext();
        }
        repo.pending.complete(
          const AdministrativeReadResult.ready(
            AdministrativeProfile(name: 'PRIVATE STALE', reference: 'SN-1005'),
          ),
        );
        await loading;
        expect(cubit.state.profile, isNull);
        expect(
          cubit.state.phase,
          revoke
              ? AdministrativeProfilePhase.permissionDenied
              : AdministrativeProfilePhase.contextUnavailable,
        );
        await cubit.close();
        repo.trainingSession.dispose();
      }
    },
  );
  test(
    'search context loss clears candidates and selection and ignores late search responses',
    () async {
      final repo = PendingSearch();
      final cubit = CandidateSearchCubit(repo);
      final pending = cubit.search('query');
      repo.trainingSession.loseContext();
      repo.response.complete([
        const IdentityCandidate(name: 'PRIVATE STALE', reference: 'SN-1'),
      ]);
      await pending;
      expect(cubit.state.status, CandidateStatus.restricted);
      expect(cubit.state.results, isEmpty);
      expect(cubit.state.selected, isNull);
      await cubit.close();
      repo.trainingSession.dispose();
    },
  );
  test(
    'active search/profile lose context without moving any legacy provenance',
    () async {
      final ref = await register();
      final profile = AdministrativeProfileCubit(reader);
      final search = CandidateSearchCubit(reader);
      await profile.load(ref);
      await search.search(ref);
      search.choose(search.state.results.single);
      reader.trainingSession.loseContext();
      expect(profile.state.profile, isNull);
      expect(search.state.results, isEmpty);
      expect(search.state.selected, isNull);
      expect(
        (await reader.readAdministrativeProfile(ref)).status,
        AdministrativeReadStatus.contextUnavailable,
      );
      await expectLater(
        reader.searchLocal(ref),
        throwsA(isA<RegistrationFailure>()),
      );
      reader.trainingSession.restoreOriginalContext();
      expect(profile.state.profile, isNull);
      await profile.load(ref);
      expect(profile.state.profile, isNotNull);
      final unknown = await (await store.database).query(
        'patient_context',
        where: "provenance = 'UNKNOWN'",
      );
      expect(unknown, hasLength(4));
      expect(
        unknown.every(
          (r) => r['organization_id'] == null && r['origin_branch_id'] == null,
        ),
        true,
      );
      await profile.close();
      await search.close();
    },
  );
  test(
    'invalid/mismatched authorization context denies direct access by default',
    () async {
      final ref = await register();
      for (final session in [
        TrainingSession('admin-reader', valid: false),
        TrainingSession('reviewer'),
      ]) {
        final repo = SqliteRegistrationRepository(
          store,
          actorId: 'admin-reader',
          session: session,
        );
        expect(
          (await repo.readAdministrativeProfile(ref)).status,
          AdministrativeReadStatus.permissionDenied,
        );
        session.dispose();
      }
      reader.trainingSession.invalidateAuthorization();
      expect(
        (await reader.readAdministrativeProfile(ref)).status,
        AdministrativeReadStatus.permissionDenied,
      );
    },
  );
  test(
    'unsupported branch switch fails closed and never reassigns patients',
    () async {
      await expectLater(
        reader.selectBranch(
          const TrainingBranch(
            organizationId: 'other',
            id: 'other',
            organizationName: 'other',
            name: 'other',
          ),
        ),
        throwsA(isA<RegistrationFailure>()),
      );
      expect(reader.trainingSession.contextValid, false);
      expect(
        (await reader.readAdministrativeProfile('SN-1001')).status,
        AdministrativeReadStatus.contextUnavailable,
      );
      expect(
        (await (await store.database).query(
          'local_branch_context',
        )).single['branch_id'],
        'training-branch',
      );
    },
  );
  test(
    'review command retries are durable and produce one decision and one audit',
    () async {
      final held = await prepare('held', 'shared-phone');
      final decisions = await Future.wait(
        List.generate(
          6,
          (_) => reviewer.review(
            held.reviewId!,
            0,
            ReviewDecision.reviewed,
            ReviewReason.distinctSynthetic,
          ),
        ),
      );
      expect(decisions.every((r) => r.revision == 1), true);
      final db = await store.database;
      expect(
        await db.query(
          'registration_audit',
          where: "action = 'review_reviewed'",
        ),
        hasLength(1),
      );
      await store.close();
      final recovered = await reviewer.recoverReview(
        held.reviewId!,
        0,
        ReviewDecision.reviewed,
        ReviewReason.distinctSynthetic,
      );
      expect(recovered.status, ReviewRecoveryStatus.applied);
      await expectLater(
        reviewer.review(
          held.reviewId!,
          0,
          ReviewDecision.rejected,
          ReviewReason.suspectedDuplicate,
        ),
        throwsA(isA<RegistrationFailure>()),
      );
      expect((await creator.complete(held.id)).status, 'committed');
      expect(
        (await reviewer.review(
          held.reviewId!,
          0,
          ReviewDecision.reviewed,
          ReviewReason.distinctSynthetic,
        )).status,
        'committed',
      );
      expect((await (await store.database).query('patients')), hasLength(5));
    },
  );
  test(
    'redundant approval with current revision cannot add duplicate review events',
    () async {
      final held = await prepare('held', 'shared-phone');
      await reviewer.review(
        held.reviewId!,
        0,
        ReviewDecision.reviewed,
        ReviewReason.distinctSynthetic,
      );
      final repeated = await reviewer.review(
        held.reviewId!,
        1,
        ReviewDecision.reviewed,
        ReviewReason.distinctSynthetic,
      );
      expect(repeated.revision, 1);
      expect(
        await (await store.database).query(
          'registration_audit',
          where: "action = 'review_reviewed'",
        ),
        hasLength(1),
      );
    },
  );
  test(
    'lost review acknowledgement blocks blind UI retries until read-only reconciliation',
    () async {
      final held = await prepare('held', 'shared-phone');
      final repo = LostReviewAck(store);
      final cubit = RegistrationCubit(repo);
      await cubit.load();
      await cubit.decide(
        held,
        ReviewDecision.reviewed,
        ReviewReason.distinctSynthetic,
      );
      expect(cubit.state.phase, RegistrationPhase.unknown);
      await cubit.decide(
        held,
        ReviewDecision.reviewed,
        ReviewReason.distinctSynthetic,
      );
      expect(repo.decisions, 1);
      await cubit.load();
      expect(cubit.state.phase, RegistrationPhase.ready);
      expect(cubit.state.operations.single.reviewState, 'reviewed');
      expect(cubit.state.error, contains('لم يتم إرسال قرار جديد'));
      expect(repo.decisions, 1);
      await cubit.close();
    },
  );
  test(
    'review reconciliation distinguishes not-applied, applied and conflicting payloads',
    () async {
      final held = await prepare('held', 'shared-phone');
      expect(
        (await reviewer.recoverReview(
          held.reviewId!,
          0,
          ReviewDecision.reviewed,
          ReviewReason.distinctSynthetic,
        )).status,
        ReviewRecoveryStatus.notApplied,
      );
      await reviewer.review(
        held.reviewId!,
        0,
        ReviewDecision.rejected,
        ReviewReason.suspectedDuplicate,
      );
      expect(
        (await reviewer.recoverReview(
          held.reviewId!,
          0,
          ReviewDecision.reviewed,
          ReviewReason.distinctSynthetic,
        )).status,
        ReviewRecoveryStatus.conflict,
      );
      expect(
        (await reviewer.recoverReview(
          held.reviewId!,
          0,
          ReviewDecision.rejected,
          ReviewReason.suspectedDuplicate,
        )).status,
        ReviewRecoveryStatus.applied,
      );
    },
  );
  test(
    'legacy random audit review rows acknowledge exact retries without record rewrites',
    () async {
      final held = await prepare('held', 'shared-phone');
      await reviewer.review(
        held.reviewId!,
        0,
        ReviewDecision.reviewed,
        ReviewReason.distinctSynthetic,
      );
      final db = await store.database;
      await db.update(
        'registration_audit',
        {'id': 'legacy-random-audit-id'},
        where: 'id = ?',
        whereArgs: ['review:${held.reviewId}:0'],
      );
      final before = await db.query('identity_reviews');
      await reviewer.review(
        held.reviewId!,
        0,
        ReviewDecision.reviewed,
        ReviewReason.distinctSynthetic,
      );
      expect(await db.query('identity_reviews'), before);
      expect(
        await db.query(
          'registration_audit',
          where: "action = 'review_reviewed'",
        ),
        hasLength(1),
      );
    },
  );
  test(
    'startup recovers pending registration without automatically creating a patient',
    () async {
      await prepare('interrupted', 'independent-new');
      await store.close();
      final cubit = RegistrationCubit(creator);
      await cubit.load();
      expect(cubit.state.current!.id, 'interrupted');
      expect(cubit.state.current!.status, 'ready');
      expect(await (await store.database).query('patients'), hasLength(4));
      await cubit.resume(cubit.state.current!);
      expect(cubit.state.current!.resultReference, 'SN-1005');
      await cubit.close();
    },
  );
  test(
    'registration recovery finds canonical intent and rejects conflicting same-ID payload',
    () async {
      final f = TrainingEvidenceFixture.cases.first;
      await creator.prepare('canonical', f.input, f.id);
      expect(
        (await creator.recoverRegistration('transport-id', f.input, f.id))!.id,
        'canonical',
      );
      await expectLater(
        creator.recoverRegistration(
          'canonical',
          TrainingEvidenceFixture.cases[1].input,
          f.id,
        ),
        throwsA(isA<RegistrationFailure>()),
      );
      expect(await (await store.database).query('patients'), hasLength(4));
    },
  );
  test(
    'context loss clears operation UI and reconciliation returns original durable context',
    () async {
      final held = await prepare('held', 'shared-phone');
      final cubit = RegistrationCubit(creator);
      await cubit.load();
      expect(cubit.state.operations, isNotEmpty);
      creator.trainingSession.loseContext();
      expect(cubit.state.phase, RegistrationPhase.restricted);
      expect(cubit.state.operations, isEmpty);
      expect(cubit.state.current, isNull);
      await cubit.resume(held);
      expect(await (await store.database).query('patients'), hasLength(4));
      creator.trainingSession.restoreOriginalContext();
      await cubit.load();
      expect(cubit.state.current!.id, held.id);
      expect(cubit.state.current!.branchId, 'training-branch');
      await cubit.close();
    },
  );
}
