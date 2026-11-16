import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:snowy_clinic/features/patients/cubit/patients_cubit.dart';
import 'package:snowy_clinic/features/patients/cubit/patients_state.dart';
import 'package:snowy_clinic/features/patients/cubit/patient_editor_cubit.dart';
import 'package:snowy_clinic/features/patients/cubit/patient_editor_state.dart';
import 'package:snowy_clinic/features/patients/domain/patient_input.dart';
import 'support.dart';

void main() {
  test(
    'load failure retry, empty state and persistent search after save/reload',
    () async {
      final repo = FakePatients()..failLoad = true;
      final cubit = PatientsCubit(repo);
      await cubit.load();
      expect(cubit.state.status, LoadStatus.error);
      repo.failLoad = false;
      await cubit.load();
      cubit.search('مريم');
      expect(cubit.state.results.single.fullName, 'مريم أحمد');
      cubit.saved(FakePatients.makePatient('1', 'مريم معدلة'));
      await cubit.load();
      expect(cubit.state.query, 'مريم');
      expect(cubit.state.results.length, 1);
      repo.patients = [];
      await cubit.load();
      expect(cubit.state.status, LoadStatus.empty);
      await cubit.close();
    },
  );
  test('save blocks repeated submissions and retries after failure', () async {
    final repo = FakePatients()
      ..pending = Completer<void>()
      ..failSave = true;
    final cubit = PatientEditorCubit(repo);
    const input = PatientInput(fullName: 'مريض جديد');
    final first = cubit.save(input);
    await cubit.save(input);
    expect(repo.writes, 1);
    expect(cubit.state.status, SaveStatus.saving);
    repo.pending!.complete();
    await first;
    expect(cubit.state.status, SaveStatus.error);
    repo.failSave = false;
    await cubit.save(input);
    expect(repo.writes, 2);
    expect(cubit.state.status, SaveStatus.success);
    await cubit.save(input);
    expect(repo.writes, 2);
    await cubit.close();
  });
}
