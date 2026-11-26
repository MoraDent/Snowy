import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snowy_clinic/core/snowy_desktop.dart';
import 'package:snowy_clinic/features/scheduling/scheduling_repository.dart';
import 'package:snowy_clinic/features/scheduling/scheduling_screen.dart';

import 'm22_ui_test.dart' show choose, schedulingTestHost, visible;
import 'weekly_agenda_test.dart' show WeeklyFixture;

void main() {
  testWidgets(
    'Windows V2 filters, dates, segments, closures and grants share the same scope',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1024, 768);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = WeeklyFixture()
        ..profile = DoctorSchedule({
          for (final day in [1, 2, 3, 4, 7])
            day: const WorkingPattern([WorkInterval(540, 1020)], 1),
        }, {});
      await tester.pumpWidget(schedulingTestHost(repo));
      await tester.pumpAndSettle();

      final bookingAction = find.byKey(const Key('agenda-book-search'));
      expect(bookingAction, findsNothing);
      expect(find.byKey(const Key('agenda-week-timeline')), findsNothing);
      await choose(tester, 'agenda-branch', 'فرع أ');
      final segmentFinder = find.byKey(const Key('agenda-view-segments'));
      final segments = tester.widget<SegmentedButton<int>>(segmentFinder);
      expect(segments.selected, {7});
      expect(
        segments.segments.singleWhere((segment) => segment.value == 30).enabled,
        isFalse,
      );
      expect(find.text('No clinic hours'), findsWidgets);
      expect(find.byKey(const Key('agenda-week-empty')), findsOneWidget);

      final next = find.byKey(const Key('agenda-week-next'));
      Focus.of(
        tester.element(
          find
              .descendant(of: next, matching: find.byType(SnowyOutlineIcon))
              .first,
        ),
      ).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      final date = find.byKey(const Key('agenda-date'));
      await tester.tap(date, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      tester
          .widget<CalendarDatePicker>(find.byType(CalendarDatePicker))
          .onDateChanged(DateTime(2026, 12, 31));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      final entry = find.byKey(const Key('agenda-open-cross-hour'));
      expect(entry, findsOneWidget);

      await choose(tester, 'agenda-doctor', 'طبيب أ — تدريب');
      final timeline = find.byKey(const Key('agenda-week-timeline'));
      expect(
        find.descendant(of: timeline, matching: find.text('طبيب أ — تدريب')),
        findsNothing,
      );
      final search = find.byKey(const Key('agenda-local-search'));
      await tester.enterText(search, 'unmatched');
      await tester.pumpAndSettle();
      expect(find.text('No matching references.'), findsOneWidget);
      expect(entry, findsNothing);
      await tester.enterText(search, '');
      await tester.pumpAndSettle();
      expect(entry, findsOneWidget);
      await tester.tap(find.byKey(const Key('agenda-session-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('العربية'));
      await tester.pumpAndSettle();
      expect(find.text('الجدول الأسبوعي'), findsOneWidget);
      tester.view.physicalSize = const Size(1920, 1080);
      await tester.pumpAndSettle();
      final arabicCardTime = find.descendant(
        of: entry,
        matching: find.text('09:40–10:25'),
      );
      expect(
        tester.widget<Text>(arabicCardTime).textDirection,
        TextDirection.ltr,
      );

      for (final size in const [
        Size(1280, 960),
        Size(1366, 768),
        Size(1920, 1080),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(timeline, findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      tester.view.devicePixelRatio = 1.5;
      await tester.pumpAndSettle();
      expect(timeline, findsOneWidget);
      expect(tester.takeException(), isNull);
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1.25;
      await tester.pumpAndSettle();
      expect(segmentFinder, findsNothing);
      expect(tester.takeException(), isNull);
      tester.view.devicePixelRatio = 1.5;
      await tester.pumpAndSettle();
      final compactWeek = find.byKey(const Key('agenda-week-list'));
      await visible(tester, compactWeek);
      expect(compactWeek, findsOneWidget);
      expect(tester.takeException(), isNull);

      repo.trainingSession.invalidateAuthorization();
      await tester.pumpAndSettle();
      expect(entry, findsNothing);
      expect(bookingAction, findsNothing);
      expect(timeline, findsNothing);
    },
    variant: const TargetPlatformVariant({TargetPlatform.windows}),
  );

  testWidgets(
    'Windows V2 displays the booking entry only while the real route permits it',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 960);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = WeeklyFixture();
      await tester.pumpWidget(
        schedulingTestHost(
          repo,
          home: SchedulingScreen(
            repository: repo,
            canStartBooking: () =>
                repo.trainingSession.valid && repo.trainingSession.contextValid,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await choose(tester, 'agenda-branch', 'فرع أ');
      expect(find.text('New Appointment'), findsOneWidget);
      repo.trainingSession.loseContext();
      await tester.pumpAndSettle();
      expect(find.text('New Appointment'), findsNothing);
      expect(find.byKey(const Key('agenda-week-timeline')), findsNothing);
    },
    variant: const TargetPlatformVariant({TargetPlatform.windows}),
  );
}
