import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/workspace_exit_scope.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:uuid/uuid.dart';
import '../../core/snowy_desktop.dart';
import '../../core/theme.dart';
import '../training/training_session_controls.dart';
import 'agenda_strings.dart';
import 'arrived_patient_queue.dart';
import 'appointment_actions.dart';
import 'agenda_toolbar.dart';
import 'daily_agenda.dart';
import 'desktop_agenda_chrome.dart';
import 'scheduling_navigation.dart';
import 'scheduling_repository.dart';
import 'scheduling_cubit.dart';
import 'scheduling_dialog.dart';
import 'schedule_editor.dart';

class SchedulingScreen extends StatefulWidget {
  const SchedulingScreen({
    required this.repository,
    this.canStartBooking,
    this.initialBranch,
    this.initialEnglish,
    this.dailyTraining = false,
    this.inWorkspace = false,
    super.key,
  });

  final DoctorSchedulingRepository repository;
  final bool Function()? canStartBooking;
  final String? initialBranch;
  final bool? initialEnglish;
  final bool dailyTraining;
  final bool inWorkspace;

  @override
  State<SchedulingScreen> createState() => _SchedulingScreenState();
}

class _SchedulingScreenState extends State<SchedulingScreen> {
  Brightness? _brightness;
  late bool _english =
      widget.initialEnglish ??
      (defaultTargetPlatform == TargetPlatform.windows);

  @override
  Widget build(BuildContext context) {
    final english = widget.inWorkspace
        ? widget.initialEnglish ?? _english
        : _english;
    final windows = defaultTargetPlatform == TargetPlatform.windows;
    final wide = MediaQuery.sizeOf(context).width >= SnowyUi.wideNavigation;
    final brightness =
        _brightness ??
        (widget.dailyTraining
            ? Theme.of(context).brightness
            : windows
            ? Brightness.dark
            : MediaQuery.platformBrightnessOf(context));
    final content = BlocProvider(
      create: (_) => SchedulingCubit(
        widget.repository,
        startInWeek: windows && wide && widget.repository.grants.agenda,
        showWeekClosures: windows,
        initialBranch: widget.initialBranch,
      )..load(),
      child: _SchedulingContent(
        widget.repository,
        english: english,
        canStartBooking: widget.canStartBooking,
        dailyTraining: widget.dailyTraining,
        inWorkspace: widget.inWorkspace,
        onLanguage: () => setState(() => _english = !_english),
        onAppearance: () => setState(() {
          _brightness = brightness == Brightness.dark
              ? Brightness.light
              : Brightness.dark;
        }),
      ),
    );
    if (widget.inWorkspace) return content;
    return Theme(
      data: wide
          ? SnowyDesktop.theme(brightness, arabic: windows && !english)
          : buildSnowyTheme(brightness: brightness),
      child: content,
    );
  }
}

class _SchedulingContent extends StatefulWidget {
  const _SchedulingContent(
    this.repository, {
    required this.english,
    required this.canStartBooking,
    required this.dailyTraining,
    required this.inWorkspace,
    required this.onLanguage,
    required this.onAppearance,
  });

  final DoctorSchedulingRepository repository;
  final bool english;
  final bool Function()? canStartBooking;
  final bool dailyTraining;
  final bool inWorkspace;
  final VoidCallback onLanguage;
  final VoidCallback onAppearance;
  @override
  State<_SchedulingContent> createState() => _SchedulingContentState();
}

class _SchedulingContentState extends State<_SchedulingContent> {
  int tab = 0;
  bool _editorDirty = false, _allowPop = false, _asking = false;

  int _weekDay = 0;
  String? _selectedBooking;
  String? _detailsHistoryBooking;
  final _referenceSearch = TextEditingController();

  @override
  void dispose() {
    _referenceSearch.dispose();
    super.dispose();
  }

  void _openDetails(AgendaItem item) {
    if (context.read<SchedulingCubit>().locked) return;
    setState(() => _selectedBooking = item.id);
  }

  void _closeDetails() => setState(() => _selectedBooking = null);

