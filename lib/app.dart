import 'dart:async';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/common_widgets.dart';
import 'core/theme.dart';
import 'data/local_database.dart';
import 'features/training/data/sqlite_employee_usage_store.dart';
import 'features/training/data/sqlite_training_repository.dart';
import 'features/training/domain/training_repository.dart';
import 'features/training/domain/training_authorization.dart';
import 'features/training/training_workspace.dart';
import 'features/training/cubit/training_startup_cubit.dart';
import 'features/training/training_startup.dart';
import 'features/training/daily_training_search.dart';
import 'features/registration/data/sqlite_registration_repository.dart';
import 'features/scheduling/doctor_appointment_adapter.dart';
import 'features/scheduling/scheduling_repository.dart';
import 'features/scheduling/scheduling_screen.dart';
import 'features/scheduling/sqlite_scheduling_repository.dart';
import 'features/registration/registration_screen.dart';
import 'features/patients/data/sqlite_patient_repository.dart';
import 'features/patients/domain/entities/patient.dart';
import 'features/patients/domain/patient_repository.dart';
import 'features/patients/cubit/patients_cubit.dart';
import 'features/dashboard/cubit/dashboard_cubit.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/patients/patients_screen.dart';

class SnowyApp extends StatelessWidget {
  const SnowyApp({
    super.key,
    this.repository,
    this.trainingRepository,
    this.trainingStore,
    this.allowLegacyHarness = false,
    this.isolatedReception = false,
  });
  final PatientRepository? repository;
  final TrainingRepository? trainingRepository;
  final LocalDatabase? trainingStore;
  final bool allowLegacyHarness;
  final bool isolatedReception;

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider<PatientRepository>(
      create: (_) =>
          repository ??
          SqlitePatientRepository(
            trainingStore ??
                LocalDatabase(
                  fileName: 'snowy-training-m12.sqlite',
                  syntheticTraining: true,
                ),
            allowLegacyAccess: false,
          ),
      dispose: (value) {
        if (repository == null && value is SqlitePatientRepository) {
          unawaited(value.store.close());
        }
      },
      child: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (context) =>
                PatientsCubit(context.read<PatientRepository>())..load(),
          ),
          BlocProvider(
            create: (context) =>
                DashboardCubit(context.read<PatientRepository>())..load(),
          ),
        ],
        child: MaterialApp(
          title: 'Snowy — Training only',
          debugShowCheckedModeBanner: false,
          theme: buildSnowyTheme(),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
          home: Builder(
            builder: (context) {
              final patients = context.read<PatientRepository>();
              if (repository == null &&
                  trainingRepository == null &&
                  patients is SqlitePatientRepository)
                return _dailyTrainingHome(patients.store, isolatedReception);
              final training =
                  trainingRepository ??
                  (patients is SqlitePatientRepository
                      ? SqliteTrainingRepository(patients.store)
                      : null);
              // Non-SQLite repository injection keeps the existing isolated UI
              // harness compatible. Production composition always enters training.
              return training == null
                  ? (allowLegacyHarness
                        ? const SnowyShell()
                        : const Scaffold(
                            body: Center(
                              child: Text('الوصول الكامل غير متاح لهذه الجلسة'),
                            ),
                          ))
                  : TrainingWorkspace(
                      repository: training,
                      allowLegacyAccess: allowLegacyHarness,
                      legacyWorkspace: const SnowyShell(),
                    );
            },
          ),
        ),
      ),
    );
  }
}

