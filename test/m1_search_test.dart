import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/app.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/patients/data/sqlite_patient_repository.dart';
import 'package:snowy_clinic/features/patients/domain/entities/patient.dart';
import 'package:snowy_clinic/features/patients/domain/entities/patient_records.dart';
import 'package:snowy_clinic/features/patients/domain/patient_input.dart';
import 'package:snowy_clinic/features/training/cubit/training_cubit.dart';
import 'package:snowy_clinic/features/training/data/sqlite_training_repository.dart';
import 'package:snowy_clinic/features/training/domain/training_repository.dart';
import 'support.dart';

const fixtureBranch = TrainingBranch(
  organizationId: 'test-org',
  id: 'test-branch',
  organizationName: 'مؤسسة تدريب صناعية',
  name: 'فرع تدريب صناعي',
);
const candidate = IdentityCandidate(
  name: 'مريض تدريب باسم عربي طويل لاختبار العرض',
  reference: 'SN-123',
  birthYear: 2000,
  phoneLastFour: '5678',
);

class TrainingFake implements TrainingRepository {
  TrainingBranch? selected = fixtureBranch;
  bool fail = false;
  final requests = <String, Completer<List<IdentityCandidate>>>{};
  bool controlled = false;
  @override
  Future<List<TrainingBranch>> branches() async {
    if (fail) throw StateError('synthetic failure');
    return [fixtureBranch];
  }

  @override
  Future<TrainingBranch?> selectedBranch() async => selected;
  @override
  Future<void> selectBranch(TrainingBranch branch) async {
    if (fail) throw StateError('synthetic write failure');
    selected = branch;
  }

  @override
  Future<List<IdentityCandidate>> searchLocal(String query) async {
    if (fail) throw StateError('synthetic search failure');
    if (controlled)
      return (requests[query] = Completer<List<IdentityCandidate>>()).future;
    return query == 'missing' ? [] : [candidate];
  }
}

class SearchOnlyPatients extends FakePatients {
  int fullReads = 0;
  @override
  Future<List<Patient>> getPatients() async {
    fullReads++;
    throw StateError('full Patient must not be loaded by restricted search');
  }

  @override
  Future<Patient?> getPatient(String id) async {
    fullReads++;
    throw StateError('no profile permission');
  }

  @override
  Future<List<PatientVisit>> getVisits(String id) async {
    fullReads++;
    throw StateError('no visits');
  }

  @override
  Future<List<PatientAppointment>> getAppointments() async {
    fullReads++;
    throw StateError('no appointments');
  }
}

