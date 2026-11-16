import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/core/theme.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/registration/data/sqlite_registration_repository.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import 'package:snowy_clinic/features/registration/registration_screen.dart';
import 'm12_ui_test.dart' show tapText;

class SqliteUiRepository extends SqliteRegistrationRepository {
  SqliteUiRepository(super.store, {super.actorId});
  Completer<void> nextRead = Completer<void>();
  void signal() {
    if (!nextRead.isCompleted) nextRead.complete();
  }

  @override
  Future<List<RegistrationView>> operations() async {
    try {
      return await super.operations();
    } finally {
      signal();
    }
  }

  @override
  Future<List<RegistrationView>> reviewQueue() async {
    try {
      return await super.reviewQueue();
    } finally {
      signal();
    }
  }
}

Widget sqlHost(SqliteUiRepository repo, {String? fontFamily}) {
  final theme = buildSnowyTheme();
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: fontFamily == null
        ? theme
        : theme.copyWith(
            textTheme: theme.textTheme.apply(fontFamily: fontFamily),
          ),
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (context, child) =>
        Directionality(textDirection: TextDirection.rtl, child: child!),
    home: RegistrationScreen(repository: repo),
  );
}

Future<void> mountSql(
  WidgetTester tester,
  SqliteUiRepository repo, {
  Widget? widget,
}) async {
  repo.nextRead = Completer<void>();
  await tester.pumpWidget(widget ?? sqlHost(repo));
  await tester.runAsync(
    () => repo.nextRead.future.timeout(const Duration(seconds: 15)),
  );
  await tester.pumpAndSettle();
}

Future<void> tapSql(
  WidgetTester tester,
  SqliteUiRepository repo,
  String text,
) async {
  tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .jumpTo(0);
  await tester.pumpAndSettle();
  final target = find.text(text);
  await tester.scrollUntilVisible(
    target,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  repo.nextRead = Completer<void>();
  await tester.runAsync(() async {
    await tester.tap(target);
    await repo.nextRead.future.timeout(const Duration(seconds: 15));
  });
  await tester.pumpAndSettle();
}

void main() {
  LiveTestWidgetsFlutterBinding();
  testWidgets(
    'real form to SQLite duplicate review to resumed registration end-to-end',
    (tester) async {
      sqfliteFfiInit();
      tester.view.physicalSize = const Size(1100, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      late Directory dir;
      late LocalDatabase store;
      late SqliteUiRepository reception, reviewer;
      await tester.runAsync(() async {
        dir = await Directory.systemTemp.createTemp('snowy_m12_sql_ui_');
        store = LocalDatabase(
          path: '${dir.path}/training.sqlite',
          factory: databaseFactoryFfi,
          syntheticTraining: true,
        );
        reception = SqliteUiRepository(store);
        reviewer = SqliteUiRepository(store, actorId: 'reviewer');
        await reception.selectBranch((await reception.branches()).single);
      });
      try {
        await mountSql(tester, reception);
        await tapText(tester, 'شخص صناعي مختلف بهاتف مشترك — يحتاج مراجعة');
        await tapSql(tester, reception, 'حفظ');
        expect(find.textContaining('إنشاء المريض متوقف'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
        await mountSql(tester, reviewer);
        await tapSql(tester, reviewer, 'مراجعة: شخص صناعي مستقل');
        final reviewed = await tester.runAsync(reviewer.reviewQueue);
        expect(reviewed!.single.reviewState, 'reviewed');
        await tester.pumpWidget(const SizedBox());
        await mountSql(tester, reception);
        await tapSql(
          tester,
          reception,
          'استئناف العملية المحفوظة — بدون طلب جديد',
        );
        expect(
          find.textContaining('محفوظ محليًا — غير مسجل مركزيًا: SN-1005'),
          findsOneWidget,
        );
        final records = await tester.runAsync(
          () async => (await store.database).query('patients'),
        );
        expect(records, hasLength(5));
        final logs = await tester.runAsync(
          () async => reception.audit((await reception.operations()).single.id),
        );
        expect(
          logs!.map((e) => e.action),
          containsAll([
            'registration_held',
            'review_reviewed',
            'registration_committed',
          ]),
        );
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(() async {
          await store.close();
          await dir.delete(recursive: true);
        });
      }
    },
  );
}
