import 'dart:async';
import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:snowy_clinic/features/appointments/appointment_screen.dart';
import 'package:snowy_clinic/features/scheduling/doctor_appointment_adapter.dart';
import 'm22_ui_test.dart' show ScheduleUiFake;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snowy_clinic/core/workspace_exit_scope.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/registration/data/sqlite_registration_repository.dart';
import 'package:snowy_clinic/features/registration/domain/registration_repository.dart';
import 'package:snowy_clinic/features/scheduling/scheduling_repository.dart';
import 'package:snowy_clinic/features/scheduling/sqlite_scheduling_repository.dart';
import 'package:snowy_clinic/features/training/cubit/training_startup_cubit.dart';
import 'package:snowy_clinic/features/training/data/sqlite_training_repository.dart';
import 'package:snowy_clinic/features/training/training_startup.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _primary = TrainingBranch(
  organizationId: 'training-org',
  id: 'training-branch',
  organizationName: 'مؤسسة تدريبية',
  name: 'فرع التدريب',
);
const _secondary = TrainingBranch(
  organizationId: 'training-org',
  id: 'training-branch-b',
  organizationName: 'مؤسسة تدريبية',
  name: 'فرع تدريبي ب',
);

Finder _key(String value) => find.byKey(ValueKey(value));

Future<void> _tap(WidgetTester tester, String key) async {
  final target = _key(key);
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _sessionAction(WidgetTester tester, String key) async {
  if (_key('workspace-session-menu').evaluate().isNotEmpty) {
    await _tap(tester, 'workspace-session-menu');
  }
  await _tap(tester, key);
}

Widget _app({
  Future<List<TrainingBranch>> Function()? load,
  Future<void> Function(TrainingBranch)? confirm,
  void Function(EmployeeUse, TrainingDailyRoute)? open,
  Widget Function(TrainingDailyRoute)? feature,
}) => MaterialApp(
  supportedLocales: const [Locale('en'), Locale('ar')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: TrainingStartup(
    installation: Object(),
    loadBranches: load ?? () async => [_primary, _secondary],
    confirmBranch: confirm ?? (_) async {},
    buildDailyRoute: (use, route, english) {
      open?.call(use, route);
      return feature?.call(route) ??
          Scaffold(
            appBar: AppBar(),
            body: const Text('Daily feature', key: Key('test-feature')),
          );
    },
  ),
);

Future<void> _confirm(
  WidgetTester tester, [
  String branch = 'training-branch',
]) async {
  await _tap(tester, 'startup-branch-$branch');
  await _tap(tester, 'startup-confirm-branch');
}

EmployeeUse? _currentUse(WidgetTester tester) =>
    BlocProvider.of<TrainingStartupCubit>(
      tester.element(
        find
            .descendant(
              of: find.byType(TrainingStartup),
              matching: find.byType(Scaffold),
            )
            .first,
      ),
    ).state.use;

void main() {
  sqfliteFfiInit();

  for (final draft in [false, true]) {
    testWidgets('Windows exit from nested booking, draft=$draft', (
      tester,
    ) async {
      final repository = DoctorAppointmentAdapter(
        ScheduleUiFake(),
        'training-branch',
      );
      await tester.pumpWidget(
        _app(
          feature: (_) => Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => AppointmentScreen(
                      repository: repository,
                      reference: 'SN-1005',
                    ),
                  ),
                ),
                child: const Text('Open booking'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _confirm(tester);
      await _tap(tester, 'startup-profile-reception');
      final use = _currentUse(tester);
      await tester.tap(find.text('Open booking'));
      await tester.pumpAndSettle();
      expect(find.byType(AppointmentScreen), findsOneWidget);
      if (draft) {
        final duration = _key('booking-duration');
        await tester.scrollUntilVisible(
          duration,
          100,
          scrollable: find
              .descendant(
                of: find.byType(AppointmentScreen),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.enterText(duration, '45');
        final cancel = tester.binding.handleRequestAppExit();
        await tester.pumpAndSettle();
        await tester.tap(find.text('كمّل التعديل'));
        await tester.pumpAndSettle();
        expect(await cancel, AppExitResponse.cancel);
        expect(_currentUse(tester), same(use));
        expect(find.text('45'), findsOneWidget);
      }
      final exit = tester.binding.handleRequestAppExit();
      await tester.pumpAndSettle();
      if (draft) {
        await tester.tap(find.text('تجاهل المدخلات'));
        await tester.pumpAndSettle();
      }
      expect(await exit, AppExitResponse.exit);
      expect(_currentUse(tester), isNull);
    });
  }

  testWidgets(
    'startup waits for a verified branch and offers safe retry on failure',
    (tester) async {
      final ready = Completer<List<TrainingBranch>>();
      var attempts = 0;
      await tester.pumpWidget(
        _app(
          load: () => ready.future,
          confirm: (branch) async {
            expect(branch, _primary);
            if (++attempts == 1) throw StateError('synthetic test failure');
          },
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(_key('startup-profile-reception'), findsNothing);
      ready.complete([_primary]);
      await tester.pumpAndSettle();
      expect(
        tester.widget<FilledButton>(_key('startup-confirm-branch')).onPressed,
        isNull,
      );
      await _confirm(tester);
      expect(_key('startup-profile-reception'), findsNothing);
      await tester.tap(find.text('إعادة المحاولة'));
      await tester.pumpAndSettle();
      await _confirm(tester);
      expect(_key('startup-profile-reception'), findsOneWidget);
      expect(_key('startup-profile-doctorOmar'), findsNothing);
      expect(attempts, 2);
    },
  );

  testWidgets(
    'switch/end create independent sessions and scope the daily destinations',
    (tester) async {
      EmployeeUse? previousUse;
      final visited = <TrainingDailyRoute>[];
      await tester.pumpWidget(
        _app(
          open: (use, route) {
            visited.add(route);
            previousUse ??= use;
          },
        ),
      );
      await tester.pumpAndSettle();
      await _confirm(tester);
      await _tap(tester, 'startup-profile-reception');
      final first = _currentUse(tester)?.id;
      expect(first, isNotNull);
      expect(find.text(first ?? ''), findsNothing);
      expect(_key('training-workspace'), findsOneWidget);
      expect(visited.first, TrainingDailyRoute.agenda);
      await _tap(tester, 'workspace-session-menu');
      expect(_key('startup-started-at'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(first, matches(RegExp(r'^[0-9a-f-]{36}$')));
      expect(_key('startup-open-agenda'), findsOneWidget);
      expect(_key('startup-open-registration'), findsOneWidget);
      await _tap(tester, 'startup-open-search');
      expect(visited.last, TrainingDailyRoute.search);
      expect(_currentUse(tester)?.id, first);
      await _sessionAction(tester, 'startup-switch');
      expect(previousUse?.scope.valid, isFalse);
      await _tap(tester, 'startup-profile-search');
      expect(_currentUse(tester)?.id, isNot(first));
      expect(_key('startup-open-agenda'), findsNothing);
      expect(_key('startup-open-registration'), findsNothing);
      await _sessionAction(tester, 'startup-end');
      expect(_key('startup-ended'), findsOneWidget);
      expect(_currentUse(tester), isNull);
      await tester.tap(find.text('تغيير الفرع'));
      await tester.pumpAndSettle();
      await _confirm(tester, 'training-branch-b');
      expect(_key('startup-profile-search'), findsNothing);
      await _tap(tester, 'startup-profile-doctor');
      expect(_key('startup-open-agenda'), findsOneWidget);
      expect(_key('startup-open-registration'), findsNothing);
      expect(_key('startup-open-search'), findsNothing);
      await _sessionAction(tester, 'startup-end');
    },
  );

  testWidgets(
    'keyboard activity resets idle; suspension hides the route and reconfirms the same use',
    (tester) async {
      EmployeeUse? current;
      await tester.pumpWidget(_app(open: (use, _) => current = use));
      await tester.pumpAndSettle();
      await _confirm(tester);
      await _tap(tester, 'startup-profile-reception');
      final id = _currentUse(tester)?.id;
      await _tap(tester, 'startup-open-agenda');
      await tester.pump(const Duration(minutes: 9, seconds: 58));
      expect(_key('test-feature'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump(const Duration(minutes: 9, seconds: 59));
      expect(_key('test-feature'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(current?.scope.contextValid, isFalse);
      expect(_key('test-feature'), findsNothing);
      expect(_key('startup-switch'), findsOneWidget);
      await _tap(tester, 'startup-resume');
      expect(current?.scope.contextValid, isTrue);
      expect(_key('test-feature'), findsOneWidget);
      expect(_currentUse(tester)?.id, id);
      await _sessionAction(tester, 'startup-end');
    },
  );

  testWidgets(
    'suspension conceals feature dialogs and keeps a failed reconfirmation closed',
    (tester) async {
      var confirmed = 0;
      await tester.pumpWidget(
        MaterialApp(
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: TrainingStartup(
            installation: Object(),
            loadBranches: () async => [_primary],
            confirmBranch: (_) async {
              if (++confirmed == 2)
                throw StateError('Synthetic context unavailable');
            },
            buildDailyRoute: (_, _, _) => Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    useRootNavigator: false,
                    builder: (_) => const AlertDialog(
                      title: Text('Synthetic feature dialog'),
                    ),
                  ),
                  child: const Text('Open test dialog'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _confirm(tester);
      await _tap(tester, 'startup-profile-reception');
      await _tap(tester, 'startup-open-agenda');
      await tester.tap(find.text('Open test dialog'));
      await tester.pumpAndSettle();
      expect(find.text('Synthetic feature dialog'), findsOneWidget);
      await tester.pump(TrainingStartupCubit.idleLimit);
      await tester.pumpAndSettle();
      expect(find.text('Synthetic feature dialog'), findsNothing);
      expect(_key('startup-exit-guard'), findsOneWidget);
      expect(_key('startup-end'), findsNothing);
      expect(_key('startup-switch'), findsNothing);
      await _tap(tester, 'startup-resume');
      expect(find.text('Synthetic feature dialog'), findsNothing);
      expect(_key('startup-exit-guard'), findsOneWidget);
      expect(_key('startup-end'), findsNothing);
      expect(_key('startup-switch'), findsNothing);
      await _tap(tester, 'startup-resume');
      expect(find.text('Synthetic feature dialog'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'a paused session home can switch and end without restoring its grant',
    (tester) async {
      var confirms = 0;
      await tester.pumpWidget(
        _app(
          confirm: (_) async {
            confirms++;
          },
        ),
      );
      await tester.pumpAndSettle();
      await _confirm(tester);
      await _tap(tester, 'startup-profile-reception');
      final oldUse = _currentUse(tester);
      await tester.pump(TrainingStartupCubit.idleLimit);
      await tester.pumpAndSettle();
      expect(oldUse?.scope.contextValid, isFalse);
      await _tap(tester, 'startup-switch');
      expect(oldUse?.scope.valid, isFalse);
      await _tap(tester, 'startup-profile-doctor');
      final newUse = _currentUse(tester);
      expect(newUse?.id, isNot(oldUse?.id));
      expect(_key('startup-open-registration'), findsNothing);
      await tester.pump(TrainingStartupCubit.idleLimit);
      await tester.pumpAndSettle();
      await _sessionAction(tester, 'startup-end');
      expect(newUse?.scope.valid, isFalse);
      expect(_currentUse(tester), isNull);
      expect(confirms, 1);
    },
  );

  testWidgets(
    'profile cards wrap at narrow width and work with keyboard and semantics',
    (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(_app());
        await tester.pumpAndSettle();
        await _confirm(tester);
        final reception = _key('startup-profile-reception');
        final doctor = _key('startup-profile-doctor');
        expect(
          tester.getTopLeft(doctor).dy,
          greaterThan(tester.getTopLeft(reception).dy),
        );
        expect(find.text('مريم سالم'), findsOneWidget);
        expect(find.text('موظف تسجيل'), findsOneWidget);
        expect(tester.getSemantics(reception).label, contains('مريم سالم'));
        expect(tester.getSemantics(reception).label, contains('موظف تسجيل'));
        final cardText = tester.element(find.text('مريم سالم'));
        final focus = Focus.of(cardText);
        for (var step = 0; step < 8 && !focus.hasPrimaryFocus; step++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
        }
        expect(focus.hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(_currentUse(tester)?.profile, DailyTrainingProfile.reception);
        await _sessionAction(tester, 'startup-end');
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets('startup and active workspace adapt to English and dark theme', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('English'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm organization and branch'), findsOneWidget);
    await _confirm(tester);
    await _tap(tester, 'startup-profile-doctor');
    expect(find.text('Active session'), findsOneWidget);
    await tester.tap(find.byTooltip('Dark mode'));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(_key('startup-current-profile'))).brightness,
      Brightness.dark,
    );
    await tester.tap(find.byTooltip('العربية'));
    await tester.pumpAndSettle();
    expect(find.text('جلسة نشطة'), findsOneWidget);
    expect(
      Directionality.of(tester.element(_key('startup-current-profile'))),
      TextDirection.rtl,
    );
    await _sessionAction(tester, 'startup-end');
  });

  testWidgets('workspace adapts navigation and denies unknown routes', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 960);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final opened = <TrainingDailyRoute>[];
    await tester.pumpWidget(_app(open: (_, route) => opened.add(route)));
    await tester.pumpAndSettle();
    await _confirm(tester);
    await _tap(tester, 'startup-profile-reception');
    expect(_key('workspace-sidebar'), findsOneWidget);
    expect(opened.last, TrainingDailyRoute.agenda);
    final use = _currentUse(tester);
    final searchFocus = tester
        .widget<ListTile>(_key('startup-open-search'))
        .focusNode!;
    for (
      var attempt = 0;
      attempt < 16 && !searchFocus.hasPrimaryFocus;
      attempt++
    ) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(
      searchFocus.hasPrimaryFocus,
      isTrue,
      reason: debugDescribeFocusTree(),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(opened.last, TrainingDailyRoute.search);
    expect(_currentUse(tester), same(use));
    await _tap(tester, 'startup-open-agenda');
    tester.view.physicalSize = const Size(768, 850);
    await tester.pumpAndSettle();
    expect(_key('workspace-compact-navigation'), findsOneWidget);
    tester.view.physicalSize = const Size(360, 740);
    await tester.pumpAndSettle();
    expect(_key('workspace-mobile-navigation'), findsOneWidget);

    final feature = tester.element(_key('test-feature'));
    final nav = Navigator.of(feature);
    unawaited(nav.pushNamed<void>('/finance'));
    await tester.pumpAndSettle();
    expect(find.text('الوجهة غير متاحة'), findsOneWidget);
    expect(opened.last, TrainingDailyRoute.agenda);
    nav.pop();
    await tester.pumpAndSettle();
    await _tap(tester, 'startup-open-search');
    expect(opened.last, TrainingDailyRoute.search);
    expect(_currentUse(tester), same(use));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'pending work and cancelled draft review keep the original workspace',
    (tester) async {
      var pending = true;
      await tester.pumpWidget(
        _app(
          feature: (route) => Builder(
            builder: (context) {
              final guard = WorkspaceExitScope.maybeOf(context)!;
              guard.isClear = () => !pending;
              guard.confirm = () async {
                if (pending) return false;
                return await showDialog<bool>(
                      context: context,
                      useRootNavigator: false,
                      builder: (dialog) => AlertDialog(
                        title: const Text('Confirm draft exit'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(dialog, false),
                            child: const Text('Keep draft'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(dialog, true),
                            child: const Text('Discard draft'),
                          ),
                        ],
                      ),
                    ) ??
                    false;
              };
              return Scaffold(
                body: Text(route.name, key: const Key('guarded-feature')),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _confirm(tester);
      await _tap(tester, 'startup-profile-reception');
      final use = _currentUse(tester);
      await _tap(tester, 'startup-open-registration');
      expect(find.text('agenda'), findsOneWidget);
      await _sessionAction(tester, 'startup-end');
      expect(_currentUse(tester), same(use));
      pending = false;
      await _tap(tester, 'startup-open-registration');
      await tester.tap(find.text('Keep draft'));
      await tester.pumpAndSettle();
      expect(find.text('agenda'), findsOneWidget);
      await _tap(tester, 'startup-open-registration');
      await tester.tap(find.text('Discard draft'));
      await tester.pumpAndSettle();
      expect(find.text('registration'), findsOneWidget);
      expect(_currentUse(tester), same(use));
    },
  );

  test(
    'foreign and explicitly non-training stores cannot enter startup',
    () async {
      final dir = await Directory.systemTemp.createTemp('snowy_m31_isolation_');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/snowy-training-m12.sqlite');
      final legacy = LocalDatabase(
        path: file.path,
        factory: databaseFactoryFfi,
      );
      expect(
        await SqliteTrainingRepository(legacy).eligibleBranches(),
        isEmpty,
      );
      expect(await file.exists(), isFalse);
      await legacy.database;
      await legacy.close();
      final renamed = LocalDatabase(
        path: file.path,
        factory: databaseFactoryFfi,
        syntheticTraining: true,
      );
      try {
        expect(
          await SqliteTrainingRepository(renamed).eligibleBranches(),
          isEmpty,
        );
      } finally {
        await renamed.close();
      }
    },
  );

  test(
    'training repository rejects cross-branch reads, protected actions and suspended access',
    () async {
      final dir = await Directory.systemTemp.createTemp('snowy_m31_scope_');
      addTearDown(() => dir.delete(recursive: true));
      final store = LocalDatabase(
        path: '${dir.path}/isolated.sqlite',
        factory: databaseFactoryFfi,
        syntheticTraining: true,
      );
      addTearDown(store.close);
      final branches = SqliteTrainingRepository(store);
      final allowed = await branches.eligibleBranches();
      expect(allowed.map((item) => item.id), [_primary.id, _secondary.id]);
      await branches.selectBranch(allowed.first);
      final use = EmployeeUse(
        allowed.first,
        DailyTrainingProfile.reception,
        installation: store,
      );
      addTearDown(use.scope.dispose);
      final agenda = SqliteSchedulingRepository(
        store,
        use.scope,
        grants: SchedulingGrants(
          actorId: use.profile.actorId,
          branches: {_primary.id},
          agenda: true,
          book: true,
          readHistory: false,
        ),
      );
      final registration = SqliteRegistrationRepository(
        store,
        session: use.scope,
        allowAuditRead: false,
      );
      final denied = throwsA(
        isA<BookingFailure>().having(
          (error) => error.code,
          'code',
          'scheduling_denied',
        ),
      );
      final date = DateTime(2026, 11, 26);
      expect(await agenda.agenda(_primary.id, date, 7), isEmpty);
      await expectLater(agenda.agenda(_secondary.id, date, 7), denied);
      await expectLater(
        agenda.history(_primary.id, 'synthetic-operation'),
        denied,
      );
      for (final action in ['cancel', 'reschedule']) {
        await expectLater(
          agenda.execute(
            SchedulingCommand(
              id: 'synthetic-$action',
              branchId: _primary.id,
              action: action,
            ),
          ),
          denied,
        );
      }
      expect(registration.canReadAdministrativeProfile, isFalse);
      expect(registration.canReview, isFalse);
      await expectLater(
        registration.audit('synthetic-operation'),
        throwsA(isA<RegistrationFailure>()),
      );
      use.scope.loseContext();
      await expectLater(agenda.agenda(_primary.id, date, 7), denied);
      await expectLater(
        registration.searchLocal('synthetic'),
        throwsA(isA<RegistrationFailure>()),
      );
      use.scope.restoreOriginalContext();
      expect(await agenda.agenda(_primary.id, date, 7), isEmpty);
    },
  );
}
