import 'package:flutter/material.dart';
import '../domain/entities/patient.dart';

extension PatientPresentation on Patient {
  String get initials => fullName
      .trim()
      .split(RegExp(r'\s+'))
      .take(2)
      .map((part) => part.characters.first)
      .join();
  Color get color => const [
    Color(0xFFE5F5F2),
    Color(0xFFFFF1E2),
    Color(0xFFEDEBFA),
    Color(0xFFFFE9E8),
  ][id.codeUnits.fold(0, (a, b) => a + b) % 4];
}