void main() {
  sqfliteFfiInit();
  test(
    'restricted candidate contract has exactly the four permitted data fields',
    () async {
      final source = await File(
        'lib/features/training/domain/training_repository.dart',
      ).readAsString();
      final contract = source
          .split('class IdentityCandidate {')[1]
          .split('class TrainingBranch')[0];
      final declarations = RegExp(
        r'final\s+([\w?]+)\s+(\w+)\s*;',
      ).allMatches(contract).map((m) => '${m[1]} ${m[2]}').toList();
      expect(declarations, [
        'String name',
        'String reference',
        'int? birthYear',
        'String? phoneLastFour',
      ]);
      expect(candidate, isNot(isA<Patient>()));
    },
  );

  test(
    'SQL projection searches normalized private phone without returning full Patient data',
    () async {
      final directory = await Directory.systemTemp.createTemp('snowy_search_');
      final store = LocalDatabase(
        path: '${directory.path}/test.sqlite',
        factory: databaseFactoryFfi,
        syntheticTraining: true,
      );
      addTearDown(() async {
        await store.close();
        await directory.delete(recursive: true);
      });
      final patients = SqlitePatientRepository(store);
      final training = SqliteTrainingRepository(store);
      await training.selectBranch(
        (await training.branches()).singleWhere(
          (b) => b.id == 'training-branch',
        ),
      );
      final patient = await patients.create(
        PatientInput(
          fullName: 'مريم ٢',
          phone: '٠١٠ (١٢٣٤)-٥٦٧٨',
          dateOfBirth: DateTime(2000, 2, 29),
          address: 'SYNTHETIC PRIVATE ADDRESS',
        ),
      );
      for (final query in [
        '0101234',
        '٠١٠١٢٣٤',
        '1234-567',
        '(١٢٣٤) ٥٦٧',
        'مريم 2',
        patient.fileNumber.toLowerCase(),
      ]) {
        final result = (await training.searchLocal(query)).single;
        expect(result.name, 'مريم ٢', reason: query);
        expect(result.reference, patient.fileNumber);
        expect(result.birthYear, 2000);
        expect(result.phoneLastFour, '5678');
      }
      expect(await training.searchLocal("' OR 1=1 --"), isEmpty);
      expect(await training.searchLocal('---'), isEmpty);
      expect((await patients.getPatient(patient.id))!.phone, '٠١٠ (١٢٣٤)-٥٦٧٨');
      final unknown = (await training.searchLocal('SN-1001')).single;
      expect(unknown.birthYear, isNull);
      await store.close();
      expect((await training.selectedBranch())!.id, 'training-branch');
      expect(
        (await training.searchLocal(patient.fileNumber)).single.phoneLastFour,
        '5678',
      );
    },
  );

  test(
    'staged restricted SQL preserves all digit sets, phone masking and scope',
    () async {
      final store = LocalDatabase(
        path: inMemoryDatabasePath,
        factory: databaseFactoryFfi,
        syntheticTraining: true,
      );
      addTearDown(store.close);
      final db = await store.database;
      final id = 'synthetic-parser-regression';
      const phone = '+٠١٢٣٤٥٦٧٨٩\t(۰۱۲)\n-۳۴\r';
      await db.insert('patients', {
        'id': id,
        'file_number': 'TEST-۰۱۲۳۴۵۶۷۸۹',
        'full_name': 'تدريب ٠١٢٣٤٥٦٧٨٩',
        'phone': phone,
        'created_at': '2040-01-01T00:00:00Z',
        'updated_at': '2040-01-01T00:00:00Z',
        'is_archived': 0,
      });
      final repo = SqliteTrainingRepository(store);
      for (final q in [
        'تدريب 0123456789',
        'TEST-0123456789',
        '+0123456789(012)-34',
      ]) {
        final row = (await repo.projectLocal(db, q)).single;
        expect(row.phoneLastFour, '1234');
        expect(row.reference, 'TEST-۰۱۲۳۴۵۶۷۸۹');
        expect(row.birthYear, isNull);
        expect(await repo.projectLocal(db, q, syntheticOnly: true), isEmpty);
      }
      expect(
        (await db.query(
          'patients',
          columns: ['phone'],
          where: 'id = ?',
          whereArgs: [id],
        )).single['phone'],
        phone,
      );
      expect(await repo.projectLocal(db, "' OR 1=1 --"), isEmpty);
    },
  );

  test(
    'candidate Cubit discards stale requests, clears selections and supports retry',
    () async {
      final repo = TrainingFake()..controlled = true;
      final cubit = CandidateSearchCubit(repo);
      addTearDown(cubit.close);
      final first = cubit.search('first');
      final second = cubit.search('second');
      repo.requests['second']!.complete([candidate]);
      await second;
      cubit.choose(candidate);
      expect(cubit.state.selected, candidate);
      repo.requests['first']!.complete([]);
      await first;
      expect(cubit.state.query, 'second');
      expect(cubit.state.selected, candidate);
      repo.controlled = false;
      repo.fail = true;
      await cubit.search('retry');
      expect(cubit.state.status, CandidateStatus.error);
      expect(cubit.state.selected, isNull);
      expect(cubit.state.results, isEmpty);
      repo.fail = false;
      await cubit.search('retry');
      expect(cubit.state.results, [candidate]);
      await cubit.search('missing');
      expect(cubit.state.results, isEmpty);
    },
  );

  test(
    'branch bootstrap and selection errors do not claim a saved context',
    () async {
      final repo = TrainingFake()..selected = null;
      final cubit = TrainingCubit(repo);
      addTearDown(cubit.close);
      repo.fail = true;
      await cubit.load();
      expect(cubit.state.status, TrainingStatus.error);
      repo.fail = false;
      await cubit.load();
      expect(cubit.state.status, TrainingStatus.chooseBranch);
      repo.fail = true;
      await cubit.select(fixtureBranch);
      expect(cubit.state.status, TrainingStatus.error);
      expect(cubit.state.selected, isNull);
      repo.fail = false;
      await cubit.load();
      await cubit.select(fixtureBranch);
      expect(cubit.state.status, TrainingStatus.ready);
    },
  );

  for (final width in [390.0, 699.0, 700.0, 849.0, 850.0, 1100.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'restricted search RTL width=$width scale=$scale never preloads full objects or opens profile',
        (tester) async {
          tester.view.physicalSize = Size(width, 1000);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final repo = SearchOnlyPatients();
          final semantics = tester.ensureSemantics();
          try {
            await tester.pumpWidget(
              SnowyApp(repository: repo, trainingRepository: TrainingFake()),
            );
            await tester.pumpAndSettle();
            expect(
              find.text('تغطية الجهاز المحلي فقط — LOCAL COVERAGE ONLY'),
              findsOneWidget,
            );
            expect(
              Directionality.of(
                tester.element(find.text('بحث محلي محدود — تدريب فقط')),
              ),
              TextDirection.rtl,
            );
            await tester.scrollUntilVisible(
              find.text(candidate.name),
              200,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            await tester.tap(find.text(candidate.name));
            await tester.pumpAndSettle();
            expect(
              find.textContaining('الاختيار لا يؤكد الهوية'),
              findsOneWidget,
            );
            expect(find.text('تعديل بيانات المريض'), findsNothing);
            expect(repo.fullReads, 0);
            final tree = tester
                .getSemantics(find.byType(Scaffold).first)
                .toStringDeep(minLevel: DiagnosticLevel.info);
            expect(tree, contains('5678'));
            for (final secret in [
              '01012345678',
              '2000-02-29',
              'SYNTHETIC PRIVATE ADDRESS',
              'SYNTHETIC PRIVATE VISIT',
            ]) {
              expect(tree, isNot(contains(secret)));
            }
            expect(tester.takeException(), isNull);
          } finally {
            semantics.dispose();
          }
        },
      );
    }
  }

  testWidgets(
    'branch selection and explicit training-management boundary preserve old workflows',
    (tester) async {
      tester.view.physicalSize = const Size(1100, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final training = TrainingFake()..selected = null;
      await tester.pumpWidget(
        SnowyApp(
          repository: FakePatients(),
          allowLegacyHarness: true,
          trainingRepository: training,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.textContaining('مؤسسة تدريب صناعية — فرع تدريب صناعي'),
      );
      await tester.pumpAndSettle();
      expect(training.selected, fixtureBranch);
      final management = find.text(
        'إدارة بيانات التدريب الكاملة — المسار السابق',
      );
      await tester.ensureVisible(management);
      await tester.tap(management);
      await tester.pumpAndSettle();
      expect(find.text('إدارة بيانات التدريب الكاملة'), findsOneWidget);
      await tester.tap(find.text('فتح الإدارة التدريبية'));
      await tester.pumpAndSettle();
      expect(find.text('مريم أحمد'), findsOneWidget);
      await tester.tap(find.text('رجوع للبحث المحدود'));
      await tester.pumpAndSettle();
      expect(find.text('بحث محلي محدود — تدريب فقط'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
