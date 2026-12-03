import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/scheduling/scheduling_repository.dart';
import 'package:snowy_clinic/features/training/domain/training_session.dart';

import '../training/clinical_store.dart';
import '../training/tooth_chart.dart';
import '../training/tooth_diagram.dart';
import '../training/tooth_entry.dart';
import '../training/visit_screen.dart';

class _DraftStore extends ClinicalTrainingStore {
  _DraftStore()
    : super(
        LocalDatabase(path: 'synthetic-clinic.sqlite', syntheticTraining: true),
      );

  final commit = Completer<VisitRow>();
  int writes = 0;
  Map<NoteField, String>? submitted;

  @override
  Future<VisitRow> openVisit(TrainingVisitGrant grant) async => {
    'content': '{}',
    'revision': 0,
    'plans': <VisitRow>[],
  };

  @override
  Future<VisitRow> writeVisit(
    TrainingVisitGrant grant,
    int revision,
    Map<NoteField, String> notes, {
    required bool complete,
    ToothEntry? finding,
  }) {
    writes++;
    submitted = notes;
    expect(revision, 0);
    expect(complete, isFalse);
    return commit.future;
  }
}

void main() {
  testWidgets(
    'explicit draft save waits for a committed revision and confirms in view',
    (tester) async {
      final store = _DraftStore();
      final use = TrainingSession.daily(
        TrainingSession.omarActor,
        organizationId: TrainingSession.trainingOrganization,
        branchId: TrainingSession.primaryBranch,
        installation: store.installation,
      );
      const item = AgendaItem(
        id: 'book-test',
        reference: 'SN-1005',
        branchId: TrainingSession.primaryBranch,
        startLocal: '2026-12-03T10:00',
        minutes: 45,
        status: 'arrived',
        revision: 1,
        doctorId: 'doctor-b',
      );
      await tester.pumpWidget(
        MaterialApp(home: TrainingVisitScreen(store, use, item, true)),
      );
      await tester.pumpAndSettle();
      final save = find.byKey(const Key('visit-save'));
      final exam = find.byKey(const ValueKey('exam'));
      await tester.scrollUntilVisible(
        exam,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(exam, 'Synthetic molar check');
      await tester.pumpAndSettle();
      expect(find.text('Unsaved changes'), findsOneWidget);
      expect(store.writes, 0);
      await tester.tap(save);
      await tester.pump();
      expect(store.writes, 1);
      expect(store.submitted?[NoteField.exam], 'Synthetic molar check');
      expect(find.text('Draft saved'), findsNothing);
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      store.commit.complete({
        'content': jsonEncode({'exam': 'Synthetic molar check'}),
        'revision': 1,
        'plans': <VisitRow>[],
      });
      await tester.pumpAndSettle();
      expect(find.text('Draft saved'), findsOneWidget);
      const other = AgendaItem(
        id: 'second-booking',
        reference: 'SN-1006',
        branchId: TrainingSession.primaryBranch,
        startLocal: '2026-12-03T11:00',
        minutes: 30,
        status: 'arrived',
        revision: 1,
        doctorId: 'doctor-b',
      );
      await tester.pumpWidget(
        MaterialApp(home: TrainingVisitScreen(store, use, other, true)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Draft saved'), findsNothing);
      expect(find.text('Synthetic molar check'), findsNothing);
      expect(find.textContaining('SN-1006'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      use.dispose();
    },
  );

  testWidgets(
    'FDI crown selects a surface and shows existing overlay and zoom',
    (tester) async {
      tester.view.physicalSize = const Size(900, 1050);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      ToothEntry? pending;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                ToothChart(
                  english: true,
                  readOnly: false,
                  entries: const [
                    ToothEntry(
                      16,
                      'O',
                      ChartKind.performed,
                      'Synthetic prior finding',
                    ),
                  ],
                  onChanged: (entry) => pending = entry,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.text('Permanent dental chart · FDI'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('tooth-16')));
      await tester.pumpAndSettle();
      final crown = find.byKey(const Key('tooth-crown'));
      final paint = tester.widget<CustomPaint>(
        find.descendant(of: crown, matching: find.byType(CustomPaint)),
      );
      expect((paint.painter as CrownDiagram).conditions.keys, contains('O'));
      await tester.tapAt(tester.getCenter(crown));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ChoiceChip>(find.byKey(const ValueKey('surface-O')))
            .selected,
        isTrue,
      );
      await tester.enterText(
        find.byKey(const Key('tooth-description')),
        'Synthetic new finding',
      );
      expect(pending?.tooth, 16);
      expect(pending?.surface, 'O');
      expect(find.text('Synthetic prior finding'), findsOneWidget);
      await tester.tap(find.byTooltip('Zoom in'));
      await tester.pumpAndSettle();
      expect(find.text('150%'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('tooth-11')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('surface-I')), findsOneWidget);
      expect(find.byKey(const ValueKey('surface-O')), findsNothing);
    },
  );
}
