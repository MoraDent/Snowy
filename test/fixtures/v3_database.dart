import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'historical_database.dart';

Future<Map<String, List<Map<String, Object?>>>> v3Fixture(
  String path, {
  bool failV4 = false,
}) async {
  await historicalFixture(path, 2);
  final db = await databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: 3,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onUpgrade: (db, old, next) async {
        await db.execute(
          'CREATE TABLE organizations (id TEXT NOT NULL PRIMARY KEY, display_name TEXT NOT NULL, is_training INTEGER NOT NULL CHECK(is_training = 1))',
        );
        await db.execute(
          'CREATE TABLE branches (id TEXT NOT NULL PRIMARY KEY, organization_id TEXT NOT NULL REFERENCES organizations(id), display_name TEXT NOT NULL, UNIQUE(id, organization_id))',
        );
        await db.execute(
          '''CREATE TABLE local_branch_context (singleton INTEGER NOT NULL PRIMARY KEY CHECK(singleton = 1), branch_id TEXT NOT NULL,
        organization_id TEXT NOT NULL, is_training INTEGER NOT NULL CHECK(is_training = 1), FOREIGN KEY(branch_id, organization_id) REFERENCES branches(id, organization_id))''',
        );
        await db.execute(
          '''CREATE TABLE patient_context (patient_id TEXT NOT NULL PRIMARY KEY REFERENCES patients(id), organization_id TEXT REFERENCES organizations(id), origin_branch_id TEXT,
        provenance TEXT NOT NULL CHECK(provenance IN ('UNKNOWN','TRAINING_ORIGIN')), recorded_at TEXT NOT NULL,
        FOREIGN KEY(origin_branch_id, organization_id) REFERENCES branches(id, organization_id),
        CHECK((provenance = 'UNKNOWN' AND organization_id IS NULL AND origin_branch_id IS NULL) OR
          (provenance = 'TRAINING_ORIGIN' AND organization_id IS NOT NULL AND origin_branch_id IS NOT NULL)))''',
        );
        await db.execute(
          'CREATE INDEX patient_context_origin ON patient_context(organization_id, origin_branch_id)',
        );
        await db.insert('organizations', {
          'id': 'training-org',
          'display_name': 'مؤسسة صناعية سابقة',
          'is_training': 1,
        });
        await db.insert('branches', {
          'id': 'training-branch',
          'organization_id': 'training-org',
          'display_name': 'فرع صناعي سابق',
        });
        await db.insert('local_branch_context', {
          'singleton': 1,
          'branch_id': 'training-branch',
          'organization_id': 'training-org',
          'is_training': 1,
        });
        await db.execute(
          "INSERT INTO patient_context(patient_id, provenance, recorded_at) SELECT id, 'UNKNOWN', '2026-11-16T00:00:00Z' FROM patients",
        );
        if (failV4)
          await db.execute(
            'CREATE TABLE identity_reviews (preserved_sentinel TEXT)',
          );
      },
    ),
  );
  final before = <String, List<Map<String, Object?>>>{};
  for (final table in [
    'patients',
    'visits',
    'appointments',
    'counters',
    'organizations',
    'branches',
    'local_branch_context',
    'patient_context',
  ]) {
    before[table] = await db.query(
      table,
      orderBy: table == 'counters'
          ? 'name'
          : table == 'local_branch_context'
          ? 'singleton'
          : table == 'patient_context'
          ? 'patient_id'
          : 'id',
    );
  }
  await db.close();
  final file = File(path), backup = await File(path).copy('$path.v3-backup');
  expect(await backup.readAsBytes(), await file.readAsBytes());
  final verified = await databaseFactoryFfi.openDatabase(
    backup.path,
    options: OpenDatabaseOptions(readOnly: true),
  );
  expect(await verified.getVersion(), 3);
  expect(
    (await verified.rawQuery('PRAGMA integrity_check')).single.values.single,
    'ok',
  );
  expect(await verified.rawQuery('PRAGMA foreign_key_check'), isEmpty);
  await verified.close();
  return before;
}
