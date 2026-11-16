import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import '../test/m13_workflow_test.dart'
    show ProfileUiRepository, profileRouteHost;
import '../test/m12_sql_ui_test.dart' show mountSql;
import '../test/m12_ui_test.dart' show tapText;

void main() {
  LiveTestWidgetsFlutterBinding();
  testWidgets('M1.4 live SQLite profile revocation and context-loss evidence', (
    tester,
  ) async {
    sqfliteFfiInit();
    for (final entry in {
      'M14Arabic': 'C:/Windows/Fonts/arial.ttf',
      'MaterialIcons':
          '.tooling/flutter-sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    }.entries) {
      final loader = FontLoader(entry.key);
      loader.addFont(
        Future.value(
          ByteData.sublistView(await File(entry.value).readAsBytes()),
        ),
      );
      await loader.load();
    }
    final dir = await Directory.systemTemp.createTemp('snowy_m14_visual_');
    final store = LocalDatabase(
      path: '${dir.path}/synthetic.sqlite',
      factory: databaseFactoryFfi,
      syntheticTraining: true,
    );
    final creator = ProfileUiRepository(store),
        reader = ProfileUiRepository(store, actorId: 'admin-reader');
    await creator.selectBranch((await creator.branches()).single);
    final fixture = TrainingEvidenceFixture.cases.first;
    await creator.prepare('evidence', fixture.input, fixture.id);
    await creator.complete('evidence');
    await Directory('docs/m1-4/previews').create(recursive: true);
    await tester.binding.setSurfaceSize(const Size(390, 1000));
    tester.view.devicePixelRatio = 1;
    final boundary = GlobalKey();
    Future<void> capture(String name) async {
      final picture =
          await (boundary.currentContext!.findRenderObject()
                  as RenderRepaintBoundary)
              .toImage();
      final bytes = await picture.toByteData(format: ui.ImageByteFormat.png);
      await File(
        'docs/m1-4/previews/$name.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
      picture.dispose();
    }

    try {
      await mountSql(
        tester,
        reader,
        widget: RepaintBoundary(
          key: boundary,
          child: profileRouteHost(reader, 'SN-1005', fontFamily: 'M14Arabic'),
        ),
      );
      await capture('profile-before-revocation-390');
      await tapText(tester, 'سحب صلاحية القراءة الإدارية الآن');
      expect(find.text('هنا مصطفى تدريب'), findsNothing);
      expect(find.textContaining('الوصول الإداري غير مسموح'), findsOneWidget);
      await capture('profile-revoked-390');
      await tapText(tester, 'محاكاة تغيير/فقد سياق الفرع');
      expect(find.textContaining('سياق التدريب غير متاح'), findsOneWidget);
      await capture('profile-context-lost-390');
    } finally {
      await tester.pumpWidget(const SizedBox());
      await store.close();
      await dir.delete(recursive: true);
      await tester.binding.setSurfaceSize(null);
      tester.view.resetDevicePixelRatio();
    }
  });
}
