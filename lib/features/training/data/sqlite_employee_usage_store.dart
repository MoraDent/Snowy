import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' as mobile;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

import '../domain/employee_usage_store.dart';
import '../domain/employee_usage_timeline.dart';
import '../domain/training_repository.dart';
import '../domain/training_session.dart';

/// This repository is local to the training startup composition. Reads are
/// internal to transition validation and recovery. There is no read capability
/// for a selected profile, nor any log/export API.
class SqliteEmployeeUsageStore implements EmployeeUsageStore {
  SqliteEmployeeUsageStore({
    required this.installation,
    required this.resolvePath,
    required this.eligibleBranches,
    DatabaseFactory? factory,
  }) : _factory = factory;

  static const version = 1;
  static const _applicationId = 0x53555345;
  static const _events = 'training_usage_events';
  static const _contextStream = 'device-context';
  static const _uuid = Uuid();
  static final _leasedPaths = <String>{};
  static final _uuidPattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );
  static const _profiles = {
    'reception',
    TrainingSession.salmaActor,
    TrainingSession.omarActor,
    'observer',
    'training-finance-manager',
  };

  final Object installation;
  final Future<String> Function() resolvePath;
  final Future<List<TrainingBranch>> Function() eligibleBranches;
  final DatabaseFactory? _factory;
  Database? _db;
  RandomAccessFile? _lease;
  String? _leaseKey;
  String? _deviceId;
  Set<({String organization, String branch})> _branches = {};

  @override
  Future<void> initialize(DateTime observedAt) async {
    final branches = await eligibleBranches();
    _branches = {
      for (final branch in branches)
        (organization: branch.organizationId, branch: branch.id),
    };
    if (_branches.isEmpty) throw StateError('Training context is unavailable');
    if (_db == null) await _open();
    final (db, device) = _connection();
    await db.transaction((txn) async {
      final latest = await txn.rawQuery(
        '''
        SELECT e.* FROM $_events e
        WHERE e.device_id = ? AND e.session_id IS NOT NULL
          AND e.status IN ('active', 'suspended')
          AND NOT EXISTS (
            SELECT 1 FROM $_events later
              WHERE later.stream_id = e.stream_id AND later.sequence > e.sequence
          )
      ''',
        [device],
      );
      for (final row in latest) {
        final org = row['organization_id'] as String;
        final branch = row['branch_id'] as String;
        if (!_branches.contains((organization: org, branch: branch))) continue;
        final stream = row['stream_id'] as String;
        final sequence = (row['sequence'] as int) + 1;
        await txn.insert(_events, {
          ...row,
          'event_id': '$stream:$sequence',
          'sequence': sequence,
          'event_type': EmployeeUsageEventKind.interruptionDetected.name,
          'observed_at_utc': _utc(observedAt),
          'status': 'interrupted',
          'end_reason': 'unexpectedInterruption',
          'ended_at_utc': null,
        });
      }
    });
  }

  Future<void> _open() async {
    final path = p.normalize(p.absolute(await resolvePath()));
    final key = Platform.isWindows ? path.toLowerCase() : path;
    if (!_leasedPaths.add(key)) {
      throw StateError('The training session store is already in use');
    }
    _leaseKey = key;
    try {
      await Directory(p.dirname(path)).create(recursive: true);
      _lease = await File('$path.lock').open(mode: FileMode.append);
      await _lease?.lock(FileLock.exclusive);
      final identity = File('$path.device');
      final databaseFile = File(path);
      final exists = await databaseFile.exists();
      if (exists) await _validateHeader(databaseFile);
      if (!await identity.exists()) {
        if (exists) throw StateError('Training device identity is missing');
        await identity.writeAsString(_uuid.v4(), flush: true);
      }
      final device = await identity.readAsString();
      if (!_uuidPattern.hasMatch(device)) {
        throw StateError('Invalid training device identity');
      }
      var factory = _factory;
      if (factory == null) {
        if (Platform.isWindows || Platform.isLinux) {
          sqfliteFfiInit();
          factory = databaseFactoryFfi;
        } else {
          factory = mobile.databaseFactorySqflitePlugin;
        }
      }
      final db = await factory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: version,
          singleInstance: false,
          onConfigure: (db) async {
            await db.execute('PRAGMA foreign_keys = ON');
            await db.execute('PRAGMA synchronous = FULL');
          },
          onCreate: (db, _) => _create(db, device),
          onUpgrade: (_, old, next) => throw StateError('Unsupported schema'),
          onDowngrade: (_, old, next) => throw StateError('Unsupported schema'),
        ),
      );
      _db = db;
      final trusted = await db.query('training_usage_installation');
      final check = await db.rawQuery('PRAGMA quick_check(1)');
      if (trusted.length != 1 ||
          trusted.single['device_id'] != device ||
          check.length != 1 ||
          check.single.values.single != 'ok') {
        throw StateError('Training session store integrity check failed');
      }
      _deviceId = device;
    } catch (_) {
      await close();
      rethrow;
    }
  }

  static Future<void> _validateHeader(File file) async {
    final handle = await file.open();
    try {
      final bytes = await handle.read(100);
      if (bytes.length != 100 ||
          String.fromCharCodes(bytes.take(16)) != 'SQLite format 3\u0000') {
        throw StateError('Invalid training session store header');
      }
      final header = ByteData.sublistView(bytes);
      if (header.getUint32(60) != version ||
          header.getUint32(68) != _applicationId) {
        throw StateError('Unexpected database for training sessions');
      }
    } finally {
      await handle.close();
    }
  }

  static Future<void> _create(Database db, String device) async {
    await db.execute('PRAGMA application_id = $_applicationId');
    await db.execute('''
      CREATE TABLE training_usage_installation (
        device_id TEXT PRIMARY KEY NOT NULL
      )
    ''');
    await db.insert('training_usage_installation', {'device_id': device});
    await db.execute('''
      CREATE TABLE $_events (
        event_id TEXT PRIMARY KEY NOT NULL,
        device_id TEXT NOT NULL REFERENCES training_usage_installation(device_id),
        stream_id TEXT NOT NULL,
        session_id TEXT,
        profile_id TEXT,
        organization_id TEXT NOT NULL,
        branch_id TEXT NOT NULL,
        event_type TEXT NOT NULL,
        observed_at_utc TEXT NOT NULL,
        sequence INTEGER NOT NULL CHECK(sequence >= 1),
        status TEXT NOT NULL CHECK(status IN
          ('context', 'active', 'suspended', 'ended', 'interrupted')),
        end_reason TEXT,
        ended_at_utc TEXT,
        last_activity_at_utc TEXT,
        event_version INTEGER NOT NULL DEFAULT 1 CHECK(event_version = 1),
        sync_state TEXT NOT NULL DEFAULT 'local' CHECK(sync_state = 'local'),
        UNIQUE(stream_id, sequence),
        CHECK((status = 'context' AND session_id IS NULL AND profile_id IS NULL
                    AND last_activity_at_utc IS NULL)
              OR (status <> 'context' AND session_id IS NOT NULL
                    AND session_id = stream_id AND profile_id IS NOT NULL
                    AND last_activity_at_utc IS NOT NULL)),
        CHECK((status = 'ended' AND ended_at_utc IS NOT NULL AND end_reason IS NOT NULL)
           OR (status = 'interrupted' AND ended_at_utc IS NULL AND end_reason IS NOT NULL)
           OR (status NOT IN ('ended', 'interrupted')
               AND ended_at_utc IS NULL AND end_reason IS NULL))
      )
    ''');
    await db.execute(
      'CREATE INDEX training_usage_device_status ON $_events(device_id, status)',
    );
    for (final action in ['UPDATE', 'DELETE']) {
      await db.execute('''
        CREATE TRIGGER usage_events_no_${action.toLowerCase()}
        BEFORE $action ON $_events
        BEGIN SELECT RAISE(ABORT, 'Training usage events are append-only'); END
      ''');
    }
  }

  @override
  Future<void> confirmContext(
    TrainingBranch branch,
    DateTime observedAt,
  ) async {
    _requireBranch(branch.organizationId, branch.id);
    final (db, device) = _connection();
    await db.transaction((txn) async {
      final previous = await _latest(txn, _contextStream, device);
      if (previous?['organization_id'] == branch.organizationId &&
          previous?['branch_id'] == branch.id) {
        return;
      }
      if (await _hasOpenSession(txn, device)) {
        throw StateError('Training context cannot change during a session');
      }
      final sequence = (previous?['sequence'] as int? ?? 0) + 1;
      await txn.insert(_events, {
        'event_id': '$_contextStream:$sequence',
        'device_id': device,
        'stream_id': _contextStream,
        'organization_id': branch.organizationId,
        'branch_id': branch.id,
        'event_type': 'contextConfirmed',
        'observed_at_utc': _utc(observedAt),
        'sequence': sequence,
        'status': 'context',
      });
    });
  }

  @override
  Future<void> append(
    EmployeeUsageTimeline timeline,
    EmployeeUsageEvent event,
  ) async {
    final scope = timeline.scope;
    _requireBranch(scope.organizationId, scope.branchId);
    if (!identical(scope.installation, installation) ||
        !_profiles.contains(timeline.selectedProfileId) ||
        !_uuidPattern.hasMatch(timeline.sessionId)) {
      throw StateError('Invalid training session scope');
    }
    final (db, device) = _connection();
    final kind = event.kind;
    final status = switch (kind) {
      EmployeeUsageEventKind.started ||
      EmployeeUsageEventKind.resumed ||
      EmployeeUsageEventKind.activityCheckpoint => 'active',
      EmployeeUsageEventKind.idleSuspended ||
      EmployeeUsageEventKind.backgroundSuspended ||
      EmployeeUsageEventKind.shutdownRequested => 'suspended',
      EmployeeUsageEventKind.ended ||
      EmployeeUsageEventKind.switched ||
      EmployeeUsageEventKind.applicationExit => 'ended',
      EmployeeUsageEventKind.interruptionDetected => throw StateError(
        'Recovery events belong to startup',
      ),
    };
    final stream = timeline.sessionId;
    final row = <String, Object?>{
      'event_id': '$stream:${event.sequence}',
      'device_id': device,
      'stream_id': stream,
      'session_id': stream,
      'profile_id': timeline.selectedProfileId,
      'organization_id': scope.organizationId,
      'branch_id': scope.branchId,
      'event_type': kind.name,
      'observed_at_utc': _utc(event.observedAt),
      'sequence': event.sequence,
      'status': status,
      'last_activity_at_utc': _utc(event.lastConfirmedActivityAt),
      'end_reason': status == 'ended' ? kind.name : null,
      'ended_at_utc': status == 'ended' ? _utc(event.observedAt) : null,
    };
    await db.transaction((txn) async {
      final stored = await txn.query(
        _events,
        where: 'event_id = ?',
        whereArgs: [row['event_id']],
        limit: 1,
      );
      if (stored.isNotEmpty) {
        if (row.entries.every(
          (entry) => stored.single[entry.key] == entry.value,
        )) {
          return;
        }
        throw StateError('Training event replay has different content');
      }
      final selected = await _latest(txn, _contextStream, device);
      if (selected?['organization_id'] != scope.organizationId ||
          selected?['branch_id'] != scope.branchId) {
        throw StateError('Training session context is not confirmed');
      }
      final previous = await _latest(txn, stream, device);
      final previousStatus = previous?['status'];
      final valid = switch (kind) {
        EmployeeUsageEventKind.started => previous == null,
        EmployeeUsageEventKind.idleSuspended ||
        EmployeeUsageEventKind.backgroundSuspended ||
        EmployeeUsageEventKind.activityCheckpoint => previousStatus == 'active',
        EmployeeUsageEventKind.resumed => previousStatus == 'suspended',
        _ => previousStatus == 'active' || previousStatus == 'suspended',
      };
      if (!valid ||
          event.sequence != (previous?['sequence'] as int? ?? 0) + 1 ||
          (previous != null &&
              (previous['organization_id'] != scope.organizationId ||
                  previous['branch_id'] != scope.branchId ||
                  previous['profile_id'] != timeline.selectedProfileId))) {
        throw StateError('Invalid training session event transition');
      }
      if (kind == EmployeeUsageEventKind.started &&
          await _hasOpenSession(txn, device)) {
        throw StateError('Training session remains open');
      }
      await txn.insert(_events, row);
    });
  }

  static Future<bool> _hasOpenSession(
    DatabaseExecutor db,
    String device,
  ) async {
    final rows = await db.rawQuery(
      '''
      SELECT 1 FROM $_events e
      WHERE e.device_id = ? AND e.status IN ('active', 'suspended')
        AND NOT EXISTS (SELECT 1 FROM $_events later
          WHERE later.stream_id = e.stream_id AND later.sequence > e.sequence)
      LIMIT 1
    ''',
      [device],
    );
    return rows.isNotEmpty;
  }

  static Future<Map<String, Object?>?> _latest(
    DatabaseExecutor db,
    String stream,
    String device,
  ) async {
    final rows = await db.query(
      _events,
      where: 'stream_id = ? AND device_id = ?',
      whereArgs: [stream, device],
      orderBy: 'sequence DESC',
      limit: 1,
    );
    return rows.firstOrNull;
  }

  void _requireBranch(String organization, String branch) {
    if (!_branches.contains((organization: organization, branch: branch))) {
      throw StateError('Unapproved training branch');
    }
  }

  (Database, String) _connection() {
    final db = _db;
    final device = _deviceId;
    if (db == null || device == null) {
      throw StateError('Training session store is unavailable');
    }
    return (db, device);
  }

  static String _utc(DateTime value) => value.toUtc().toIso8601String();

  @override
  Future<void> close() async {
    final db = _db;
    _db = null;
    _deviceId = null;
    try {
      await db?.close();
    } finally {
      final lease = _lease;
      final key = _leaseKey;
      _lease = null;
      _leaseKey = null;
      try {
        await lease?.close();
      } finally {
        _leasedPaths.remove(key);
      }
    }
  }
}
