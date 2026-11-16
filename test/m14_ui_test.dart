import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snowy_clinic/features/patients/domain/patient_input.dart';
import 'package:snowy_clinic/app.dart';
import 'package:snowy_clinic/features/training/domain/training_session.dart';
import 'package:snowy_clinic/features/administrative_profile/domain/administrative_profile_repository.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import 'package:snowy_clinic/features/registration/domain/operation_recovery_repository.dart';
import 'm13_profile_ui_test.dart' show AdministrativeFake, profileHost, view;
import 'm12_ui_test.dart' show tapText, host;
import 'registration_support.dart';
import 'm1_search_test.dart' show candidate, SearchOnlyPatients;

class ActiveAdministrativeFake extends AdministrativeFake
    implements TrainingSessionSource {
  @override
  final trainingSession = TrainingSession('admin-reader');
  @override
  bool get canReadAdministrativeProfile => trainingSession.administrativeRead;
  @override
  Future<AdministrativeReadResult> readAdministrativeProfile(
    String reference,
  ) async {
    if (!trainingSession.valid || !trainingSession.administrativeRead)
      return trainingSession.contextValid
          ? const AdministrativeReadResult.permissionDenied()
          : const AdministrativeReadResult.contextUnavailable();
    return super.readAdministrativeProfile(reference);
  }
}

class UnknownReviewFake extends RegistrationFake
    implements OperationRecoveryRepository {
  UnknownReviewFake() : super(actorId: 'reviewer');
  @override
  Future<RegistrationView> review(
    String id,
    int revision,
    ReviewDecision decision,
    ReviewReason reason,
  ) async {
    await super.review(id, revision, decision, reason);
    throw StateError('synthetic lost acknowledgement');
  }

  @override
  Future<ReviewRecovery> recoverReview(
    String id,
    int revision,
    ReviewDecision decision,
    ReviewReason reason,
  ) async => ReviewRecovery(ReviewRecoveryStatus.applied, saved.single);
  @override
  Future<RegistrationView?> recoverRegistration(
    String id,
    PatientInput input,
    String evidence,
  ) async => null;
}

void main() {
  for (final width in [390.0, 699.0, 700.0, 849.0, 850.0, 1100.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'open profile revocation width=$width scale=$scale clears protected content',
        (tester) async {
          view(tester, width, scale);
          final repo = ActiveAdministrativeFake();
          await tester.pumpWidget(profileHost(repo));
          await tester.pumpAndSettle();
          await tester.scrollUntilVisible(
            find.textContaining('اسم إداري صناعي'),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(find.textContaining('اسم إداري صناعي'), findsOneWidget);
          await tapText(tester, 'سحب صلاحية القراءة الإدارية الآن');
          expect(find.textContaining('اسم إداري صناعي'), findsNothing);
          expect(
            find.textContaining('الوصول الإداري غير مسموح'),
            findsOneWidget,
          );
          expect(find.text('رقم المرجع المحلي: SN-123'), findsNothing);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          repo.trainingSession.dispose();
        },
      );
    }
  }
  testWidgets('late response cannot restore an open revoked profile', (
    tester,
  ) async {
    view(tester, 1100, 1);
    final repo = ActiveAdministrativeFake()
      ..pendingRead = Completer<AdministrativeReadResult>();
    await tester.pumpWidget(profileHost(repo));
    await tester.pump();
    await tester.tap(find.text('سحب صلاحية القراءة الإدارية الآن'));
    await tester.pump();
    repo.pendingRead!.complete(repo.result);
    await tester.pumpAndSettle();
    expect(find.textContaining('اسم إداري صناعي'), findsNothing);
    expect(find.textContaining('الوصول الإداري غير مسموح'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    repo.trainingSession.dispose();
  });
  testWidgets('context loss and restoration require a fresh protected read', (
    tester,
  ) async {
    view(tester, 700, 1);
    final repo = ActiveAdministrativeFake();
    await tester.pumpWidget(profileHost(repo));
    await tester.pumpAndSettle();
    await tapText(tester, 'محاكاة تغيير/فقد سياق الفرع');
    expect(find.textContaining('اسم إداري صناعي'), findsNothing);
    expect(find.textContaining('سياق التدريب غير متاح'), findsOneWidget);
    await tapText(tester, 'استعادة سياق فرع التدريب الأصلي');
    expect(find.textContaining('اسم إداري صناعي'), findsNothing);
    await tapText(tester, 'إعادة المحاولة');
    expect(find.textContaining('اسم إداري صناعي'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    repo.trainingSession.dispose();
  });
  testWidgets(
    'search context change removes candidates and selected identity immediately',
    (tester) async {
      view(tester, 1100, 1);
      final repo = ActiveAdministrativeFake();
      final full = SearchOnlyPatients();
      await tester.pumpWidget(
        SnowyApp(repository: full, trainingRepository: repo),
      );
      await tester.pumpAndSettle();
      await tapText(tester, candidate.name);
      expect(find.textContaining('تطابق محتمل مختار:'), findsOneWidget);
      await tapText(tester, 'محاكاة تغيير/فقد سياق الفرع');
      expect(find.text(candidate.name), findsNothing);
      expect(find.textContaining('تطابق محتمل مختار:'), findsNothing);
      expect(full.fullReads, 0);
      await tester.pumpWidget(const SizedBox());
      repo.trainingSession.dispose();
    },
  );
  testWidgets('invalid session denies a direct profile route', (tester) async {
    view(tester, 390, 1);
    final repo = ActiveAdministrativeFake();
    repo.trainingSession.invalidateAuthorization();
    await tester.pumpWidget(profileHost(repo));
    await tester.pumpAndSettle();
    expect(find.textContaining('اسم إداري صناعي'), findsNothing);
    expect(find.textContaining('الوصول الإداري غير مسموح'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    repo.trainingSession.dispose();
  });
  testWidgets(
    'unknown review outcome blocks exit and blind retries until reconciliation',
    (tester) async {
      view(tester, 1100, 1);
      final repo = UnknownReviewFake();
      repo.saved.add(repo.value());
      await tester.pumpWidget(host(repo));
      await tester.pumpAndSettle();
      await tapText(tester, 'مراجعة: شخص صناعي مستقل');
      expect(find.textContaining('النتيجة غير مؤكدة'), findsOneWidget);
      expect(repo.decisions, 1);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.textContaining('النتيجة غير مؤكدة'), findsOneWidget);
      await tapText(tester, 'استعلام عن نفس العملية');
      expect(
        find.textContaining('تم العثور على قرار المراجعة المحفوظ'),
        findsOneWidget,
      );
      expect(repo.saved.single.reviewState, 'reviewed');
      expect(repo.decisions, 1);
    },
  );
}
