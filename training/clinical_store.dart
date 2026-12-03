import 'dart:convert';
import 'tooth_entry.dart';

import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/training/domain/training_session.dart';

part 'treatment_repository.dart';
part 'finance_repository.dart';
part 'dashboard_repository.dart';
part 'administrative_closure.dart';

enum VisitAction {
  open,
  save,
  complete,
  history,
  createPlan,
  addItem,
  progressItem,
}

enum NoteField {
  medical('Medical history', 'التاريخ المرضي'),
  dental('Dental history', 'التاريخ السني'),
  allergies('Allergies', 'الحساسية'),
  alerts('Medical alerts', 'تنبيهات طبية'),
  complaint('Chief complaint', 'الشكوى الرئيسية'),
  exam('Clinical examination', 'الفحص السريري'),
  diagnosis('Diagnosis', 'التشخيص'),
  notes('Clinical notes', 'ملاحظات الزيارة');

  const NoteField(this.english, this.arabic);
  final String english, arabic;
}

typedef VisitRow = Map<String, Object?>;

class TrainingVisitGrant {
  TrainingVisitGrant._(
    this.authority,
    this.session,
    this.epoch,
    this.branch,
    this.patient,
    this.booking,
    this.action,
    this.deadline,
  );
  final ClinicalTrainingStore authority;
  final TrainingSession session;
  final int epoch;
  String get doctorId => TrainingSession.assignedDoctorFor(session.actorId)!;
  final String branch, patient, booking;
  final VisitAction action;
  final Duration deadline;
  bool _used = false;
}

class ClinicalTrainingStore {
  ClinicalTrainingStore(this.installation, {Duration Function()? elapsed})
    : elapsed = elapsed ?? (Stopwatch()..start()).elapsedTime {
    if (!installation.syntheticTraining ||
        installation.path == null ||
        p.basename(installation.path!) != 'synthetic-clinic.sqlite') {
      throw StateError('Dedicated training installation required');
    }
  }
  final LocalDatabase installation;
  final Duration Function() elapsed;
  Future<Database>? _opening;
  static const doctor = 'doctor-a';
  static const employee = TrainingSession.salmaActor;
  static const lifetime = Duration(minutes: 5);

  TrainingVisitGrant grant(
    TrainingSession session,
    String branch,
    String patient,
    String booking,
    VisitAction action,
  ) {
    final grant = TrainingVisitGrant._(
      this,
      session,
      session.revision,
      branch,
      patient,
      booking,
      action,
      elapsed() + lifetime,
    );
    _check(grant, action);
    return grant;
  }

  void _check(TrainingVisitGrant grant, VisitAction action) {
    final s = grant.session;
    if (!identical(grant.authority, this) ||
        grant.action != action ||
        grant.patient.isEmpty ||
        grant.booking.isEmpty ||
        !s.valid ||
        !s.contextValid ||
        s.revision != grant.epoch ||
        TrainingSession.assignedDoctorFor(s.actorId) == null ||
        s.organizationId != TrainingSession.trainingOrganization ||
        s.branchId != grant.branch ||
        !identical(s.dailyScope?.installation, installation) ||
        elapsed() >= grant.deadline) {
      throw StateError('Training access denied');
    }
  }

  Future<Database> _open() async {
    final factory = installation.factory ?? databaseFactoryFfi;
    return factory.openDatabase(
      p.join(p.dirname(installation.path!), 'synthetic-visits.sqlite'),
      options: OpenDatabaseOptions(
        version: 4,
        onUpgrade: (db, old, _) async {
          if (old == 1) await _createPlanTables(db);
          if (old < 3) await _createFinanceTables(db);
          if (old < 4) await _createClosureTable(db);
        },
        onConfigure: (db) => db.execute('PRAGMA foreign_keys=ON'),
        onCreate: (db, _) async {
          await db.execute('''CREATE TABLE encounters(
          booking TEXT PRIMARY KEY, patient TEXT NOT NULL, branch TEXT NOT NULL, doctor TEXT NOT NULL,
          organization TEXT NOT NULL, started TEXT NOT NULL, completed TEXT, revision INTEGER NOT NULL,
          content TEXT NOT NULL)''');
          await db.execute(
            'CREATE INDEX encounter_history ON encounters(organization,branch,doctor,patient,started)',
          );
          await db.execute(
            '''CREATE TABLE events(id INTEGER PRIMARY KEY, booking TEXT NOT NULL REFERENCES encounters(booking),
          action TEXT NOT NULL, employee TEXT NOT NULL, revision INTEGER NOT NULL, at TEXT NOT NULL)''',
          );
          await _createPlanTables(db);
          await _createFinanceTables(db);
          await _createClosureTable(db);
        },
      ),
    );
  }

