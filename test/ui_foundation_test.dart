import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snowy_clinic/features/scheduling/agenda_strings.dart';

import 'm22_ui_test.dart' show ScheduleUiFake, openBranch, schedulingTestHost;

void main() {
  testWidgets(
    'agenda keeps scope when the shell changes appearance and width',
    (tester) async {
      final repo = ScheduleUiFake();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1100, 920);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(schedulingTestHost(repo));
      await tester.pumpAndSettle();
      await openBranch(tester);

      final agenda = find.text('الأجندة');
      expect(agenda, findsOneWidget);
      expect(tester.getCenter(agenda).dx, greaterThan(880));
      await tester.tap(find.byTooltip('English'));
      await tester.pumpAndSettle();

      final englishAgenda = find.text('Agenda');
      expect(englishAgenda, findsOneWidget);
      expect(tester.getCenter(englishAgenda).dx, lessThan(216));
      expect(
        Directionality.of(tester.element(englishAgenda)),
        TextDirection.ltr,
      );

      await tester.tap(find.byTooltip('Dark mode'));
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(englishAgenda)).brightness,
        Brightness.dark,
      );

      tester.view.physicalSize = const Size(390, 1100);
      await tester.pumpAndSettle();
      expect(englishAgenda, findsOneWidget);
      expect(
        find.text(const AgendaStrings(true).reference('SN-1005')),
        findsOneWidget,
      );
      expect(repo.writes, 0);
      expect(tester.takeException(), isNull);
    },
  );
}
