import '../domain/entities/patient.dart';
import '../../../core/number_normalization.dart';

enum LoadStatus { loading, success, empty, error }

class PatientsState {
  const PatientsState({
    this.status = LoadStatus.loading,
    this.patients = const [],
    this.query = '',
    this.error,
  });
  final LoadStatus status;
  final List<Patient> patients;
  final String query;
  final String? error;
  List<Patient> get results {
    final term = normalizeDigits(query.trim()).toLowerCase();
    final phoneTerm = normalizePhone(query.trim());
    return patients
        .where(
          (p) =>
              normalizeDigits(p.fullName).toLowerCase().contains(term) ||
              normalizeDigits(p.fileNumber).toLowerCase().contains(term) ||
              (phoneTerm.isNotEmpty &&
                  normalizePhone(p.phone ?? '').contains(phoneTerm)),
        )
        .toList();
  }
}
