import 'package:flutter_bloc/flutter_bloc.dart';
import '../domain/patient_repository.dart';
import 'patients_state.dart';
import 'patient_profile_state.dart';

class PatientProfileCubit extends Cubit<PatientProfileState> {
  PatientProfileCubit(this.repository, this.id)
    : super(const PatientProfileState());
  final PatientRepository repository;
  final String id;
  Future<void> load() async {
    emit(const PatientProfileState());
    try {
      final patient = await repository.getPatient(id);
      final visits = await repository.getVisits(id);
      if (!isClosed)
        emit(
          PatientProfileState(
            status: patient == null ? LoadStatus.empty : LoadStatus.success,
            patient: patient,
            visits: visits,
          ),
        );
    } catch (_) {
      if (!isClosed) emit(const PatientProfileState(status: LoadStatus.error));
    }
  }
}
