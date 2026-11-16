import 'package:flutter_bloc/flutter_bloc.dart';
import '../domain/patient_input.dart';
import '../domain/patient_repository.dart';
import 'patient_editor_state.dart';

class PatientEditorCubit extends Cubit<PatientEditorState> {
  PatientEditorCubit(this.repository) : super(const PatientEditorState());
  final PatientRepository repository;
  Future<void> save(PatientInput input, {String? id}) async {
    if (state.status == SaveStatus.saving || state.status == SaveStatus.success)
      return;
    emit(const PatientEditorState(status: SaveStatus.saving));
    try {
      final patient = id == null
          ? await repository.create(input)
          : await repository.update(id, input);
      if (!isClosed)
        emit(PatientEditorState(status: SaveStatus.success, patient: patient));
    } catch (error) {
      if (!isClosed)
        emit(
          PatientEditorState(
            status: SaveStatus.error,
            error: error is PatientFailure
                ? error.message
                : 'تعذّر الحفظ. بياناتك موجودة؛ جرّب الحفظ تاني.',
          ),
        );
    }
  }
}
