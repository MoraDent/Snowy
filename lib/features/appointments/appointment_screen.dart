import '../../core/number_normalization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../training/training_session_controls.dart';
import 'appointment_repository.dart';
import 'appointment_cubit.dart';

class AppointmentScreen extends StatelessWidget {
  const AppointmentScreen({
    required this.repository,
    required this.reference,
    this.dailyTraining = false,
    super.key,
  });
  final AppointmentRepository repository;
  final String reference;
  final bool dailyTraining;
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => AppointmentCubit(repository, reference)..load(),
    child: _BookingForm(repository, reference, dailyTraining: dailyTraining),
  );
}

class _BookingForm extends StatefulWidget {
  const _BookingForm(
    this.repository,
    this.reference, {
    required this.dailyTraining,
  });
  final bool dailyTraining;
  final AppointmentRepository repository;
  final String reference;
  @override
  State<_BookingForm> createState() => _BookingFormState();
}

class _BookingFormState extends State<_BookingForm> {
  String? _doctor;
  DateTime? _day;
  TimeOfDay? _time;
  final _minutes = TextEditingController(text: '30');
  bool _branch = false, _dirty = false, _allowPop = false, _asking = false;
  Future<void> _exit() async {
    if (_asking) return;
    final phase = context.read<AppointmentCubit>().state.phase;
    _asking = true;
    final leave =
        !_dirty ||
        (phase != BookingPhase.ready && phase != BookingPhase.error) ||
        await showDialog<bool>(
              useRootNavigator: false,
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('مدخلات موعد غير محفوظة'),
                content: const Text(
                  'تجاهل المدخلات غير المرسلة؟ الحجوزات المحفوظة لن تتغير.',
                ),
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
            ) ==
            true;
    _asking = false;
    if (!mounted || !leave) return;
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  Widget _summary(TrainingBooking item, {bool confirmed = false}) => Column(
    key: confirmed ? const Key('booking-confirmed') : null,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (confirmed) ...[
        Text(
          item.status == 'cancelled'
              ? 'عملية حجز سابقة محفوظة — الموعد ملغى ولم يُنشّط'
              : 'تم حفظ الموعد محليًا — غير مقبول مركزيًا',
        ),
        Text('مرجع محلي: ${item.reference}'),
      ],
      if (item.doctorName != null) Text('الطبيب: ${item.doctorName}'),
      if (item.doctorName != null)
        Text(
          'الحالة: ${const {'booked': 'محجوز', 'cancelled': 'ملغى', 'arrived': 'وصل'}[item.status] ?? item.status}',
        ),
      Text(item.startLocal, textDirection: TextDirection.ltr),
      Text('${item.minutes} دقيقة'),
      SelectableText(item.operationId, textDirection: TextDirection.ltr),
    ],
  );
  @override
  void dispose() {
    _minutes.dispose();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<AppointmentCubit, BookingState>(
    builder: (context, state) {
      final locked =
          state.phase == BookingPhase.saving ||
          state.phase == BookingPhase.unknown ||
          state.phase == BookingPhase.loading ||
          state.needsReconcile;
      final form =
          state.phase == BookingPhase.ready ||
          state.phase == BookingPhase.error;
      return PopScope(
        canPop: !locked && (!(_dirty && form) || _allowPop),
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop && !locked) _exit();
        },
        child: Scaffold(
          appBar: AppBar(
            title: const Text('حجز موعد — TRAINING ONLY'),
            automaticallyImplyLeading: false,
            leading: locked ? null : BackButton(onPressed: _exit),
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 700),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (!widget.dailyTraining)
                      TrainingSessionControls(widget.repository),
                    const Text(
                      'تغطية محلية فقط. حجز الموعد لا يعني حضورًا أو زيارة أو جلسة علاج أو إجراءً منفذًا أو رسومًا أو قبولًا مركزيًا.',
                    ),
                    Text(
                      widget.repository is DoctorSelectionSource
                          ? 'جدولة بالأطباء للتدريب فقط؛ لا تجاوز لتعارض الطبيب حتى بين الفروع المحلية. المقاعد والموارد مؤجلة. مواعيد قديمة بلا طبيب تحتاج مراجعة ولا تُنسب تلقائيًا.'
                          : 'مسار M2.1 صناعي قديم للاختبار: مسار واحد دون طبيب؛ ليس مسار الحجز الحالي.',
                    ),
                    if (state.message != null)
                      Text(state.message!, key: const Key('booking-message')),
                    if (state.phase == BookingPhase.loading ||
                        state.phase == BookingPhase.saving)
                      const LinearProgressIndicator(),
                    if (state.phase == BookingPhase.denied ||
                        state.phase == BookingPhase.unknown)
                      OutlinedButton(
                        onPressed: context.read<AppointmentCubit>().load,
                        child: const Text('استعلام آمن عن النتيجة والسياق'),
                      ),
                    if (form) ...[
                      Text('مرجع المريض المؤهل صناعيًا: ${widget.reference}'),
                      if (widget.repository is DoctorSelectionSource)
                        DropdownButtonFormField<String>(
                          key: const Key('booking-doctor'),
                          initialValue: _doctor,
                          decoration: const InputDecoration(
                            labelText: 'طبيب الموعد — اختيار صريح',
                          ),
                          isExpanded: true,
                          items: state.doctors
                              .map(
                                (d) => DropdownMenuItem(
                                  value: d.id,
                                  child: Text(d.name),
                                ),
                              )
                              .toList(),
                          onChanged: (v) => setState(() {
                            _doctor = v;
                            _dirty = true;
                          }),
                        ),
                      CheckboxListTile(
                        value: _branch,
                        onChanged: (v) => setState(() {
                          _branch = v ?? false;
                          _dirty = true;
                        }),
                        title: const Text(
                          'اختيار الفرع الحالي: training-org / training-branch',
                        ),
                      ),
                      OutlinedButton(
                        key: const Key('booking-date'),
                        onPressed: () async {
                          final d = await showDatePicker(
                            useRootNavigator: false,
                            context: context,
                            initialDate: _day ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2100, 12, 31),
                          );
                          if (mounted && d != null)
                            setState(() {
                              _day = d;
                              _dirty = true;
                            });
                        },
                        child: Text(
                          _day == null
                              ? 'اختيار تاريخ الموعد'
                              : '${_day!.year}-${_day!.month}-${_day!.day}',
                        ),
                      ),
                      OutlinedButton(
                        key: const Key('booking-time'),
                        onPressed: () async {
                          final t = await showTimePicker(
                            useRootNavigator: false,
                            context: context,
                            initialTime:
                                _time ?? const TimeOfDay(hour: 9, minute: 0),
                          );
                          if (mounted && t != null)
                            setState(() {
                              _time = t;
                              _dirty = true;
                            });
                        },
                        child: Text(
                          _time == null
                              ? 'اختيار وقت البداية'
                              : _time!.format(context),
                        ),
                      ),
                      TextField(
                        key: const Key('booking-duration'),
                        controller: _minutes,
                        onChanged: (_) => setState(() => _dirty = true),
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'المدة بالدقائق — ١ إلى ٤٨٠ للتدريب',
                        ),
                      ),
                      FilledButton(
                        key: const Key('booking-save'),
                        onPressed: () {
                          if (!_branch ||
                              _day == null ||
                              _time == null ||
                              widget.repository is DoctorSelectionSource &&
                                  _doctor == null) {
                            final english =
                                Localizations.localeOf(context).languageCode ==
                                'en';
                            final missing = [
                              if (widget.repository is DoctorSelectionSource &&
                                  _doctor == null)
                                english
                                    ? 'the appointment doctor'
                                    : 'طبيب الموعد',
                              if (!_branch) english ? 'the branch' : 'الفرع',
                              if (_day == null)
                                english ? 'the date' : 'التاريخ',
                              if (_time == null)
                                english ? 'the start time' : 'وقت البداية',
                            ];
                            final message = english
                                ? 'Select ${missing.join(', ')}.'
                                : 'اختار ${missing.join(' و')}';
                            ScaffoldMessenger.of(
                              context,
                            ).showSnackBar(SnackBar(content: Text(message)));
                            return;
                          }
                          context.read<AppointmentCubit>().submit(
                            BookingInput(
                              reference: widget.reference,
                              doctorId: _doctor,
                              branchId: 'training-branch',
                              start: DateTime(
                                _day!.year,
                                _day!.month,
                                _day!.day,
                                _time!.hour,
                                _time!.minute,
                              ),
                              minutes:
                                  int.tryParse(
                                    normalizeDigits(_minutes.text),
                                  ) ??
                                  0,
                            ),
                          );
                        },
                        child: const Text('حفظ الموعد محليًا'),
                      ),
                    ],
                    if (state.saved != null) ...[
                      _summary(state.saved!, confirmed: true),
                      OutlinedButton(
                        onPressed: () {
                          setState(() {
                            _doctor = null;
                            _branch = false;
                            _day = null;
                            _time = null;
                            _dirty = false;
                          });
                          context.read<AppointmentCubit>().newBooking();
                        },
                        child: const Text('موعد جديد لنفس المريض'),
                      ),
                    ],
                    if (state.phase == BookingPhase.ready ||
                        state.phase == BookingPhase.saved) ...[
                      const Text(
                        'الحجوزات الجديدة المحفوظة لهذا المريض بالفرع',
                      ),
                      for (final item in state.items)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: _summary(item),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
