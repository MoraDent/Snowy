import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snowy_clinic/features/scheduling/daily_agenda.dart';
import 'package:snowy_clinic/features/scheduling/scheduling_repository.dart';

import 'm22_ui_test.dart'
    show
        ScheduleUiFake,
        choose,
        openBranch,
        schedulingTestHost,
        showAgendaFilters,
        visible;

void main() {
  testWidgets('appointment can be opened from the keyboard', (tester) async {
    const item = AgendaItem(
      id: 'keyboard',
      reference: 'TEST-KEY',
      branchId: 'scope',
      doctorId: 'doctor',
      doctorName: 'Doctor',
      startLocal: '2040-01-02T09:00',
      minutes: 10,
      status: 'booked',
      revision: 0,
    );
    String? opened;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 390,
              child: DailyAgenda(
                items: [item],
                doctors: const [TrainingDoctor('doctor', 'Doctor')],
                doctorFilter: null,
                english: true,
                onOpen: (item) => opened = item.id,
                selected: null,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(opened, item.id);
  });

  testWidgets(
    'minute geometry stays proportional and overlaps use separate lanes',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1000, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      const doctor = TrainingDoctor('doctor-a', 'طبيب أ');
      AgendaItem entry(String id, String time, int minutes, String status) =>
          AgendaItem(
            id: id,
            reference: id,
            branchId: 'scope',
            doctorId: doctor.id,
            doctorName: doctor.name,
            startLocal: '2040-01-02T$time',
            minutes: minutes,
            status: status,
            revision: 0,
          );
      final items = [
        entry('baseline', '09:00', 30, 'booked'),
        entry('cross-hour', '09:40', 45, 'booked'),
        entry('cancelled', '10:00', 20, 'cancelled'),
        entry('touching', '10:25', 30, 'booked'),
      ];
      String? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: StatefulBuilder(
                builder: (context, setState) => DailyAgenda(
                  items: items,
                  doctors: const [doctor],
                  doctorFilter: null,
                  english: true,
                  onOpen: (item) => setState(() => selected = item.id),
                  selected: selected,
                ),
              ),
            ),
          ),
        ),
      );
      Rect rect(String id) =>
          tester.getRect(find.byKey(Key('agenda-open-$id')));
      final baseline = rect('baseline');
      final crossHour = rect('cross-hour');
      final cancelled = rect('cancelled');
      final touching = rect('touching');
      final minute = baseline.height / 30;
      expect(crossHour.top - baseline.top, closeTo(40 * minute, .01));
      expect(crossHour.height, closeTo(45 * minute, .01));
      expect(crossHour.bottom, closeTo(touching.top, .01));
      expect(crossHour.overlaps(cancelled), isFalse);
      expect(find.text('09:40–10:25'), findsOneWidget);
      await tester.tap(find.byKey(const Key('agenda-open-cross-hour')));
      await tester.pumpAndSettle();
      expect(selected, 'cross-hour');
      expect(rect('cross-hour'), crossHour);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'compact starts are chronological and wide doctor columns scroll',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final doctors = [
        for (var i = 1; i <= 5; i++) TrainingDoctor('doctor-$i', 'Doctor $i'),
      ];
      final items = [
        for (final (id, time) in [('late', '12:30'), ('early', '08:15')])
          AgendaItem(
            id: id,
            reference: id,
            branchId: 'local',
            doctorId: doctors.first.id,
            doctorName: doctors.first.name,
            startLocal: '2040-01-02T$time',
            minutes: 45,
            status: 'booked',
            revision: 0,
          ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DailyAgenda(
                items: items,
                doctors: doctors,
                doctorFilter: null,
                english: true,
                onOpen: (_) {},
                selected: null,
              ),
            ),
          ),
        ),
      );

      final early = find.byKey(const Key('agenda-open-early'));
      final late = find.byKey(const Key('agenda-open-late'));
      expect(tester.getTopLeft(early).dy, lessThan(tester.getTopLeft(late).dy));

      tester.view.physicalSize = const Size(850, 800);
      await tester.pumpAndSettle();
      final horizontal = tester.state<ScrollableState>(
        find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.right,
        ),
      );
      expect(horizontal.position.maxScrollExtent, greaterThan(0));
      expect(
        find.text('Blank cells do not indicate availability.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'wide timeline becomes a compact list and gates appointment details',
    (tester) async {
      final repository = ScheduleUiFake();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(schedulingTestHost(repository));
      await tester.pumpAndSettle();
      await openBranch(tester);

      final timeline = find.byKey(const Key('agenda-daily-timeline'));
      final list = find.byKey(const Key('agenda-daily-list'));
      final entry = find.byKey(const Key('agenda-open-booking-a'));
      final cancel = find.byKey(const Key('cancel-booking-a'));
      expect(timeline, findsOneWidget);
      expect(list, findsNothing);
      expect(
        find.descendant(of: timeline, matching: find.text('طبيب أ — تدريب')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: timeline, matching: find.text('طبيب ب — تدريب')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: timeline, matching: find.text('09:00–09:30')),
        findsOneWidget,
      );
      expect(cancel, findsNothing);
      await visible(tester, entry);
      await tester.tap(entry);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('agenda-detail-pane')), findsOneWidget);

      tester.view.physicalSize = const Size(390, 900);
      await tester.pumpAndSettle();
      expect(timeline, findsNothing);
      expect(list, findsOneWidget);
      expect(find.byKey(const Key('agenda-detail-sheet')), findsOneWidget);
      expect(find.byKey(const Key('agenda-filter-toggle')), findsOneWidget);
      expect(find.byKey(const Key('agenda-doctor')), findsNothing);
      expect(find.text('تفاصيل الموعد'), findsOneWidget);
      expect(cancel, findsOneWidget);
      expect(repository.writes, 0);
      expect(tester.takeException(), isNull);

      repository.trainingSession.invalidateAuthorization();
      await tester.pumpAndSettle();
      expect(find.text('تفاصيل الموعد'), findsNothing);
      expect(find.textContaining('SN-1005'), findsNothing);
      expect(cancel, findsNothing);
    },
  );

  testWidgets(
    'branch loading does not disclose the previous scope or show an empty result',
    (tester) async {
      final repository = _DeferredBranch();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 1000);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(schedulingTestHost(repository));
      await tester.pumpAndSettle();
      await openBranch(tester);
      final entry = find.byKey(const Key('agenda-open-booking-a'));
      await visible(tester, entry);
      await tester.tap(entry);
      await tester.pumpAndSettle();
      expect(find.text('تفاصيل الموعد'), findsOneWidget);

      await showAgendaFilters(tester, 'agenda-branch');
      final branch = find.byKey(const Key('agenda-branch'));
      await visible(tester, branch);
      await tester.tap(branch);
      await tester.pumpAndSettle();
      await tester.tap(find.text('فرع ب').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.textContaining('SN-1005'), findsNothing);
      expect(find.text('لا مواعيد في النطاق المحلي المختار.'), findsNothing);

      repository.result.complete([]);
      await tester.pumpAndSettle();
      expect(find.text('لا مواعيد في النطاق المحلي المختار.'), findsOneWidget);
      expect(find.text('تفاصيل الموعد'), findsNothing);
      await choose(tester, 'agenda-branch', 'فرع أ');
      expect(entry, findsOneWidget);
      expect(find.text('تفاصيل الموعد'), findsNothing);
    },
  );
}

class _DeferredBranch extends ScheduleUiFake {
  final result = Completer<List<AgendaItem>>();

  @override
  Future<List<AgendaItem>> agenda(
    String branch,
    DateTime first,
    int days, {
    String? doctor,
  }) => branch == 'training-branch-b'
      ? result.future
      : super.agenda(branch, first, days, doctor: doctor);
}
