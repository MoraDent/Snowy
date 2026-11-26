import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snowy_clinic/core/snowy_desktop.dart';
import 'package:snowy_clinic/features/scheduling/daily_agenda.dart';
import 'package:snowy_clinic/features/scheduling/scheduling_repository.dart';

void main() {
  final monday = DateTime.utc(2026, 11, 23);
  for (final count in [1, 2, 5]) {
    testWidgets(
      'weekly columns are equal with $count doctors and preserved durations',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1024, 768);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final doctors = [
          for (var i = 0; i < count; i++)
            TrainingDoctor('d$i', 'Doctor ${i + 1}'),
        ];
        AgendaItem entry(
          String id,
          int doctor,
          String start,
          int length, {
          String status = 'booked',
        }) => AgendaItem(
          id: id,
          reference: 'TRAIN-0$doctor',
          branchId: 'training-branch',
          startLocal: start,
          minutes: length,
          status: status,
          revision: 0,
          doctorId: doctors[doctor].id,
          doctorName: doctors[doctor].name,
        );

        final items = [
          for (var i = 0; i < count; i++)
            entry('parallel-$i', i, '2026-11-23T09:00', 90),
          entry('old', 0, '2026-11-23T09:10', 45, status: 'cancelled'),
          entry('short', 0, '2026-11-23T11:00', 20),
        ];
        final opened = <String>[];
        Future<void> show({required bool english, DateTime? start}) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: SnowyDesktop.theme(Brightness.dark),
              home: Scaffold(
                body: Directionality(
                  textDirection: english
                      ? TextDirection.ltr
                      : TextDirection.rtl,
                  child: SingleChildScrollView(
                    child: DailyAgenda(
                      items: items,
                      doctors: doctors,
                      doctorFilter: count == 1 ? doctors.first.id : null,
                      english: english,
                      onOpen: (item) => opened.add(item.id),
                      selected: null,
                      weekStart: start,
                      desktopV2: true,
                      closedDays: {'2026-11-27', '2026-11-28'},
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        Finder card(String id) => find.byKey(Key('agenda-open-$id'));
        Rect rect(String id) => tester.getRect(card(id));

        for (final english in [true, false]) {
          await show(english: english, start: monday);
          final widths = [
            for (var i = 0; i < 7; i++)
              tester
                  .getSize(
                    find.byKey(
                      ValueKey(
                        'agenda-week-date-${dayKey(monday.add(Duration(days: i)))}',
                      ),
                    ),
                  )
                  .width,
          ];
          for (final width in widths) {
            expect(width, closeTo(widths.first, .001));
          }
          expect(
            find.byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  (widget.axisDirection == AxisDirection.left ||
                      widget.axisDirection == AxisDirection.right),
            ),
            findsNothing,
          );
          expect(
            rect('parallel-0').height / rect('short').height,
            closeTo(4.5, .001),
          );
          expect(rect('short').width, greaterThan(rect('parallel-0').width));
          expect(rect('parallel-0').overlaps(rect('old')), isFalse);
          for (var i = 1; i < count; i++) {
            expect(rect('parallel-0').top, rect('parallel-$i').top);
            expect(rect('parallel-0').overlaps(rect('parallel-$i')), isFalse);
          }
          expect(tester.takeException(), isNull);
        }

        if (count == 5) {
          final short = card('short');
          expect(
            find.descendant(of: short, matching: find.text('TRAIN-00')),
            findsOneWidget,
          );
          final tooltip = find
              .ancestor(of: short, matching: find.byType(Tooltip))
              .first;
          expect(tester.widget<Tooltip>(tooltip).message, contains('Doctor 1'));
          final pointer = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          await pointer.addPointer(location: Offset.zero);
          await pointer.moveTo(tester.getCenter(short));
          await tester.pump(const Duration(seconds: 1));
          expect(find.textContaining('Doctor 1'), findsOneWidget);
          await pointer.removePointer();
          await tester.pumpAndSettle();
          final focusTarget = find
              .descendant(of: short, matching: find.byType(LayoutBuilder))
              .first;
          Focus.of(tester.element(focusTarget)).requestFocus();
          await tester.pumpAndSettle();
          final material = find
              .ancestor(of: short, matching: find.byType(Material))
              .first;
          expect(
            (tester.widget<Material>(material).shape as RoundedRectangleBorder)
                .side
                .width,
            2,
          );
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          expect(opened, ['short']);

          final toggle = find.byKey(const Key('agenda-toggle-timeline'));
          expect(
            tester.getTopLeft(toggle).dy,
            lessThan(tester.getTopLeft(short).dy),
          );
          await tester.tap(toggle);
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('agenda-week-list')), findsOneWidget);
          for (final item in items) {
            expect(card(item.id), findsOneWidget);
          }
        }

        // The same input still uses doctor columns on the daily timeline.
        await show(english: true);
        expect(find.byKey(const Key('agenda-daily-timeline')), findsOneWidget);
        for (final doctor in doctors) {
          expect(find.text(doctor.name), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
