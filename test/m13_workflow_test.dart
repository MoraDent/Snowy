import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/core/theme.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import 'package:snowy_clinic/features/administrative_profile/domain/administrative_profile_repository.dart';
import 'package:snowy_clinic/features/administrative_profile/administrative_profile_screen.dart';
import 'package:snowy_clinic/features/training/training_workspace.dart';
import 'm12_sql_ui_test.dart' show SqliteUiRepository, mountSql, tapSql;
import 'm12_ui_test.dart' show tapText;

class ProfileUiRepository extends SqliteUiRepository {
  ProfileUiRepository(super.store, {super.actorId});
  int administrativeReads = 0;
  Completer<void> contextReady = Completer<void>();
  @override
  Future<TrainingBranch?> selectedBranch() async {
    try {
      return await super.selectedBranch();
    } finally {
      if (!contextReady.isCompleted) contextReady.complete();
    }
  }

  @override
  Future<List<IdentityCandidate>> searchLocal(String query) async {
    try {
      return await super.searchLocal(query);
    } finally {
      signal();
    }
  }

  @override
  Future<AdministrativeReadResult> readAdministrativeProfile(
    String reference,
  ) async {
    administrativeReads++;
    try {
      return await super.readAdministrativeProfile(reference);
    } finally {
      signal();
    }
  }
}

Widget profileEnvironment(Widget home, {String? fontFamily}) {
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
    home: home,
  );
}

Widget profileSearchHost(ProfileUiRepository repo, {String? fontFamily}) =>
    profileEnvironment(
      TrainingWorkspace(repository: repo, legacyWorkspace: const SizedBox()),
      fontFamily: fontFamily,
    );
Widget profileRouteHost(
  ProfileUiRepository repo,
  String reference, {
  String? fontFamily,
}) => profileEnvironment(
  AdministrativeProfileScreen(repository: repo, reference: reference),
  fontFamily: fontFamily,
);
Future<void> mountSearchSql(
  WidgetTester tester,
  ProfileUiRepository repo, {
  Widget? widget,
}) async {
  repo.contextReady = Completer<void>();
  repo.nextRead = Completer<void>();
  await tester.pumpWidget(widget ?? profileSearchHost(repo));
  await tester.runAsync(
    () => repo.contextReady.future.timeout(const Duration(seconds: 15)),
  );
  // Bootstrap completion creates the search Cubit on the next frame.
  await tester.pumpAndSettle();
  await tester.runAsync(
    () => repo.nextRead.future.timeout(const Duration(seconds: 15)),
  );
  await tester.pumpAndSettle();
}

Future<void> searchSql(
  WidgetTester tester,
  ProfileUiRepository repo,
  String query,
) async {
  repo.nextRead = Completer<void>();
  await tester.runAsync(() async {
    await tester.enterText(find.byType(TextFormField).first, query);
    await repo.nextRead.future.timeout(const Duration(seconds: 15));
  });
  await tester.pumpAndSettle();
}

void main() {
  LiveTestWidgetsFlutterBinding();
  testWidgets(
    'real training context registration review selection and authorized administrative profile',
    (tester) async {
      sqfliteFfiInit();
      await tester.binding.setSurfaceSize(const Size(1100, 1000));
      late Directory dir;
      late LocalDatabase store;
      late ProfileUiRepository creator, reviewer, reader;
      await tester.runAsync(() async {
        dir = await Directory.systemTemp.createTemp('snowy_m13_journey_');
        store = LocalDatabase(
          path: '${dir.path}/training.sqlite',
          factory: databaseFactoryFfi,
          syntheticTraining: true,
        );
        creator = ProfileUiRepository(store);
        reviewer = ProfileUiRepository(store, actorId: 'reviewer');
        reader = ProfileUiRepository(store, actorId: 'admin-reader');
        await creator.selectBranch((await creator.branches()).single);
      });
      try {
        await mountSql(tester, creator);
        await tapText(tester, 'شخص صناعي مختلف بهاتف مشترك — يحتاج مراجعة');
        await tapSql(tester, creator, 'حفظ');
        expect(find.textContaining('إنشاء المريض متوقف'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
        await mountSql(tester, reviewer);
        await tapSql(tester, reviewer, 'مراجعة: شخص صناعي مستقل');
        await tester.pumpWidget(const SizedBox());
        await mountSql(tester, creator);
        await tapSql(
          tester,
          creator,
          'استئناف العملية المحفوظة — بدون طلب جديد',
        );
        expect(
          find.textContaining('محفوظ محليًا — غير مسجل مركزيًا: SN-1005'),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox());
        await mountSearchSql(tester, reader);
        await searchSql(tester, reader, 'SN-1001');
        await tapText(tester, 'مريم أحمد');
        expect(reader.administrativeReads, 0);
        await tapSql(tester, reader, 'طلب عرض الملف الإداري — صلاحية مستقلة');
        expect(find.textContaining('الهوية غير مؤكدة'), findsOneWidget);
        await tapText(tester, 'رجوع للبحث');
        await searchSql(tester, reader, 'SN-1005');
        await tapText(tester, 'سلمى تدريب');
        expect(reader.administrativeReads, 1);
        await tapSql(tester, reader, 'طلب عرض الملف الإداري — صلاحية مستقلة');
        expect(find.text('رقم المرجع المحلي: SN-1005'), findsOneWidget);
        expect(find.text('آخر ٤ أرقام تليفون: 0001'), findsOneWidget);
        expect(find.textContaining('01000000001'), findsNothing);
        await tester.pumpWidget(const SizedBox());
        await mountSql(
          tester,
          reviewer,
          widget: profileRouteHost(reviewer, 'SN-1005'),
        );
        expect(find.textContaining('الوصول الإداري غير مسموح'), findsOneWidget);
        expect(find.text('سلمى تدريب'), findsNothing);
        final db = await tester.runAsync(() => store.database);
        expect(
          (await tester.runAsync(() => db!.query('patients'))),
          hasLength(5),
        );
        expect(
          (await tester.runAsync(
            () => db!.query(
              'registration_audit',
              where: 'action = ?',
              whereArgs: ['administrative_profile_read'],
            ),
          )),
          hasLength(1),
        );
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(() async {
          await store.close();
          await dir.delete(recursive: true);
        });
        await tester.binding.setSurfaceSize(null);
      }
    },
  );
}
