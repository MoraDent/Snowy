import 'dart:convert';
import 'dart:io';
import 'package:snowy_clinic/features/patients/domain/patient_input.dart';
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
import '../training/training_backup.dart';
import 'package:snowy_clinic/features/training/data/sqlite_employee_usage_store.dart';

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
  test(
    'isolated reception enrolls ordinary synthetic input and moves only booked appointments',
    () async {
      final desk = session('reception');
      const input = PatientInput(
        fullName: 'New sample enrollment',
        phone: '01077123456',
      );
      final ordinary = SqliteRegistrationRepository(patients, session: desk);
      await expectLater(
        ordinary.prepare('unapproved', input, manualSyntheticCase),
        throwsA(isA<RegistrationFailure>()),
      );
      final reg = SqliteRegistrationRepository(
        patients,
        session: desk,
        isolatedReception: true,
      );
      expect(
        (await reg.prepare('old-hold', input, 'unconfigured')).status,
        'held',
      );
      expect(
        (await reg.prepare('manual', input, manualSyntheticCase)).status,
        'ready',
      );
      final saved = await reg.complete('manual');
      expect(saved.status, 'committed');
      expect(
        (await reg.complete('manual')).resultReference,
        saved.resultReference,
      );
      expect((await reg.complete('old-hold')).status, 'held');
      expect(
        (await reg.prepare(
          'duplicate',
          const PatientInput(
            fullName: 'Other synthetic record',
            phone: '01077123456',
          ),
          manualSyntheticCase,
        )).status,
        'held',
      );
      SqliteSchedulingRepository scheduler(TrainingSession s) =>
          SqliteSchedulingRepository(
            patients,
            s,
            isolatedReception: true,
            grants: SchedulingGrants(
              actorId: s.actorId,
              branches: {branch},
              book: true,
              reschedule: true,
              cancel: true,
              arrive: true,
            ),
          );
      final repo = scheduler(desk);
      await repo.execute(
        SchedulingCommand(
          id: 'new-book',
          action: 'book',
          branchId: branch,
          doctorId: 'doctor-b',
          reference: saved.resultReference,
          start: DateTime(2040, 1, 2, 10),
          minutes: 30,
        ),
      );
      SchedulingCommand move(String id, int hour) => SchedulingCommand(
        id: id,
        action: 'reschedule',
        branchId: branch,
        bookingId: 'new-book',
        doctorId: 'doctor-a',
        start: DateTime(2040, 1, 2, hour),
        minutes: 30,
      );
      await expectLater(
        repo.execute(move('conflict', 9)),
        throwsA(isA<BookingFailure>()),
      );
      await expectLater(
        repo.execute(move('closed', 7)),
        throwsA(isA<BookingFailure>()),
      );
      final next = move('valid', 11);
      await expectLater(
        scheduler(
          session('reception', selected: 'training-branch-b'),
        ).execute(next),
        throwsA(isA<BookingFailure>()),
      );
      await expectLater(
        scheduler(doctor).execute(next),
        throwsA(isA<BookingFailure>()),
      );
      await repo.execute(next);
      await repo.execute(next);
      await expectLater(
        repo.execute(
          SchedulingCommand(
            id: 'cancel-denied',
            action: 'cancel',
            branchId: branch,
            bookingId: 'new-book',
            expectedRevision: 1,
          ),
        ),
        throwsA(isA<BookingFailure>()),
      );
      await repo.execute(
        SchedulingCommand(
          id: 'checked-in',
          action: 'arrive',
          branchId: branch,
          bookingId: 'new-book',
          expectedRevision: 1,
        ),
      );
      await expectLater(
        repo.execute(
          SchedulingCommand(
            id: 'late-change',
            action: 'reschedule',
            branchId: branch,
            bookingId: 'new-book',
            doctorId: 'doctor-b',
            start: DateTime(2040, 1, 2, 10),
            minutes: 30,
            expectedRevision: 2,
          ),
        ),
        throwsA(isA<BookingFailure>()),
      );
    },
  );
  tearDown(() async {
    await clinical.close();
    await patients.close();
    await dir.delete(recursive: true);
  });
  test(
    'partial draft update retains acknowledged fields and explicit clearing survives reopen',
    () async {
      await clinical.openVisit(grant(VisitAction.open));
      await clinical.writeVisit(grant(VisitAction.save), 0, {
        NoteField.exam: 'Synthetic exam',
        NoteField.notes: 'Temporary note',
      }, complete: false);
      await clinical.writeVisit(grant(VisitAction.save), 1, {
        NoteField.notes: '',
      }, complete: false);
      await clinical.close();
      final reopened = ClinicalTrainingStore(patients);
      addTearDown(reopened.close);
      final scoped = reopened.grant(
        doctor,
        branch,
        ref,
        'book',
        VisitAction.open,
      );
      final row = await reopened.openVisit(scoped);
      final content = jsonDecode(row['content'] as String) as Map;
      expect(content['exam'], 'Synthetic exam');
      expect(content['notes'], '');
      expect(row['revision'], 2);
    },
  );
  test('Omar starts and resumes only his assigned arrived encounter', () async {
    final desk = session('reception');
    final omar = session(TrainingSession.omarActor);
    final repo = SqliteSchedulingRepository(
      patients,
      desk,
      grants: SchedulingGrants(
        actorId: 'reception',
        branches: {branch},
        book: true,
        arrive: true,
      ),
    );
    await repo.execute(
      SchedulingCommand(
        id: 'omar-book',
        action: 'book',
        branchId: branch,
        doctorId: 'doctor-b',
        reference: ref,
        start: DateTime(2040, 1, 2, 10),
        minutes: 45,
      ),
    );
    TrainingVisitGrant omarGrant(VisitAction action) =>
        clinical.grant(omar, branch, ref, 'omar-book', action);
    await expectLater(
      clinical.openVisit(omarGrant(VisitAction.open)),
      throwsStateError,
    );
    await repo.execute(
      SchedulingCommand(
        id: 'omar-arrival',
        action: 'arrive',
        branchId: branch,
        bookingId: 'omar-book',
      ),
    );
    await expectLater(
      clinical.openVisit(
        clinical.grant(doctor, branch, ref, 'omar-book', VisitAction.open),
      ),
      throwsStateError,
    );
    await expectLater(
      clinical.openVisit(
        clinical.grant(omar, branch, ref, 'book', VisitAction.open),
      ),
      throwsStateError,
    );
    expect(
      () => clinical.grant(desk, branch, ref, 'omar-book', VisitAction.open),
      throwsStateError,
    );
    expect(
      (await clinical.openVisit(omarGrant(VisitAction.open)))['doctor'],
      'doctor-b',
    );
    await clinical.writeVisit(omarGrant(VisitAction.save), 0, {
      NoteField.exam: 'Synthetic molar exam',
    }, complete: false);
    expect(
      (await clinical.openVisit(omarGrant(VisitAction.open)))['content'],
      contains('Synthetic molar exam'),
    );
    expect((await clinical.activitySummary(omar))['active'], 1);
    expect((await clinical.activitySummary(doctor))['active'], 0);
  });

  test(
    'branch dashboard uses actual arrivals and encounters with role-specific counts',
    () async {
      final desk = session('reception');
      final scheduled = DateTime(2040, 1, 2);
      final before = await clinical.activitySummary(desk, day: scheduled);
      expect(before, {'appointments': 1, 'waiting': 1, 'registered': 0});
      expect((await clinical.activitySummary(desk))['registered'], 1);
      await clinical.openVisit(grant(VisitAction.open));
      final active = await clinical.activitySummary(doctor, day: scheduled);
      expect(active, {
        'appointments': 1,
        'waiting': 0,
        'active': 1,
        'completed': 0,
        'pending': 0,
      });
      await expectLater(
        clinical.activitySummary(session('observer')),
        throwsStateError,
      );
      await expectLater(
        clinical.activitySummary(
          session('reception', selected: 'training-branch-b'),
        ),
        throwsStateError,
      );
      await clinical.writeVisit(grant(VisitAction.complete), 0, {
        NoteField.complaint: 'synthetic',
        NoteField.exam: 'synthetic',
        NoteField.diagnosis: 'synthetic',
      }, complete: true);
      expect((await clinical.activitySummary(doctor))['completed'], 1);
    },
  );
  test(
    'Windows protected backup restores an isolated verified snapshot and rejects tampering',
    () async {
      const selected = TrainingBranch(
        organizationId: TrainingSession.trainingOrganization,
        id: branch,
        organizationName: 'Training',
        name: 'Training branch',
      );
      final usage = SqliteEmployeeUsageStore(
        installation: patients,
        resolvePath: () async => '${patients.path}.employee-usage.sqlite',
        eligibleBranches: () async => [selected],
        factory: databaseFactoryFfi,
      );
      addTearDown(usage.close);
      await usage.initialize(DateTime.now());
      await usage.confirmContext(selected, DateTime.now());
      final row = await clinical.openVisit(grant(VisitAction.open));
      final service = TrainingArchives(clinical);
      final finance = session(TrainingLedger.manager);
      for (final c in [
        const TreatmentCommand(
          'plan',
          VisitAction.createPlan,
          'plan',
          label: 'Synthetic plan',
        ),
        const TreatmentCommand(
          'add',
          VisitAction.addItem,
          'plan',
          item: 'item',
          label: 'Synthetic procedure',
          estimate: 2000,
        ),
        const TreatmentCommand(
          'done',
          VisitAction.progressItem,
          'plan',
          item: 'item',
          status: 'completed',
        ),
      ]) {
        await clinical.applyTreatment(grant(c.action), c);
      }
      for (final c in [
        const LedgerCommand(
          LedgerAction.invoice,
          id: 'bill',
          item: 'item',
          amount: 1500,
        ),
        const LedgerCommand(
          LedgerAction.payment,
          id: 'paid',
          item: 'item',
          amount: 500,
        ),
      ]) {
        await clinical.ledger(clinical.ledgerGrant(finance, c));
      }
      expect(
        () => service.confirm(doctor, ArchiveAction.backup),
        throwsStateError,
      );
      final backup = service.confirm(finance, ArchiveAction.backup);
      final id = await service.run(backup);
      await expectLater(service.run(backup), throwsStateError);
      await clinical.writeVisit(grant(VisitAction.save), 0, {
        NoteField.notes: 'later synthetic note',
      }, complete: false);
      final restored = await service.run(
        service.confirm(finance, ArchiveAction.restore, snapshot: id),
      );
      expect(restored, isNot(dir.path));
      final recovered = await databaseFactoryFfi.openDatabase(
        '$restored/${TrainingArchives.clinical}',
        options: OpenDatabaseOptions(readOnly: true),
      );
      try {
        expect((await recovered.query('ledger')).length, 2);
        expect((await recovered.query('invoices')).single['amount'], 1500);
        expect((await recovered.query('treatment_events')).length, 3);
        expect(
          (await recovered.query('encounters')).single['content'],
          row['content'],
        );
      } finally {
        await recovered.close();
      }
      expect(
        (await clinical.openVisit(grant(VisitAction.open)))['content'],
        contains('later synthetic note'),
      );
      final archive = Directory('${dir.path}/training-backups');
      expect(await archive.list().length, 2);
      final sealed = File(
        '${archive.path}/$id/${TrainingArchives.clinical}.dpapi',
      );
      final bytes = await sealed.readAsBytes();
      bytes[bytes.length ~/ 2] ^= 1;
      await sealed.writeAsBytes(bytes, flush: true);
      await expectLater(
        service.run(
          service.confirm(finance, ArchiveAction.restore, snapshot: id),
        ),
        throwsStateError,
      );
      expect(
        await dir
            .list()
            .where((e) => e.path.contains('verified-restore-'))
            .length,
        1,
      );
    },
    skip: !Platform.isWindows,
  );
  test(
    'reception closes a completed visit once while a balance is outstanding',
    () async {
      final desk = session('reception'),
          manager = session(TrainingLedger.manager);
      Future<AdministrativeState> close(TrainingSession s) =>
          clinical.closeAdministratively(s, branch, 'book', ref);
      await clinical.openVisit(grant(VisitAction.open));
      await expectLater(close(desk), throwsStateError);
      for (final c in [
        const TreatmentCommand(
          'plan',
          VisitAction.createPlan,
          'plan',
          label: 'Training',
        ),
        const TreatmentCommand(
          'add',
          VisitAction.addItem,
          'plan',
          item: 'item',
          label: 'Training procedure',
        ),
        const TreatmentCommand(
          'done',
          VisitAction.progressItem,
          'plan',
          item: 'item',
          status: 'completed',
        ),
      ]) {
        await clinical.applyTreatment(grant(c.action), c);
      }
      await clinical.ledger(
        clinical.ledgerGrant(
          manager,
          const LedgerCommand(
            LedgerAction.invoice,
            id: 'bill',
            item: 'item',
            amount: 7500,
          ),
        ),
      );
      // Reopen the previous synthetic sidecar with an outstanding invoice.
      await clinical.close();
      final legacy = await databaseFactoryFfi.openDatabase(
        '${dir.path}/synthetic-visits.sqlite',
      );
      try {
        await legacy.transaction((tx) async {
          await tx.execute('DROP TABLE administrative_closures');
          await tx.execute('PRAGMA user_version=3');
        });
      } finally {
        await legacy.close();
      }
      await clinical.writeVisit(grant(VisitAction.complete), 0, {
        NoteField.complaint: 'synthetic',
        NoteField.exam: 'synthetic',
        NoteField.diagnosis: 'synthetic',
      }, complete: true);
      await expectLater(close(doctor), throwsStateError);
      await expectLater(close(manager), throwsStateError);
      await expectLater(
        close(session('reception', selected: 'training-branch-b')),
        throwsStateError,
      );
      expect(
        await clinical.administrativeState(desk, branch, 'book', ref),
        AdministrativeState.ready,
      );
      expect(await Future.wait([close(desk), close(desk)]), [
        AdministrativeState.closed,
        AdministrativeState.closed,
      ]);
      await clinical.close();
      expect(
        await clinical.administrativeState(desk, branch, 'book', ref),
        AdministrativeState.closed,
      );
      final balances = await clinical.ledger(
        clinical.ledgerGrant(manager, const LedgerCommand(LedgerAction.read)),
      );
      expect(balances['accounts']!.single['balance'], 7500);
      final db = await databaseFactoryFfi.openDatabase(
        '${dir.path}/synthetic-visits.sqlite',
      );
      expect(
        (await db.query('administrative_closures')).single['employee'],
        'reception',
      );
      expect(
        (await clinical.history(
          grant(VisitAction.history),
        )).single['completed'],
        isNotNull,
      );
    },
  );
  test('v1 encounter and audit survive the treatment-plan migration', () async {
    final db = await databaseFactoryFfi.openDatabase(
      '${dir.path}/synthetic-visits.sqlite',
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute('''CREATE TABLE encounters(booking TEXT PRIMARY KEY,
          patient TEXT NOT NULL,branch TEXT NOT NULL,doctor TEXT NOT NULL,
          organization TEXT NOT NULL,started TEXT NOT NULL,completed TEXT,
          revision INTEGER NOT NULL,content TEXT NOT NULL)''');
          await db.execute(
            '''CREATE TABLE events(id INTEGER PRIMARY KEY,
          booking TEXT NOT NULL REFERENCES encounters(booking),action TEXT NOT NULL,
          employee TEXT NOT NULL,revision INTEGER NOT NULL,at TEXT NOT NULL)''',
          );
        },
      ),
    );
    final source = await patients.database;
    final patient = (await source.query(
      'training_bookings',
      columns: ['patient_id'],
      where: 'operation_id=?',
      whereArgs: ['book'],
    )).single;
    await db.insert('encounters', {
      'booking': 'book',
      'patient': patient['patient_id'],
      'branch': branch,
      'doctor': ClinicalTrainingStore.doctor,
      'organization': doctor.organizationId,
      'started': '2040-01-02T09:00:00Z',
      'revision': 7,
      'content': '{"notes":"legacy synthetic note"}',
    });
    await db.insert('events', {
      'booking': 'book',
      'action': 'saved',
      'employee': doctor.actorId,
      'revision': 7,
      'at': '2040-01-02T09:00:00Z',
    });
    await db.close();
    final row = await clinical.openVisit(grant(VisitAction.open));
    expect(row['revision'], 7);
    expect(row['content'], contains('legacy synthetic note'));
    expect(row['plans'], isEmpty);
    await clinical.close();
    final migrated = await databaseFactoryFfi.openDatabase(
      '${dir.path}/synthetic-visits.sqlite',
    );
    try {
      expect(await migrated.getVersion(), 4);
      expect(
        await migrated.query('events', where: 'action=?', whereArgs: ['saved']),
        hasLength(1),
      );
      expect(await migrated.rawQuery('PRAGMA foreign_key_check'), isEmpty);
    } finally {
      await migrated.close();
    }
  });
  test(
    'v2 plans and completion events survive the finance migration',
    () async {
      await clinical.openVisit(grant(VisitAction.open));
      for (final c in [
        const TreatmentCommand(
          'plan',
          VisitAction.createPlan,
          'plan',
          label: 'Prior plan',
        ),
        const TreatmentCommand(
          'add',
          VisitAction.addItem,
          'plan',
          item: 'item',
          label: 'Prior procedure',
        ),
        const TreatmentCommand(
          'done',
          VisitAction.progressItem,
          'plan',
          item: 'item',
          status: 'completed',
        ),
      ]) {
        await clinical.applyTreatment(grant(c.action), c);
      }
      await clinical.close();
      final prior = await databaseFactoryFfi.openDatabase(
        '${dir.path}/synthetic-visits.sqlite',
      );
      // Reconstruct the previous sidecar schema only in this isolated fixture.
      await prior.transaction((tx) async {
        for (final table in [
          'administrative_closures',
          'ledger',
          'invoices',
          'prices',
          'finance_settings',
        ]) {
          await tx.execute('DROP TABLE $table');
        }
        await tx.execute('PRAGMA user_version=2');
      });
      await prior.close();
      final data = await clinical.ledger(
        clinical.ledgerGrant(
          session(TrainingLedger.manager),
          const LedgerCommand(LedgerAction.read),
        ),
      );
      expect(data['ready']!.single['description'], 'Prior procedure');
      expect(data['history'], isEmpty);
      expect(
        (await clinical.openVisit(grant(VisitAction.open)))['plans'],
        hasLength(1),
      );
    },
  );
  test(
    'manager ledger separates charges, collections and protected adjustments',
    () async {
      final manager = session(TrainingLedger.manager);
      Future<Map<String, List<VisitRow>>> post(
        LedgerCommand c, {
        bool confirmed = false,
      }) => clinical.ledger(
        clinical.ledgerGrant(manager, c, confirmed: confirmed),
      );
      await clinical.openVisit(grant(VisitAction.open));
      for (final c in [
        const TreatmentCommand(
          'p',
          VisitAction.createPlan,
          'p',
          label: 'Training plan',
        ),
        const TreatmentCommand(
          'i',
          VisitAction.addItem,
          'p',
          item: 'i',
          label: 'Training item',
          estimate: 100,
        ),
        const TreatmentCommand(
          'd',
          VisitAction.progressItem,
          'p',
          item: 'i',
          status: 'completed',
        ),
      ]) {
        await clinical.applyTreatment(grant(c.action), c);
      }
      const invoice = LedgerCommand(
        LedgerAction.invoice,
        id: 'charge',
        item: 'i',
        amount: 12500,
      );
      const pay = LedgerCommand(
        LedgerAction.payment,
        id: 'partial',
        item: 'i',
        amount: 5000,
      );
      const read = LedgerCommand(LedgerAction.read);
      expect(() => clinical.ledgerGrant(doctor, read), throwsStateError);
      await expectLater(
        clinical.ledger(
          clinical.ledgerGrant(
            session(TrainingLedger.manager, selected: 'training-branch-b'),
            read,
          ),
        ),
        throwsStateError,
      );
      await post(invoice);
      await post(invoice);
      await post(pay);
      expect((await post(pay))['accounts']!.single['balance'], 7500);
      const refund = LedgerCommand(
        LedgerAction.refund,
        id: 'refund',
        item: 'i',
        amount: 200,
        reference: 'partial',
        label: 'Synthetic refund',
      );
      expect(() => clinical.ledgerGrant(manager, refund), throwsStateError);
      expect(
        (await post(refund, confirmed: true))['accounts']!.single['balance'],
        7700,
      );
      await expectLater(
        post(
          const LedgerCommand(
            LedgerAction.payment,
            id: 'excess',
            item: 'i',
            amount: 7701,
          ),
        ),
        throwsStateError,
      );
      await post(
        const LedgerCommand(
          LedgerAction.payment,
          id: 'final',
          item: 'i',
          amount: 7700,
        ),
      );
      await clinical.close();
      final snapshot = await post(read);
      expect(snapshot['history'], hasLength(4));
      expect(snapshot['accounts']!.single['balance'], 0);
      final revoked = clinical.ledgerGrant(manager, read);
      manager.loseContext();
      await expectLater(clinical.ledger(revoked), throwsStateError);
    },
  );
  test(
    'patient plans survive reopen, estimates stay separate and retry records one performed tooth',
    () async {
      await clinical.openVisit(grant(VisitAction.open));
      Future<VisitRow> apply(TreatmentCommand c) =>
          clinical.applyTreatment(grant(c.action), c);
      for (final id in ['plan1', 'plan2']) {
        await apply(
          TreatmentCommand(
            id,
            VisitAction.createPlan,
            id,
            label: 'Synthetic plan',
          ),
        );
      }
      const add = TreatmentCommand(
        'add',
        VisitAction.addItem,
        'plan1',
        item: 'item',
        label: 'Synthetic procedure',
        tooth: 16,
        surface: 'O',
        estimate: 12550,
      );
      await apply(add);
      await apply(add);
      await apply(
        const TreatmentCommand(
          'start',
          VisitAction.progressItem,
          'plan1',
          item: 'item',
          status: 'ongoing',
        ),
      );
      const done = TreatmentCommand(
        'done',
        VisitAction.progressItem,
        'plan1',
        item: 'item',
        status: 'completed',
      );
      await apply(done);
      await clinical.close();
      final row = await apply(done);
      expect((row['plans'] as List).length, 2);
      expect(
        RegExp('treatmentItem').allMatches(row['content'] as String).length,
        1,
      );
      await expectLater(
        apply(
          const TreatmentCommand(
            'again',
            VisitAction.progressItem,
            'plan1',
            item: 'item',
            status: 'completed',
          ),
        ),
        throwsStateError,
      );
      await expectLater(
        apply(
          const TreatmentCommand(
            'add',
            VisitAction.addItem,
            'plan2',
            item: 'item',
            label: 'changed',
          ),
        ),
        throwsStateError,
      );
    },
  );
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
