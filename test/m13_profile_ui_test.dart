import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snowy_clinic/app.dart';
import 'package:snowy_clinic/core/theme.dart';
import 'package:snowy_clinic/features/administrative_profile/domain/administrative_profile_repository.dart';
import 'package:snowy_clinic/features/administrative_profile/administrative_profile_screen.dart';
import 'registration_support.dart';
import 'm1_search_test.dart' show SearchOnlyPatients, candidate;

class AdministrativeFake extends RegistrationFake
    implements AdministrativeProfileRepository {
  AdministrativeFake({this.allowed = true});
  final bool allowed;
  AdministrativeReadResult result = const AdministrativeReadResult.ready(
    AdministrativeProfile(
      name: 'اسم إداري صناعي طويل لاختبار النص العربي',
      reference: 'SN-123',
      birthYear: 1991,
      phoneLastFour: '0001',
    ),
  );
  Completer<AdministrativeReadResult>? pendingRead;
  bool fail = false;
  int reads = 0;
  @override
  bool get canReadAdministrativeProfile => allowed;
  @override
  Future<AdministrativeReadResult> readAdministrativeProfile(
    String reference,
  ) async {
    reads++;
    if (!allowed) return const AdministrativeReadResult.permissionDenied();
    if (fail) throw StateError('synthetic failure');
    return pendingRead == null ? result : pendingRead!.future;
  }
}

Widget profileHost(AdministrativeFake repo, {String reference = 'SN-123'}) =>
    MaterialApp(
      theme: buildSnowyTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: AdministrativeProfileScreen(repository: repo, reference: reference),
    );
void view(WidgetTester tester, double width, double scale) {
  tester.view.physicalSize = Size(width, 1000);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

void main() {
  for (final width in [390.0, 699.0, 700.0, 849.0, 850.0, 1100.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'minimal administrative profile RTL width=$width scale=$scale',
        (tester) async {
          view(tester, width, scale);
          final handle = tester.ensureSemantics();
          try {
            await tester.pumpWidget(profileHost(AdministrativeFake()));
            await tester.pumpAndSettle();
            expect(
              Directionality.of(tester.element(find.byType(AppBar))),
              TextDirection.rtl,
            );
            await tester.scrollUntilVisible(
              find.text('اسم إداري صناعي طويل لاختبار النص العربي'),
              200,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            expect(find.text('رقم المرجع المحلي: SN-123'), findsOneWidget);
            expect(find.text('آخر ٤ أرقام تليفون: 0001'), findsOneWidget);
            final tree = tester
                .getSemantics(find.byType(Scaffold).first)
                .toStringDeep(minLevel: DiagnosticLevel.info);
            for (final secret in [
              '01077770001',
              '1991-04-18',
              'PRIVATE MEDICAL HISTORY',
              'FINANCIAL BALANCE',
              'SYNTHETIC PRIVATE ADDRESS',
            ]) {
              expect(tree, isNot(contains(secret)));
            }
            expect(find.text('تعديل بيانات المريض'), findsNothing);
            expect(tester.takeException(), isNull);
          } finally {
            handle.dispose();
          }
        },
      );
    }
  }
  testWidgets(
    'selecting a candidate never reads a profile until a separate explicit action',
    (tester) async {
      view(tester, 1100, 1);
      final repo = AdministrativeFake();
      final full = SearchOnlyPatients();
      await tester.pumpWidget(
        SnowyApp(repository: full, trainingRepository: repo),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(candidate.name));
      await tester.pumpAndSettle();
      expect(repo.reads, 0);
      expect(full.fullReads, 0);
      final button = find.text('طلب عرض الملف الإداري — صلاحية مستقلة');
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(repo.reads, 1);
      expect(find.text('الملف الإداري المحدود'), findsOneWidget);
      expect(full.fullReads, 0);
      await tester.ensureVisible(find.text('رجوع للبحث'));
      await tester.tap(find.text('رجوع للبحث'));
      await tester.pumpAndSettle();
      expect(find.textContaining('تطابق محتمل مختار:'), findsOneWidget);
    },
  );
  testWidgets(
    'direct route and crafted reference cannot bypass denied permission or leak names',
    (tester) async {
      view(tester, 390, 1);
      final repo = AdministrativeFake(allowed: false);
      await tester.pumpWidget(profileHost(repo, reference: 'SN-known-secret'));
      await tester.pumpAndSettle();
      expect(repo.reads, 1);
      expect(find.textContaining('الوصول الإداري غير مسموح'), findsOneWidget);
      expect(find.textContaining('اسم إداري صناعي'), findsNothing);
      expect(find.textContaining('SN-known-secret'), findsNothing);
    },
  );
  for (final result in [
    const AdministrativeReadResult.notFound(),
    const AdministrativeReadResult.identityUnresolved(),
    const AdministrativeReadResult.contextUnavailable(),
  ]) {
    testWidgets(
      'direct route displays ${result.status} without retained protected fields',
      (tester) async {
        view(tester, 390, 2);
        final repo = AdministrativeFake()..result = result;
        await tester.pumpWidget(profileHost(repo));
        await tester.pumpAndSettle();
        expect(find.textContaining('اسم إداري صناعي'), findsNothing);
        expect(find.text('رقم المرجع المحلي: SN-123'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'loading clears profile content; failure retries and changed repository cannot retain a grant',
    (tester) async {
      view(tester, 700, 1);
      final repo = AdministrativeFake()
        ..pendingRead = Completer<AdministrativeReadResult>();
      await tester.pumpWidget(profileHost(repo));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.textContaining('اسم إداري صناعي'), findsNothing);
      repo.pendingRead!.completeError(StateError('synthetic failure'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('تعذّر إكمال القراءة الإدارية'),
        findsOneWidget,
      );
      repo.pendingRead = null;
      await tester.tap(find.text('إعادة المحاولة'));
      await tester.pumpAndSettle();
      expect(find.textContaining('اسم إداري صناعي'), findsOneWidget);
      await tester.pumpWidget(profileHost(AdministrativeFake(allowed: false)));
      await tester.pumpAndSettle();
      expect(find.textContaining('الوصول الإداري غير مسموح'), findsOneWidget);
      expect(find.textContaining('اسم إداري صناعي'), findsNothing);
    },
  );
}
