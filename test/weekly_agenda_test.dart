import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snowy_clinic/features/scheduling/scheduling_repository.dart';

import 'm22_ui_test.dart'
    show ScheduleUiFake, choose, openBranch, schedulingTestHost, visible;

void main() {
  testWidgets(
    'week headings cross the year and the grid keeps minute geometry',
    (tester) async {
      final repo = WeeklyFixture();
      await showWeek(tester, repo, const Size(1440, 1000));
      expect(find.text('2026-12-28 – 2027-01-03'), findsOneWidget);
      for (var index = 0; index < 7; index++) {
        final date = DateTime.utc(2026, 12, 28 + index);
        expect(
          find.byKey(Key('agenda-week-date-${dayKey(date)}')),
          findsOneWidget,
        );
      }
      expect(find.byKey(const Key('agenda-week-timeline')), findsOneWidget);
      expect(find.byKey(const Key('agenda-week-list')), findsNothing);

      Rect rect(String id) =>
          tester.getRect(find.byKey(Key('agenda-open-$id')));
      final base = rect('base');
      final booked = rect('cross-hour');
      final overlap = rect('overlap');
      final following = rect('following');
      final unit = base.height / 30;
      expect(booked.top - base.top, closeTo(40 * unit, .01));
      expect(booked.height, closeTo(45 * unit, .01));
      expect(booked.bottom, closeTo(following.top, .01));
      expect(booked.overlaps(overlap), isFalse);
      expect(
        find.descendant(
          of: find.byKey(const Key('agenda-open-overlap')),
          matching: find.textContaining('ملغى'),
        ),
        findsOneWidget,
      );
      final midnight = find.byKey(const Key('agenda-open-midnight'));
      expect(midnight, findsNWidgets(2));
      final slices = midnight.evaluate().map((element) {
        final box = element.renderObject! as RenderBox;
        return box.size.height;
      }).toList()..sort();
      expect(slices.first, closeTo(10 * unit, .01));
      expect(slices.last, closeTo(20 * unit, .01));
      expect(tester.takeException(), isNull);

      await tapVisible(tester, find.byKey(const Key('agenda-week-next')));
      expect(repo.lastAnchor, DateTime.utc(2027, 1, 4));
      expect(
        find.byKey(const Key('agenda-week-date-2027-01-10')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('agenda-open-cross-hour')), findsNothing);
      await tapVisible(tester, find.byKey(const Key('agenda-week-previous')));
      expect(repo.lastAnchor, DateTime.utc(2026, 12, 28));
      expect(find.byKey(const Key('agenda-open-cross-hour')), findsOneWidget);
    },
  );

  testWidgets(
    'desktop week keeps selection through resize and removes data on revocation',
    (tester) async {
      final repo = WeeklyFixture();
      await showWeek(tester, repo, const Size(1440, 1000));
      await tapVisible(tester, find.byTooltip('المظهر الداكن'));
      await tapVisible(tester, find.byTooltip('English'));
      expect(find.text('Weekly schedule'), findsOneWidget);
      final date = find.byKey(const Key('agenda-week-date-2026-12-31'));
      await visible(tester, date);
      Focus.of(tester.element(date)).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(
        find.ancestor(
          of: date,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Semantics && widget.properties.selected == true,
          ),
        ),
        findsOneWidget,
      );
      tester.view.physicalSize = const Size(390, 1000);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('agenda-week-timeline')), findsNothing);
      expect(find.byKey(const Key('agenda-week-list')), findsOneWidget);
      final booking = find.byKey(const Key('agenda-open-cross-hour'));
      expect(booking, findsOneWidget);
      await tapVisible(tester, booking);
      expect(find.text('Appointment details'), findsOneWidget);
      repo.trainingSession.invalidateAuthorization();
      await tester.pumpAndSettle();
      expect(booking, findsNothing);
      expect(find.text('Appointment details'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'mobile selects a single day and clears protected weekly details',
    (tester) async {
      final repo = WeeklyFixture();
      await showWeek(tester, repo, const Size(390, 1000));
      final booking = find.byKey(const Key('agenda-open-cross-hour'));
      final sheet = find.byKey(const Key('agenda-detail-sheet'));
      final reads = repo.reads;
      expect(find.byKey(const Key('agenda-week-timeline')), findsNothing);
      expect(find.byKey(const Key('agenda-week-list')), findsOneWidget);
      expect(booking, findsNothing);
      await tapVisible(tester, find.byKey(const Key('agenda-week-day-3')));
      expect(find.text('31/12'), findsOneWidget);
      expect(find.text('01/01'), findsOneWidget);
      expect(booking, findsOneWidget);
      expect(find.byKey(const Key('agenda-open-friday')), findsNothing);
      expect(repo.reads, reads);
      await tapVisible(tester, booking);
      expect(sheet, findsOneWidget);
      expect(find.byKey(const Key('reschedule-cross-hour')), findsOneWidget);

      await choose(tester, 'agenda-branch', 'فرع ب');
      expect(sheet, findsNothing);
      expect(booking, findsNothing);
      expect(find.textContaining('WD-002'), findsNothing);
      await openBranch(tester);
      await tapVisible(tester, find.byKey(const Key('agenda-week-day-3')));
      await tapVisible(tester, booking);
      repo.trainingSession.invalidateAuthorization();
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(booking, findsNothing);
      expect(find.byKey(const Key('agenda-week-range')), findsNothing);
    },
  );
}

