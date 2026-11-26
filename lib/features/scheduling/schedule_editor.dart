import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../core/number_normalization.dart';
import 'scheduling_repository.dart';

const weekdayLabels = {
  1: 'الاثنين',
  2: 'الثلاثاء',
  3: 'الأربعاء',
  4: 'الخميس',
  5: 'الجمعة',
  6: 'السبت',
  7: 'الأحد',
};
String minuteLabel(int minute) =>
    '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';
String intervalLabel(List<WorkInterval> ranges) => ranges.isEmpty
    ? 'لا عمل'
    : ranges
          .map((r) => '${minuteLabel(r.start)}-${minuteLabel(r.end)}')
          .join(', ');
List<WorkInterval> parseWorkingIntervals(String text) {
  if (text.trim().isEmpty) return const [];
  final result = <WorkInterval>[];
  int time(String text) {
    final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(text.trim());
    if (m == null) throw const BookingFailure('invalid_intervals');
    final h = int.parse(m[1]!), min = int.parse(m[2]!);
    if (h > 24 || min > 59 || h == 24 && min != 0)
      throw const BookingFailure('invalid_intervals');
    return h * 60 + min;
  }

  for (final token in normalizeDigits(text).replaceAll('،', ',').split(',')) {
    final pair = token.trim().split('-');
    if (pair.length != 2) throw const BookingFailure('invalid_intervals');
    result.add(WorkInterval(time(pair[0]), time(pair[1])));
  }
  return normalizeIntervals(result);
}

class ScheduleEditor extends StatefulWidget {
  const ScheduleEditor({
    required this.branch,
    required this.doctor,
    required this.schedule,
    required this.enabled,
    required this.submit,
    this.onDirtyChanged,
    super.key,
  });
  final ValueChanged<bool>? onDirtyChanged;
  final String branch, doctor;
  final DoctorSchedule schedule;
  final bool enabled;
  final Future<void> Function(SchedulingCommand) submit;
  @override
  State<ScheduleEditor> createState() => _ScheduleEditorState();
}