  Widget _details(
    AgendaItem item,
    SchedulingState state, {
    required bool side,
  }) {
    return Material(
      key: Key(side ? 'agenda-detail-pane' : 'agenda-detail-sheet'),
      color: Theme.of(context).colorScheme.surfaceContainer,
      elevation: side ? 0 : 4,
      borderRadius: side
          ? BorderRadius.zero
          : const BorderRadius.vertical(
              top: Radius.circular(SnowyUi.cardRadius),
            ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.all(SnowyUi.spaceSmall),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * (side ? 1 : .64),
          ),
          child: SingleChildScrollView(
            primary: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _appointmentCard(item, state),
                if (item.id == _detailsHistoryBooking)
                  for (final entry in state.history) _historyCard(entry),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _toolbar(SchedulingState state, SchedulingCubit cubit, bool locked) {
    final english = widget.english;
    final enabled = !locked && state.branch != null;
    final strings = AgendaStrings(english);
    final branchName = state.branches
        .where((item) => item.id == state.branch)
        .firstOrNull
        ?.name;
    final doctorName = state.doctors
        .where((item) => item.id == state.doctor)
        .firstOrNull
        ?.name;
    final desktop = MediaQuery.sizeOf(context).width >= SnowyUi.wideNavigation;
    final colors = Theme.of(context).colorScheme;
    final control = OutlineInputBorder(
      borderRadius: BorderRadius.circular(desktop ? 12 : 4),
    );
    InputDecoration label(String text) => InputDecoration(
      labelText: text,
      border: control,
      enabledBorder: desktop
          ? control.copyWith(
              borderSide: BorderSide(color: colors.outlineVariant),
            )
          : null,
      filled: desktop,
      fillColor: desktop ? colors.surfaceContainerHigh : null,
    );
    DropdownMenuItem<String> option(String? value, String name) =>
        DropdownMenuItem(
          value: value,
          child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
        );

    return Directionality(
      textDirection: english ? TextDirection.ltr : TextDirection.rtl,
      child: AgendaToolbar(
        strings: strings,
        needsBranch: state.branch == null,
        scope: [
          if (branchName != null) strings.branchName(branchName),
          if (doctorName != null) strings.doctorName(doctorName),
        ].join(' · '),
        branch: DropdownButtonFormField<String>(
          key: const Key('agenda-branch'),
          initialValue: state.branch,
          isExpanded: true,
          decoration: label(strings.branch),
          items: [
            for (final branch in state.branches)
              option(branch.id, strings.branchName(branch.name)),
          ],
          onChanged: locked
              ? null
              : (branch) => _filter(
                  cubit,
                  branch: branch,
                  day: state.day,
                  days: state.days,
                ),
        ),
        doctor: DropdownButtonFormField<String>(
          key: const Key('agenda-doctor'),
          initialValue: state.doctor,
          isExpanded: true,
          decoration: label(strings.doctor),
          items: [
            option(null, strings.allDoctors),
            for (final doctor in state.doctors)
              option(doctor.id, strings.doctorName(doctor.name)),
          ],
          onChanged: enabled
              ? (doctor) => _filter(
                  cubit,
                  branch: state.branch,
                  doctor: doctor,
                  day: state.day,
                  days: state.days,
                )
              : null,
        ),
        date: OutlinedButton.icon(
          key: const Key('agenda-date'),
          icon: const SnowyOutlineIcon(SnowyGlyph.calendar, size: 18),
          label: Text(
            dayKey(state.day ?? DateTime.now()),
            textDirection: TextDirection.ltr,
          ),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, SnowyUi.controlHeight),
            padding: const EdgeInsets.symmetric(horizontal: SnowyUi.spaceSmall),
          ),
          onPressed: enabled
              ? () async {
                  final firstDate = DateTime(2020);
                  final lastDate = DateTime(2100, 12, 31);
                  final selected = state.day ?? DateTime.now();
                  final initialDate = selected.isBefore(firstDate)
                      ? firstDate
                      : selected.isAfter(lastDate)
                      ? lastDate
                      : selected;
                  final day = await showDatePicker(
                    useRootNavigator: false,
                    context: context,
                    locale: english ? const Locale('en') : const Locale('ar'),
                    initialDate: initialDate,
                    firstDate: firstDate,
                    lastDate: lastDate,
                  );
                  if (day != null && mounted) {
                    await _filter(
                      cubit,
                      branch: state.branch,
                      doctor: state.doctor,
                      day: day,
                      days: state.days,
                    );
                  }
                }
              : null,
        ),
        view: InputDecorator(
          decoration: label(strings.view).copyWith(
            fillColor: desktop && state.days == 7
                ? colors.primaryContainer
                : null,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: SnowyUi.spaceMedium,
            ),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              key: const Key('agenda-days'),
              isExpanded: true,
              itemHeight: null,
              value: state.days,
              selectedItemBuilder: (_) => [
                Text(strings.day),
                Text(strings.week),
              ],
              items: [
                DropdownMenuItem(value: 1, child: Text(strings.day)),
                DropdownMenuItem(
                  value: 7,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: SnowyUi.spaceSmall,
                    ),
                    child: Text(strings.trainingWeek),
                  ),
                ),
              ],
              onChanged: enabled
                  ? (days) => _filter(
                      cubit,
                      branch: state.branch,
                      doctor: state.doctor,
                      day: state.day,
                      days: days,
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  Widget _weekNavigation(
    SchedulingState state,
    SchedulingCubit cubit,
    bool locked,
  ) {
    final start = state.day;
    if (start == null) return const SizedBox.shrink();
    final strings = AgendaStrings(widget.english);
    final end = start.add(const Duration(days: 6));
    final previous = start.subtract(const Duration(days: 7));
    final next = start.add(const Duration(days: 7));

    VoidCallback? move(DateTime target) =>
        locked ||
            target.add(const Duration(days: 6)).isBefore(DateTime.utc(2020)) ||
            target.isAfter(DateTime.utc(2100, 12, 31))
        ? null
        : () => _filter(
            cubit,
            branch: state.branch,
            doctor: state.doctor,
            day: target,
            days: 7,
          );

    return Directionality(
      textDirection: widget.english ? TextDirection.ltr : TextDirection.rtl,
      child: Row(
        children: [
          IconButton(
            key: const Key('agenda-week-previous'),
            tooltip: strings.previousWeek,
            onPressed: move(previous),
            icon: SnowyOutlineIcon(
              widget.english ? SnowyGlyph.left : SnowyGlyph.right,
            ),
          ),
          Expanded(
            child: Text(
              '${dayKey(start)} – ${dayKey(end)}',
              key: const Key('agenda-week-range'),
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          IconButton(
            key: const Key('agenda-week-next'),
            tooltip: strings.nextWeek,
            onPressed: move(next),
            icon: SnowyOutlineIcon(
              widget.english ? SnowyGlyph.right : SnowyGlyph.left,
            ),
          ),
        ],
      ),
    );
  }

  void _selectWeekDay(int index) {
    if (_weekDay == index || context.read<SchedulingCubit>().locked) return;
    setState(() {
      _weekDay = index;
      _selectedBooking = null;
      _detailsHistoryBooking = null;
    });
  }

  Widget _feedback(List<Widget> children) => Semantics(
    liveRegion: true,
    child: Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(SnowyUi.spaceMedium),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
      ),
    ),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.inWorkspace) return;
    final guard = WorkspaceExitScope.maybeOf(context);
    guard?.isClear = () =>
        mounted && !_editorDirty && !_asking && !_operationBlocksExit;
    guard?.confirm = () async {
      if (!mounted || _operationBlocksExit || !await _discard() || !mounted)
        return false;
      return !_operationBlocksExit;
    };
  }

  bool get _operationBlocksExit {
    final state = context.read<SchedulingCubit>().state;
    return state.pending ||
        state.phase == SchedulingPhase.saving ||
        state.phase == SchedulingPhase.loading ||
        state.phase == SchedulingPhase.unknown;
  }

  Future<bool> _discard() async {
    if (!_editorDirty) return true;
    if (_asking) return false;
    _asking = true;
    final result = await showDialog<bool>(
      useRootNavigator: false,
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          widget.english
              ? 'Unsaved schedule changes'
              : 'تعديلات جدول غير محفوظة',
        ),
        content: Text(
          widget.english
              ? 'Discard the unsent inputs and change views?'
              : 'تجاهل المدخلات غير المرسلة وتغيير العرض؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(widget.english ? 'Keep editing' : 'كمّل التعديل'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(widget.english ? 'Discard inputs' : 'تجاهل المدخلات'),
          ),
        ],
      ),
    );
    _asking = false;
    if (!mounted || result != true) return false;
    setState(() => _editorDirty = false);
    return true;
  }

