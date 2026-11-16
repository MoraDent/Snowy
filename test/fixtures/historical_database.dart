import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Authored historical DDL; deliberately independent of LocalDatabase.onCreate.
Future<Map<String, List<Map<String, Object?>>>> historicalFixture(
  String path,
  int version, {
  bool failMigration = false,
}) async {
  final db = await databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: version,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, _) async {
        await db.execute('''CREATE TABLE patients (
        id TEXT PRIMARY KEY, file_number TEXT NOT NULL UNIQUE,
        full_name TEXT NOT NULL CHECK(length(trim(full_name)) BETWEEN 2 AND 120),
        phone TEXT, date_of_birth TEXT, gender TEXT CHECK(gender IN ('male','female')),
        address TEXT, is_archived INTEGER NOT NULL DEFAULT 0 CHECK(is_archived IN (0,1)),
        created_at TEXT NOT NULL, updated_at TEXT NOT NULL)''');
        await db.execute(
          'CREATE TABLE counters (name TEXT PRIMARY KEY, value INTEGER NOT NULL)',
        );
        await db.execute(
          '''CREATE TABLE visits (id TEXT PRIMARY KEY,
        patient_id TEXT NOT NULL REFERENCES patients(id), date TEXT NOT NULL,
        title TEXT NOT NULL, created_at TEXT NOT NULL, updated_at TEXT NOT NULL)''',
        );
        await db.execute(
          '''CREATE TABLE appointments (id TEXT PRIMARY KEY,
        patient_id TEXT NOT NULL REFERENCES patients(id), date TEXT NOT NULL,
        service TEXT NOT NULL, created_at TEXT NOT NULL, updated_at TEXT NOT NULL)''',
        );
        await db.execute(
          'CREATE INDEX visits_patient ON visits(patient_id, date)',
        );
        await db.execute(
          'CREATE INDEX appointments_date ON appointments(date)',
        );
        if (version == 2)
          await db.execute('CREATE INDEX patients_name ON patients(full_name)');
        await db.insert('counters', {'name': 'patient_file', 'value': 8700});
        for (final id in ['legacy/non-uuid', 'seed-patient-1']) {
          await db.insert('patients', {
            'id': id,
            'file_number': id == 'seed-patient-1' ? 'SN-42' : 'SN-8700',
            'full_name': 'سجل صناعي معدل $id',
            'phone': id == 'seed-patient-1' ? null : '٠١٠ (١٢٣٤)-٥٦٧٨',
            'date_of_birth': id == 'seed-patient-1' ? null : '2000-02-29',
            'gender': id == 'seed-patient-1' ? null : 'female',
            'address': 'SYNTHETIC PRIVATE ADDRESS',
            'is_archived': id == 'seed-patient-1' ? 0 : 1,
            'created_at': '2020-01-02T03:04:05.000Z',
            'updated_at': '2025-02-03T04:05:06.000Z',
          });
        }
        await db.insert('visits', {
          'id': 'legacy-visit',
          'patient_id': 'legacy/non-uuid',
          'date': '2024-01-01',
          'title': 'SYNTHETIC PRIVATE VISIT',
          'created_at': '2024-01-01T00:00:00Z',
          'updated_at': '2024-01-01T00:00:00Z',
        });
        await db.insert('appointments', {
          'id': 'legacy-appointment',
          'patient_id': 'seed-patient-1',
          'date': '2026-01-01T12:00:00',
          'service': 'SYNTHETIC PRIVATE SERVICE',
          'created_at': '2024-01-01T00:00:00Z',
          'updated_at': '2024-01-01T00:00:00Z',
        });
        if (failMigration)
          await db.execute('CREATE TABLE branches (historical_collision TEXT)');
      },
    ),
  );
  final before = <String, List<Map<String, Object?>>>{};
  for (final table in ['patients', 'visits', 'appointments', 'counters']) {
    before[table] = await db.query(
      table,
      orderBy: table == 'counters' ? 'name' : 'id',
    );
  }
  await db.close();
  // Independent closed-file copy, verified byte for byte before ANY upgrade.
  final original = File(path);
  final backup = await original.copy('$path.pre-upgrade');
  expect(await backup.readAsBytes(), await original.readAsBytes());
  final check = await databaseFactoryFfi.openDatabase(
    backup.path,
    options: OpenDatabaseOptions(readOnly: true),
  );
  expect(await check.getVersion(), version);
  expect(
    (await check.rawQuery('PRAGMA integrity_check')).single.values.single,
    'ok',
  );
  expect(await check.rawQuery('PRAGMA foreign_key_check'), isEmpty);
  await check.close();
  return before;
}
