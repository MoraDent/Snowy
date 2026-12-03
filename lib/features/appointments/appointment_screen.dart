import '../../core/number_normalization.dart';
import '../../core/workspace_exit_scope.dart';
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
  Future<List<int>>? _availableStarts;
  int get _duration => int.tryParse(normalizeDigits(_minutes.text.trim())) ?? 0;
  final _minutes = TextEditingController(text: '30');
  bool _branch = false, _dirty = false, _allowPop = false, _asking = false;
  WorkspaceExitGuard? _workspace;
  ModalRoute<dynamic>? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _workspace?.windowExitChecks.remove(_route);
    _workspace = WorkspaceExitScope.maybeOf(context);
    _route = ModalRoute.of(context);
    if (_route case final route?) {
      _workspace?.windowExitChecks[route] = WorkspaceExitGuard()
        ..isClear = (() => mounted && !_blocksExit && !_hasDraft)
        ..confirm = _confirmLeave;
    }
  }

  BookingState get _booking => context.read<AppointmentCubit>().state;
  bool get _blocksExit =>
      _asking ||
      _booking.needsReconcile ||
      const {
        BookingPhase.saving,
        BookingPhase.unknown,
        BookingPhase.loading,
      }.contains(_booking.phase);
  bool get _hasDraft =>
      _dirty &&
      (_booking.phase == BookingPhase.ready ||
          _booking.phase == BookingPhase.error ||
          _booking.phase == BookingPhase.denied);

  Future<bool> _confirmLeave() async {
    if (!mounted || _blocksExit) return false;
    if (!_hasDraft) return true;
    _asking = true;
    final leave =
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
    return mounted && leave && !_blocksExit;
  }

  Future<void> _exit() async {
    if (!await _confirmLeave() || !mounted) return;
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
    _workspace?.windowExitChecks.remove(_route);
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
                            _availableStarts = null;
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
                              _availableStarts = null;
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
                              _availableStarts = null;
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
                        onChanged: (_) => setState(() {
                          _availableStarts = null;
                          _dirty = true;
                        }),
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'المدة بالدقائق — ١ إلى ٤٨٠ للتدريب',
                        ),
                      ),
                      if (widget.repository is BookingAvailabilitySource) ...[
                        OutlinedButton(
                          key: const Key('booking-availability'),
                          onPressed:
                              _doctor == null ||
                                  _day == null ||
                                  _duration < BookingInput.minMinutes ||
                                  _duration > BookingInput.maxMinutes
                              ? null
                              : () {
                                  final lookup = context
                                      .read<AppointmentCubit>()
                                      .availableStarts(
                                        BookingInput(
                                          reference: widget.reference,
                                          branchId: 'training-branch',
                                          doctorId: _doctor,
                                          start: _day!,
                                          minutes: _duration,
                                        ),
                                      );
                                  setState(() {
                                    _availableStarts = lookup;
                                  });
                                },
                          child: const Text('عرض الأوقات المتاحة'),
                        ),
                        if (_availableStarts case final lookup?)
                          FutureBuilder<List<int>>(
                            key: ObjectKey(lookup),
                            future: lookup,
                            builder: (context, snapshot) {
                              if (snapshot.connectionState !=
                                  ConnectionState.done) {
                                return const LinearProgressIndicator();
                              }
                              if (snapshot.hasError) {
                                return const Text(
                                  'تعذّر عرض الأوقات. راجع الفرع والجلسة وحاول مرة تانية.',
                                );
                              }
                              final starts = snapshot.data ?? const <int>[];
                              if (starts.isEmpty) {
                                return const Text(
                                  'مفيش وقت متاح للطبيب في اليوم ده بالمدة المطلوبة. اختار يوم أو مدة تانية.',
                                );
                              }
                              return DropdownButtonFormField<int>(
                                key: const Key('booking-available-start'),
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'اختار من الأوقات المتاحة',
                                ),
                                items: [
                                  for (final start in starts)
                                    DropdownMenuItem(
                                      value: start,
                                      child: Text(
                                        TimeOfDay(
                                          hour: start ~/ 60,
                                          minute: start % 60,
                                        ).format(context),
                                      ),
                                    ),
                                ],
                                onChanged: (start) {
                                  if (start == null) return;
                                  setState(() {
                                    _time = TimeOfDay(
                                      hour: start ~/ 60,
                                      minute: start % 60,
                                    );
                                    _dirty = true;
                                  });
                                },
                              );
                            },
                          ),
                      ],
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
                          setState(() => _availableStarts = null);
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
                              minutes: _duration,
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
