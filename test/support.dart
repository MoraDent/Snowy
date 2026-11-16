import 'dart:async';
import 'package:snowy_clinic/features/patients/domain/entities/patient.dart';
import 'package:snowy_clinic/features/patients/domain/patient_input.dart';
import 'package:snowy_clinic/features/patients/domain/patient_repository.dart';

class FakePatients implements PatientRepository {
  List<Patient> patients = [
    makePatient('1', 'مريم أحمد'),
    makePatient('2', 'عمر محمود'),
  ];
  bool failLoad = false, failSave = false;
  int writes = 0;
  Completer<void>? pending;
  static Patient makePatient(String id, String name) => Patient(
    id: id,
    fileNumber: 'SN-$id',
    fullName: name,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );
  @override
  Future<List<Patient>> getPatients() async {
    if (failLoad) throw Exception('offline');
    return [...patients];
  }

  @override
  Future<Patient?> getPatient(String id) async =>
      patients.where((p) => p.id == id).firstOrNull;
  @override
  Future<List<PatientVisit>> getVisits(String id) async => [];
  @override
  Future<List<PatientAppointment>> getAppointments() async => [];
  Future<Patient> _save(PatientInput input, String id) async {
    writes++;
    if (pending != null) await pending!.future;
    if (failSave) throw Exception('disk');
    input.validate();
    final patient = Patient(
      id: id,
      fileNumber: 'SN-$id',
      fullName: input.fullName,
      phone: input.phone,
      dateOfBirth: input.dateOfBirth,
      gender: input.gender,
      address: input.address,
      isArchived: input.isArchived,
      createdAt: DateTime(2026),
      updatedAt: DateTime.now(),
    );
    patients = [...patients.where((p) => p.id != id), patient];
    return patient;
  }

  @override
  Future<Patient> create(PatientInput input) => _save(input, 'new');
  @override
  Future<Patient> update(String id, PatientInput input) => _save(input, id);
}
