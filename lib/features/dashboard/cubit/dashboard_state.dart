import '../../patients/domain/patient_repository.dart';
import '../../patients/cubit/patients_state.dart';

class DashboardState {
  const DashboardState({
    this.status = LoadStatus.loading,
    this.appointments = const [],
  });
  final LoadStatus status;
  final List<PatientAppointment> appointments;
}
