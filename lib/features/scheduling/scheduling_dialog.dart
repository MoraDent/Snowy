import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../core/number_normalization.dart';
import '../appointments/appointment_repository.dart';
import 'agenda_strings.dart';
import 'scheduling_repository.dart';

Future<SchedulingCommand?> appointmentChangeDialog(
  BuildContext context,
  DoctorSchedulingRepository repository,
  AgendaItem item,
  List<TrainingDoctor> doctors, {
  required bool cancel,
  bool english = false,
  required Future<BookingFailure?> Function(SchedulingCommand) submitReschedule,
}) => showDialog<SchedulingCommand>(
  context: context,
  barrierDismissible: false,
  builder: (_) => Directionality(
    textDirection: english ? TextDirection.ltr : TextDirection.rtl,
    child: _ChangeDialog(
      repository,
      item,
      doctors,
      cancel,
      submitReschedule,
      english,
    ),
  ),
);

class _ChangeDialog extends StatefulWidget {
  const _ChangeDialog(
    this.repository,
    this.item,
    this.doctors,
    this.cancel,
    this.submitReschedule,
    this.english,
  );
  final DoctorSchedulingRepository repository;
  final AgendaItem item;
  final List<TrainingDoctor> doctors;
  final bool cancel;
  final bool english;
  final Future<BookingFailure?> Function(SchedulingCommand) submitReschedule;
  @override
  State<_ChangeDialog> createState() => _ChangeDialogState();
}

class _ChangeDialogState extends State<_ChangeDialog> {
  final reason = TextEditingController();
  late final TextEditingController minutes;
  late DateTime day;
  late TimeOfDay time;
  String? doctor;
  String? error;
  bool _closing = false;
  bool _submitting = false;
  String _label(String ar, String en) => widget.english ? en : ar;
  @override
  void initState() {
    super.initState();
    day = widget.item.start;
    time = TimeOfDay.fromDateTime(day);
    doctor = widget.item.doctorId;
    minutes = TextEditingController(text: '${widget.item.minutes}');
    widget.repository.trainingSession.addListener(_lost);
  }

  void _lost() {
    if (!mounted || _closing) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    _closing = true;
    Navigator.of(context).popUntil((r) => r == route);
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    widget.repository.trainingSession.removeListener(_lost);
    reason.dispose();
    minutes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_submitting,
    child: AlertDialog(
      title: Text(
        widget.cancel
            ? _label('إلغاء موعد — صلاحية مستقلة', 'Cancel appointment')
            : _label('إعادة جدولة — صلاحية مستقلة', 'Reschedule appointment'),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _label(
                'تدريب فقط. الأصل والتاريخ يفضلوا محفوظين. لا رسوم أو إجراء طبي.',
                'Training only. The original appointment and its history are retained.',
              ),
            ),
            if (!widget.cancel) ...[
              DropdownButtonFormField<String>(
                key: const Key('change-doctor'),
                initialValue: doctor,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: _label('الطبيب', 'Doctor'),
                ),
                items: widget.doctors
                    .map(
                      (d) => DropdownMenuItem(
                        value: d.id,
                        child: Text(
                          AgendaStrings(widget.english).doctorName(d.name),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: _submitting
                    ? null
                    : (v) => setState(() => doctor = v),
              ),
              OutlinedButton(
                key: const Key('change-date'),
                onPressed: _submitting
                    ? null
                    : () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: day,
                          locale: Locale(widget.english ? 'en' : 'ar'),
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2100, 12, 31),
                        );
                        if (mounted && !_closing && d != null)
                          setState(() => day = d);
                      },
                child: Text(dayKey(day)),
              ),
              OutlinedButton(
                key: const Key('change-time'),
                onPressed: _submitting
                    ? null
                    : () async {
                        final t = await showTimePicker(
                          context: context,
                          initialTime: time,
                          builder: (context, child) => Localizations.override(
                            context: context,
                            locale: Locale(widget.english ? 'en' : 'ar'),
                            child: child,
                          ),
                        );
                        if (mounted && !_closing && t != null)
                          setState(() => time = t);
                      },
                child: Text(time.format(context)),
              ),
              TextField(
                key: const Key('change-duration'),
                controller: minutes,
                enabled: !_submitting,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _label('المدة بالدقائق', 'Duration in minutes'),
                ),
              ),
            ],
            TextField(
              key: const Key('change-reason'),
              controller: reason,
              enabled: !_submitting,
              maxLength: 500,
              decoration: InputDecoration(
                labelText: _label(
                  'سبب إداري مطلوب — بدون تفاصيل طبية',
                  'Administrative reason',
                ),
              ),
            ),
            if (error != null) Semantics(liveRegion: true, child: Text(error!)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.pop(context),
          child: Text(_label('رجوع بدون إرسال', 'Go back')),
        ),
        FilledButton(
          key: const Key('change-confirm'),
          onPressed: _submitting ? null : _confirm,
          child: Text(
            _submitting
                ? _label('جارٍ حفظ التغيير…', 'Saving…')
                : _label('تأكيد الإجراء المحلي', 'Confirm local action'),
          ),
        ),
      ],
    ),
  );

  Future<void> _confirm() async {
    if (_submitting || _closing) return;
    if (reason.text.trim().isEmpty || !widget.cancel && doctor == null) {
      setState(
        () => error = _label(
          'السبب والطبيب مطلوبين حسب الإجراء',
          'Enter a reason and select a doctor when required.',
        ),
      );
      return;
    }
    final duration = widget.cancel
        ? null
        : int.tryParse(normalizeDigits(minutes.text));
    if (!widget.cancel &&
        (duration == null ||
            duration < BookingInput.minMinutes ||
            duration > BookingInput.maxMinutes)) {
      setState(
        () => error = _label(
          'أدخل مدة من ${BookingInput.minMinutes} إلى ${BookingInput.maxMinutes} دقيقة.',
          'Enter a duration from ${BookingInput.minMinutes} to ${BookingInput.maxMinutes} minutes.',
        ),
      );
      return;
    }
    final command = SchedulingCommand(
      id: const Uuid().v4(),
      action: widget.cancel ? 'cancel' : 'reschedule',
      branchId: widget.item.branchId,
      bookingId: widget.item.id,
      doctorId: widget.cancel ? null : doctor,
      start: widget.cancel
          ? null
          : DateTime(day.year, day.month, day.day, time.hour, time.minute),
      minutes: duration,
      expectedRevision: widget.item.revision,
      reason: reason.text,
    );
    if (widget.cancel) {
      Navigator.pop(context, command);
      return;
    }
    setState(() {
      _submitting = true;
      error = null;
    });
    final rejection = await widget.submitReschedule(command);
    if (!mounted || _closing) return;
    if (rejection?.code == 'doctor_conflict') {
      setState(() {
        _submitting = false;
        error = _label(
          'تعذرت إعادة الجدولة بسبب تعارض مع موعد آخر للطبيب. عدّل الطبيب أو الوقت ثم أكّد من جديد.',
          'The doctor has another appointment at that time. Change the doctor or the time, then confirm again.',
        );
      });
      return;
    }
    _closing = true;
    Navigator.pop(context);
  }
}
