import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/registration/data/sqlite_registration_repository.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';

/// Run in two separate flutter-test processes. Never accepts a clinic database.
void main() {
  sqfliteFfiInit();
  test('isolated synthetic process-restart probe', () async {
    const path = String.fromEnvironment('M12_DB');
    const phase = String.fromEnvironment('M12_PHASE');
    if (!path.replaceAll('\\', '/').contains('/snowy_m12_restart_') ||
        !path.endsWith('restart.sqlite'))
      throw StateError(
        'Only an explicitly isolated restart fixture is allowed',
      );
    if (phase == 'write') expect(await File(path).exists(), false);
    if (phase == 'read') expect(await File(path).exists(), true);
    final store = LocalDatabase(
      path: path,
      factory: databaseFactoryFfi,
      syntheticTraining: phase == 'write',
    );
    final reception = SqliteRegistrationRepository(store);
    final reviewer = SqliteRegistrationRepository(store, actorId: 'reviewer');
    try {
      if (phase == 'write') {
        await reception.selectBranch((await reception.branches()).single);
        final fresh = TrainingEvidenceFixture.cases.singleWhere(
          (f) => f.id == 'independent-new',
        );
        final duplicate = TrainingEvidenceFixture.cases.singleWhere(
          (f) => f.id == 'shared-phone',
        );
        await reception.prepare('restart-committed', fresh.input, fresh.id);
        expect(
          (await reception.complete('restart-committed')).resultReference,
          'SN-1005',
        );
        final held = await reception.prepare(
          'restart-held',
          duplicate.input,
          duplicate.id,
        );
        await reviewer.review(
          held.reviewId!,
          0,
          ReviewDecision.reviewed,
          ReviewReason.distinctSynthetic,
        );
        final patient = (await (await store.database).query(
          'patients',
          where: 'file_number = ?',
          whereArgs: ['SN-1005'],
        )).single;
        await File('$path.checkpoint.json').writeAsString(jsonEncode(patient));
      } else if (phase == 'read') {
        expect((await reception.selectedBranch())!.id, 'training-branch');
        final operations = await reception.operations();
        expect(operations, hasLength(2));
        expect(
          operations.singleWhere((o) => o.id == 'restart-held').reviewState,
          'reviewed',
        );
        expect(
          (await reception.complete('restart-committed')).resultReference,
          'SN-1005',
        );
        final preserved = (await (await store.database).query(
          'patients',
          where: 'file_number = ?',
          whereArgs: ['SN-1005'],
        )).single;
        expect(
          preserved,
          jsonDecode(await File('$path.checkpoint.json').readAsString()),
        );
        expect(
          (await reception.complete('restart-held')).resultReference,
          'SN-1006',
        );
        expect(
          (await reception.audit(
            'restart-held',
          )).any((a) => a.action == 'review_reviewed'),
          true,
        );
        expect((await (await store.database).query('patients')).length, 6);
      } else {
        throw StateError('Specify write or read phase');
      }
      expect(
        await (await store.database).rawQuery('PRAGMA foreign_key_check'),
        isEmpty,
      );
    } finally {
      await store.close();
    }
  });
}
