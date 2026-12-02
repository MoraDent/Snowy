import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';
import 'package:snowy_clinic/features/training/domain/training_session.dart';
import 'clinical_store.dart';

enum ArchiveAction { backup, restore }

class ArchiveGrant {
  ArchiveGrant._(
    this.authority,
    this.session,
    this.revision,
    this.action,
    this.snapshot,
    this.deadline,
  );
  final TrainingArchives authority;
  final TrainingSession session;
  final int revision;
  final ArchiveAction action;
  final String? snapshot;
  final Duration deadline;
  bool used = false;
}

class TrainingArchives {
  TrainingArchives(this.store);
  final ClinicalTrainingStore store;
  static const patient = 'synthetic-clinic.sqlite',
      clinical = 'synthetic-visits.sqlite',
      usage = 'synthetic-clinic.sqlite.employee-usage.sqlite';
  static const members = [patient, clinical, usage, '$usage.device'];
  static const uuid = Uuid();
  static final _identifier = RegExp(
    r'^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$',
  );
  Directory get root => Directory(p.dirname(store.installation.path!));
  DatabaseFactory get factory =>
      store.installation.factory ?? databaseFactoryFfi;
  ArchiveGrant confirm(
    TrainingSession session,
    ArchiveAction action, {
    String? snapshot,
  }) {
    if (action == ArchiveAction.restore &&
        !_identifier.hasMatch(snapshot ?? ''))
      throw const FormatException('Backup ID required');
    final g = ArchiveGrant._(
      this,
      session,
      session.revision,
      action,
      snapshot,
      store.elapsed() + ClinicalTrainingStore.lifetime,
    );
    _check(g);
    return g;
  }

  void _check(ArchiveGrant g) {
    final s = g.session;
    if (!Platform.isWindows ||
        !identical(g.authority, this) ||
        s.actorId != TrainingLedger.manager ||
        !s.valid ||
        !s.contextValid ||
        s.organizationId != TrainingSession.trainingOrganization ||
        s.branchId != TrainingSession.primaryBranch ||
        !identical(s.dailyScope?.installation, store.installation) ||
        s.revision != g.revision ||
        store.elapsed() >= g.deadline)
      throw StateError('Archive authorization denied');
  }

  Future<void> _eligible(ArchiveGrant g) async {
    _check(g);
    final source = await store.installation.database;
    final rows = await source.rawQuery(
      '''SELECT 1 FROM local_branch_context c JOIN training_runtime r ON r.singleton=1
        WHERE c.singleton=1 AND c.is_training=1 AND r.synthetic_eligible=1 AND c.organization_id=? AND c.branch_id=?''',
      [g.session.organizationId, g.session.branchId],
    );
    if (rows.length != 1) throw StateError('Dedicated training scope required');
    _check(g);
  }

  Future<void> _local(String path, FileSystemEntityType type) async {
    if (await FileSystemEntity.type(path, followLinks: false) != type ||
        !p.equals(
          await File(path).resolveSymbolicLinks(),
          p.join(
            await Directory(p.dirname(path)).resolveSymbolicLinks(),
            p.basename(path),
          ),
        ))
      throw StateError('Unexpected archive path');
  }

  Future<String> run(ArchiveGrant g) async {
    _check(g);
    if (g.used) throw StateError('Archive grant consumed');
    g.used = true;
    await _eligible(g);
    await _local(root.path, FileSystemEntityType.directory);
    final vault = Directory(p.join(root.path, 'training-backups'));
    await vault.create();
    await _local(vault.path, FileSystemEntityType.directory);
    if (g.action == ArchiveAction.backup) return _backup(g, vault);
    final archive = Directory(p.join(vault.path, g.snapshot));
    await _local(archive.path, FileSystemEntityType.directory);
    await _backup(g, vault);
    final work = await root.createTemp('restore-stage-');
    var published = false;
    try {
      await _crypt(archive, work, seal: false, id: g.snapshot!);
      if (await File(p.join(root.path, members.last)).readAsString() !=
          await File(p.join(work.path, members.last)).readAsString())
        throw StateError('Wrong training installation');
      await _verify(work);
      await _eligible(g);
      final result = p.join(root.path, 'verified-restore-${uuid.v4()}');
      await work.rename(result);
      published = true;
      return result;
    } finally {
      if (!published && await work.exists()) await work.delete(recursive: true);
    }
  }

