// Independent verified M2.1 schema-v5 source snapshot; class renamed only.
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as mobile;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class V5Snapshot {
  V5Snapshot({
    this.path,
    this.factory,
    this.fileName = 'snowy.sqlite',
    this.syntheticTraining = false,
  });
  final String? path;
  final String fileName;
  final bool syntheticTraining;
  final DatabaseFactory? factory;
  Future<Database>? _opening;
  static const version = 5;

  Future<Database> get database => _opening ??= _openRecoverable();
  Future<Database> _openRecoverable() async {
    try {
      return await _open();
    } catch (_) {
      _opening = null;
      rethrow;
    }
  }

  Future<Database> _open() async {
    var selectedFactory = factory;
    var selectedPath = path;
    if (selectedFactory == null) {
      if (Platform.isWindows || Platform.isLinux) {
        sqfliteFfiInit();
        selectedFactory = databaseFactoryFfi;
      } else {
        selectedFactory = mobile.databaseFactorySqflitePlugin;
      }
    }
    if (selectedPath == null) {
      final directory = await getApplicationSupportDirectory();
      await directory.create(recursive: true);
      selectedPath = p.join(directory.path, fileName);
    }
    return selectedFactory.openDatabase(
      selectedPath,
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
            "INSERT INTO counters VALUES ('patient_file', 1004)",
          );
          await db.execute(
            '''CREATE TABLE visits (
          id TEXT PRIMARY KEY, patient_id TEXT NOT NULL REFERENCES patients(id),
          date TEXT NOT NULL, title TEXT NOT NULL, created_at TEXT NOT NULL, updated_at TEXT NOT NULL)''',
          );
          await db.execute(
            '''CREATE TABLE appointments (
          id TEXT PRIMARY KEY, patient_id TEXT NOT NULL REFERENCES patients(id),
          date TEXT NOT NULL, service TEXT NOT NULL, created_at TEXT NOT NULL, updated_at TEXT NOT NULL)''',
          );
          await db.execute(
            'CREATE INDEX visits_patient ON visits(patient_id, date)',
          );
          await db.execute(
            'CREATE INDEX appointments_date ON appointments(date)',
          );
          final names = ['مريم أحمد', 'عمر محمود', 'ليلى حسن', 'يوسف علي'];
          final dates = [
            '2026-11-08',
            '2026-11-05',
            '2026-11-03',
            '2026-11-01',
          ];
          const stamp = '2026-11-12T00:00:00.000Z';
          for (var i = 0; i < names.length; i++) {
            final id = 'seed-patient-${i + 1}';
            await db.insert('patients', {
              'id': id,
              'file_number': 'SN-${1001 + i}',
              'full_name': names[i],
              'phone': '0100000000${i + 1}',
              'created_at': stamp,
              'updated_at': stamp,
            });
            await db.insert('visits', {
              'id': 'seed-visit-${i + 1}',
              'patient_id': id,
              'date': dates[i],
              'title': 'زيارة تدريبية سابقة',
              'created_at': stamp,
              'updated_at': stamp,
            });
            if (i < 3) {
              await db.insert('appointments', {
                'id': 'seed-appointment-${i + 1}',
                'patient_id': id,
                'date': [
                  '2026-11-12T10:00:00',
                  '2026-11-12T11:30:00',
                  '2026-11-12T13:00:00',
                ][i],
                'service': ['متابعة تنظيف', 'كشف ومراجعة', 'جلسة علاج'][i],
                'created_at': stamp,
                'updated_at': stamp,
              });
            }
          }
          await _upgrade(db, 1, version);
          // Only a fresh known synthetic seed enables training; upgrades never
          // certify existing data based on a label or filename.
          if (syntheticTraining) {
            await db.update('training_runtime', {
              'synthetic_eligible': 1,
            }, where: 'singleton = 1');
            await db.execute(
              'INSERT INTO synthetic_patients(patient_id) SELECT id FROM patients',
            );
          }
        },
        onUpgrade: _upgrade,
      ),
    );
  }

  // sqflite wraps onCreate/onUpgrade in a transaction. A failure leaves the
  // previous schema/data intact; upgrading never invokes the training seed.
  static Future<void> _upgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    for (var target = oldVersion + 1; target <= newVersion; target++) {
      switch (target) {
        case 2:
          await db.execute('CREATE INDEX patients_name ON patients(full_name)');
        case 3:
          await db.execute('''CREATE TABLE organizations (
            id TEXT NOT NULL PRIMARY KEY, display_name TEXT NOT NULL,
            is_training INTEGER NOT NULL CHECK(is_training = 1))''');
          await db.execute('''CREATE TABLE branches (
            id TEXT NOT NULL PRIMARY KEY, organization_id TEXT NOT NULL REFERENCES organizations(id),
            display_name TEXT NOT NULL, UNIQUE(id, organization_id))''');
          await db.execute(
            '''CREATE TABLE local_branch_context (
            singleton INTEGER NOT NULL PRIMARY KEY CHECK(singleton = 1),
            branch_id TEXT NOT NULL, organization_id TEXT NOT NULL,
            is_training INTEGER NOT NULL CHECK(is_training = 1),
            FOREIGN KEY(branch_id, organization_id) REFERENCES branches(id, organization_id))''',
          );
          await db.execute(
            '''CREATE TABLE patient_context (
            patient_id TEXT NOT NULL PRIMARY KEY REFERENCES patients(id),
            organization_id TEXT REFERENCES organizations(id), origin_branch_id TEXT,
            provenance TEXT NOT NULL CHECK(provenance IN ('UNKNOWN', 'TRAINING_ORIGIN')),
            recorded_at TEXT NOT NULL,
            FOREIGN KEY(origin_branch_id, organization_id) REFERENCES branches(id, organization_id),
            CHECK((provenance = 'UNKNOWN' AND organization_id IS NULL AND origin_branch_id IS NULL)
              OR (provenance = 'TRAINING_ORIGIN' AND organization_id IS NOT NULL AND origin_branch_id IS NOT NULL)))''',
          );
          await db.execute(
            'CREATE INDEX patient_context_origin ON patient_context(organization_id, origin_branch_id)',
          );
          await db.execute(
            '''INSERT INTO patient_context(patient_id, provenance, recorded_at)
            SELECT id, 'UNKNOWN', ? FROM patients''',
            [DateTime.now().toUtc().toIso8601String()],
          );
          await db.insert('organizations', {
            'id': 'training-org',
            'display_name': 'مؤسسة تدريب محلية',
            'is_training': 1,
          });
          await db.insert('branches', {
            'id': 'training-branch',
            'organization_id': 'training-org',
            'display_name': 'فرع التدريب المحلي',
          });
        case 4:
          await db.execute(
            '''CREATE TABLE training_runtime (
            singleton INTEGER NOT NULL PRIMARY KEY CHECK(singleton = 1),
            synthetic_eligible INTEGER NOT NULL CHECK(synthetic_eligible IN (0,1)))''',
          );
          await db.insert('training_runtime', {
            'singleton': 1,
            'synthetic_eligible': 0,
          });
          await db.execute('''CREATE TABLE synthetic_patients (
            patient_id TEXT NOT NULL PRIMARY KEY REFERENCES patients(id))''');
          await db.execute(
            '''CREATE TABLE registration_operations (
            id TEXT NOT NULL PRIMARY KEY, requester_id TEXT NOT NULL,
            organization_id TEXT NOT NULL, branch_id TEXT NOT NULL,
            input_json TEXT NOT NULL, evidence_case TEXT NOT NULL, policy_version TEXT NOT NULL,
            status TEXT NOT NULL CHECK(status IN ('ready','held','committed')),
            patient_id TEXT UNIQUE REFERENCES patients(id),
            created_at TEXT NOT NULL, updated_at TEXT NOT NULL,
            UNIQUE(organization_id, branch_id, input_json, evidence_case),
            FOREIGN KEY(branch_id, organization_id) REFERENCES branches(id, organization_id),
            CHECK((status = 'committed' AND patient_id IS NOT NULL) OR (status <> 'committed' AND patient_id IS NULL)))''',
          );
          await db.execute(
            'CREATE INDEX registration_requester ON registration_operations(requester_id, branch_id, created_at)',
          );
          await db.execute('''CREATE TABLE identity_reviews (
            id TEXT NOT NULL PRIMARY KEY, operation_id TEXT NOT NULL UNIQUE REFERENCES registration_operations(id),
            state TEXT NOT NULL CHECK(state IN ('pending','reviewed','rejected','escalated')),
            reason_code TEXT NOT NULL, evidence_json TEXT NOT NULL,
            candidate_refs_json TEXT NOT NULL, revision INTEGER NOT NULL DEFAULT 0,
            reviewer_id TEXT, decision_code TEXT, updated_at TEXT NOT NULL)''');
          await db.execute(
            '''CREATE TABLE registration_audit (
            id TEXT NOT NULL PRIMARY KEY, operation_id TEXT REFERENCES registration_operations(id),
            actor_id TEXT NOT NULL, organization_id TEXT NOT NULL, branch_id TEXT NOT NULL,
            action TEXT NOT NULL, reason_code TEXT NOT NULL, created_at TEXT NOT NULL)''',
          );
          await db.execute(
            'CREATE INDEX registration_audit_operation ON registration_audit(operation_id, created_at)',
          );
        case 5:
          await db.execute(
            """CREATE TABLE training_bookings (
            operation_id TEXT NOT NULL PRIMARY KEY CHECK(length(operation_id) BETWEEN 1 AND 128),
            patient_id TEXT NOT NULL REFERENCES patients(id), patient_reference TEXT NOT NULL,
            organization_id TEXT NOT NULL, branch_id TEXT NOT NULL,
            start_local TEXT NOT NULL, duration_minutes INTEGER NOT NULL CHECK(duration_minutes BETWEEN 1 AND 480),
            start_tick INTEGER NOT NULL, end_tick INTEGER NOT NULL CHECK(end_tick > start_tick),
            actor_id TEXT NOT NULL, created_at TEXT NOT NULL,
            UNIQUE(branch_id, patient_id, start_tick, duration_minutes),
            FOREIGN KEY(branch_id, organization_id) REFERENCES branches(id, organization_id))""",
          );
          await db.execute(
            'CREATE INDEX training_booking_interval ON training_bookings(branch_id, start_tick, end_tick)',
          );
          await db.execute(
            """CREATE TABLE booking_audit (
            id TEXT NOT NULL PRIMARY KEY, operation_id TEXT NOT NULL UNIQUE REFERENCES training_bookings(operation_id),
            actor_id TEXT NOT NULL, organization_id TEXT NOT NULL, branch_id TEXT NOT NULL,
            action TEXT NOT NULL, reason_code TEXT NOT NULL, created_at TEXT NOT NULL)""",
          );
        default:
          throw UnsupportedError('No migration for schema $target');
      }
    }
  }

  Future<void> close() async {
    final opening = _opening;
    if (opening != null) await (await opening).close();
    _opening = null;
  }
}
