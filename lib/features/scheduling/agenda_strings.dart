/// Copy for the bilingual daily agenda. Business messages belong to M2.2.
class AgendaStrings {
  const AgendaStrings(this.english);
  final bool english;

  String get appointments => english ? 'Appointments' : 'المواعيد';
  String get trainingOnly => english ? 'Training only' : 'تدريب فقط';
  String get searchReferences =>
      english ? 'Search appointment references' : 'ابحث بمرجع الموعد';
  String get closedDay => english ? 'No clinic hours' : 'لا توجد ساعات عمل';
  String get newAppointment => english ? 'New Appointment' : 'موعد جديد';
  String get allDoctorsCompact => english ? 'All doctors' : 'كل الأطباء';
  String get selectBranch => english ? 'Select branch' : 'اختار الفرع';
  String get noMatches =>
      english ? 'No matching references.' : 'مفيش مراجع مطابقة.';

  String branchName(String name) => !english
      ? name
      : switch (name) {
          'فرع التدريب المحلي' => 'Local Training Branch',
          'فرع ب — تدريب صناعي' => 'Training Branch B',
          _ => name,
        };

  String doctorName(String name) => !english
      ? name
      : switch (name) {
          'د. سلمى — تدريب' => 'Dr. Salma',
          'د. عمر — تدريب' => 'Dr. Omar',
          _ => name,
        };

  String role(String actor) => switch (actor) {
    'reception' => english ? 'Reception' : 'الاستقبال',
    'training-clinician' => english ? 'Clinician' : 'الطبيب',
    'training-manager' => english ? 'Branch manager' : 'مدير الفرع',
    _ => english ? 'Training session' : 'جلسة تدريب',
  };

  String schedulingMessage(String message) => !english
      ? message
      : switch (message) {
          'العملية محفوظة محليًا — ليست قبولًا مركزيًا.' =>
            'Saved locally. Central acceptance is pending.',
          'لم يُعثر على أثر محفوظ. لم يُعد إرسال الطلب؛ راجع الحالة قبل محاولة صريحة.' =>
            'No saved result found. Review the status before making a new request.',
          'تمت مطابقة العملية المحفوظة؛ لم يُرسل إجراء جديد.' =>
            'The saved result was found. A new request was not sent.',
          'نتيجة العملية غير مؤكدة؛ استعلم عن نفس العملية قبل أي إعادة إرسال.' =>
            'The result is uncertain. Check this operation before trying again.',
          'صلاحية الجدولة أو نطاق الفرع غير متاحين.' =>
            'Scheduling permission or branch scope is unavailable.',
          'تم حجب الأجندة بعد تغيّر الجلسة أو السياق. استعد السياق الأصلي واستعلم قبل إعادة الإرسال.' =>
            'The agenda was hidden after a session or context change. Restore context and check the result.',
          'تعارض مع موعد للطبيب في فرع محلي. لا يوجد تجاوز.' =>
            'The doctor already has an overlapping appointment in a local branch.',
          'تعارض موعد للمريض؛ المنع الحالي قاعدة تدريبية مؤقتة.' =>
            'The patient already has an overlapping appointment.',
          'الوقت خارج جدول الطبيب أو داخل إجازة/استراحة.' =>
            'The time is outside the doctor’s working hours.',
          'الطبيب غير مرتبط بالفرع المختار.' =>
            'The doctor is not assigned to this branch.',
          'الحالة تغيّرت. حمّل الأجندة/الجدول وراجعها قبل إجراء جديد.' =>
            'The appointment changed. Reload the agenda and review it.',
          'الحالة لا تسمح بالإجراء: لا إلغاء مباشر لوصل، ولا إعادة تنشيط لملغى.' =>
            'The current appointment status does not allow this action.',
          _ =>
            'Review the appointment, inputs, and branch scope before continuing.',
        };

  String get branch => english ? 'Branch' : 'الفرع';
  String get doctor => english ? 'Doctor' : 'الطبيب';
  String get allDoctors => english
      ? 'All doctors and unassigned'
      : 'كل الأطباء بما فيهم غير المعيّن';
  String get unassigned => english ? 'Unassigned' : 'غير معيّن';
  String get view => english ? 'View' : 'العرض';
  String get day => english ? 'Day' : 'أجندة يومية';
  String get week => english ? 'Week' : 'أجندة أسبوعية';
  String get trainingWeek => english
      ? 'Training week · Monday–Sunday'
      : 'أسبوع تدريبي — الاثنين إلى الأحد';
  String get filters => english ? 'Filters' : 'الفلاتر';
  String get time => english ? 'Time' : 'الوقت';
  String get blankCells => english
      ? 'Blank cells do not indicate availability.'
      : 'الخلايا الفارغة لا تدل على توفر مواعيد.';
  String get showList => english ? 'Appointment list' : 'قائمة المواعيد';
  String get showTimeline => english ? 'Timeline' : 'الجدول الزمني';
  String get details => english ? 'Appointment details' : 'تفاصيل الموعد';
  String get closeDetails => english ? 'Close details' : 'إغلاق التفاصيل';
  String get audit => english ? 'Audit history' : 'التاريخ والتدقيق';
  String get cancel => english ? 'Cancel appointment' : 'إلغاء بصلاحية مستقلة';
  String get reschedule =>
      english ? 'Reschedule' : 'إعادة جدولة بصلاحية مستقلة';
  String get conflict => english ? 'Schedule conflict' : 'تعارض مع جدول العمل';

  String get previousWeek => english ? 'Previous week' : 'الأسبوع السابق';
  String get nextWeek => english ? 'Next week' : 'الأسبوع التالي';
  String get emptyWeek => english
      ? 'No appointments in the loaded week.'
      : 'لا مواعيد في الأسبوع المحمّل.';
  String get emptyDay => english
      ? 'No appointments on this day in the loaded scope.'
      : 'لا مواعيد في اليوم ده ضمن النطاق المحمّل.';

  String weekday(int value) => (english
      ? const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
      : const [
          'الاثنين',
          'الثلاثاء',
          'الأربعاء',
          'الخميس',
          'الجمعة',
          'السبت',
          'الأحد',
        ])[value - 1];

  String shortDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}';

  String reference(String value) => english
      ? 'Local ref: ${fixedOrder(value)}'
      : 'مرجع محلي: ${fixedOrder(value)}';
  String duration(int value) => english ? '$value min' : '$value دقيقة';
  String status(String value) => switch (value) {
    'booked' => english ? 'Booked' : 'محجوز',
    'cancelled' => english ? 'Cancelled' : 'ملغى',
    'arrived' => english ? 'Arrived' : 'وصل',
    _ => english ? 'Unknown status' : 'حالة غير مدعومة',
  };

  String range(int start, int end) {
    final nextDay = end >= 1440 ? (english ? ' (+1 day)' : ' (+١ يوم)') : '';
    return '${agendaClock(start)}–${agendaClock(end % 1440)}$nextDay';
  }

  static String fixedOrder(String value) => '\u2066$value\u2069';
}

String agendaClock(int minute) =>
    '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';