  Future<String> _backup(ArchiveGrant g, Directory vault) async {
    final work = await root.createTemp('snapshot-stage-');
    Directory? sealed;
    try {
      for (final name in members) {
        await _local(p.join(root.path, name), FileSystemEntityType.file);
      }
      final handles = <Database>[];
      try {
        // Hold a reserved write lock on each source while independent readers
        // materialize committed SQLite snapshots, including WAL pages.
        for (final name in members.take(3)) {
          final db = await factory.openDatabase(
            p.join(root.path, name),
            options: OpenDatabaseOptions(singleInstance: false),
          );
          handles.add(db);
          await db.execute('BEGIN IMMEDIATE');
        }
        for (final name in members.take(3)) {
          final reader = await factory.openDatabase(
            p.join(root.path, name),
            options: OpenDatabaseOptions(singleInstance: false),
          );
          try {
            await reader.execute('VACUUM INTO ?', [p.join(work.path, name)]);
          } finally {
            await reader.close();
          }
        }
        await File(
          p.join(root.path, members.last),
        ).copy(p.join(work.path, members.last));
      } finally {
        for (final db in handles.reversed) {
          await db.close();
        }
      }
      await _verify(work);
      _check(g);
      sealed = await vault.createTemp('seal-stage-');
      final id = uuid.v4();
      await _crypt(work, sealed, seal: true, id: id);
      await _eligible(g);
      await sealed.rename(p.join(vault.path, id));
      sealed = null;
      return id;
    } finally {
      if (sealed != null && await sealed.exists())
        await sealed.delete(recursive: true);
      if (await work.exists()) await work.delete(recursive: true);
    }
  }

  Future<void> _verify(Directory dir) async {
    final identity = await File(p.join(dir.path, members.last)).readAsString();
    if (!_identifier.hasMatch(identity))
      throw StateError('Invalid training device');
    final db = await factory.openDatabase(
      p.join(dir.path, patient),
      options: OpenDatabaseOptions(singleInstance: false, readOnly: true),
    );
    try {
      await db.execute('ATTACH DATABASE ? AS visit', [
        p.join(dir.path, clinical),
      ]);
      await db.execute('ATTACH DATABASE ? AS usage', [p.join(dir.path, usage)]);
      final clinicalVersion = (await db.rawQuery(
        'PRAGMA visit.user_version',
      )).single.values.single;
      if (clinicalVersion != 3 && clinicalVersion != 4)
        throw StateError('Unsupported clinical snapshot version');
      for (final (name, version) in [
        ('main', 6),
        ('visit', clinicalVersion),
        ('usage', 1),
      ]) {
        if ((await db.rawQuery(
                  'PRAGMA $name.user_version',
                )).single.values.single !=
                version ||
            (await db.rawQuery(
                  'PRAGMA $name.integrity_check',
                )).single.values.single !=
                'ok' ||
            (await db.rawQuery('PRAGMA $name.foreign_key_check')).isNotEmpty)
          throw StateError('Snapshot integrity failure');
      }
      if ((await db.rawQuery(
                'SELECT 1 FROM training_runtime WHERE singleton=1 AND synthetic_eligible=1',
              )).length !=
              1 ||
          (await db.rawQuery(
                'SELECT 1 FROM usage.training_usage_installation WHERE device_id=?',
                [identity],
              )).length !=
              1)
        throw StateError('Invalid training installation');
      for (final sql in [
        '''SELECT e.booking FROM visit.encounters e LEFT JOIN training_bookings b ON b.operation_id=e.booking AND b.patient_id=e.patient AND b.branch_id=e.branch AND b.organization_id=e.organization
           LEFT JOIN synthetic_patients s ON s.patient_id=b.patient_id LEFT JOIN booking_changes c ON c.booking_id=b.operation_id AND c.revision=(SELECT MAX(revision) FROM booking_changes WHERE booking_id=b.operation_id)
           WHERE s.patient_id IS NULL OR c.status IS NOT 'arrived' OR c.doctor_id IS NOT e.doctor''',
        '''SELECT i.id FROM visit.plan_items i JOIN visit.plans p ON p.id=i.plan_id JOIN visit.encounters a ON a.booking=p.origin JOIN visit.encounters b ON b.booking=i.origin
           LEFT JOIN visit.encounters d ON d.booking=i.done_at_visit WHERE a.patient!=b.patient OR a.branch!=b.branch OR a.doctor!=b.doctor OR a.organization!=b.organization OR (i.status='completed')!=(d.booking IS NOT NULL) OR (d.booking IS NOT NULL AND (d.patient!=a.patient OR d.branch!=a.branch OR d.organization!=a.organization OR d.doctor!=a.doctor))''',
        '''SELECT f.item FROM visit.invoices f JOIN visit.plan_items i ON i.id=f.item JOIN visit.encounters e ON e.booking=i.done_at_visit
           WHERE e.patient!=f.patient OR e.branch!=f.branch OR e.organization!=f.org OR i.status!='completed' OR (SELECT COUNT(*) FROM visit.ledger l WHERE l.item=f.item AND l.action='invoice' AND l.amount=f.amount)!=1''',
        '''SELECT l.id FROM visit.ledger l JOIN visit.invoices f ON f.item=l.item WHERE l.branch!=f.branch OR l.org!=f.org OR l.currency!=f.currency''',
        '''SELECT u.event_id FROM usage.training_usage_events u LEFT JOIN branches b ON b.id=u.branch_id AND b.organization_id=u.organization_id WHERE b.id IS NULL''',
        if (clinicalVersion == 4)
          """SELECT a.booking FROM visit.administrative_closures a JOIN visit.encounters e ON e.booking=a.booking WHERE e.completed IS NULL OR a.employee!='reception'""",
      ]) {
        if ((await db.rawQuery('$sql LIMIT 1')).isNotEmpty)
          throw StateError('Broken training snapshot relationship');
      }
    } finally {
      await db.close();
    }
  }

