import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/registration/data/sqlite_registration_repository.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import 'package:snowy_clinic/features/scheduling/sqlite_scheduling_repository.dart';
import 'package:snowy_clinic/features/scheduling/scheduling_repository.dart';
import 'package:snowy_clinic/features/training/domain/training_session.dart';
import 'package:snowy_clinic/features/training/domain/training_authorization.dart';
import '../training/clinical_store.dart';
import '../training/tooth_entry.dart';

void main() {
  sqfliteFfiInit();
  late LocalDatabase patients;
  late ClinicalTrainingStore clinical;
  late Directory dir;
  late String ref;
  late Duration elapsed;
  const branch = TrainingSession.primaryBranch;
  TrainingSession session(String actor, {String selected = branch}) =>
      TrainingSession.daily(
        actor,
        organizationId: TrainingSession.trainingOrganization,
        branchId: selected,
        installation: patients,
      );
  late TrainingSession doctor;
  TrainingVisitGrant grant(VisitAction action) =>
      clinical.grant(doctor, branch, ref, 'book', action);
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('snowy_clinical_');
    patients = LocalDatabase(
      path: '${dir.path}/synthetic-clinic.sqlite',
      factory: databaseFactoryFfi,
      syntheticTraining: true,
    );
    elapsed = Duration.zero;
    clinical = ClinicalTrainingStore(patients, elapsed: () => elapsed);
    doctor = session(ClinicalTrainingStore.employee);
    final desk = session('reception');
    final reg = SqliteRegistrationRepository(patients, session: desk);
    await reg.selectBranch((await reg.branches()).single);
    final fixture = TrainingEvidenceFixture.cases.first;
    await reg.prepare('register', fixture.input, fixture.id);
    ref = (await reg.complete('register')).resultReference!;
    final schedule = SqliteSchedulingRepository(
      patients,
      desk,
      grants: SchedulingGrants(
        actorId: 'reception',
        branches: {branch},
        book: true,
        arrive: true,
      ),
    );
    await schedule.execute(
      SchedulingCommand(
        id: 'book',
        action: 'book',
        branchId: branch,
        doctorId: 'doctor-a',
        reference: ref,
        start: DateTime(2040, 1, 2, 9),
        minutes: 30,
      ),
    );
    await schedule.execute(
      SchedulingCommand(
        id: 'arrival',
        action: 'arrive',
        branchId: branch,
        bookingId: 'book',
      ),
    );
  });
  tearDown(() async {
    await clinical.close();
    await patients.close();
    await dir.delete(recursive: true);
  });
  test(
    'one encounter per booking, revisioned draft, reopen, completion and immutable history',
    () async {
      final starts = await Future.wait([
        clinical.openVisit(grant(VisitAction.open)),
        clinical.openVisit(grant(VisitAction.open)),
      ]);
      expect(starts.first['started'], starts.last['started']);
      final notes = {
        for (final f in NoteField.values) f: 'synthetic ${f.name}',
      };
      await clinical.writeVisit(
        grant(VisitAction.save),
        0,
        notes,
        complete: false,
      );
      await expectLater(
        clinical.writeVisit(grant(VisitAction.save), 0, {}, complete: false),
        throwsStateError,
      );
      await clinical.close();
      clinical = ClinicalTrainingStore(patients);
      final resumed = await clinical.openVisit(grant(VisitAction.open));
      expect(resumed['revision'], 1);
      expect(resumed['content'], contains('synthetic allergies'));
      await expectLater(
        clinical.writeVisit(grant(VisitAction.complete), 1, {}, complete: true),
        throwsFormatException,
      );
      await clinical.writeVisit(
        grant(VisitAction.complete),
        1,
        notes,
        complete: true,
      );
      final history = await clinical.history(grant(VisitAction.history));
      expect(history.single['completed'], isNotNull);
      expect(history.single['content'], resumed['content']);
      await expectLater(
        clinical.writeVisit(grant(VisitAction.save), 2, {}, complete: false),
        throwsStateError,
      );
      final db = await databaseFactoryFfi.openDatabase(
        '${dir.path}/synthetic-visits.sqlite',
      );
      expect((await db.query('events', where: "action='started'")).length, 1);
      expect((await db.query('events', where: "action='completed'")).length, 1);
    },
  );
  test(
    'FDI records remain linked to their encounter and retain ordered history',
    () async {
      await clinical.openVisit(grant(VisitAction.open));
      const finding = ToothEntry(
        16,
        'O',
        ChartKind.existing,
        'synthetic finding',
      );
      const procedure = ToothEntry(
        16,
        'O',
        ChartKind.performed,
        'synthetic procedure',
      );
      await expectLater(
        clinical.writeVisit(
          grant(VisitAction.save),
          0,
          {},
          complete: false,
          finding: const ToothEntry(
            11,
            'O',
            ChartKind.planned,
            'invalid anterior surface',
          ),
        ),
        throwsFormatException,
      );
      await clinical.writeVisit(
        grant(VisitAction.save),
        0,
        {},
        complete: false,
        finding: finding,
      );
      final row = await clinical.writeVisit(
        grant(VisitAction.complete),
        1,
        {
          NoteField.complaint: 'synthetic',
          NoteField.exam: 'synthetic',
          NoteField.diagnosis: 'synthetic',
        },
        complete: true,
        finding: procedure,
      );
      await clinical.close();
      final history = await clinical.history(grant(VisitAction.history));
      expect(history.single['content'], row['content']);
      expect(history.single['content'], contains('synthetic finding'));
      expect(history.single['content'], contains('synthetic procedure'));
      expect(
        const ToothEntry(
          55,
          'O',
          ChartKind.planned,
          'synthetic',
        ).encode()['tooth'],
        55,
      );
    },
  );
  test(
    'clinical simulation rejects wrong subject, branch, resource, operation, replay and expired or revoked grants',
    () async {
      expect(
        () => clinical.grant(
          session('reception'),
          branch,
          ref,
          'book',
          VisitAction.save,
        ),
        throwsStateError,
      );
      expect(
        () => clinical.grant(
          session(
            ClinicalTrainingStore.employee,
            selected: 'training-branch-b',
          ),
          branch,
          ref,
          'book',
          VisitAction.open,
        ),
        throwsStateError,
      );
      await expectLater(
        clinical.openVisit(
          clinical.grant(doctor, branch, 'other', 'book', VisitAction.open),
        ),
        throwsStateError,
      );
      await expectLater(
        clinical.openVisit(
          clinical.grant(doctor, branch, ref, 'other', VisitAction.open),
        ),
        throwsStateError,
      );
      await expectLater(
        clinical.openVisit(grant(VisitAction.save)),
        throwsStateError,
      );
      final once = grant(VisitAction.open);
      await clinical.openVisit(once);
      await expectLater(clinical.openVisit(once), throwsStateError);
      final stale = grant(VisitAction.open);
      elapsed = ClinicalTrainingStore.lifetime;
      await expectLater(clinical.openVisit(stale), throwsStateError);
      final revoked = grant(VisitAction.open);
      doctor.invalidateAuthorization();
      await expectLater(clinical.openVisit(revoked), throwsStateError);
    },
  );
  test(
    'normal authorization gate refuses clinical operations and normal runner excludes simulation',
    () async {
      expect(
        TrainingAuthorization.evaluate(
          session: doctor,
          operation: TrainingOperation.clinicalApprove,
          actorId: doctor.actorId,
          organizationId: doctor.organizationId,
          branchId: branch,
          installation: patients,
          trainingConfigured: true,
          revision: doctor.revision,
          permitted: true,
        ),
        AuthorizationDenial.protectedOperation,
      );
      if (Platform.isWindows) {
        Future<int> check(String entry) async =>
            (await Process.run('powershell', [
              '-NoProfile',
              '-ExecutionPolicy',
              'Bypass',
              '-File',
              'windows/check_training_boundary.ps1',
              '-Root',
              Directory.current.path,
              '-Entry',
              entry,
            ])).exitCode;
        expect(await check('lib/main.dart'), 0);
        expect(await check('training/main.dart'), isNot(0));
      }
    },
  );
}