Widget _dailyTrainingHome(LocalDatabase store, bool isolatedReception) {
  final branches = SqliteTrainingRepository(store);
  return TrainingStartup(
    installation: store,
    usageStore: SqliteEmployeeUsageStore(
      installation: store,
      factory: store.factory,
      eligibleBranches: branches.eligibleBranches,
      resolvePath: () async {
        final trainingPath = store.path;
        if (trainingPath != null) return '$trainingPath.employee-usage.sqlite';
        final support = await getApplicationSupportDirectory();
        return path.join(support.path, 'snowy-training-employee-usage.sqlite');
      },
    ),
    loadBranches: branches.eligibleBranches,
    confirmBranch: (branch) async {
      final allowed = await branches.eligibleBranches();
      if (!allowed.any(
        (item) =>
            item.id == branch.id &&
            item.organizationId == branch.organizationId,
      )) {
        throw StateError(
          'The training branch no longer has a verified context',
        );
      }
      // Registration and limited identity search retain their original branch.
      if (branch.id == SqliteRegistrationRepository.branch) {
        await branches.selectBranch(branch);
      }
    },
    buildDailyRoute: (use, route, english) {
      final primary = use.branch.id == SqliteRegistrationRepository.branch;
      final reception = use.profile == DailyTrainingProfile.reception;
      final roster = use.profile != DailyTrainingProfile.search;
      final allowed =
          TrainingAuthorization.evaluate(
            session: use.scope,
            operation: route.operation,
            actorId: use.profile.actorId,
            organizationId: use.branch.organizationId,
            branchId: use.branch.id,
            installation: store,
            trainingConfigured: store.syntheticTraining,
            revision: use.scope.revision,
            permitted: true,
          ) ==
          null;
      if (!allowed) {
        return Scaffold(
          body: Center(
            child: Text(english ? 'Access unavailable' : 'الوصول غير متاح'),
          ),
        );
      }
      SqliteRegistrationRepository registration() =>
          SqliteRegistrationRepository(
            store,
            actorId: use.profile.actorId,
            session: use.scope,
            allowAuditRead: false,
            isolatedReception: isolatedReception,
          );
      SqliteSchedulingRepository scheduling() => SqliteSchedulingRepository(
        store,
        use.scope,
        isolatedReception: isolatedReception,
        grants: SchedulingGrants(
          actorId: use.profile.actorId,
          branches: {use.branch.id},
          agenda: roster,
          book: reception && primary,
          arrive: reception,
          reschedule: isolatedReception && reception,
          readHistory: false,
        ),
      );
      return switch (route) {
        TrainingDailyRoute.agenda => SchedulingScreen(
          repository: scheduling(),
          initialBranch: use.branch.id,
          initialEnglish: english,
          dailyTraining: true,
          inWorkspace: true,
        ),
        TrainingDailyRoute.search => DailyTrainingSearch(
          repository: registration(),
          english: english,
          appointments: reception
              ? DoctorAppointmentAdapter(scheduling(), use.branch.id)
              : null,
        ),
        TrainingDailyRoute.registration => RegistrationScreen(
          repository: registration(),
          manualSynthetic: isolatedReception,
          dailyTraining: true,
          inWorkspace: true,
        ),
      };
    },
  );
}

class SnowyShell extends StatefulWidget {
  const SnowyShell({super.key});

  @override
  State<SnowyShell> createState() => _SnowyShellState();
}

class _SnowyShellState extends State<SnowyShell> {
  int _tab = 0;
  Patient? _selectedPatient;

  void _openPatient(Patient patient) {
    setState(() => _selectedPatient = patient);
  }

  void _selectTab(int index) {
    setState(() {
      _tab = index;
      _selectedPatient = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<void>(
      canPop: _selectedPatient == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectedPatient != null) {
          setState(() => _selectedPatient = null);
        }
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 850;
          final page = _selectedPatient != null
              ? PatientProfileScreen(
                  key: ValueKey(_selectedPatient!.id),
                  patientId: _selectedPatient!.id,
                  backLabel: _tab == 0 ? 'رجوع للرئيسية' : 'رجوع للمرضى',
                  onBack: () => setState(() => _selectedPatient = null),
                )
              : _tab == 0
              ? DashboardScreen(
                  onSeePatients: () => _selectTab(1),
                  onPatientTap: _openPatient,
                )
              : PatientsScreen(onPatientTap: _openPatient);

          if (wide) {
            return Scaffold(
              body: SafeArea(
                child: Row(
                  children: [
                    _SideNavigation(
                      selectedIndex: _tab,
                      onSelected: _selectTab,
                    ),
                    const VerticalDivider(width: 1, color: Color(0xFFE7EEEC)),
                    Expanded(child: page),
                  ],
                ),
              ),
            );
          }
          return Scaffold(
            body: SafeArea(child: page),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: _selectTab,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.grid_view_rounded),
                  label: 'الرئيسية',
                ),
                NavigationDestination(
                  icon: Icon(Icons.people_alt_outlined),
                  label: 'المرضى',
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SideNavigation extends StatelessWidget {
  const _SideNavigation({
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 230,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Brand(),
            const SizedBox(height: 28),
            _NavItem(
              icon: Icons.grid_view_rounded,
              label: 'الرئيسية',
              selected: selectedIndex == 0,
              onTap: () => onSelected(0),
            ),
            _NavItem(
              icon: Icons.people_alt_outlined,
              label: 'المرضى',
              selected: selectedIndex == 1,
              onTap: () => onSelected(1),
            ),
            const Spacer(),
            const DemoBadge(compact: false),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(
          icon,
          color: selected ? SnowyColors.teal : const Color(0xFF7B8C89),
        ),
        title: Text(
          label,
          style: TextStyle(
            color: selected ? SnowyColors.teal : SnowyColors.ink,
          ),
        ),
        selected: selected,
        selectedTileColor: const Color(0xFFE7F5F2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        onTap: onTap,
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: SnowyColors.teal,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.spa_rounded, color: Colors.white),
        ),
        const SizedBox(width: 11),
        const Text(
          'Snowy',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: SnowyColors.ink,
          ),
        ),
      ],
    );
  }
}