class _ScheduleEditorState extends State<ScheduleEditor> {
  int weekday = 1;
  DateTime day = DateTime.now();
  String kind = 'leave';
  final weekly = TextEditingController(),
      exception = TextEditingController(text: '09:00-12:00'),
      weeklyReason = TextEditingController(),
      exceptionReason = TextEditingController();
  String? error;
  bool _weeklyDirty = false, _exceptionDirty = false;
  bool get _dirty => _weeklyDirty || _exceptionDirty;
  void dirty(bool value, {bool weeklyField = true}) {
    if (weeklyField) {
      _weeklyDirty = value;
    } else {
      _exceptionDirty = value;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onDirtyChanged?.call(_dirty);
    });
  }

  Future<bool> _discardTarget(bool weeklyField) async {
    if (!(weeklyField ? _weeklyDirty : _exceptionDirty)) return true;
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تعديلات غير محفوظة'),
        content: const Text('تجاهل مدخلات هذا الجزء وتغيير اليوم؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('كمّل التعديل'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('تجاهل المدخلات'),
          ),
        ],
      ),
    );
    if (!mounted || result != true) return false;
    if (weeklyField) {
      weeklyReason.clear();
    } else {
      exceptionReason.clear();
    }
    dirty(false, weeklyField: weeklyField);
    return true;
  }

  @override
  void initState() {
    super.initState();
    weekly.text = intervalLabel(
      widget.schedule.weekly[weekday]?.ranges ?? [],
    ).replaceAll('لا عمل', '');
  }

  @override
  void didUpdateWidget(covariant ScheduleEditor old) {
    super.didUpdateWidget(old);
    if (old.schedule.weekly[weekday]?.revision !=
        widget.schedule.weekly[weekday]?.revision) {
      weekly.text = intervalLabel(
        widget.schedule.weekly[weekday]?.ranges ?? [],
      ).replaceAll('لا عمل', '');
      weeklyReason.clear();
      dirty(false);
    }
    if (old.schedule.exceptions[dayKey(day)]?.revision !=
        widget.schedule.exceptions[dayKey(day)]?.revision) {
      exceptionReason.clear();
      dirty(false, weeklyField: false);
    }
  }

  @override
  void dispose() {
    weekly.dispose();
    exception.dispose();
    weeklyReason.dispose();
    exceptionReason.dispose();
    super.dispose();
  }

  Future<void> save(bool isWeekly) async {
    try {
      final reason = isWeekly ? weeklyReason.text : exceptionReason.text;
      if (reason.trim().isEmpty) {
        setState(() => error = 'اكتب سببًا إداريًا للتغيير');
        return;
      }
      final ranges = isWeekly
          ? parseWorkingIntervals(weekly.text)
          : kind == 'leave' || kind == 'inherit'
          ? const <WorkInterval>[]
          : parseWorkingIntervals(exception.text);
      setState(() => error = null);
      await widget.submit(
        SchedulingCommand(
          id: const Uuid().v4(),
          action: isWeekly ? 'weekly' : 'exception',
          branchId: widget.branch,
          doctorId: widget.doctor,
          weekday: isWeekly ? weekday : null,
          date: isWeekly ? null : dayKey(day),
          exceptionKind: isWeekly ? null : kind,
          intervals: ranges,
          expectedRevision: isWeekly
              ? (widget.schedule.weekly[weekday]?.revision ?? 0)
              : (widget.schedule.exceptions[dayKey(day)]?.revision ?? 0),
          reason: reason,
        ),
      );
    } on BookingFailure {
      setState(
        () => error = 'صيغة الفترات: 09:00-12:00,13:00-17:00 بدون تداخل.',
      );
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        'جداول صناعية فقط. الإجازة لا تلغي مواعيد موجودة؛ الأجندة هتعرض تعارضًا للمراجعة. لا سعة مقاعد أو موارد أو تجاوز.',
      ),
      for (final day in weekdayLabels.entries)
        Wrap(
          alignment: WrapAlignment.start,
          spacing: 8,
          children: [
            Text('${day.value}:'),
            Text(
              intervalLabel(widget.schedule.weekly[day.key]?.ranges ?? []),
              textDirection: TextDirection.ltr,
            ),
          ],
        ),
      const Divider(),
      const Text('تعديل يوم أسبوعي — فترات متعددة'),
      DropdownButton<int>(
        key: const Key('schedule-weekday'),
        value: weekday,
        isExpanded: true,
        itemHeight: null,
        items: weekdayLabels.entries
            .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
            .toList(),
        onChanged: widget.enabled
            ? (v) async {
                if (v != null && await _discardTarget(true) && mounted)
                  setState(() {
                    weekday = v;
                    weekly.text = intervalLabel(
                      widget.schedule.weekly[weekday]?.ranges ?? [],
                    ).replaceAll('لا عمل', '');
                  });
              }
            : null,
      ),
      TextField(
        key: const Key('schedule-weekly-ranges'),
        controller: weekly,
        onChanged: (_) => dirty(true),
        enabled: widget.enabled,
        textDirection: TextDirection.ltr,
        decoration: const InputDecoration(
          labelText: 'فترات أسبوعية — فارغ يعني لا عمل',
          hintText: '09:00-12:00,13:00-17:00',
        ),
      ),
      TextField(
        key: const Key('schedule-weekly-reason'),
        controller: weeklyReason,
        onChanged: (_) => dirty(true),
        enabled: widget.enabled,
        maxLength: 500,
        decoration: const InputDecoration(
          labelText: 'سبب تعديل الجدول — بدون تفاصيل طبية',
        ),
      ),
      OutlinedButton(
        key: const Key('schedule-save-weekly'),
        onPressed: widget.enabled ? () => save(true) : null,
        child: const Text('حفظ الجدول الأسبوعي مع التدقيق'),
      ),
      const Divider(),
      const Text('استثناء بتاريخ محدد'),
      OutlinedButton(
        key: const Key('schedule-exception-date'),
        onPressed: widget.enabled
            ? () async {
                final date = await showDatePicker(
                  context: context,
                  initialDate: day,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100, 12, 31),
                );
                if (mounted &&
                    date != null &&
                    await _discardTarget(false) &&
                    mounted)
                  setState(() {
                    day = date;
                    final e = widget.schedule.exceptions[dayKey(day)];
                    kind = e?.kind ?? 'leave';
                    exception.text = e == null
                        ? '09:00-12:00'
                        : intervalLabel(e.ranges).replaceAll('لا عمل', '');
                  });
              }
            : null,
        child: Text(dayKey(day)),
      ),
      DropdownButtonFormField<String>(
        key: const Key('schedule-exception-kind'),
        initialValue: kind,
        isExpanded: true,
        items:
            const {
                  'leave': 'إجازة/عطلة للطبيب',
                  'extra': 'يوم عمل إضافي — يوم غير عامل',
                  'override': 'تعديل ساعات هذا اليوم',
                  'inherit': 'الرجوع للجدول الأسبوعي',
                }.entries
                .map(
                  (e) => DropdownMenuItem(value: e.key, child: Text(e.value)),
                )
                .toList(),
        onChanged: widget.enabled
            ? (v) => setState(() {
                kind = v ?? 'leave';
                dirty(true, weeklyField: false);
              })
            : null,
      ),
      if (kind == 'extra' || kind == 'override')
        TextField(
          key: const Key('schedule-exception-ranges'),
          controller: exception,
          onChanged: (_) => dirty(true, weeklyField: false),
          enabled: widget.enabled,
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(
            labelText: 'ساعات الاستثناء',
            hintText: '09:00-12:00,13:00-17:00',
          ),
        ),
      TextField(
        key: const Key('schedule-exception-reason'),
        controller: exceptionReason,
        onChanged: (_) => dirty(true, weeklyField: false),
        enabled: widget.enabled,
        maxLength: 500,
        decoration: const InputDecoration(
          labelText: 'سبب الاستثناء — بدون تفاصيل طبية',
        ),
      ),
      OutlinedButton(
        key: const Key('schedule-save-exception'),
        onPressed: widget.enabled ? () => save(false) : null,
        child: const Text('حفظ الاستثناء مع التدقيق'),
      ),
      if (_dirty) const Text('مدخلات جدول غير محفوظة'),
      if (error != null) Text(error!),
      for (final e
          in (widget.schedule.exceptions.entries.toList()
            ..sort((a, b) => a.key.compareTo(b.key))))
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(e.key, textDirection: TextDirection.ltr),
            Text(
              const {
                    'leave': 'إجازة',
                    'extra': 'يوم إضافي',
                    'override': 'ساعات معدلة',
                    'inherit': 'الجدول الأسبوعي',
                  }[e.value.kind] ??
                  'استثناء غير متاح',
            ),
            Text(
              intervalLabel(e.value.ranges),
              textDirection: TextDirection.ltr,
            ),
          ],
        ),
    ],
  );
}
