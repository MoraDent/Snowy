import 'package:uuid/uuid.dart';
import '../../../data/local_database.dart';
import '../domain/entities/patient.dart';
import '../domain/patient_input.dart';
import '../domain/patient_repository.dart';

class SqlitePatientRepository implements PatientRepository {
  SqlitePatientRepository(this.store, {this.allowLegacyAccess = true});
  final bool allowLegacyAccess;
  void _requireLegacyAccess() {
    if (!allowLegacyAccess)
      throw const PatientFailure(
        'Full patient access is unavailable in M1.2 training sessions',
      );
  }

  final LocalDatabase store;
  Patient _patient(Map<String, Object?> row) => Patient(
    id: row['id'] as String,
    fileNumber: row['file_number'] as String,
    fullName: row['full_name'] as String,
    phone: row['phone'] as String?,
    dateOfBirth: row['date_of_birth'] == null
        ? null
        : DateTime.parse(row['date_of_birth'] as String),
    gender: row['gender'] == null
        ? null
        : PatientGender.values.byName(row['gender'] as String),
    address: row['address'] as String?,
    isArchived: row['is_archived'] == 1,
    createdAt: DateTime.parse(row['created_at'] as String),
    updatedAt: DateTime.parse(row['updated_at'] as String),
  );
  Map<String, Object?> _values(PatientInput input) => {
    'full_name': input.fullName.trim(),
    'phone': _optional(input.phone),
    'address': _optional(input.address),
    'gender': input.gender?.name,
    'date_of_birth': input.dateOfBirth?.toIso8601String().substring(0, 10),
    'is_archived': input.isArchived ? 1 : 0,
    'updated_at': DateTime.now().toUtc().toIso8601String(),
  };
  String? _optional(String? value) =>
      value == null || value.trim().isEmpty ? null : value.trim();
  @override
  Future<List<Patient>> getPatients() async {
    _requireLegacyAccess();
    return (await (await store.database).query(
      'patients',
      orderBy: 'created_at DESC, file_number DESC',
    )).map(_patient).toList();
  }

  @override
  Future<Patient?> getPatient(String id) async {
    _requireLegacyAccess();
    final rows = await (await store.database).query(
      'patients',
      where: 'id = ?',
      whereArgs: [id],
    );
    return rows.isEmpty ? null : _patient(rows.single);
  }

  @override
  Future<Patient> create(PatientInput input) async {
    _requireLegacyAccess();
    input.validate();
    final db = await store.database;
    return db.transaction((txn) async {
      // Allocation and insert share one transaction: failed writes roll back the counter.
      await txn.rawUpdate(
        "UPDATE counters SET value = value + 1 WHERE name = ?",
        ['patient_file'],
      );
      final sequence =
          (await txn.query(
                'counters',
                where: 'name = ?',
                whereArgs: ['patient_file'],
              )).single['value']
              as int;
      final values = _values(input);
      values.addAll({
        'id': const Uuid().v4(),
        'file_number': 'SN-$sequence',
        'created_at': values['updated_at'],
      });
      await txn.insert('patients', values);
      final contexts = await txn.query(
        'local_branch_context',
        where: 'singleton = ? AND is_training = ?',
        whereArgs: [1, 1],
      );
      final context = contexts.isEmpty ? null : contexts.single;
      await txn.insert('patient_context', {
        'patient_id': values['id'],
        'organization_id': context?['organization_id'],
        'origin_branch_id': context?['branch_id'],
        'provenance': context == null ? 'UNKNOWN' : 'TRAINING_ORIGIN',
        'recorded_at': values['created_at'],
      });
      return _patient(values);
    });
  }

  @override
  Future<Patient> update(String id, PatientInput input) async {
    _requireLegacyAccess();
    input.validate();
    final db = await store.database;
    return db.transaction((txn) async {
      final changed = await txn.update(
        'patients',
        _values(input),
        where: 'id = ?',
        whereArgs: [id],
      );
      if (changed != 1) throw const PatientFailure('ملف المريض غير موجود');
      return _patient(
        (await txn.query('patients', where: 'id = ?', whereArgs: [id])).single,
      );
    });
  }

  @override
  Future<List<PatientVisit>> getVisits(String patientId) async {
    _requireLegacyAccess();
    return (await (await store.database).query(
          'visits',
          where: 'patient_id = ?',
          whereArgs: [patientId],
          orderBy: 'date DESC',
        ))
        .map(
          (r) => PatientVisit(
            id: r['id'] as String,
            patientId: r['patient_id'] as String,
            date: DateTime.parse(r['date'] as String),
            title: r['title'] as String,
          ),
        )
        .toList();
  }

  @override
  Future<List<PatientAppointment>> getAppointments() async {
    _requireLegacyAccess();
    return (await (await store.database).query('appointments', orderBy: 'date'))
        .map(
          (r) => PatientAppointment(
            id: r['id'] as String,
            patientId: r['patient_id'] as String,
            date: DateTime.parse(r['date'] as String),
            service: r['service'] as String,
          ),
        )
        .toList();
  }
}
