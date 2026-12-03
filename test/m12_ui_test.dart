import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snowy_clinic/app.dart';
import 'package:snowy_clinic/core/common_widgets.dart';
import 'package:snowy_clinic/core/theme.dart';
import 'package:snowy_clinic/features/registration/registration_screen.dart';
import 'registration_support.dart';
import 'm1_search_test.dart' show SearchOnlyPatients;

Widget host(RegistrationFake repo, {bool manualSynthetic = false}) =>
    MaterialApp(
      theme: buildSnowyTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: RegistrationScreen(
        repository: repo,
        manualSynthetic: manualSynthetic,
      ),
    );
Future<void> tapText(WidgetTester tester, String text) async {
  final finder = find.text(text);
  tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .jumpTo(0);
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void viewport(WidgetTester tester, double width, double scale) {
  tester.view.physicalSize = Size(width, 1000);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

void main() {
  testWidgets('a historical evidence hold does not take over manual intake', (
    tester,
  ) async {
    viewport(tester, 1100, 1);
    final repo = RegistrationFake();
    final historical = repo.value(
      id: 'legacy-hold',
      reason: 'evidence_unavailable',
    );
    repo.saved.add(historical);
    await tester.pumpWidget(host(repo, manualSynthetic: true));
    await tester.pumpAndSettle();

    expect(find.byType(PatientForm), findsOneWidget);
    expect(find.textContaining('legacy-hold'), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField).first,
      'New Training Sample',
    );
    await tapText(tester, 'حفظ');
    expect(repo.prepares, 0);
    await tapText(tester, 'أؤكد أن بيانات المريض صناعية ومخصصة للتدريب');
    await tapText(tester, 'حفظ');
    expect(repo.saved.first, same(historical));
    expect(repo.saved.last.resultReference, 'SN-1005');
    expect(repo.prepares, 1);
    expect(repo.completions, 1);
  });

  testWidgets('a recovered held request permits a separate new registration', (
    tester,
  ) async {
    viewport(tester, 1100, 1);
    final repo = RegistrationFake();
    repo.saved.add(repo.value(id: 'held-original'));
    await tester.pumpWidget(host(repo));
    await tester.pumpAndSettle();
    expect(find.byType(PatientForm), findsNothing);
    expect(find.text('بدء تسجيل مريض آخر'), findsOneWidget);
    await tapText(tester, 'بدء تسجيل مريض آخر');
    await tapText(tester, 'أدلة مستقلة صناعية — سجل جديد');
    await tapText(tester, 'حفظ');
    expect(repo.saved.first.status, 'held');
    expect(repo.saved.last.status, 'committed');
    expect(repo.saved.last.id, isNot(repo.saved.first.id));
  });
  for (final width in [390.0, 699.0, 700.0, 849.0, 850.0, 1100.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'registration form RTL width=$width scale=$scale validates and saves one synthetic operation',
        (tester) async {
          viewport(tester, width, scale);
          final repo = RegistrationFake();
          await tester.pumpWidget(host(repo));
          await tester.pumpAndSettle();
          expect(
            Directionality.of(tester.element(find.byType(AppBar))),
            TextDirection.rtl,
          );
          await tapText(tester, 'حفظ');
          expect(repo.prepares, 0);
          expect(
            find.text('اكتب اسمًا من حرفين إلى ١٢٠ حرفًا'),
            findsOneWidget,
          );
          await tapText(tester, 'أدلة مستقلة صناعية — سجل جديد');
          expect(find.text('تعديل بيانات المريض'), findsNothing);
          expect(find.text('ملف مؤرشف'), findsNothing);
          await tapText(tester, 'حفظ');
          expect(repo.prepares, 1);
          expect(repo.completions, 1);
          expect(
            find.textContaining('محفوظ محليًا — غير مسجل مركزيًا'),
            findsOneWidget,
          );
          expect(find.byType(PatientForm), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
  testWidgets(
    'held request displays only candidate allowlist and never clinical/profile actions',
    (tester) async {
      viewport(tester, 390, 1);
      final repo = RegistrationFake();
      await tester.pumpWidget(host(repo));
      await tester.pumpAndSettle();
      await tapText(tester, 'شخص صناعي مختلف بهاتف مشترك — يحتاج مراجعة');
      await tapText(tester, 'حفظ');
      expect(repo.completions, 0);
      expect(find.textContaining('إنشاء المريض متوقف'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('مرشح صناعي'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('مرشح صناعي'), findsOneWidget);
      expect(find.textContaining('01000000001'), findsNothing);
      expect(find.text('تعديل بيانات المريض'), findsNothing);
      expect(find.text('مراجعة: شخص صناعي مستقل'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('reviewer gets minimal queue and cannot submit a registration', (
    tester,
  ) async {
    viewport(tester, 1100, 1);
    final repo = RegistrationFake(actorId: 'reviewer');
    repo.saved.add(repo.value());
    await tester.pumpWidget(host(repo));
    await tester.pumpAndSettle();
    expect(find.byType(PatientForm), findsNothing);
    expect(find.textContaining('01000000001'), findsNothing);
    await tapText(tester, 'مراجعة: شخص صناعي مستقل');
    expect(repo.decisions, 1);
    expect(repo.completions, 0);
    expect(repo.prepares, 0);
    expect(repo.saved.single.reviewState, 'reviewed');
    await tapText(tester, 'سجل تدقيق العملية');
    expect(find.text('سجل تدقيق التدريب'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'unknown result keeps form input and blocks new save until reconciliation',
    (tester) async {
      viewport(tester, 700, 1);
      final repo = RegistrationFake()..loseAck = true;
      await tester.pumpWidget(host(repo));
      await tester.pumpAndSettle();
      await tapText(tester, 'أدلة مستقلة صناعية — سجل جديد');
      expect(find.text('تعديل بيانات المريض'), findsNothing);
      expect(find.text('ملف مؤرشف'), findsNothing);
      await tapText(tester, 'حفظ');
      expect(find.textContaining('النتيجة غير مؤكدة'), findsOneWidget);
      expect(find.text('هنا مصطفى تدريب'), findsOneWidget);
      expect(
        tester.widget<PatientForm>(find.byType(PatientForm)).blocked,
        isTrue,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(PatientForm), findsOneWidget);
      await tapText(tester, 'استعلام عن نفس العملية');
      expect(
        find.textContaining('محفوظ محليًا — غير مسجل مركزيًا'),
        findsOneWidget,
      );
      expect(repo.prepares, 1);
      expect(repo.completions, 1);
    },
  );
  testWidgets(
    'default restricted workspace denies full training management and does not read full objects',
    (tester) async {
      viewport(tester, 1100, 1);
      final patients = SearchOnlyPatients();
      await tester.pumpWidget(
        SnowyApp(repository: patients, trainingRepository: RegistrationFake()),
      );
      await tester.pumpAndSettle();
      final finder = find.text('إدارة بيانات التدريب الكاملة — المسار السابق');
      await tester.scrollUntilVisible(
        finder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      final button = tester.widget<OutlinedButton>(
        find.ancestor(of: finder, matching: find.byType(OutlinedButton)),
      );
      expect(button.onPressed, isNull);
      expect(patients.fullReads, 0);
      expect(find.text('فتح الإدارة التدريبية'), findsNothing);
    },
  );
  testWidgets(
    'unknown actor cannot obtain form or review controls through direct navigation',
    (tester) async {
      viewport(tester, 390, 2);
      await tester.pumpWidget(host(RegistrationFake(actorId: 'untrusted')));
      await tester.pumpAndSettle();
      expect(find.byType(PatientForm), findsNothing);
      expect(find.text('مراجعة: شخص صناعي مستقل'), findsNothing);
      expect(find.text('denied'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
