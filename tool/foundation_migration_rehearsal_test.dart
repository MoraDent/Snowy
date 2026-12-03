import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/registration/data/sqlite_registration_repository.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import 'package:snowy_clinic/features/scheduling/scheduling_repository.dart';
import 'package:snowy_clinic/features/scheduling/sqlite_scheduling_repository.dart';
import 'package:snowy_clinic/features/training/domain/training_session.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../test/fixtures/historical_database.dart';
import '../training/clinical_store.dart';

typedef SourceRow = (String, String, Map<String, Object?>);

void main() {
  sqfliteFfiInit();
  test(
    'source-to-manifest rehearsal preserves patient, clinical, financial and legacy links',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'snowy_canonical_rehearsal_',
      );
      addTearDown(() => dir.delete(recursive: true));
      final store = LocalDatabase(
        path: '${dir.path}/synthetic-clinic.sqlite',
        factory: databaseFactoryFfi,
        syntheticTraining: true,
      );
      final clinical = ClinicalTrainingStore(store);
      addTearDown(store.close);
      addTearDown(clinical.close);
      const branch = TrainingSession.primaryBranch;
      TrainingSession session(String actor) => TrainingSession.daily(
        actor,
        organizationId: TrainingSession.trainingOrganization,
        branchId: branch,
        installation: store,
      );
      final reception = session('reception');
      final registration = SqliteRegistrationRepository(
        store,
        session: reception,
      );
      await registration.selectBranch((await registration.branches()).single);
      final fixture = TrainingEvidenceFixture.cases.first;
      await registration.prepare(
        'manifest-register',
        fixture.input,
        fixture.id,
      );
      final reference = (await registration.complete(
        'manifest-register',
      )).resultReference!;
      final repo = SqliteSchedulingRepository(
        store,
        reception,
        grants: SchedulingGrants(
          actorId: reception.actorId,
          branches: const {branch},
          book: true,
          arrive: true,
        ),
      );
      await repo.execute(
        SchedulingCommand(
          id: 'manifest-book',
          action: 'book',
          branchId: branch,
          reference: reference,
          doctorId: 'doctor-a',
          start: DateTime(2040, 1, 2, 9),
          minutes: 30,
        ),
      );
      await repo.execute(
        SchedulingCommand(
          id: 'manifest-arrival',
          action: 'arrive',
          branchId: branch,
          bookingId: 'manifest-book',
        ),
      );
      final clinician = session(ClinicalTrainingStore.employee);
      TrainingVisitGrant grant(VisitAction action) =>
          clinical.grant(clinician, branch, reference, 'manifest-book', action);
      await clinical.openVisit(grant(VisitAction.open));
      await clinical.writeVisit(grant(VisitAction.save), 0, {
        NoteField.exam: 'Synthetic retained draft',
      }, complete: false);
      for (final cmd in const [
        TreatmentCommand(
          'plan-event',
          VisitAction.createPlan,
          'p',
          label: 'Synthetic plan',
        ),
        TreatmentCommand(
          'item-event',
          VisitAction.addItem,
          'p',
          item: 'i',
          label: 'Synthetic item',
          estimate: 20000,
        ),
        TreatmentCommand(
          'done-event',
          VisitAction.progressItem,
          'p',
          item: 'i',
          status: 'completed',
        ),
      ]) {
        await clinical.applyTreatment(grant(cmd.action), cmd);
      }
      final manager = session(TrainingLedger.manager);
      for (final cmd in const [
        LedgerCommand(
          LedgerAction.invoice,
          id: 'charge',
          item: 'i',
          amount: 20000,
        ),
        LedgerCommand(
          LedgerAction.payment,
          id: 'payment',
          item: 'i',
          amount: 7500,
        ),
        LedgerCommand(
          LedgerAction.refund,
          id: 'refund',
          item: 'i',
          amount: 500,
          reference: 'payment',
          label: 'Synthetic refund',
        ),
      ]) {
        await clinical.ledger(
          clinical.ledgerGrant(manager, cmd, confirmed: true),
        );
      }
      await clinical.close();
      await store.close();

      final historicalPath = '${dir.path}/historical.sqlite';
      final historicalRows = await historicalFixture(historicalPath, 2);
      final historical = LocalDatabase(
        path: historicalPath,
        factory: databaseFactoryFfi,
      );
      final historicalDb = await historical.database;
      for (final entry in historicalRows.entries) {
        expect(
          await historicalDb.query(
            entry.key,
            orderBy: entry.key == 'counters' ? 'name' : 'id',
          ),
          entry.value,
        );
      }
      await historical.close();

      final modernFile = File(store.path!);
      final clinicalFile = File('${dir.path}/synthetic-visits.sqlite');
      final legacyFile = File(historicalPath);
      final mappings = <SourceRow>[];
      for (final (scope, file, tables) in [
        (
          'primary-v6',
          modernFile,
          {
            'patients': 'id',
            'patient_context': 'patient_id',
            'training_bookings': 'operation_id',
            'booking_doctors': 'booking_id',
            'booking_changes': 'operation_id',
            'registration_operations': 'id',
          },
        ),
        (
          'clinical-v4',
          clinicalFile,
          {
            'encounters': 'booking',
            'plans': 'id',
            'plan_items': 'id',
            'treatment_events': 'id',
            'invoices': 'item',
            'ledger': 'id',
          },
        ),
        (
          'legacy-v2-to-v6',
          legacyFile,
          {'patients': 'id', 'visits': 'id', 'appointments': 'id'},
        ),
      ]) {
        final snapshot = await file.readAsBytes();
        final db = await databaseFactoryFfi.openDatabase(
          file.path,
          options: OpenDatabaseOptions(readOnly: true),
        );
        try {
          expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
          for (final entry in tables.entries) {
            for (final row in await db.query(entry.key, orderBy: entry.value)) {
              mappings.add((
                '$scope/${entry.key}',
                row[entry.value] as String,
                row,
              ));
            }
          }
        } finally {
          await db.close();
        }
        expect(await file.readAsBytes(), snapshot);
      }

      final target = await databaseFactoryFfi.openDatabase(
        '${dir.path}/manifest.sqlite',
      );
      addTearDown(target.close);
      await target.execute(
        'CREATE TABLE mapping(domain TEXT, id TEXT, payload TEXT NOT NULL, PRIMARY KEY(domain,id))',
      );
      Future<void> stage({bool interrupt = false}) =>
          target.transaction((tx) async {
            for (final (n, (domain, id, payload)) in mappings.indexed) {
              await tx.insert('mapping', {
                'domain': domain,
                'id': id,
                'payload': jsonEncode(payload),
              }, conflictAlgorithm: ConflictAlgorithm.ignore);
              if (interrupt && n == mappings.length ~/ 2)
                throw StateError('synthetic interruption');
            }
          });
      await expectLater(stage(interrupt: true), throwsStateError);
      expect(await target.query('mapping'), isEmpty);
      await stage();
      await stage();
      expect(await target.query('mapping'), hasLength(mappings.length));
      for (final (domain, id, payload) in mappings) {
        final record = (await target.query(
          'mapping',
          where: 'domain=? AND id=?',
          whereArgs: [domain, id],
        )).single;
        expect(jsonDecode(record['payload'] as String), payload);
      }

      Map<String, Object?> row(String domain, String id) =>
          mappings.singleWhere((r) => r.$1 == domain && r.$2 == id).$3;
      final booking = row('primary-v6/training_bookings', 'manifest-book');
      final link = row('primary-v6/booking_changes', 'manifest-arrival');
      final patient = row(
        'primary-v6/patients',
        booking['patient_id'] as String,
      );
      final visit = row('clinical-v4/encounters', 'manifest-book');
      expect(patient['file_number'], reference);
      expect(visit['patient'], patient['id']);
      expect(visit['branch'], booking['branch_id']);
      expect(visit['doctor'], link['doctor_id']);
      expect(link['revision'], 1);
      expect(visit['content'], contains('Synthetic retained draft'));
      final invoice = row('clinical-v4/invoices', 'i');
      expect(invoice['patient'], patient['id']);
      expect(invoice['branch'], branch);
      expect(invoice['currency'], 'EGP');
      final item = row('clinical-v4/plan_items', 'i');
      expect(
        row('clinical-v4/plans', item['plan_id'] as String)['origin'],
        visit['booking'],
      );
      final payment = row('clinical-v4/ledger', 'payment');
      final refund = row('clinical-v4/ledger', 'refund');
      expect(refund['reference'], payment['id']);
      expect(payment['item'], invoice['item']);
      expect(refund['item'], invoice['item']);
      final outstanding =
          (invoice['amount'] as int) -
          (payment['amount'] as int) +
          (refund['amount'] as int);
      expect(outstanding, 13000);
      final exceptions = mappings.where(
        (r) =>
            r.$1 == 'legacy-v2-to-v6/visits' ||
            r.$1 == 'legacy-v2-to-v6/appointments',
      );
      expect(
        exceptions.map((r) => r.$2),
        unorderedEquals(['legacy-visit', 'legacy-appointment']),
      );
      expect(
        (await target.rawQuery('PRAGMA integrity_check')).single.values.single,
        'ok',
      );
      stdout.writeln(
        'manifest_rows=${mappings.length} interrupted_rows=0 duplicate_replay_additions=0 historic_unlinked=${exceptions.length} outstanding_minor=$outstanding',
      );
    },
  );
}
