import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import 'package:snowy_clinic/features/registration/registration_screen.dart';
import 'package:snowy_clinic/features/scheduling/agenda_strings.dart';

class _TrainingRegistration implements RegistrationRepository {
  @override
  bool get canRegister => true;

  @override
  bool get canReview => false;

  @override
  Future<List<RegistrationView>> operations() async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
    'English training registration presents the original validated form',
    (tester) async {
      tester.view.physicalSize = const Size(390, 820);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = _TrainingRegistration();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: RegistrationScreen(
            repository: repo,
            dailyTraining: true,
            inWorkspace: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Training registration'), findsOneWidget);
      expect(find.text('Patient name *'), findsOneWidget);
      expect(find.text('اسم المريض *'), findsNothing);
      expect(
        find.text('Independent synthetic evidence — new record'),
        findsOneWidget,
      );

      await tester.scrollUntilVisible(
        find.text('Save'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Save'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
        find.text('Enter a name from 2 to 120 characters'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'approved synthetic branch and doctor names have localized captions',
    () {
      const english = AgendaStrings(true);
      const arabic = AgendaStrings(false);
      expect(english.branchName('فرع التدريب المحلي'), 'Local Training Branch');
      expect(english.branchName('فرع ب — تدريب صناعي'), 'Training Branch B');
      expect(english.doctorName('د. سلمى — تدريب'), 'Dr. Salma');
      expect(arabic.branchName('فرع ب — تدريب صناعي'), 'فرع ب — تدريب صناعي');
    },
  );
}
