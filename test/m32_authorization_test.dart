import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snowy_clinic/app.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/registration/data/sqlite_registration_repository.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import 'package:snowy_clinic/features/scheduling/scheduling_repository.dart';
import 'package:snowy_clinic/features/scheduling/sqlite_scheduling_repository.dart';
import 'package:snowy_clinic/features/training/domain/training_authorization.dart';
import 'package:snowy_clinic/features/training/domain/training_session.dart';
import 'package:snowy_clinic/features/training/presentation/protected_authorization_dialog.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const org = TrainingSession.trainingOrganization;
const primary = TrainingSession.primaryBranch;
const secondary = 'training-branch-b';

void main() {
  final installation = Object();
  TrainingSession daily(
    String actor, {
    String branch = primary,
    Object? store,
  }) {
    final session = TrainingSession.daily(
      actor,
      organizationId: org,
      branchId: branch,
      installation: store ?? installation,
    );
    addTearDown(session.dispose);
    return session;
  }

  AuthorizationDenial? decide(
    TrainingSession session,
    TrainingOperation? operation, {
    String? actor,
    String branch = primary,
    String organization = org,
    Object? store,
    bool trainingConfigured = true,
    bool permitted = true,
    int? revision,
  }) => TrainingAuthorization.evaluate(
    session: session,
    operation: operation,
    actorId: actor ?? session.actorId,
    organizationId: organization,
    branchId: branch,
    installation: store ?? installation,
    trainingConfigured: trainingConfigured,
    revision: revision ?? session.revision,
    permitted: permitted,
  );

  test(
    'operation and permission are explicit and normal roles remain scoped',
    () {
      final receptionist = daily('reception');
      expect(TrainingOperation.identity('unsupported'), isNull);
      expect(TrainingOperation.schedulingCommand('agenda'), isNull);
      expect(decide(receptionist, null), AuthorizationDenial.unknownOperation);
      expect(
        decide(receptionist, TrainingOperation.agenda, permitted: false),
        AuthorizationDenial.missingPermission,
      );
      expect(decide(receptionist, TrainingOperation.book), isNull);
      expect(
        decide(daily('observer'), TrainingOperation.searchIdentity),
        isNull,
      );
      expect(
        decide(daily('observer'), TrainingOperation.agenda),
        AuthorizationDenial.missingPermission,
      );
      expect(
        decide(daily('training-clinician'), TrainingOperation.book),
        AuthorizationDenial.missingPermission,
      );
      final branchB = daily('reception', branch: secondary);
      expect(
        decide(branchB, TrainingOperation.agenda, branch: secondary),
        isNull,
      );
      expect(
        decide(branchB, TrainingOperation.createIdentity, branch: secondary),
        AuthorizationDenial.missingPermission,
      );
    },
  );

  test(
    'organization, branch, actor and installation must match the same use',
    () {
      final session = daily('reception');
      expect(
        decide(session, TrainingOperation.agenda, branch: secondary),
        AuthorizationDenial.outsideScope,
      );
      expect(
        decide(session, TrainingOperation.agenda, organization: 'another-org'),
        AuthorizationDenial.outsideScope,
      );
      expect(
        decide(session, TrainingOperation.agenda, store: Object()),
        AuthorizationDenial.outsideScope,
      );
      expect(
        decide(session, TrainingOperation.agenda, trainingConfigured: false),
        AuthorizationDenial.outsideScope,
      );
      expect(
        decide(session, TrainingOperation.agenda, actor: 'observer'),
        AuthorizationDenial.invalidSession,
      );
    },
  );

  test(
    'an old decision cannot replay after suspension, restoration or revocation',
    () {
      final first = daily('reception');
      final epoch = first.revision;
      expect(decide(first, TrainingOperation.agenda, revision: epoch), isNull);
      first.loseContext();
      expect(
        decide(first, TrainingOperation.agenda, revision: epoch),
        AuthorizationDenial.unavailableContext,
      );
      first.restoreOriginalContext();
      expect(
        decide(first, TrainingOperation.agenda, revision: epoch),
        AuthorizationDenial.staleSession,
      );
      expect(decide(first, TrainingOperation.agenda), isNull);
      first.invalidateAuthorization();
      first.restoreOriginalContext();
      expect(
        decide(first, TrainingOperation.agenda),
        AuthorizationDenial.invalidSession,
      );
      final replacement = daily('reception');
      expect(decide(replacement, TrainingOperation.agenda), isNull);
      expect(
        decide(first, TrainingOperation.agenda, revision: replacement.revision),
        AuthorizationDenial.invalidSession,
      );
    },
  );

  test(
    'daily actor roles cannot issue or substitute admin and clinical proof',
    () {
      for (final actor in ['reception', 'admin-reader', 'training-clinician']) {
        final session = daily(actor);
        expect(session.administrativeRead, isFalse);
        for (final operation in TrainingOperation.values.where(
          (op) => op.level != ProtectionLevel.normalAccess,
        )) {
          expect(
            decide(session, operation),
            AuthorizationDenial.protectedOperation,
            reason: '${operation.id} must stay closed for $actor',
          );
        }
      }
      final fixture = TrainingSession('admin-reader');
      addTearDown(fixture.dispose);
      for (final operation in [
        TrainingOperation.clinicalApprove,
        TrainingOperation.finance,
        TrainingOperation.recoverPin,
      ]) {
        expect(
          decide(fixture, operation),
          AuthorizationDenial.protectedOperation,
        );
      }
    },
  );

  test(
    'direct and concurrent repository calls cannot widen daily scope',
    () async {
      sqfliteFfiInit();
      final dir = await Directory.systemTemp.createTemp('snowy_m32_scope_');
      addTearDown(() => dir.delete(recursive: true));
      final store = LocalDatabase(
        path: '${dir.path}/allowed.sqlite',
        factory: databaseFactoryFfi,
        syntheticTraining: true,
      );
      addTearDown(store.close);
      final foreignPath = '${dir.path}/foreign.sqlite';
      final foreign = LocalDatabase(
        path: foreignPath,
        factory: databaseFactoryFfi,
        syntheticTraining: true,
      );
      addTearDown(foreign.close);
      final session = daily('reception', store: store);
      final permissive = SchedulingGrants(
        actorId: 'reception',
        branches: {primary, secondary},
        agenda: true,
        book: true,
        manage: true,
        cancel: true,
        reschedule: true,
      );
      final repo = SqliteSchedulingRepository(
        store,
        session,
        grants: permissive,
      );
      final wrongDevice = SqliteSchedulingRepository(
        foreign,
        session,
        grants: permissive,
      );
      final date = DateTime(2026, 11, 26);
      final denied = throwsA(
        isA<BookingFailure>().having(
          (failure) => failure.code,
          'code',
          'scheduling_denied',
        ),
      );
      await Future.wait([
        expectLater(repo.agenda(secondary, date, 1), denied),
        expectLater(wrongDevice.agenda(primary, date, 1), denied),
        expectLater(repo.history(primary, 'synthetic-booking'), denied),
        for (final action in [
          'cancel',
          'reschedule',
          'weekly',
          'exception',
          'unknown',
          'agenda',
        ])
          expectLater(
            repo.execute(
              SchedulingCommand(
                id: 'synthetic-$action',
                branchId: primary,
                action: action,
              ),
            ),
            denied,
          ),
        expectLater(
          repo.recover(
            SchedulingCommand(
              id: 'synthetic-replay',
              branchId: primary,
              action: 'reschedule',
            ),
          ),
          denied,
        ),
      ]);
      expect(await File(foreignPath).exists(), isFalse);
      expect(await repo.agenda(primary, date, 1), isEmpty);
      final registration = SqliteRegistrationRepository(
        store,
        session: session,
      );
      await expectLater(
        registration.audit('synthetic-booking'),
        throwsA(isA<RegistrationFailure>()),
      );
      final db = await store.database;
      expect(await db.query('scheduling_operations'), isEmpty);
    },
  );

  testWidgets('normal app navigation has no named protected routes', (
    tester,
  ) async {
    await tester.pumpWidget(
      SnowyApp(
        trainingStore: LocalDatabase(
          path: ':memory:',
          factory: databaseFactoryFfi,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    for (final route in ['/finance', '/clinical', '/admin']) {
      expect(() => navigator.pushNamed<void>(route), throwsFlutterError);
    }
  });

  testWidgets(
    'training preview distinguishes context and never accepts input',
    (tester) async {
      for (final locale in const [Locale('en'), Locale('ar')]) {
        for (final kind in AuthorizationPromptKind.values) {
          for (final state in AuthorizationPromptState.values) {
            await tester.pumpWidget(
              MaterialApp(
                locale: locale,
                supportedLocales: const [Locale('en'), Locale('ar')],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                home: Scaffold(
                  body: ProtectedAuthorizationDialog(
                    kind: kind,
                    status: state,
                    operationLabel: 'Synthetic operation',
                    scopeLabel: 'Synthetic branch',
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            final field = tester.widget<TextField>(find.byType(TextField));
            expect(field.obscureText, isTrue);
            expect(field.enabled, isFalse);
            expect(
              tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
              isNull,
            );
            expect(
              Directionality.of(tester.element(find.byType(TextField))),
              locale.languageCode == 'ar'
                  ? TextDirection.rtl
                  : TextDirection.ltr,
            );
          }
        }
      }
    },
  );
}
