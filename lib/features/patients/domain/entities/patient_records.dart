class PatientVisit {
  const PatientVisit({
    required this.id,
    required this.patientId,
    required this.date,
    required this.title,
  });
  final String id, patientId, title;
  final DateTime date;
}

class PatientAppointment {
  const PatientAppointment({
    required this.id,
    required this.patientId,
    required this.date,
    required this.service,
  });
  final String id, patientId, service;
  final DateTime date;
}
