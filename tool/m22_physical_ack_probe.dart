// Test-only entry point. Never used by lib/main.dart or the normal APK.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:snowy_clinic/core/theme.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/registration/data/sqlite_registration_repository.dart';
import 'package:snowy_clinic/features/scheduling/doctor_appointment_adapter.dart';
import 'package:snowy_clinic/features/scheduling/scheduling_repository.dart';
import 'package:snowy_clinic/features/scheduling/sqlite_scheduling_repository.dart';
import 'package:snowy_clinic/features/training/training_workspace.dart';

class PhysicalAckProbeRepository extends SqliteSchedulingRepository {
  PhysicalAckProbeRepository(
    super.store,
    super.trainingSession, {
    super.grants,
  });
  bool _dropOne = true;
  @override
  Future<SchedulingReceipt> execute(SchedulingCommand command) async {
    final receipt = await super.execute(command);
    if (_dropOne && command.action == 'book') {
      _dropOne = false;
      debugPrint('M22_TEST_ACK_DROPPED operation=${receipt.operationId}');
      throw StateError('TEST ONLY: one committed booking acknowledgment lost');
    }
    return receipt;
  }
}

void main() {
  const enabled = bool.fromEnvironment('M22_PHYSICAL_ACK_PROBE');
  if (!enabled)
    throw StateError('Explicit physical acceptance probe flag required');
  final store = LocalDatabase(
    fileName: 'snowy-training-m12.sqlite',
    syntheticTraining: true,
  );
  final identity = SqliteRegistrationRepository(store);
  final probe = PhysicalAckProbeRepository(
    store,
    identity.trainingSession,
    grants: SchedulingGrants(
      actorId: 'reception',
      branches: {'training-branch', 'training-branch-b'},
      agenda: true,
      book: true,
      cancel: true,
      reschedule: true,
    ),
  );
  runApp(
    MaterialApp(
      title: 'TEST ONLY — ONE LOST ACK',
      debugShowCheckedModeBanner: false,
      theme: buildSnowyTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (_, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(8),
                child: Text(
                  'TEST ONLY — إسقاط إقرار حفظ واحد للتدريب. ليس مشغّل النسخة العادية.',
                ),
              ),
              Expanded(
                child: TrainingWorkspace(
                  repository: identity,
                  appointments: DoctorAppointmentAdapter(
                    probe,
                    'training-branch',
                  ),
                  scheduling: probe,
                  legacyWorkspace: const SizedBox(),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
