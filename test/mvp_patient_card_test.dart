import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snowy_clinic/features/training/daily_training_search.dart';
import 'package:snowy_clinic/features/training/domain/training_repository.dart';
import 'package:snowy_clinic/features/training/domain/training_session.dart';

class _Directory implements TrainingRepository, TrainingSessionSource {
  @override
  final trainingSession = TrainingSession('observer');
  @override
  Future<List<IdentityCandidate>> searchLocal(String query) async => [
    const IdentityCandidate(name: 'Synthetic One', reference: 'S-001'),
    const IdentityCandidate(name: 'Synthetic Two', reference: 'S-002'),
  ];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('opening a limited card preserves search access boundaries', (
    tester,
  ) async {
    final directory = _Directory();
    await tester.pumpWidget(
      MaterialApp(
        home: DailyTrainingSearch(repository: directory, english: true),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Synthetic One'));
    await tester.pumpAndSettle();
    expect(find.text('Limited patient card'), findsOneWidget);
    expect(find.text('Synthetic Two'), findsNothing);
    expect(find.byIcon(Icons.event_available_outlined), findsNothing);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Synthetic Two'), findsOneWidget);
    await tester.tap(find.text('Synthetic One'));
    await tester.pumpAndSettle();
    directory.trainingSession.invalidateAuthorization();
    await tester.pumpAndSettle();
    expect(find.text('Limited patient card'), findsNothing);
    expect(find.text('Synthetic One'), findsNothing);
  });
}
