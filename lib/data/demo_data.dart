import 'package:flutter/material.dart';

class DemoPatient {
  const DemoPatient({
    required this.name,
    required this.fileNumber,
    required this.phone,
    required this.lastVisit,
    required this.initials,
    required this.color,
  });

  final String name;
  final String fileNumber;
  final String phone;
  final String lastVisit;
  final String initials;
  final Color color;
}

const demoPatients = <DemoPatient>[
  DemoPatient(
    name: 'مريم أحمد',
    fileNumber: 'SN-1001',
    phone: '010 0000 0001',
    lastVisit: 'الأحد، ٨ نوفمبر',
    initials: 'مأ',
    color: Color(0xFFE5F5F2),
  ),
  DemoPatient(
    name: 'عمر محمود',
    fileNumber: 'SN-1002',
    phone: '010 0000 0002',
    lastVisit: 'الخميس، ٥ نوفمبر',
    initials: 'عم',
    color: Color(0xFFFFF1E2),
  ),
  DemoPatient(
    name: 'ليلى حسن',
    fileNumber: 'SN-1003',
    phone: '010 0000 0003',
    lastVisit: 'الثلاثاء، ٣ نوفمبر',
    initials: 'لح',
    color: Color(0xFFEDEBFA),
  ),
  DemoPatient(
    name: 'يوسف علي',
    fileNumber: 'SN-1004',
    phone: '010 0000 0004',
    lastVisit: 'الأحد، ١ نوفمبر',
    initials: 'يع',
    color: Color(0xFFFFE9E8),
  ),
];
