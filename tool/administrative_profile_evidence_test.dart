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
    show
        ProfileUiRepository,
        profileSearchHost,
        profileRouteHost,
        searchSql,
        mountSearchSql;
import '../test/m12_sql_ui_test.dart' show mountSql, tapSql;
import '../test/m12_ui_test.dart' show tapText;

void main() {
  LiveTestWidgetsFlutterBinding();
  testWidgets('SQLite-backed M1.3 administrative profile evidence', (
    tester,
  ) async {
    sqfliteFfiInit();
    for (final entry in {
      'M13Arabic': 'C:/Windows/Fonts/arial.ttf',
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
    final dir = await Directory.systemTemp.createTemp('snowy_m13_visual_');
    final store = LocalDatabase(
      path: '${dir.path}/synthetic.sqlite',
      factory: databaseFactoryFfi,
      syntheticTraining: true,
    );
    final creator = ProfileUiRepository(store),
        reader = ProfileUiRepository(store, actorId: 'admin-reader');
    await creator.selectBranch((await creator.branches()).single);
    final fixture = TrainingEvidenceFixture.cases.first;
    await creator.prepare('profile-evidence', fixture.input, fixture.id);
    await creator.complete('profile-evidence');
    await Directory('docs/m1-3/previews').create(recursive: true);
    tester.view.devicePixelRatio = 1;
    Future<void> size(double width) async {
      tester.view.physicalSize = Size(width, 1000);
      await tester.binding.setSurfaceSize(Size(width, 1000));
    }

    Future<void> capture(String name, GlobalKey boundary) async {
      final image =
          await (boundary.currentContext!.findRenderObject()
                  as RenderRepaintBoundary)
              .toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        'docs/m1-3/previews/$name.png',
      ).writeAsBytes(data!.buffer.asUint8List());
      image.dispose();
    }

    try {
      await size(390);
      var boundary = GlobalKey();
      await mountSearchSql(
        tester,
        reader,
        widget: RepaintBoundary(
          key: boundary,
          child: profileSearchHost(reader, fontFamily: 'M13Arabic'),
        ),
      );
      await searchSql(tester, reader, 'SN-1005');
      await tapText(tester, 'هنا مصطفى تدريب');
      expect(reader.administrativeReads, 0);
      await capture('selected-candidate-390', boundary);
      await tapSql(tester, reader, 'طلب عرض الملف الإداري — صلاحية مستقلة');
      // The pushed route is painted by the Navigator overlay, inside the same boundary.
      expect(find.text('رقم المرجع المحلي: SN-1005'), findsOneWidget);
      await capture('administrative-ready-390', boundary);
      await size(1100);
      await tester.pumpAndSettle();
      await capture('administrative-ready-1100', boundary);
      await tester.pumpWidget(const SizedBox());
      await size(390);
      boundary = GlobalKey();
      await mountSql(
        tester,
        creator,
        widget: RepaintBoundary(
          key: boundary,
          child: profileRouteHost(creator, 'SN-1005', fontFamily: 'M13Arabic'),
        ),
      );
      expect(find.textContaining('الوصول الإداري غير مسموح'), findsOneWidget);
      await capture('administrative-denied-390', boundary);
      await tester.pumpWidget(const SizedBox());
      boundary = GlobalKey();
      await mountSql(
        tester,
        reader,
        widget: RepaintBoundary(
          key: boundary,
          child: profileRouteHost(reader, 'SN-1001', fontFamily: 'M13Arabic'),
        ),
      );
      expect(find.textContaining('الهوية غير مؤكدة'), findsOneWidget);
      await capture('identity-unresolved-390', boundary);
    } finally {
      await tester.pumpWidget(const SizedBox());
      await store.close();
      await dir.delete(recursive: true);
      await tester.binding.setSurfaceSize(null);
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    }
  });
}
