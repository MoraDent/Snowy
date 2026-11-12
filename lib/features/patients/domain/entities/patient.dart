import 'package:equatable/equatable.dart';

enum PatientGender { male, female }

class Patient extends Equatable {
  const Patient({
    required this.id,
    required this.fileNumber,
    required this.fullName,
    this.phone,
    this.dateOfBirth,
    this.gender,
    this.address,
    required this.createdAt,
    required this.updatedAt,
    this.isArchived = false,
  });

  final String id;
  final String fileNumber;
  final String fullName;
  final String? phone;
  final DateTime? dateOfBirth;
  final PatientGender? gender;
  final String? address;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isArchived;

  @override
  List<Object?> get props => [
    id,
    fileNumber,
    fullName,
    phone,
    dateOfBirth,
    gender,
    address,
    createdAt,
    updatedAt,
    isArchived,
  ];
}
