import 'entities/patient.dart';
import '../../../core/number_normalization.dart';

class PatientInput {
  const PatientInput({
    required this.fullName,
    this.phone,
    this.dateOfBirth,
    this.gender,
    this.address,
    this.isArchived = false,
  });
  final String fullName;
  final String? phone;
  final DateTime? dateOfBirth;
  final PatientGender? gender;
  final String? address;
  final bool isArchived;

  static String? validateName(String? value) {
    final name = value?.trim() ?? '';
    return name.length < 2 || name.length > 120
        ? 'اكتب اسمًا من حرفين إلى ١٢٠ حرفًا'
        : null;
  }

  static String? validatePhone(String? value) {
    final phone = value?.trim() ?? '';
    final digits = normalizePhone(phone);
    return phone.isNotEmpty && !RegExp(r'^\+?[0-9]{7,15}$').hasMatch(digits)
        ? 'اكتب رقم تواصل صحيحًا'
        : null;
  }

  static String? validateBirthDate(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final date = DateTime.tryParse(value.trim());
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value.trim()) ||
        date == null ||
        date.toIso8601String().substring(0, 10) != value.trim() ||
        date.isAfter(DateTime.now()) ||
        date.year < 1900)
      return 'اكتب تاريخًا صحيحًا بصيغة YYYY-MM-DD';
    return null;
  }

  void validate() {
    final error =
        validateName(fullName) ??
        validatePhone(phone) ??
        validateBirthDate(dateOfBirth?.toIso8601String().substring(0, 10));
    if (error != null || (address?.length ?? 0) > 500) {
      throw const PatientFailure('راجع بيانات المريض المدخلة');
    }
  }
}

class PatientFailure implements Exception {
  const PatientFailure(this.message);
  final String message;
}
