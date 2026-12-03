import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:snowy_clinic/app.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/scheduling/appointment_actions.dart';
import 'package:snowy_clinic/features/training/domain/training_session.dart';
import 'clinical_store.dart';
import 'closure_control.dart';
import 'finance_screen.dart';
import 'dashboard.dart';
import 'visit_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final local = Platform.environment['LOCALAPPDATA'];
  if (!Platform.isWindows ||
      p.basename(Platform.resolvedExecutable).toLowerCase() !=
          'snowyclinicaltraining.exe' ||
      local == null ||
      !p.isAbsolute(local))
    throw StateError('Dedicated Windows training runner required');
  final root = await Directory(
    p.join(local, 'SnowyClinicalTraining'),
  ).create(recursive: true);
  final installation = LocalDatabase(
    path: p.join(root.path, 'synthetic-clinic.sqlite'),
    syntheticTraining: true,
  );
  runApp(clinicalTrainingApp(installation));
}

Widget clinicalTrainingApp(LocalDatabase installation) {
  final store = ClinicalTrainingStore(installation);
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Column(
      children: [
        const ColoredBox(
          color: Color(0xff654100),
          child: SizedBox(
            width: double.infinity,
            child: Padding(
              padding: EdgeInsets.all(4),
              child: Text(
                'TRAINING — NOT FOR REAL PATIENT DATA',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.white,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: AppointmentActions(
            omarProfileEnabled: true,
            dashboardBuilder: (session, english) =>
                TrainingDashboard(store, session, english),
            managerBuilder: (session, english) =>
                TrainingFinanceScreen(store, session, english),
            buildAction: (session, item, english) {
              if (session.actorId == 'reception' && item.status == 'arrived')
                return ClosureControl(store, session, item, english);
              final doctor = TrainingSession.assignedDoctorFor(session.actorId);
              if (doctor == null || item.status != 'arrived') {
                return const SizedBox.shrink();
              }
              if (item.doctorId != doctor) {
                return Text(
                  english
                      ? 'Open this visit from the assigned doctor’s profile.'
                      : 'افتح الزيارة من ملف الطبيب المعيّن للموعد.',
                );
              }
              return Builder(
                builder: (context) => FilledButton(
                  key: const Key('training-visit'),
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) =>
                          TrainingVisitScreen(store, session, item, english),
                    ),
                  ),
                  child: Text(
                    english
                        ? 'Start / open training visit'
                        : 'بدء أو فتح الزيارة التدريبية',
                  ),
                ),
              );
            },
            child: SnowyApp(
              trainingStore: installation,
              isolatedReception: true,
            ),
          ),
        ),
      ],
    ),
  );
}
