import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/registration/data/sqlite_registration_repository.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import 'package:snowy_clinic/features/administrative_profile/domain/administrative_profile_repository.dart';

void main() {
  sqfliteFfiInit();
  test(
    'M1.3 synthetic administrative profile survives process restart',
    () async {
      const path = String.fromEnvironment('M13_DB'),
          phase = String.fromEnvironment('M13_PHASE');
      if (!path.replaceAll('\\', '/').contains('/snowy_m13_restart_') ||
          !path.endsWith('restart.sqlite'))
        throw StateError('Only an isolated M1.3 restart fixture is allowed');
      expect(await File(path).exists(), phase == 'read');
      final store = LocalDatabase(
        path: path,
        factory: databaseFactoryFfi,
        syntheticTraining: phase == 'write',
      );
      final creator = SqliteRegistrationRepository(store),
          reader = SqliteRegistrationRepository(store, actorId: 'admin-reader');
      try {
        if (phase == 'write') {
          await creator.selectBranch((await creator.branches()).single);
          final fixture = TrainingEvidenceFixture.cases.first;
          await creator.prepare('restart-profile', fixture.input, fixture.id);
          expect(
            (await creator.complete('restart-profile')).resultReference,
            'SN-1005',
          );
          final profile = (await reader.readAdministrativeProfile(
            'SN-1005',
          )).profile!;
          final patientId = (await (await store.database).query(
            'patients',
            columns: ['id'],
            where: 'file_number = ?',
            whereArgs: [profile.reference],
          )).single['id'];
          await File('$path.checkpoint.json').writeAsString(
            jsonEncode({
              'id': patientId,
              'name': profile.name,
              'reference': profile.reference,
              'year': profile.birthYear,
              'tail': profile.phoneLastFour,
            }),
          );
        } else if (phase == 'read') {
          expect((await reader.selectedBranch())!.id, 'training-branch');
          final before =
              jsonDecode(await File('$path.checkpoint.json').readAsString())
                  as Map<String, dynamic>;
          final result = await reader.readAdministrativeProfile(
            before['reference'] as String,
          );
          expect(result.status, AdministrativeReadStatus.ready);
          final profile = result.profile!;
          final patientId = (await (await store.database).query(
            'patients',
            columns: ['id'],
            where: 'file_number = ?',
            whereArgs: [profile.reference],
          )).single['id'];
          expect({
            'id': patientId,
            'name': profile.name,
            'reference': profile.reference,
            'year': profile.birthYear,
            'tail': profile.phoneLastFour,
          }, before);
          expect(
            (await creator.complete('restart-profile')).resultReference,
            'SN-1005',
          );
          expect(
            (await creator.readAdministrativeProfile('SN-1005')).status,
            AdministrativeReadStatus.permissionDenied,
          );
          expect(
            (await reader.readAdministrativeProfile('SN-1001')).status,
            AdministrativeReadStatus.identityUnresolved,
          );
          expect((await (await store.database).query('patients')).length, 5);
          expect(
            (await (await store.database).query(
              'registration_audit',
              where: 'action = ?',
              whereArgs: ['administrative_profile_read'],
            )),
            hasLength(2),
          );
        } else {
          throw StateError('Use write or read phase');
        }
        expect(
          await (await store.database).getVersion(),
          LocalDatabase.version,
        );
        expect(
          await (await store.database).rawQuery('PRAGMA foreign_key_check'),
          isEmpty,
        );
      } finally {
        await store.close();
      }
    },
  );
}