  Future<void> _crypt(
    Directory from,
    Directory to, {
    required bool seal,
    required String id,
  }) async {
    final windows = Platform.environment['SystemRoot'];
    if (windows == null) throw StateError('Windows required');
    if (!seal) {
      for (final name in ['manifest', ...members]) {
        await _local(
          p.join(from.path, '$name.dpapi'),
          FileSystemEntityType.file,
        );
      }
    }
    final result = await Process.run(
      p.join(
        windows,
        'System32',
        'WindowsPowerShell',
        'v1.0',
        'powershell.exe',
      ),
      ['-NoProfile', '-NonInteractive', '-Command', _script],
      environment: {
        'SNOWY_ARCHIVE_INPUT': from.path,
        'SNOWY_ARCHIVE_ID': id,
        'SNOWY_ARCHIVE_OUTPUT': to.path,
        'SNOWY_ARCHIVE_MODE': seal ? 'seal' : 'open',
        'SNOWY_ARCHIVE_MEMBERS': jsonEncode(members),
      },
    );
    if (result.exitCode != 0)
      throw StateError(
        'Windows archive protection or manifest verification failed (exit ${result.exitCode}, ${seal ? "seal" : "open"})',
      );
  }

  static const _script = r'''
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Security
$names=ConvertFrom-Json $env:SNOWY_ARCHIVE_MEMBERS
$src=$env:SNOWY_ARCHIVE_INPUT
$dst=$env:SNOWY_ARCHIVE_OUTPUT
$hash=[Security.Cryptography.SHA256]::Create()
try{
  if($env:SNOWY_ARCHIVE_MODE -eq 'seal'){
    $checks=@{}
    foreach($n in $names){
      $bytes=[IO.File]::ReadAllBytes((Join-Path $src $n))
      $checks[$n]=[Convert]::ToBase64String($hash.ComputeHash($bytes))
      [IO.File]::WriteAllBytes((Join-Path $dst ($n+'.dpapi')),[Security.Cryptography.ProtectedData]::Protect($bytes,$null,'CurrentUser'))
    }
    $json=@{version=1;id=$env:SNOWY_ARCHIVE_ID;application='SnowyClinicalTraining';sha256=$checks}|ConvertTo-Json -Compress
    [IO.File]::WriteAllBytes((Join-Path $dst 'manifest.dpapi'),[Security.Cryptography.ProtectedData]::Protect([Text.Encoding]::UTF8.GetBytes($json),$null,'CurrentUser'))
  }else{
    $manifest=ConvertFrom-Json ([Text.Encoding]::UTF8.GetString([Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes((Join-Path $src 'manifest.dpapi')),$null,'CurrentUser')))
    if($manifest.version -ne 1 -or $manifest.id -cne $env:SNOWY_ARCHIVE_ID -or $manifest.application -cne 'SnowyClinicalTraining'){throw 'Manifest rejected'}
    foreach($n in $names){
      $bytes=[Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes((Join-Path $src ($n+'.dpapi'))),$null,'CurrentUser')
      if([Convert]::ToBase64String($hash.ComputeHash($bytes)) -cne $manifest.sha256.$n){throw 'Digest mismatch'}
      [IO.File]::WriteAllBytes((Join-Path $dst $n),$bytes)
    }
  }
}catch{exit (100+$_.InvocationInfo.ScriptLineNumber)}finally{$hash.Dispose()}
''';
}
