import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/appointments/sqlite_appointment_repository.dart';
import 'package:snowy_clinic/features/appointments/appointment_repository.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import 'package:snowy_clinic/features/training/training_workspace.dart';
import 'm13_workflow_test.dart'
    show ProfileUiRepository, profileEnvironment, mountSearchSql;
import 'm12_ui_test.dart' show tapText;

class BookingUiSql extends SqliteAppointmentRepository {
  BookingUiSql(super.access) : super(allowLegacyBooking: true);
  Completer<void> next = Completer<void>();
  @override
  Future<List<TrainingBooking>> bookings(String reference) async {
    try {
      return await super.bookings(reference);
    } finally {
      if (!next.isCompleted) next.complete();
    }
  }
}

void main() {
  LiveTestWidgetsFlutterBinding();
  testWidgets(
    'actual restricted selection -> eligible booking -> durable SQLite restart',
    (tester) async {
      sqfliteFfiInit();
      const preview = bool.fromEnvironment('M21_PREVIEW');
      if (preview) {
        for (final entry in {
          'M21Arabic': 'C:/Windows/Fonts/arial.ttf',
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
      }
      final dir = await Directory.systemTemp.createTemp('snowy_m21_ui_');
      final path = '${dir.path}/synthetic.sqlite';
      final store = LocalDatabase(
        path: path,
        factory: databaseFactoryFfi,
        syntheticTraining: true,
      );
      final access = ProfileUiRepository(store);
      final booking = BookingUiSql(access);
      await tester.binding.setSurfaceSize(const Size(390, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 1100);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Future<void> capture(String name) async {
        if (!preview) return;
        await tester.pumpAndSettle();
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const Key('m21-preview')),
        );
        final img = await boundary.toImage(pixelRatio: 1);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        await File(
          'docs/m2-1/previews/$name.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        img.dispose();
      }

      try {
        await access.selectBranch((await access.branches()).single);
        final f = TrainingEvidenceFixture.cases.first;
        await access.prepare('ui-patient', f.input, f.id);
        final ref = (await access.complete('ui-patient')).resultReference!;
        final host = profileEnvironment(
          TrainingWorkspace(
            repository: access,
            appointments: booking,
            legacyWorkspace: const SizedBox(),
          ),
          fontFamily: preview ? 'M21Arabic' : null,
        );
        await mountSearchSql(
          tester,
          access,
          widget: RepaintBoundary(key: const Key('m21-preview'), child: host),
        );
        await tapText(tester, f.input.fullName);
        expect(find.byKey(const Key('booking-save')), findsNothing);
        expect(access.administrativeReads, 0);
        await tester.runAsync(() async {
          await tapText(tester, 'طلب حجز موعد — فحص أهلية مستقل');
          await booking.next.future.timeout(const Duration(seconds: 20));
        });
        await tester.pumpAndSettle();
        Future<void> tapKey(String key) async {
          tester
              .state<ScrollableState>(find.byType(Scrollable).last)
              .position
              .jumpTo(0);
          await tester.pumpAndSettle();
          await tester.scrollUntilVisible(
            find.byKey(Key(key)),
            150,
            scrollable: find.byType(Scrollable).last,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(Key(key)));
          await tester.pumpAndSettle();
        }

        tester
            .state<ScrollableState>(find.byType(Scrollable).last)
            .position
            .jumpTo(0);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byType(CheckboxListTile),
          150,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(find.byType(CheckboxListTile));
        await tester.pumpAndSettle();
        await tapKey('booking-date');
        await tester.tap(find.text('حسنًا'));
        await tester.pumpAndSettle();
        await tapKey('booking-time');
        await tester.tap(find.text('حسنًا'));
        await tester.pumpAndSettle();
        await capture('booking-form-390');
        booking.next = Completer<void>();
        await tester.runAsync(() async {
          await tapKey('booking-save');
          await booking.next.future.timeout(const Duration(seconds: 20));
        });
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('booking-confirmed')), findsOneWidget);
        expect(access.administrativeReads, 0);
        expect(tester.takeException(), isNull);
        await capture('booking-saved-390');
        final result = (await booking.bookings(ref)).single;
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        await store.close();
        final reopened = LocalDatabase(path: path, factory: databaseFactoryFfi);
        try {
          final next = BookingUiSql(ProfileUiRepository(reopened));
          expect(
            (await next.bookings(ref)).single.operationId,
            result.operationId,
          );
          expect(
            (await (await reopened.database).query('booking_audit')).length,
            1,
          );
        } finally {
          await reopened.close();
        }
      } finally {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        await store.close();
        await dir.delete(recursive: true);
      }
    },
  );
}
