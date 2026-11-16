import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snowy_clinic/app.dart';
import 'package:snowy_clinic/core/common_widgets.dart';
import 'support.dart';

Future<void> openPatients(WidgetTester tester) async {
  await tester.tap(find.text('المرضى').first);
  await tester.pumpAndSettle();
}

Future<void> tapVisible(WidgetTester tester, String text) async {
  final target = find.text(text).last;
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'form validates, preserves failed input, retries and prevents repeated save',
    (tester) async {
      tester.view.physicalSize = const Size(1100, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = FakePatients()..failSave = true;
      await tester.pumpWidget(
        SnowyApp(allowLegacyHarness: true, repository: repo),
      );
      await tester.pumpAndSettle();
      await openPatients(tester);
      await tapVisible(tester, 'إضافة مريض');
      expect(find.byType(Dialog), findsOneWidget);
      await tapVisible(tester, 'حفظ');
      expect(find.text('اكتب اسمًا من حرفين إلى ١٢٠ حرفًا'), findsOneWidget);
      expect(repo.writes, 0);
      await tester.enterText(find.byType(TextFormField).at(1), 'مريض جديد');
      await tapVisible(tester, 'حفظ');
      expect(
        find.text('تعذّر الحفظ. بياناتك موجودة؛ جرّب الحفظ تاني.'),
        findsOneWidget,
      );
      expect(find.text('مريض جديد'), findsOneWidget);
      repo.failSave = false;
      repo.pending = Completer<void>();
      await tester.ensureVisible(find.text('إعادة محاولة الحفظ'));
      await tester.tap(find.text('إعادة محاولة الحفظ'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      final save = tester.widget<SnowyButton>(
        find.byWidgetPredicate((w) => w is SnowyButton && w.text == 'حفظ'),
      );
      expect(save.isLoading, true);
      expect(repo.writes, 2);
      repo.pending!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      expect(find.text('مريض جديد'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'search survives profile navigation and edit refreshes profile and list',
    (tester) async {
      tester.view.physicalSize = const Size(1100, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = FakePatients();
      await tester.pumpWidget(
        SnowyApp(allowLegacyHarness: true, repository: repo),
      );
      await tester.pumpAndSettle();
      await openPatients(tester);
      await tester.enterText(find.byType(TextFormField).first, 'مريم');
      await tester.pumpAndSettle();
      await tapVisible(tester, 'مريم أحمد');
      await tapVisible(tester, 'تعديل بيانات المريض');
      expect(find.text('مريم أحمد'), findsNWidgets(2));
      await tester.enterText(find.byType(TextFormField).first, 'مريم معدلة');
      await tapVisible(tester, 'حفظ');
      expect(find.text('مريم معدلة'), findsOneWidget);
      await tapVisible(tester, 'رجوع للمرضى');
      expect(find.text('مريم'), findsOneWidget);
      expect(find.text('مريم معدلة'), findsOneWidget);
      expect(find.text('عمر محمود'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'small screen editor page confirms unsaved changes; home back destination',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        SnowyApp(allowLegacyHarness: true, repository: FakePatients()),
      );
      await tester.pumpAndSettle();
      await tapVisible(tester, 'مريم أحمد');
      expect(find.text('رجوع للرئيسية'), findsOneWidget);
      await tapVisible(tester, 'رجوع للرئيسية');
      await openPatients(tester);
      await tapVisible(tester, 'إضافة مريض');
      expect(find.byType(Dialog), findsNothing);
      await tester.enterText(find.byType(TextFormField).first, 'تغييرات');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('تغييرات غير محفوظة'), findsOneWidget);
      await tapVisible(tester, 'كمّل التعديل');
      expect(find.text('تغييرات'), findsOneWidget);
      await tapVisible(tester, 'إلغاء');
      await tapVisible(tester, 'تجاهل التغييرات');
      expect(find.byType(PatientForm), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
