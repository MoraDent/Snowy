import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/data/local_database.dart';
import '../test/m12_sql_ui_test.dart'
    show SqliteUiRepository, sqlHost, mountSql, tapSql;
import '../test/m12_ui_test.dart' show tapText;

void main() {
  LiveTestWidgetsFlutterBinding();
  testWidgets('render M1.2 evidence from actual SQLite UI', (tester) async {
    sqfliteFfiInit();
    for (final entry in {
      'EvidenceArabic': 'C:/Windows/Fonts/arial.ttf',
      'MaterialIcons':
          '.tooling/flutter-sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    }.entries) {
      final loader = FontLoader(entry.key);
      final bytes = await File(entry.value).readAsBytes();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
    }
    final directory = await Directory.systemTemp.createTemp(
      'snowy_m12_visual_',
    );
    final store = LocalDatabase(
      path: '${directory.path}/training.sqlite',
      factory: databaseFactoryFfi,
      syntheticTraining: true,
    );
    final reception = SqliteUiRepository(store),
        reviewer = SqliteUiRepository(store, actorId: 'reviewer');
    await reception.selectBranch((await reception.branches()).single);
    await Directory('docs/m1-2/previews').create(recursive: true);
    tester.view.devicePixelRatio = 1;
    Future<void> capture(String name, GlobalKey boundary) async {
      final picture =
          await (boundary.currentContext!.findRenderObject()
                  as RenderRepaintBoundary)
              .toImage();
      final data = await picture.toByteData(format: ui.ImageByteFormat.png);
      await File(
        'docs/m1-2/previews/$name.png',
      ).writeAsBytes(data!.buffer.asUint8List());
      picture.dispose();
    }

    try {
      tester.view.physicalSize = const Size(390, 1000);
      await tester.binding.setSurfaceSize(const Size(390, 1000));
      var boundary = GlobalKey();
      await mountSql(
        tester,
        reception,
        widget: RepaintBoundary(
          key: boundary,
          child: sqlHost(reception, fontFamily: 'EvidenceArabic'),
        ),
      );
      await tapText(tester, 'أدلة مستقلة صناعية — سجل جديد');
      await tester.scrollUntilVisible(
        find.text('اسم المريض *'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await capture('registration-form-390', boundary);
      await tapSql(tester, reception, 'حفظ');
      expect(
        find.textContaining('محفوظ محليًا — غير مسجل مركزيًا'),
        findsOneWidget,
      );
      await capture('registration-saved-390', boundary);
      await tester.pumpWidget(const SizedBox());
      boundary = GlobalKey();
      await mountSql(
        tester,
        reception,
        widget: RepaintBoundary(
          key: boundary,
          child: sqlHost(reception, fontFamily: 'EvidenceArabic'),
        ),
      );
      await tapText(tester, 'شخص صناعي مختلف بهاتف مشترك — يحتاج مراجعة');
      await tapSql(tester, reception, 'حفظ');
      await capture('registration-held-390', boundary);
      await tester.pumpWidget(const SizedBox());
      tester.view.physicalSize = const Size(1100, 1000);
      await tester.binding.setSurfaceSize(const Size(1100, 1000));
      boundary = GlobalKey();
      await mountSql(
        tester,
        reviewer,
        widget: RepaintBoundary(
          key: boundary,
          child: sqlHost(reviewer, fontFamily: 'EvidenceArabic'),
        ),
      );
      await capture('review-pending-1100', boundary);
      await tapSql(tester, reviewer, 'مراجعة: شخص صناعي مستقل');
      await capture('review-reviewed-1100', boundary);
      expect((await reviewer.reviewQueue()).single.reviewState, 'reviewed');
      expect((await (await store.database).query('patients')).length, 5);
    } finally {
      await tester.pumpWidget(const SizedBox());
      await store.close();
      await directory.delete(recursive: true);
      await tester.binding.setSurfaceSize(null);
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    }
  });
}
