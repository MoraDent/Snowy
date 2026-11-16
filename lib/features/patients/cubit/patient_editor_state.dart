import '../domain/entities/patient.dart';

enum SaveStatus { idle, saving, success, error }

class PatientEditorState {
  const PatientEditorState({
    this.status = SaveStatus.idle,
    this.patient,
    this.error,
  });
  final SaveStatus status;
  final Patient? patient;
  final String? error;
}
