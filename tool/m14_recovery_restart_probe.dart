import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/registration/data/sqlite_registration_repository.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import 'package:snowy_clinic/features/registration/domain/operation_recovery_repository.dart';
import 'package:snowy_clinic/features/registration/cubit/registration_cubit.dart';
import 'package:snowy_clinic/features/administrative_profile/domain/administrative_profile_repository.dart';

void main() {
  sqfliteFfiInit();
  test(
    'M1.4 durable pending and unknown outcome recovery across process restart',
    () async {
      const path = String.fromEnvironment('M14_DB'),
          phase = String.fromEnvironment('M14_PHASE');
      if (!path.replaceAll('\\', '/').contains('/snowy_m14_restart_') ||
          !path.endsWith('restart.sqlite'))
        throw StateError('Only an isolated synthetic M1.4 fixture is allowed');
      expect(await File(path).exists(), phase == 'read');
      final store = LocalDatabase(
        path: path,
        factory: databaseFactoryFfi,
        syntheticTraining: phase == 'write',
      );
      final creator = SqliteRegistrationRepository(store),
          reviewer = SqliteRegistrationRepository(store, actorId: 'reviewer');
      final first = TrainingEvidenceFixture.cases.first,
          duplicate = TrainingEvidenceFixture.cases[1];
      try {
        if (phase == 'write') {
          await creator.selectBranch((await creator.branches()).single);
          await creator.prepare('pending-registration', first.input, first.id);
          final held = await creator.prepare(
            'review-unknown',
            duplicate.input,
            duplicate.id,
          );
          await reviewer.review(
            held.reviewId!,
            0,
            ReviewDecision.reviewed,
            ReviewReason.distinctSynthetic,
          );
          // Simulate interruption before creator completion/acknowledgement.
          final db = await store.database;
          await File('$path.checkpoint.json').writeAsString(
            jsonEncode(
              await db.query(
                'patients',
                columns: ['id', 'file_number'],
                orderBy: 'id',
              ),
            ),
          );
          expect(await db.query('patients'), hasLength(4));
        } else if (phase == 'read') {
          final db = await store.database;
          expect(
            await db.query(
              'patients',
              columns: ['id', 'file_number'],
              orderBy: 'id',
            ),
            jsonDecode(await File('$path.checkpoint.json').readAsString()),
          );
          expect((await creator.selectedBranch())!.id, 'training-branch');
          final cubit = RegistrationCubit(creator);
          await cubit.load();
          expect(cubit.state.current, isNotNull);
          expect(await db.query('patients'), hasLength(4));
          await cubit.close();
          final held = (await reviewer.reviewQueue()).single;
          expect(
            (await reviewer.recoverReview(
              held.reviewId!,
              0,
              ReviewDecision.reviewed,
              ReviewReason.distinctSynthetic,
            )).status,
            ReviewRecoveryStatus.applied,
          );
          await reviewer.review(
            held.reviewId!,
            0,
            ReviewDecision.reviewed,
            ReviewReason.distinctSynthetic,
          );
          expect(
            (await creator.recoverRegistration(
              'different-transport-id',
              first.input,
              first.id,
            ))!.id,
            'pending-registration',
          );
          expect(
            (await creator.complete('pending-registration')).resultReference,
            'SN-1005',
          );
          expect(
            (await creator.complete('review-unknown')).resultReference,
            'SN-1006',
          );
          await creator.complete('pending-registration');
          await creator.complete('review-unknown');
          expect(await db.query('patients'), hasLength(6));
          expect(
            await db.query(
              'registration_audit',
              where: "action = 'review_reviewed'",
            ),
            hasLength(1),
          );
          final reader = SqliteRegistrationRepository(
            store,
            actorId: 'admin-reader',
          );
          expect(
            (await reader.readAdministrativeProfile('SN-1005')).status,
            AdministrativeReadStatus.ready,
          );
          reader.trainingSession.revokeAdministrativeRead();
          expect(
            (await reader.readAdministrativeProfile('SN-1005')).status,
            AdministrativeReadStatus.permissionDenied,
          );
          final unknown = await db.query(
            'patient_context',
            where: "provenance = 'UNKNOWN'",
          );
          expect(unknown, hasLength(4));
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
