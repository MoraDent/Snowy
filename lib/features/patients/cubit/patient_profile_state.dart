import '../domain/entities/patient.dart';
import '../domain/patient_repository.dart';
import 'patients_state.dart';

class PatientProfileState {
  const PatientProfileState({
    this.status = LoadStatus.loading,
    this.patient,
    this.visits = const [],
  });
  final LoadStatus status;
  final Patient? patient;
  final List<PatientVisit> visits;
}