  Future<T> _run<T>(
    TrainingVisitGrant g,
    VisitAction action,
    Future<T> Function(Transaction, String, String) body,
  ) async {
    _check(g, action);
    if (g._used) throw StateError('Training grant already consumed');
    g._used = true;
    final source = await installation.database;
    final rows = await source.rawQuery(
      '''SELECT b.patient_id FROM training_bookings b
      JOIN synthetic_patients s ON s.patient_id=b.patient_id
      JOIN booking_changes c ON c.booking_id=b.operation_id
      WHERE b.organization_id=? AND b.branch_id=? AND b.operation_id=? AND b.patient_reference=?
      AND c.revision=(SELECT MAX(revision) FROM booking_changes WHERE booking_id=b.operation_id)
      AND c.status='arrived' AND c.doctor_id=?
      AND EXISTS(SELECT 1 FROM training_runtime WHERE singleton=1 AND synthetic_eligible=1)''',
      [g.session.organizationId, g.branch, g.booking, g.patient, g.doctorId],
    );
    if (rows.length != 1)
      throw StateError('Assigned arrived training patient required');
    final patient = rows.single['patient_id'] as String;
    final db = await (_opening ??= _open());
    final result = await db.transaction((tx) async {
      _check(g, action);
      final result = await body(
        tx,
        patient,
        DateTime.now().toUtc().toIso8601String(),
      );
      _check(g, action);
      return result;
    });
    _check(g, action);
    return result;
  }

  Future<VisitRow> _read(
    Transaction tx,
    TrainingVisitGrant g,
    String patient,
  ) async {
    final encounter = (await tx.query(
      'encounters',
      where:
          'booking=? AND patient=? AND branch=? AND doctor=? AND organization=?',
      whereArgs: [
        g.booking,
        patient,
        g.branch,
        g.doctorId,
        g.session.organizationId,
      ],
    )).single;
    final items = await tx.rawQuery(
      '''SELECT p.id AS plan_id,p.title,i.id AS item_id,i.description,i.tooth,i.surface,
      i.estimate,i.currency,i.status FROM plans p JOIN encounters e ON e.booking=p.origin
      LEFT JOIN plan_items i ON i.plan_id=p.id WHERE e.patient=? AND e.branch=? AND e.doctor=? AND e.organization=?
      ORDER BY p.rowid,i.rowid''',
      [patient, g.branch, g.doctorId, g.session.organizationId],
    );
    return {...encounter, 'plans': items};
  }

  Future<void> _event(
    Transaction tx,
    TrainingVisitGrant g,
    String action,
    int revision,
    String at,
  ) async {
    await tx.insert('events', {
      'booking': g.booking,
      'employee': g.session.actorId,
      'action': action,
      'revision': revision,
      'at': at,
    });
  }

  Future<VisitRow> openVisit(TrainingVisitGrant g) =>
      _run(g, VisitAction.open, (tx, patient, at) async {
        final exists = await tx.query(
          'encounters',
          columns: ['booking'],
          where: 'booking=?',
          whereArgs: [g.booking],
        );
        if (exists.isEmpty) {
          await tx.insert('encounters', {
            'booking': g.booking,
            'patient': patient,
            'branch': g.branch,
            'doctor': g.doctorId,
            'organization': g.session.organizationId,
            'started': at,
            'revision': 0,
            'content': '{}',
          });
          await _event(tx, g, 'started', 0, at);
        }
        final row = await _read(tx, g, patient);
        if (exists.isNotEmpty)
          await _event(tx, g, 'opened', row['revision'] as int, at);
        return row;
      });

  Future<VisitRow> writeVisit(
    TrainingVisitGrant g,
    int revision,
    Map<NoteField, String> notes, {
    required bool complete,
    ToothEntry? finding,
  }) => _run(g, complete ? VisitAction.complete : VisitAction.save, (
    tx,
    patient,
    at,
  ) async {
    final old = await _read(tx, g, patient);
    if (old['completed'] != null || old['revision'] != revision)
      throw StateError('Visit changed or completed');
    if (notes.values.any((s) => s.length > 8000) ||
        complete &&
            [
              NoteField.complaint,
              NoteField.exam,
              NoteField.diagnosis,
            ].any((f) => (notes[f] ?? '').trim().isEmpty)) {
      throw const FormatException(
        'Complaint, examination and diagnosis required',
      );
    }
    final prior = jsonDecode(old['content'] as String) as Map<String, dynamic>;
    final chart = [
      ...?prior['chart'] as List?,
      if (finding != null) finding.encode(),
    ];
    await tx.update(
      'encounters',
      {
        'content': jsonEncode({
          for (final field in NoteField.values)
            field.name: notes[field] ?? prior[field.name] as String? ?? '',
          if (chart.isNotEmpty) 'chart': chart,
        }),
        'revision': revision + 1,
        if (complete) 'completed': at,
      },
      where: 'booking=?',
      whereArgs: [g.booking],
    );
    await _event(tx, g, complete ? 'completed' : 'saved', revision + 1, at);
    if (finding != null)
      await _event(tx, g, 'chart_recorded', revision + 1, at);
    return _read(tx, g, patient);
  });

  Future<List<VisitRow>> history(
    TrainingVisitGrant g,
  ) => _run(g, VisitAction.history, (tx, patient, at) async {
    final current = await _read(tx, g, patient);
    await _event(tx, g, 'history', current['revision'] as int, at);
    return tx.query(
      'encounters',
      where:
          'patient=? AND organization=? AND branch=? AND doctor=? AND completed IS NOT NULL',
      whereArgs: [patient, g.session.organizationId, g.branch, g.doctorId],
      orderBy: 'started DESC',
    );
  });

  Future<void> close() async {
    await (await _opening)?.close();
    _opening = null;
  }
}

extension on Stopwatch {
  Duration elapsedTime() => elapsed;
}
