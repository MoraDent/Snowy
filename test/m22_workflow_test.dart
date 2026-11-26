import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import 'package:snowy_clinic/features/training/domain/training_session.dart';
import 'package:snowy_clinic/features/training/training_workspace.dart';
import 'package:snowy_clinic/features/scheduling/scheduling_repository.dart';
import 'package:snowy_clinic/features/scheduling/sqlite_scheduling_repository.dart';
import 'package:snowy_clinic/features/scheduling/doctor_appointment_adapter.dart';
import 'package:snowy_clinic/features/scheduling/scheduling_screen.dart';
import 'm13_workflow_test.dart'
    show ProfileUiRepository, profileEnvironment, mountSearchSql;
import 'm12_ui_test.dart' show tapText;

class WorkflowScheduling extends SqliteSchedulingRepository {
  WorkflowScheduling(super.store, super.trainingSession, {super.grants});
  Completer<void> loaded = Completer<void>();
  void signal() {
    if (!loaded.isCompleted) loaded.complete();
  }

  @override
  Future<List<AgendaItem>> patientBookings(String branch, String ref) async {
    try {
      return await super.patientBookings(branch, ref);
    } finally {
      signal();
    }
  }

  @override
  Future<List<SchedulingBranch>> branches() async {
    try {
      return await super.branches();
    } finally {
      signal();
    }
  }

  @override
  Future<List<AgendaItem>> agenda(
    String branch,
    DateTime first,
    int days, {
    String? doctor,
  }) async {
    try {
      return await super.agenda(branch, first, days, doctor: doctor);
    } finally {
      signal();
    }
  }

  @override
  Future<DoctorSchedule> schedule(String branch, String doctor) async {
    try {
      return await super.schedule(branch, doctor);
    } finally {
      signal();
    }
  }
}

SchedulingGrants workflowGrants(String actor, {bool manage = false}) =>
    SchedulingGrants(
      actorId: actor,
      branches: {'training-branch', 'training-branch-b'},
      agenda: true,
      book: true,
      manage: manage,
      cancel: true,
      reschedule: true,
    );