Future<void> showWeek(
  WidgetTester tester,
  WeeklyFixture repo,
  Size width,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = width;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(schedulingTestHost(repo));
  await tester.pumpAndSettle();
  await openBranch(tester);
  await choose(tester, 'agenda-days', 'أسبوع تدريبي — الاثنين إلى الأحد');
  await tapVisible(tester, find.byKey(const Key('agenda-date')));
  tester
      .widget<CalendarDatePicker>(find.byType(CalendarDatePicker))
      .onDateChanged(DateTime(2026, 12, 31));
  await tester.pumpAndSettle();
  await tester.tap(find.text('حسنًا'));
  await tester.pumpAndSettle();
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await visible(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

class WeeklyFixture extends ScheduleUiFake {
  int reads = 0;
  DateTime? lastAnchor;

  @override
  Future<List<AgendaItem>> agenda(
    String branch,
    DateTime first,
    int days, {
    String? doctor,
  }) async {
    auth();
    reads++;
    lastAnchor = first;
    if (branch != 'training-branch') return const [];
    final begin = DateTime.utc(first.year, first.month, first.day);
    final end = begin.add(Duration(days: days));
    return [
      for (final (id, ref, start, minutes, doctorId, name, status) in const [
        (
          'base',
          'WD-001',
          '2026-12-31T09:00',
          30,
          'doctor-a',
          'طبيب أ — تدريب',
          'booked',
        ),
        (
          'cross-hour',
          'WD-002',
          '2026-12-31T09:40',
          45,
          'doctor-a',
          'طبيب أ — تدريب',
          'booked',
        ),
        (
          'overlap',
          'WD-003',
          '2026-12-31T10:00',
          20,
          'doctor-a',
          'طبيب أ — تدريب',
          'cancelled',
        ),
        (
          'following',
          'WD-004',
          '2026-12-31T10:25',
          30,
          'doctor-a',
          'طبيب أ — تدريب',
          'booked',
        ),
        (
          'midnight',
          'WD-005',
          '2026-12-31T23:50',
          30,
          'doctor-b',
          'طبيب ب — تدريب',
          'cancelled',
        ),
        (
          'friday',
          'WD-006',
          '2027-01-01T11:00',
          30,
          'doctor-b',
          'طبيب ب — تدريب',
          'booked',
        ),
      ])
        if ((doctor == null || doctor == doctorId) &&
            DateTime.parse('${start}Z').isBefore(end) &&
            DateTime.parse(
              '${start}Z',
            ).add(Duration(minutes: minutes)).isAfter(begin))
          AgendaItem(
            id: id,
            reference: ref,
            branchId: branch,
            doctorId: doctorId,
            doctorName: name,
            startLocal: start,
            minutes: minutes,
            status: status,
            revision: 0,
          ),
    ];
  }
}
