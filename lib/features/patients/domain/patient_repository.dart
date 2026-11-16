import 'entities/patient.dart';
import 'patient_input.dart';

import 'entities/patient_records.dart';

export 'entities/patient_records.dart';

abstract class PatientRepository {
  Future<List<Patient>> getPatients();
  Future<Patient?> getPatient(String id);
  Future<Patient> create(PatientInput input);
  Future<Patient> update(String id, PatientInput input);
  Future<List<PatientVisit>> getVisits(String patientId);
  Future<List<PatientAppointment>> getAppointments();
}
