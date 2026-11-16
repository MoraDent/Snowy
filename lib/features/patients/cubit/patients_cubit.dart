import 'package:flutter_bloc/flutter_bloc.dart';
import '../domain/entities/patient.dart';
import '../domain/patient_repository.dart';
import 'patients_state.dart';

class PatientsCubit extends Cubit<PatientsState> {
  PatientsCubit(this.repository) : super(const PatientsState());
  final PatientRepository repository;
  void search(String query) => emit(
    PatientsState(
      status: state.status,
      patients: state.patients,
      query: query,
      error: state.error,
    ),
  );
  Future<void> load() async {
    emit(PatientsState(query: state.query, patients: state.patients));
    try {
      final patients = await repository.getPatients();
      if (!isClosed)
        emit(
          PatientsState(
            status: patients.isEmpty ? LoadStatus.empty : LoadStatus.success,
            patients: patients,
            query: state.query,
          ),
        );
    } catch (_) {
      if (!isClosed)
        emit(
          PatientsState(
            status: LoadStatus.error,
            patients: state.patients,
            query: state.query,
            error: 'تعذّر تحميل المرضى. جرّب تاني.',
          ),
        );
    }
  }

  void saved(Patient patient) {
    final patients = [...state.patients];
    final index = patients.indexWhere((p) => p.id == patient.id);
    if (index < 0) {
      patients.insert(0, patient);
    } else {
      patients[index] = patient;
    }
    emit(
      PatientsState(
        status: LoadStatus.success,
        patients: patients,
        query: state.query,
      ),
    );
  }
}