void main() {
  LiveTestWidgetsFlutterBinding();
  testWidgets(
    'real identity selection -> explicit doctor booking -> agenda reschedule/cancel -> restart',
    (tester) async {
      sqfliteFfiInit();
      const preview = bool.fromEnvironment('M22_PREVIEW');
      if (preview) {
        for (final font in {
          'M22Arabic': 'C:/Windows/Fonts/arial.ttf',
          'MaterialIcons':
              '.tooling/flutter-sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        }.entries) {
          final loader = FontLoader(font.key);
          loader.addFont(
            Future.value(
              ByteData.sublistView(await File(font.value).readAsBytes()),
            ),
          );
          await loader.load();
        }
      }
      final dir = await Directory.systemTemp.createTemp('snowy_m22_ui_');
      final path = '${dir.path}/synthetic.sqlite';
      final store = LocalDatabase(
        path: path,
        factory: databaseFactoryFfi,
        syntheticTraining: true,
      );
      final access = ProfileUiRepository(store);
      final repo = WorkflowScheduling(
        store,
        access.trainingSession,
        grants: workflowGrants('reception'),
      );
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 1100);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.binding.setSurfaceSize(const Size(390, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      Future<void> top() async {
        tester
            .state<ScrollableState>(find.byType(Scrollable).last)
            .position
            .jumpTo(0);
        await tester.pumpAndSettle();
      }

      Future<void> visible(Finder target) async {
        await top();
        await tester.scrollUntilVisible(
          target,
          150,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();
      }

      Future<void> tapKey(String key) async {
        await visible(find.byKey(Key(key)));
        await tester.tap(find.byKey(Key(key)));
        await tester.pumpAndSettle();
      }

      Future<void> sqlAction(Future<void> Function() action) async {
        repo.loaded = Completer<void>();
        await tester.runAsync(() async {
          await action();
          await repo.loaded.future.timeout(const Duration(seconds: 25));
        });
        await tester.pumpAndSettle();
      }

      Future<void> capture(String name) async {
        if (!preview) return;
        await tester.pumpAndSettle();
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const Key('m22-preview')),
        );
        final image = await boundary.toImage(pixelRatio: 1);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          'docs/m2-2/previews/$name.png',
        ).writeAsBytes(data!.buffer.asUint8List());
        image.dispose();
      }

      Widget host(Widget home) => RepaintBoundary(
        key: const Key('m22-preview'),
        child: profileEnvironment(
          home,
          fontFamily: preview ? 'M22Arabic' : null,
        ),
      );
      try {
        await access.selectBranch((await access.branches()).single);
        final branchName = (await repo.branches())
            .firstWhere((b) => b.id == 'training-branch')
            .name;
        final fixture = TrainingEvidenceFixture.cases.first;
        await access.prepare('workflow-patient', fixture.input, fixture.id);
        final ref = (await access.complete(
          'workflow-patient',
        )).resultReference!;
        await mountSearchSql(
          tester,
          access,
          widget: host(
            TrainingWorkspace(
              repository: access,
              appointments: DoctorAppointmentAdapter(repo, 'training-branch'),
              scheduling: repo,
              legacyWorkspace: const SizedBox(),
            ),
          ),
        );
        await tapText(tester, fixture.input.fullName);
        expect(access.administrativeReads, 0);
        await sqlAction(
          () => tapText(tester, 'طلب حجز موعد — فحص أهلية مستقل'),
        );
        await tapKey('booking-doctor');
        await tester.tap(find.text('د. سلمى — تدريب').last);
        await tester.pumpAndSettle();
        await visible(find.byType(CheckboxListTile));
        await tester.tap(find.byType(CheckboxListTile));
        await tester.pumpAndSettle();
        await tapKey('booking-date');
        tester
            .widget<CalendarDatePicker>(find.byType(CalendarDatePicker))
            .onDateChanged(DateTime(2040, 1, 2));
        await tester.pumpAndSettle();
        await tester.tap(find.text('حسنًا'));
        await tester.pumpAndSettle();
        expect(find.byType(DatePickerDialog), findsNothing);
        await tapKey('booking-time');
        await tester.tap(find.text('حسنًا'));
        await tester.pumpAndSettle();
        expect(find.byType(TimePickerDialog), findsNothing);
        await sqlAction(() => tapKey('booking-save'));
        expect(find.byKey(const Key('booking-confirmed')), findsOneWidget);
        expect(access.administrativeReads, 0);
        await capture('doctor-booking-saved-390');
        final booking = (await repo.patientBookings(
          'training-branch',
          ref,
        )).single;
        expect(booking.doctorId, 'doctor-a');
        await tester.tap(find.byType(BackButton).last);
        await tester.pumpAndSettle();
        await sqlAction(
          () => tapText(tester, 'أجندة الأطباء وجداول العمل — صلاحيات مستقلة'),
        );
        await tapKey('agenda-branch');
        await sqlAction(() async {
          await tester.tap(find.text(branchName).last);
        });
        await tapKey('agenda-date');
        tester
            .widget<CalendarDatePicker>(find.byType(CalendarDatePicker))
            .onDateChanged(DateTime(2040, 1, 2));
        await tester.pumpAndSettle();
        await sqlAction(() async {
          await tester.tap(find.text('حسنًا'));
        });
        await tapKey('agenda-days');
        await sqlAction(() async {
          await tester.tap(find.text('أسبوع تدريبي — الاثنين إلى الأحد').last);
        });
        tester.view.physicalSize = const Size(1100, 1000);
        await tester.binding.setSurfaceSize(const Size(1100, 1000));
        await tester.pumpAndSettle();
        await top();
        expect(find.byKey(const Key('agenda-week-timeline')), findsOneWidget);
        expect(find.byKey(const Key('agenda-book-search')), findsOneWidget);
        await capture('weekly-agenda-1100');
        await tapKey('agenda-open-${booking.id}');
        await tapKey('reschedule-${booking.id}');
        await tester.tap(find.byKey(const Key('change-doctor')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('د. عمر — تدريب').last);
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const Key('change-duration')), '٤٥');
        await tester.enterText(
          find.byKey(const Key('change-reason')),
          'نقل صناعي إلى طبيب آخر',
        );
        await sqlAction(() async {
          await tester.tap(find.byKey(const Key('change-confirm')));
        });
        expect(
          (await repo.patientBookings('training-branch', ref)).single.doctorId,
          'doctor-b',
        );
        await tapKey('cancel-${booking.id}');
        await tester.enterText(
          find.byKey(const Key('change-reason')),
          'إلغاء صناعي مستقل',
        );
        await sqlAction(() async {
          await tester.tap(find.byKey(const Key('change-confirm')));
        });
        expect(
          (await repo.patientBookings('training-branch', ref)).single.status,
          'cancelled',
        );
        expect(
          (await repo.history(
            'training-branch',
            booking.id,
          )).map((entry) => entry.action),
          containsAll(['book', 'reschedule', 'cancel']),
        );
        tester.view.physicalSize = const Size(390, 1100);
        await tester.binding.setSurfaceSize(const Size(390, 1100));
        await tester.pumpAndSettle();
        await top();
        await capture('cancelled-agenda-390');
        tester.view.physicalSize = const Size(1100, 1000);
        await tester.binding.setSurfaceSize(const Size(1100, 1000));
        await tester.pumpAndSettle();
        await tapKey('agenda-book-search');
        expect(find.byType(SchedulingScreen), findsNothing);
        expect(find.text('طلب حجز موعد — فحص أهلية مستقل'), findsOneWidget);
        tester.view.physicalSize = const Size(390, 1100);
        await tester.binding.setSurfaceSize(const Size(390, 1100));
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        final manager = WorkflowScheduling(
          store,
          TrainingSession('training-manager'),
          grants: workflowGrants('training-manager', manage: true),
        );
        manager.loaded = Completer<void>();
        await tester.pumpWidget(host(SchedulingScreen(repository: manager)));
        await tester.runAsync(
          () => manager.loaded.future.timeout(const Duration(seconds: 25)),
        );
        await tester.pumpAndSettle();
        await tapKey('agenda-branch');
        manager.loaded = Completer<void>();
        await tester.runAsync(() async {
          await tester.tap(find.text(branchName).last);
          await manager.loaded.future.timeout(const Duration(seconds: 25));
        });
        await tester.pumpAndSettle();
        await visible(find.text('جدول الطبيب'));
        await tester.tap(find.text('جدول الطبيب'));
        await tester.pumpAndSettle();
        await tapKey('schedule-doctor');
        manager.loaded = Completer<void>();
        await tester.runAsync(() async {
          await tester.tap(find.text('د. سلمى — تدريب').last);
          await manager.loaded.future.timeout(const Duration(seconds: 25));
        });
        await tester.pumpAndSettle();
        await visible(find.byKey(const Key('schedule-weekly-ranges')));
        await capture('weekly-schedule-editor-390');
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        await store.close();
        final reopened = LocalDatabase(path: path, factory: databaseFactoryFfi);
        try {
          final persisted = SqliteSchedulingRepository(
            reopened,
            TrainingSession('reception'),
            grants: workflowGrants('reception'),
          );
          final current = (await persisted.patientBookings(
            'training-branch',
            ref,
          )).single;
          expect(current.status, 'cancelled');
          expect(current.revision, 2);
          expect(
            (await persisted.history('training-branch', booking.id)).length,
            3,
          );
          final db = await reopened.database;
          expect(
            (await db.query('training_bookings')).single['duration_minutes'],
            30,
          );
          expect((await db.query('visits')).length, 4);
          expect((await db.query('appointments')).length, 3);
          expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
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
