import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snowy_clinic/features/scheduling/agenda_strings.dart';
import 'package:snowy_clinic/features/scheduling/arrived_patient_queue.dart';
import 'package:snowy_clinic/features/scheduling/scheduling_repository.dart';

void main() {
  testWidgets(
    'waiting list opens only arrived appointments and clears on scope change',
    (tester) async {
      AgendaItem item(String status) => AgendaItem(
        id: status,
        reference: 'S-$status',
        branchId: 'training-branch',
        startLocal: '2040-01-02T09:00',
        minutes: 30,
        status: status,
        revision: 1,
      );
      AgendaItem? selected;
      Widget show(List<AgendaItem> rows) => MaterialApp(
        home: Scaffold(
          body: ArrivedPatientQueue(
            items: rows,
            strings: const AgendaStrings(true),
            onOpen: (row) => selected = row,
          ),
        ),
      );
      final arrived = item('arrived');
      await tester.pumpWidget(
        show([item('booked'), arrived, item('cancelled')]),
      );
      await tester.tap(find.text('Waiting patients (1)'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('queue-open-booked')), findsNothing);
      expect(find.byKey(const Key('queue-open-cancelled')), findsNothing);
      await tester.tap(find.byKey(const Key('queue-open-arrived')));
      expect(selected, same(arrived));
      await tester.pumpWidget(show([]));
      await tester.pumpAndSettle();
      expect(find.text('No arrivals in the selected agenda.'), findsOneWidget);
      expect(find.byKey(const Key('queue-open-arrived')), findsNothing);
    },
  );
}