  Future<void> _exit() async {
    if (await _discard() && mounted) {
      setState(() {
        _allowPop = true;
        _selectedBooking = null;
        _detailsHistoryBooking = null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
    }
  }

  Future<void> _selectTab(int value) async {
    if (value == tab ||
        widget.dailyTraining ||
        context.read<SchedulingCubit>().locked)
      return;
    if (await _discard() && mounted) setState(() => tab = value);
  }

  Future<void> _filter(
    SchedulingCubit cubit, {
    required String? branch,
    String? doctor,
    DateTime? day,
    int? days,
  }) async {
    if (cubit.locked || !await _discard() || !mounted) return;
    final current = cubit.state;
    setState(() {
      if (branch != current.branch ||
          day != current.day ||
          days != current.days) {
        _weekDay = 0;
      }
      _selectedBooking = null;
      _detailsHistoryBooking = null;
    });
    await cubit.filter(branch: branch, doctor: doctor, day: day, days: days);
  }

  Future<void> change(
    AgendaItem item,
    List<TrainingDoctor> doctors,
    bool cancel,
  ) async {
    final cubit = context.read<SchedulingCubit>();
    final command = await appointmentChangeDialog(
      context,
      widget.repository,
      item,
      doctors,
      cancel: cancel,
      english: widget.english,
      submitReschedule: cubit.execute,
    );
    if (mounted && command != null) await cubit.execute(command);
  }

  String status(String value) =>
      const {
        'booked': 'محجوز',
        'cancelled': 'ملغى',
        'arrived': 'وصل — ليس جلسة علاج',
      }[value] ??
      'حالة غير مدعومة';
  String historyValue(Map<String, Object?> value) => widget.english
      ? (value.isEmpty
            ? 'No previous state'
            : '${value['start']} / ${value['minutes']} min / ${const AgendaStrings(true).status(value['status'] as String? ?? '')}')
      : value.isEmpty
      ? 'لا حالة سابقة'
      : '${value['start']} / ${value['minutes']} دقيقة / ${value['doctor'] ?? 'طبيب غير معيّن'} / ${status(value['status'] as String? ?? '')}';
  Widget _historyCard(SchedulingHistory entry) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.english
                ? '${const {'book': 'Booking', 'cancel': 'Cancellation', 'reschedule': 'Reschedule'}[entry.action] ?? 'Scheduling operation'} · ${const AgendaStrings(true).role(entry.actor)}'
                : '${const {'book': 'حجز', 'cancel': 'إلغاء', 'reschedule': 'نقل'}[entry.action] ?? 'عملية جدولة'} — ${entry.actor}',
          ),
          Text(entry.time, textDirection: TextDirection.ltr),
          Text(
            widget.english
                ? 'Reason: ${entry.reason}'
                : 'السبب: ${entry.reason}',
          ),
          Text(
            widget.english
                ? 'Before: ${historyValue(entry.before)}'
                : 'قبل: ${historyValue(entry.before)}',
          ),
          Text(
            widget.english
                ? 'After: ${historyValue(entry.after)}'
                : 'بعد: ${historyValue(entry.after)}',
          ),
          SelectableText(entry.operationId, textDirection: TextDirection.ltr),
        ],
      ),
    ),
  );

  Widget _appointmentCard(AgendaItem item, SchedulingState state) {
    final strings = AgendaStrings(widget.english);
    final start = item.start;
    final minute = start.hour * 60 + start.minute;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    strings.details,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: strings.closeDetails,
                  onPressed: _closeDetails,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Text(strings.reference(item.reference)),
            Text(
              strings.doctorName(
                item.doctorName ??
                    (strings.english
                        ? strings.unassigned
                        : 'طبيب غير معيّن — حجز سابق محفوظ'),
              ),
            ),
            Text(
              '${dayKey(start)} · ${strings.range(minute, minute + item.minutes)}',
              textDirection: TextDirection.ltr,
            ),
            Text(
              strings.english
                  ? '${strings.duration(item.minutes)} · ${strings.status(item.status)}'
                  : '${item.minutes} دقيقة — ${status(item.status)}',
            ),
            if (item.scheduleConflict)
              Text(
                strings.english
                    ? 'The appointment conflicts with current working hours. Review its schedule.'
                    : 'تعارض مع جدول العمل الحالي — يحتاج مراجعة. لم يُلغَ الموعد تلقائيًا.',
              ),
            if (item.status == 'booked' && item.start.isBefore(DateTime.now()))
              Text(
                strings.english
                    ? 'The start time has passed. Attendance is unconfirmed.'
                    : 'وقت البداية مضى؛ الحضور غير مؤكد. لا تسجيل غياب تلقائي.',
              ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (widget.repository.grants.readHistory)
                  OutlinedButton(
                    key: Key('history-${item.id}'),
                    onPressed: context.read<SchedulingCubit>().locked
                        ? null
                        : () {
                            _detailsHistoryBooking = item.id;
                            context.read<SchedulingCubit>().showHistory(
                              item.id,
                            );
                          },
                    child: Text(strings.audit),
                  ),
                if (widget.repository.grants.arrive && item.status == 'booked')
                  FilledButton.tonal(
                    key: Key('arrive-${item.id}'),
                    onPressed: context.read<SchedulingCubit>().locked
                        ? null
                        : () => context.read<SchedulingCubit>().execute(
                            SchedulingCommand(
                              id: const Uuid().v4(),
                              action: 'arrive',
                              branchId: item.branchId,
                              bookingId: item.id,
                              expectedRevision: item.revision,
                              reason: 'reception_confirmed_arrival',
                            ),
                          ),
                    child: Text(
                      strings.english ? 'Record arrival' : 'تسجيل الوصول',
                    ),
                  ),
                if (widget.repository.grants.cancel)
                  OutlinedButton(
                    key: Key('cancel-${item.id}'),
                    onPressed:
                        item.status == 'booked' &&
                            !context.read<SchedulingCubit>().locked
                        ? () => change(item, state.doctors, true)
                        : null,
                    child: Text(strings.cancel),
                  ),
                if (widget.repository.grants.reschedule)
                  OutlinedButton(
                    key: Key('reschedule-${item.id}'),
                    onPressed:
                        item.status == 'booked' &&
                            !context.read<SchedulingCubit>().locked
                        ? () => change(item, state.doctors, false)
                        : null,
                    child: Text(strings.reschedule),
                  ),
              ],
            ),
            if (item.status == 'arrived')
              if (AppointmentActions.of(context) case final actions?)
                actions.buildAction(
                  widget.repository.trainingSession,
                  item,
                  strings.english,
                ),
            if (item.status == 'arrived')
              Text(
                strings.english
                    ? 'Arrived appointments are read-only in this training session.'
                    : 'إلغاء ونقل حالة وصل غير متاحين بهذا التدريب — سياسة الإنتاج مفتوحة.',
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _desktopDate(
    SchedulingState state,
    SchedulingCubit cubit,
  ) async {
    final first = DateTime(2020);
    final last = DateTime(2100, 12, 31);
    final current = state.day ?? DateTime.now();
    final choice = await showDatePicker(
      useRootNavigator: false,
      context: context,
      locale: Locale(widget.english ? 'en' : 'ar'),
      firstDate: first,
      lastDate: last,
      initialDate: current.isBefore(first)
          ? first
          : current.isAfter(last)
          ? last
          : current,
    );
    if (!mounted || choice == null) return;
    await _filter(
      cubit,
      branch: state.branch,
      doctor: state.doctor,
      day: choice,
    );
    if (mounted && cubit.state.days == 7) _selectWeekDay(choice.weekday - 1);
  }

  Widget _desktopDates(
    SchedulingState state,
    SchedulingCubit cubit,
    AgendaStrings strings,
    bool enabled,
  ) {
    final start = state.day ?? DateTime.now();
    final end = start.add(Duration(days: state.days - 1));
    final format = DateFormat.MMMd(strings.english ? 'en' : 'ar');
    final label = state.days == 7
        ? '${format.format(start)} – ${format.format(end)}, ${end.year}'
        : '${format.format(start)}, ${start.year}';
    VoidCallback? move(int step) {
      final date = start.add(Duration(days: step * state.days));
      if (!enabled ||
          date.isAfter(DateTime.utc(2100, 12, 31)) ||
          date
              .add(Duration(days: state.days - 1))
              .isBefore(DateTime.utc(2020))) {
        return null;
      }
      return () =>
          _filter(cubit, branch: state.branch, doctor: state.doctor, day: date);
    }

    final previous = strings.english ? SnowyGlyph.left : SnowyGlyph.right;
    final next = strings.english ? SnowyGlyph.right : SnowyGlyph.left;
    final iconStyle = IconButton.styleFrom(
      minimumSize: const Size(34, 34),
      padding: const EdgeInsets.all(6),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DesktopAgendaControl(
          child: IconButton(
            key: const Key('agenda-week-previous'),
            tooltip: state.days == 7
                ? strings.previousWeek
                : (strings.english ? 'Previous day' : 'اليوم السابق'),
            onPressed: move(-1),
            style: iconStyle,
            icon: SnowyOutlineIcon(previous),
          ),
        ),
        const SizedBox(width: 8),
        DesktopAgendaControl(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton.icon(
                key: const Key('agenda-date'),
                onPressed: enabled ? () => _desktopDate(state, cubit) : null,
                icon: const SnowyOutlineIcon(SnowyGlyph.calendar, size: 15),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  foregroundColor: Theme.of(context).colorScheme.onSurface,
                ),
                label: Text(label, key: const Key('agenda-week-range')),
              ),
              IconButton(
                key: const Key('agenda-week-next'),
                tooltip: state.days == 7
                    ? strings.nextWeek
                    : (strings.english ? 'Next day' : 'اليوم التالي'),
                onPressed: move(1),
                style: iconStyle,
                icon: SnowyOutlineIcon(next),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _sessionSettings(AgendaStrings strings, bool dark) {
    showDialog<void>(
      useRootNavigator: false,
      context: context,
      builder: (context) => Directionality(
        textDirection: strings.english ? TextDirection.ltr : TextDirection.rtl,
        child: AlertDialog(
          title: Text(strings.trainingOnly),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  strings.english
                      ? 'Scheduling is limited to training branches on this device.'
                      : 'الجدولة محصورة في فروع التدريب على الجهاز ده.',
                ),
                if (!widget.dailyTraining)
                  TrainingSessionControls(
                    widget.repository,
                    english: strings.english,
                  ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onLanguage();
                  },
                  icon: const Icon(Icons.language),
                  label: Text(strings.english ? 'العربية' : 'English'),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onAppearance();
                  },
                  icon: Icon(
                    dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                  ),
                  label: Text(
                    strings.english
                        ? (dark ? 'Light mode' : 'Dark mode')
                        : (dark ? 'المظهر الفاتح' : 'المظهر الداكن'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _desktopWorkspace(
    SchedulingState state,
    SchedulingCubit cubit, {
    required bool locked,
    required bool denied,
    required AgendaItem? selected,
    required bool showPane,
  }) {
    final strings = AgendaStrings(widget.english);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final colors = theme.colorScheme;
    final hasAgenda = widget.repository.grants.agenda;
    final branch = state.branches
        .where((item) => item.id == state.branch)
        .firstOrNull;
    final doctor = state.doctors
        .where((item) => item.id == state.doctor)
        .firstOrNull;
    final canFilter = !locked && !denied;
    final canRead =
        canFilter &&
        state.phase == SchedulingPhase.ready &&
        hasAgenda &&
        branch != null;
    return Scaffold(
      appBar: widget.inWorkspace
          ? null
          : DesktopAgendaTopBar(
              strings: strings,
              search: _referenceSearch,
              canSearch: canRead,
              onBack: locked
                  ? null
                  : (selected == null ? _exit : _closeDetails),
              onSettings: () => _sessionSettings(strings, dark),
              role: strings.role(widget.repository.trainingSession.actorId),
            ),
      bottomSheet: selected != null && !showPane
          ? _details(selected, state, side: false)
          : null,
      body: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.inWorkspace)
              SchedulingNavigation(
                showSchedules: !widget.dailyTraining,
                selected: tab,
                english: strings.english,
                sidebar: true,
                desktopV2: true,
                branchName: branch == null || denied
                    ? null
                    : strings.branchName(branch.name),
                onSelected: canFilter && branch != null ? _selectTab : null,
              ),
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface,
                  gradient: dark ? SnowyDesktop.workspace : null,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ListView(
                        key: const Key('agenda-main'),
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          18,
                          14,
                          17,
                          12,
                        ),
                        children: [
                          if (widget.inWorkspace) ...[
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 368,
                                ),
                                child: DesktopAgendaSearch(
                                  strings: strings,
                                  controller: _referenceSearch,
                                  enabled: canRead,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          DesktopAgendaHeader(
                            title: state.days == 7
                                ? (strings.english
                                      ? 'Weekly Schedule'
                                      : 'الجدول الأسبوعي')
                                : (strings.english
                                      ? 'Daily Schedule'
                                      : 'الجدول اليومي'),
                            section: strings.appointments,
                            filters: denied
                                ? const []
                                : [
                                    DesktopAgendaFilter(
                                      key: const Key('agenda-doctor'),
                                      label: strings.allDoctors,
                                      selection: doctor == null
                                          ? strings.allDoctorsCompact
                                          : strings.doctorName(doctor.name),
                                      icon: SnowyGlyph.tooth,
                                      width: 146,
                                      options: [
                                        ('', strings.allDoctors),
                                        for (final item in state.doctors)
                                          (
                                            item.id,
                                            strings.doctorName(item.name),
                                          ),
                                      ],
                                      onSelected: canFilter && branch != null
                                          ? (id) => _filter(
                                              cubit,
                                              branch: branch.id,
                                              doctor: id.isEmpty ? null : id,
                                              day: state.day,
                                            )
                                          : null,
                                    ),
                                    DesktopAgendaFilter(
                                      key: const Key('agenda-branch'),
                                      label: strings.branch,
                                      selection: branch == null
                                          ? strings.selectBranch
                                          : strings.branchName(branch.name),
                                      icon: SnowyGlyph.pin,
                                      width: 158,
                                      options: [
                                        for (final item in state.branches)
                                          (
                                            item.id,
                                            strings.branchName(item.name),
                                          ),
                                      ],
                                      onSelected: canFilter
                                          ? (id) => _filter(
                                              cubit,
                                              branch: id,
                                              day: state.day,
                                            )
                                          : null,
                                    ),
                                    if (canRead &&
                                        widget.canStartBooking?.call() == true)
                                      Tooltip(
                                        message: strings.english
                                            ? 'Find an eligible patient to book'
                                            : 'ابدأ بالبحث عن مريض مؤهل للحجز',
                                        child: SnowyDesktopAction(
                                          key: const Key('agenda-book-search'),
                                          compact: true,
                                          label: strings.newAppointment,
                                          onPressed: _exit,
                                        ),
                                      ),
                                  ],
                            dates: denied
                                ? const SizedBox.shrink()
                                : _desktopDates(
                                    state,
                                    cubit,
                                    strings,
                                    canFilter && branch != null,
                                  ),
                            views: denied
                                ? const SizedBox.shrink()
                                : DesktopAgendaViews(
                                    strings: strings,
                                    days: state.days,
                                    onChange: canFilter && branch != null
                                        ? (days) => _filter(
                                            cubit,
                                            branch: branch.id,
                                            doctor: state.doctor,
                                            day: state.days == 7 && days == 1
                                                ? state.day?.add(
                                                    Duration(days: _weekDay),
                                                  )
                                                : state.day,
                                            days: days,
                                          )
                                        : null,
                                  ),
                          ),
                          const SizedBox(height: 10),
                          if (locked ||
                              denied ||
                              state.message != null ||
                              state.operationId != null)
                            _desktopFeedback(state, cubit, strings),
                          if (!locked && !denied && branch == null)
                            _feedback([
                              Text(
                                strings.english
                                    ? 'Select a training branch to open its appointments.'
                                    : 'اختار فرع تدريب لعرض مواعيده.',
                              ),
                            ]),
                          if (!locked &&
                              !denied &&
                              branch != null &&
                              !hasAgenda)
                            _feedback([
                              Text(
                                strings.english
                                    ? 'This role has no agenda access.'
                                    : 'قراءة الأجندة غير ممنوحة للشخصية دي.',
                              ),
                            ]),
                          if (canRead && widget.dailyTraining)
                            ArrivedPatientQueue(
                              items: state.items,
                              strings: strings,
                              onOpen: _openDetails,
                            ),
                          if (canRead)
                            ValueListenableBuilder<TextEditingValue>(
                              valueListenable: _referenceSearch,
                              builder: (context, query, _) {
                                final needle = query.text.trim().toLowerCase();
                                final appointments = state.items
                                    .where(
                                      (item) => item.reference
                                          .toLowerCase()
                                          .contains(needle),
                                    )
                                    .toList();
                                if (state.days == 1 && appointments.isEmpty) {
                                  return _feedback([
                                    Text(
                                      needle.isEmpty
                                          ? strings.emptyDay
                                          : strings.noMatches,
                                    ),
                                  ]);
                                }
                                return DailyAgenda(
                                  desktopV2: true,
                                  closedDays: state.closedDays,
                                  searchActive: needle.isNotEmpty,
                                  weekStart: state.days == 7 ? state.day : null,
                                  weekDay: _weekDay,
                                  onWeekDay: _selectWeekDay,
                                  items: appointments,
                                  doctors: state.doctors,
                                  doctorFilter: state.doctor,
                                  english: strings.english,
                                  onOpen: _openDetails,
                                  selected: selected?.id,
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                    if (showPane && selected != null)
                      SizedBox(
                        width: 304,
                        child: _details(selected, state, side: true),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _desktopFeedback(
    SchedulingState state,
    SchedulingCubit cubit,
    AgendaStrings strings,
  ) {
    return _feedback([
      if (state.message case final message?)
        Text(
          strings.schedulingMessage(message),
          key: const Key('scheduling-message'),
        ),
      if (state.operationId case final id?)
        SelectableText(
          id,
          key: const Key('scheduling-receipt'),
          textDirection: TextDirection.ltr,
        ),
      if (state.phase == SchedulingPhase.loading ||
          state.phase == SchedulingPhase.saving)
        const LinearProgressIndicator(),
      if (state.phase == SchedulingPhase.error ||
          state.phase == SchedulingPhase.denied ||
          state.phase == SchedulingPhase.unknown)
        TextButton(
          onPressed: cubit.load,
          child: Text(strings.english ? 'Check status' : 'استعلم عن النتيجة'),
        ),
    ]);
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocConsumer<SchedulingCubit, SchedulingState>(
    listenWhen: (_, state) =>
        state.phase == SchedulingPhase.denied ||
        state.phase == SchedulingPhase.unknown,
    listener: (_, _) {
      _selectedBooking = null;
      _detailsHistoryBooking = null;
      _referenceSearch.clear();
    },
    builder: (context, state) {
      final cubit = context.read<SchedulingCubit>();
      final locked =
          state.pending ||
          state.phase == SchedulingPhase.saving ||
          state.phase == SchedulingPhase.loading;
      final denied =
          state.phase == SchedulingPhase.denied ||
          state.phase == SchedulingPhase.unknown;
      final selected =
          !locked &&
              tab == 0 &&
              state.phase == SchedulingPhase.ready &&
              widget.repository.grants.agenda
          ? state.items.where((item) => item.id == _selectedBooking).firstOrNull
          : null;
      final english = widget.english;
      final strings = AgendaStrings(english);
      final direction = english ? TextDirection.ltr : TextDirection.rtl;
      final windowWidth = MediaQuery.sizeOf(context).width;
      final wide = windowWidth >= SnowyUi.wideNavigation;
      final showSidebar =
          !widget.inWorkspace && wide && !denied && state.branch != null;
      const paneWidth = 304.0;
      final showPane =
          selected != null &&
          windowWidth -
                  (showSidebar ? SnowyUi.sidebarWidth : 0) -
                  paneWidth -
                  2 * SnowyUi.spaceLarge >=
              dailyTimelineWidth;
      final dark = Theme.of(context).brightness == Brightness.dark;
      final desktopAgenda = wide && !denied && state.branch != null && tab == 0;
      final useV2 =
          wide && tab == 0 && defaultTargetPlatform == TargetPlatform.windows;
      final canStartBooking =
          desktopAgenda && !locked && widget.canStartBooking?.call() == true;
      return PopScope(
        canPop: selected == null && !locked && (!_editorDirty || _allowPop),
        onPopInvokedWithResult: (didPop, result) {
          if (didPop || locked) return;
          if (selected != null) {
            _closeDetails();
          } else {
            _exit();
          }
        },
        child: Directionality(
          textDirection: direction,
          child: useV2
              ? _desktopWorkspace(
                  state,
                  cubit,
                  locked: locked,
                  denied: denied,
                  selected: selected,
                  showPane: selected != null && windowWidth >= 1240,
                )
              : Scaffold(
                  appBar: widget.inWorkspace
                      ? null
                      : AppBar(
                          flexibleSpace: wide && dark
                              ? const DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: SnowyDesktop.chrome,
                                  ),
                                )
                              : null,
                          title: Row(
                            children: [
                              if (wide) ...[
                                const SizedBox(
                                  width: 31,
                                  height: 26,
                                  child: CustomPaint(painter: SnowyMark()),
                                ),
                                const SizedBox(width: SnowyUi.spaceSmall),
                              ],
                              Flexible(
                                child: Text(
                                  english
                                      ? 'Snowy · Training Only'
                                      : 'Snowy · تدريب فقط',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: SnowyUi.titleSize,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          automaticallyImplyLeading: false,
                          leading: locked
                              ? null
                              : BackButton(
                                  onPressed: selected == null
                                      ? _exit
                                      : _closeDetails,
                                ),
                          actions: [
                            IconButton(
                              tooltip: english ? 'العربية' : 'English',
                              onPressed: widget.onLanguage,
                              icon: const Icon(Icons.language),
                            ),
                            IconButton(
                              tooltip: english
                                  ? (dark ? 'Light mode' : 'Dark mode')
                                  : (dark ? 'المظهر الفاتح' : 'المظهر الداكن'),
                              onPressed: widget.onAppearance,
                              icon: Icon(
                                dark
                                    ? Icons.light_mode_outlined
                                    : Icons.dark_mode_outlined,
                              ),
                            ),
                          ],
                        ),
                  bottomSheet: selected != null && !showPane
                      ? _details(selected, state, side: false)
                      : null,
                  body: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: wide && dark ? SnowyDesktop.workspace : null,
                    ),
                    child: SafeArea(
                      child: Row(
                        // Keep the primary scrollable first in reading/focus traversal.
                        textDirection: english
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                        children: [
                          if (showPane)
                            SizedBox(
                              width: paneWidth,
                              child: Align(
                                alignment: Alignment.topCenter,
                                child: _details(selected, state, side: true),
                              ),
                            ),
                          Expanded(
                            child: Directionality(
                              textDirection: widget.inWorkspace
                                  ? direction
                                  : TextDirection.rtl,
                              child: Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: SnowyUi.workspaceWidth,
                                  ),
                                  child: ListView(
                                    key: const Key('agenda-main'),
                                    padding: const EdgeInsets.all(
                                      SnowyUi.spaceLarge,
                                    ),
                                    children: [
                                      Directionality(
                                        textDirection: direction,
                                        child: Wrap(
                                          alignment: WrapAlignment.spaceBetween,
                                          runSpacing: SnowyUi.spaceSmall,
                                          spacing: SnowyUi.spaceMedium,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            Semantics(
                                              header: true,
                                              child: Text(
                                                desktopAgenda && state.days == 7
                                                    ? (english
                                                          ? 'Weekly schedule'
                                                          : 'الجدول الأسبوعي')
                                                    : (english
                                                          ? 'Doctor agenda'
                                                          : 'أجندة الأطباء'),
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .headlineSmall
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                              ),
                                            ),
                                            if (canStartBooking)
                                              SnowyDesktopAction(
                                                key: const Key(
                                                  'agenda-book-search',
                                                ),
                                                label: english
                                                    ? 'Find patient to book'
                                                    : 'ابحث عن مريض للحجز',
                                                onPressed: _exit,
                                              ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(
                                        height: SnowyUi.spaceMedium,
                                      ),
                                      if (!desktopAgenda &&
                                          !widget.dailyTraining)
                                        TrainingSessionControls(
                                          widget.repository,
                                        ),
                                      ExpansionTile(
                                        textColor: Theme.of(
                                          context,
                                        ).colorScheme.onSurface,
                                        title: Text(
                                          english
                                              ? 'Local coverage and training rules'
                                              : 'التغطية المحلية وقواعد التدريب',
                                        ),
                                        childrenPadding:
                                            const EdgeInsetsDirectional.fromSTEB(
                                              16,
                                              0,
                                              16,
                                              12,
                                            ),
                                        children: [
                                          if (desktopAgenda &&
                                              !widget.dailyTraining)
                                            TrainingSessionControls(
                                              widget.repository,
                                            ),
                                          Text(
                                            english
                                                ? 'Scheduling uses the selected local branch. Identity search keeps its original branch.'
                                                : 'الفرع المختار يحدد نطاق الجدولة المحلية. سياق بحث الهوية يظل في فرعه الأصلي. لا قبول سحابي أو تغطية للفروع خارج الجهاز.',
                                          ),
                                          Text(
                                            english
                                                ? 'Earlier bookings without an assigned doctor are preserved. Bookings with an unknown branch stay outside the agenda. No absence or cancellation is recorded automatically.'
                                                : 'مواعيد M2.1 محفوظة بلا اختراع طبيب. المواعيد الأقدم مجهولة الفرع خارج الأجندة. لا تجاوز، ولا غياب أو إلغاء تلقائي أو آثار علاجية ومالية.',
                                          ),
                                        ],
                                      ),
                                      if (state.message != null ||
                                          state.operationId != null ||
                                          locked ||
                                          state.phase ==
                                              SchedulingPhase.error ||
                                          denied)
                                        _feedback([
                                          if (state.message != null)
                                            Text(
                                              strings.schedulingMessage(
                                                state.message!,
                                              ),
                                              key: const Key(
                                                'scheduling-message',
                                              ),
                                            ),
                                          if (state.operationId != null)
                                            SelectableText(
                                              state.operationId!,
                                              textDirection: TextDirection.ltr,
                                              key: const Key(
                                                'scheduling-receipt',
                                              ),
                                            ),
                                          if (state.phase ==
                                                  SchedulingPhase.loading ||
                                              state.phase ==
                                                  SchedulingPhase.saving)
                                            LinearProgressIndicator(
                                              semanticsLabel: english
                                                  ? 'Loading scheduling data'
                                                  : 'جاري تحميل بيانات الجدولة',
                                            ),
                                          if (state.phase ==
                                                  SchedulingPhase.error ||
                                              denied)
                                            OutlinedButton(
                                              onPressed: cubit.load,
                                              child: Text(
                                                english
                                                    ? 'Reload or check status without resending'
                                                    : 'تحميل / استعلام آمن بدون إعادة إرسال',
                                              ),
                                            ),
                                        ]),
                                      if (!denied) ...[
                                        _toolbar(state, cubit, locked),
                                        if (state.branch != null) ...[
                                          if (tab == 0 && state.days == 7)
                                            _weekNavigation(
                                              state,
                                              cubit,
                                              locked,
                                            ),
                                          const SizedBox(
                                            height: SnowyUi.spaceMedium,
                                          ),
                                          if (!wide && !widget.inWorkspace) ...[
                                            SchedulingNavigation(
                                              showSchedules:
                                                  !widget.dailyTraining,
                                              selected: tab,
                                              english: english,
                                              onSelected: locked
                                                  ? null
                                                  : _selectTab,
                                            ),
                                            const SizedBox(
                                              height: SnowyUi.spaceMedium,
                                            ),
                                          ],
                                          if (tab == 0) ...[
                                            if (widget.dailyTraining &&
                                                widget
                                                    .repository
                                                    .grants
                                                    .agenda &&
                                                state.phase ==
                                                    SchedulingPhase.ready)
                                              ArrivedPatientQueue(
                                                items: state.items,
                                                strings: strings,
                                                onOpen: _openDetails,
                                              ),
                                            if (!widget
                                                .repository
                                                .grants
                                                .agenda)
                                              Text(
                                                english
                                                    ? 'This profile does not have agenda access.'
                                                    : 'قراءة الأجندة غير ممنوحة لهذه الشخصية.',
                                              ),
                                            if (widget
                                                    .repository
                                                    .grants
                                                    .agenda &&
                                                state.days == 1 &&
                                                state.items.isEmpty &&
                                                state.phase ==
                                                    SchedulingPhase.ready)
                                              _feedback([
                                                Text(
                                                  english
                                                      ? 'No appointments in the loaded local scope.'
                                                      : 'لا مواعيد في النطاق المحلي المختار.',
                                                ),
                                              ]),
                                            if (state.phase ==
                                                    SchedulingPhase.ready &&
                                                widget
                                                    .repository
                                                    .grants
                                                    .agenda &&
                                                (state.days == 7 ||
                                                    state.items.isNotEmpty))
                                              Directionality(
                                                textDirection: direction,
                                                child: DailyAgenda(
                                                  weekStart: state.days == 7
                                                      ? state.day
                                                      : null,
                                                  weekDay: _weekDay,
                                                  onWeekDay: _selectWeekDay,
                                                  items: state.items,
                                                  doctors: state.doctors,
                                                  doctorFilter: state.doctor,
                                                  english: english,
                                                  onOpen: _openDetails,
                                                  selected: selected?.id,
                                                ),
                                              ),
                                          ],
                                          if (tab == 1) ...[
                                            DropdownButtonFormField<String>(
                                              key: const Key('schedule-doctor'),
                                              initialValue: state.editorDoctor,
                                              isExpanded: true,
                                              decoration: const InputDecoration(
                                                labelText:
                                                    'اختيار طبيب لعرض جدوله',
                                              ),
                                              items: state.doctors
                                                  .map(
                                                    (d) => DropdownMenuItem(
                                                      value: d.id,
                                                      child: Text(d.name),
                                                    ),
                                                  )
                                                  .toList(),
                                              onChanged: locked
                                                  ? null
                                                  : (v) async {
                                                      if (v != null) {
                                                        if (await _discard() &&
                                                            mounted)
                                                          cubit.editDoctor(v);
                                                      }
                                                    },
                                            ),
                                            if (state.schedule != null &&
                                                state.editorDoctor != null)
                                              if (widget
                                                  .repository
                                                  .grants
                                                  .manage)
                                                ScheduleEditor(
                                                  key: ValueKey(
                                                    '${state.branch}/${state.editorDoctor}',
                                                  ),
                                                  branch: state.branch!,
                                                  doctor: state.editorDoctor!,
                                                  schedule: state.schedule!,
                                                  enabled: !locked,
                                                  submit: cubit.execute,
                                                  onDirtyChanged: (v) {
                                                    if (mounted &&
                                                        _editorDirty != v)
                                                      setState(
                                                        () => _editorDirty = v,
                                                      );
                                                  },
                                                )
                                              else
                                                Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment
                                                          .stretch,
                                                  children: [
                                                    const Text(
                                                      'عرض فقط؛ تعديل الجدول غير ممنوح.',
                                                    ),
                                                    for (final d
                                                        in weekdayLabels
                                                            .entries)
                                                      Wrap(
                                                        spacing: 8,
                                                        children: [
                                                          Text('${d.value}:'),
                                                          Text(
                                                            intervalLabel(
                                                              state
                                                                      .schedule!
                                                                      .weekly[d
                                                                          .key]
                                                                      ?.ranges ??
                                                                  [],
                                                            ),
                                                            textDirection:
                                                                TextDirection
                                                                    .ltr,
                                                          ),
                                                        ],
                                                      ),
                                                    Text(
                                                      'ساعات اليوم المختار: ${intervalLabel(state.schedule!.availability(state.day ?? DateTime.now()))}',
                                                    ),
                                                  ],
                                                ),
                                          ],
                                        ] else
                                          Text(
                                            english
                                                ? 'Select a branch to view its agenda or doctor schedules.'
                                                : 'اختار الفرع صراحة لعرض أجندته أو جدول أطبائه.',
                                          ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (showSidebar)
                            SchedulingNavigation(
                              showSchedules: !widget.dailyTraining,
                              selected: tab,
                              english: english,
                              onSelected: locked ? null : _selectTab,
                              sidebar: true,
                              branchName: state.branches
                                  .where((branch) => branch.id == state.branch)
                                  .firstOrNull
                                  ?.name,
                            ),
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
