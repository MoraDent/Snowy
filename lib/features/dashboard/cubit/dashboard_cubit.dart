import 'package:flutter_bloc/flutter_bloc.dart';
import '../../patients/domain/patient_repository.dart';
import '../../patients/cubit/patients_state.dart';
import 'dashboard_state.dart';

class DashboardCubit extends Cubit<DashboardState> {
  DashboardCubit(this.repository) : super(const DashboardState());
  final PatientRepository repository;
  Future<void> load() async {
    emit(const DashboardState());
    try {
      final appointments = await repository.getAppointments();
      if (!isClosed)
        emit(
          DashboardState(
            status: appointments.isEmpty
                ? LoadStatus.empty
                : LoadStatus.success,
            appointments: appointments,
          ),
        );
    } catch (_) {
      if (!isClosed) emit(const DashboardState(status: LoadStatus.error));
    }
  }
}
