import 'package:snowy_clinic/features/appointments/appointment_repository.dart'
    show BookingInput;
import 'package:snowy_clinic/features/appointments/appointment_screen.dart';
import 'package:snowy_clinic/features/scheduling/doctor_appointment_adapter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:snowy_clinic/core/theme.dart';
import 'package:snowy_clinic/features/training/domain/training_session.dart';
import 'package:snowy_clinic/features/scheduling/scheduling_repository.dart';
import 'package:snowy_clinic/features/scheduling/scheduling_screen.dart';
import 'package:snowy_clinic/features/scheduling/scheduling_cubit.dart';

class ScheduleUiFake implements DoctorSchedulingRepository {
  ScheduleUiFake({bool allowed = true, this.lost = false})
    : grants = allowed
          ? SchedulingGrants(
              actorId: 'training-manager',
              branches: {'training-branch', 'training-branch-b'},
              agenda: true,
              manage: true,
              cancel: true,
              reschedule: true,
            )
          : SchedulingGrants();
  @override
  final trainingSession = TrainingSession('training-manager');
  @override
  final SchedulingGrants grants;
  bool lost;
  bool doctorConflict = false;
  bool conflictWhileRefreshing = false;
  final attempts = <SchedulingCommand>[];
  int writes = 0;
  String state = 'booked';
  int revision = 0;
  String doctor = 'doctor-a';
  SchedulingCommand? last;
  final commands = <String, SchedulingCommand>{};
  DoctorSchedule profile = DoctorSchedule({
    for (var d = 1; d <= 7; d++)
      d: const WorkingPattern([
        WorkInterval(540, 720),
        WorkInterval(780, 1020),
      ], 1),
  }, {});
  void auth() {
    if (!trainingSession.valid ||
        !trainingSession.contextValid ||
        !grants.agenda)
      throw const BookingFailure('scheduling_denied');
  }

  @override
  Future<List<int>> availableStarts(BookingInput selection) async => [540, 555];

  @override
  Future<List<SchedulingBranch>> branches() async {
    auth();
    return const [
      SchedulingBranch('training-branch', 'فرع أ'),
      SchedulingBranch('training-branch-b', 'فرع ب'),
    ];
  }

  @override
  Future<List<TrainingDoctor>> doctors(String branch) async {
    auth();
    return [
      const TrainingDoctor('doctor-a', 'طبيب أ — تدريب'),
      if (branch == 'training-branch')
        const TrainingDoctor('doctor-b', 'طبيب ب — تدريب'),
    ];
  }

  @override
  Future<DoctorSchedule> schedule(String branch, String doc) async {
    auth();
    return profile;
  }

  @override
  Future<void> checkPatient(String branch, String ref) async => auth();
  @override
  Future<List<AgendaItem>> agenda(
    String branch,
    DateTime first,
    int days, {
    String? doctor,
  }) async {
    auth();
    if (conflictWhileRefreshing && writes > 0) {
      throw const BookingFailure('doctor_conflict');
    }
    if (branch == 'training-branch-b') return const [];
    final rows = [
      AgendaItem(
        id: 'booking-a',
        reference: 'SN-1005',
        branchId: branch,
        doctorId: this.doctor,
        doctorName: this.doctor == 'doctor-a'
            ? 'طبيب أ — تدريب'
            : 'طبيب ب — تدريب',
        startLocal: '${dayKey(first)}T09:00',
        minutes: 30,
        status: state,
        revision: revision,
        scheduleConflict: profile.exceptions.values.any(
          (e) => e.kind == 'leave',
        ),
      ),
      if (days == 7)
        AgendaItem(
          id: 'booking-b',
          reference: 'SN-1006',
          branchId: branch,
          doctorId: 'doctor-b',
          doctorName: 'طبيب ب — تدريب',
          startLocal: '${dayKey(first.add(const Duration(days: 2)))}T11:00',
          minutes: 30,
          status: 'booked',
          revision: 0,
        ),
    ];
    return rows.where((e) => doctor == null || e.doctorId == doctor).toList();
  }

  @override
  Future<List<AgendaItem>> patientBookings(String b, String r) async => [];
  @override
  Future<List<SchedulingHistory>> history(String b, String id) async => [
    const SchedulingHistory(
      operationId: 'history-command',
      action: 'reschedule',
      actor: 'training-manager',
      time: '2040-01-02T08:00:00Z',
      reason: 'سبب صناعي',
      before: {
        'start': '2040-01-02T09:00',
        'minutes': 30,
        'status': 'booked',
        'doctor': 'doctor-a',
      },
      after: {
        'start': '2040-01-02T10:00',
        'minutes': 30,
        'status': 'booked',
        'doctor': 'doctor-b',
      },
    ),
  ];
  @override
  Future<SchedulingReceipt> execute(SchedulingCommand c) async {
    auth();
    if (c.action == 'cancel' && !grants.cancel ||
        c.action == 'reschedule' && !grants.reschedule)
      throw const BookingFailure('scheduling_denied');
    if (c.reason.trim().isEmpty) throw const BookingFailure('invalid_command');
    attempts.add(c);
    if (c.action == 'reschedule' && doctorConflict) {
      throw const BookingFailure('doctor_conflict');
    }
    writes++;
    last = c;
    commands[c.id] = c;
    if (c.action == 'cancel') {
      state = 'cancelled';
      revision++;
    }
    if (c.action == 'reschedule') {
      doctor = c.doctorId!;
      revision++;
    }
    if (c.action == 'weekly') {
      profile = DoctorSchedule({
        ...profile.weekly,
        c.weekday!: WorkingPattern(c.intervals, c.expectedRevision + 1),
      }, profile.exceptions);
    }
    if (c.action == 'exception') {
      profile = DoctorSchedule(profile.weekly, {
        ...profile.exceptions,
        c.date!: WorkingPattern(
          c.intervals,
          c.expectedRevision + 1,
          kind: c.exceptionKind!,
        ),
      });
    }
    if (lost) throw StateError('synthetic unknown');
    return SchedulingReceipt(c.id, bookingId: c.bookingId);
  }

  @override
  Future<SchedulingReceipt?> recover(SchedulingCommand c) async {
    auth();
    return commands.containsKey(c.id)
        ? SchedulingReceipt(c.id, bookingId: c.bookingId)
        : null;
  }
}

Widget schedulingTestHost(
  ScheduleUiFake repo, {
  double scale = 1,
  Widget? home,
}) => MaterialApp(
  theme: buildSnowyTheme(),
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: Directionality(textDirection: TextDirection.rtl, child: child!),
  ),
  home: home ?? SchedulingScreen(repository: repo),
);
Future<void> visible(WidgetTester tester, Finder finder) async {
  tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .jumpTo(0);
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

Future<void> showAgendaFilters(WidgetTester tester, String field) async {
  final toggle = find.byKey(const Key('agenda-filter-toggle'));
  if (find.byKey(Key(field)).evaluate().isEmpty &&
      toggle.evaluate().isNotEmpty) {
    await visible(tester, toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
  }
}

Future<void> choose(WidgetTester tester, String key, String label) async {
  if (key == 'agenda-branch' || key == 'agenda-doctor') {
    await showAgendaFilters(tester, key);
  }
  await visible(tester, find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

Future<void> openBranch(WidgetTester tester) async =>
    choose(tester, 'agenda-branch', 'فرع أ');
Future<void> openDailyDetails(WidgetTester tester) async {
  final entry = find.byKey(const Key('agenda-open-booking-a'));
  await visible(tester, entry);
  await tester.tap(entry);
  await tester.pumpAndSettle();
}

void main() {
  for (final width in [390.0, 699.0, 700.0, 849.0, 850.0, 1100.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('daily/weekly and schedule layouts RTL $width x $scale', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 1100);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          schedulingTestHost(ScheduleUiFake(), scale: scale),
        );
        await tester.pumpAndSettle();
        await openBranch(tester);
        await choose(tester, 'agenda-days', 'أسبوع تدريبي — الاثنين إلى الأحد');
        final wednesday = find.byKey(const Key('agenda-week-day-2'));
        if (wednesday.evaluate().isNotEmpty) {
          await visible(tester, wednesday);
          await tester.tap(wednesday);
          await tester.pumpAndSettle();
        }
        await visible(tester, find.byKey(const Key('agenda-open-booking-b')));
        expect(find.byKey(const Key('agenda-open-booking-b')), findsOneWidget);
        await visible(tester, find.text('جدول الطبيب'));
        await tester.tap(find.text('جدول الطبيب'));
        await tester.pumpAndSettle();
        await choose(tester, 'schedule-doctor', 'طبيب أ — تدريب');
        await visible(tester, find.byKey(const Key('schedule-save-exception')));
        expect(tester.takeException(), isNull);
      });
    }
  }
  testWidgets('default deny route exposes no agenda/patient/doctor data', (
    tester,
  ) async {
    await tester.pumpWidget(schedulingTestHost(ScheduleUiFake(allowed: false)));
    await tester.pumpAndSettle();
    expect(find.textContaining('SN-1005'), findsNothing);
    expect(find.byKey(const Key('agenda-branch')), findsNothing);
    expect(find.textContaining('نطاق الفرع'), findsOneWidget);
  });
  testWidgets('branch and doctor filters clear previous results', (
    tester,
  ) async {
    await tester.pumpWidget(schedulingTestHost(ScheduleUiFake()));
    await tester.pumpAndSettle();
    await openBranch(tester);
    await choose(tester, 'agenda-days', 'أسبوع تدريبي — الاثنين إلى الأحد');
    await choose(tester, 'agenda-doctor', 'طبيب ب — تدريب');
    final wednesday = find.byKey(const Key('agenda-week-day-2'));
    if (wednesday.evaluate().isNotEmpty) {
      await visible(tester, wednesday);
      await tester.tap(wednesday);
      await tester.pumpAndSettle();
    }
    await visible(tester, find.byKey(const Key('agenda-open-booking-b')));
    expect(find.byKey(const Key('agenda-open-booking-a')), findsNothing);
    await choose(tester, 'agenda-branch', 'فرع ب');
    expect(find.textContaining('SN-100'), findsNothing);
    await visible(tester, find.text('لا مواعيد في الأسبوع المحمّل.'));
    expect(find.text('لا مواعيد في الأسبوع المحمّل.'), findsOneWidget);
  });
  testWidgets(
    'cancellation requires reason and preserves a cancelled visible status',
    (tester) async {
      final repo = ScheduleUiFake();
      await tester.pumpWidget(schedulingTestHost(repo));
      await tester.pumpAndSettle();
      await openBranch(tester);
      await openDailyDetails(tester);
      await visible(tester, find.byKey(const Key('cancel-booking-a')));
      await tester.tap(find.byKey(const Key('cancel-booking-a')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('change-confirm')));
      await tester.pumpAndSettle();
      expect(repo.writes, 0);
      await tester.enterText(
        find.byKey(const Key('change-reason')),
        'إلغاء صناعي',
      );
      await tester.tap(find.byKey(const Key('change-confirm')));
      await tester.pumpAndSettle();
      expect(repo.last!.action, 'cancel');
      expect(repo.last!.reason, 'إلغاء صناعي');
      await visible(tester, find.textContaining('ملغى').last);
      expect(repo.state, 'cancelled');
      await visible(tester, find.byKey(const Key('scheduling-receipt')));
      expect(
        tester
            .widget<SelectableText>(find.byKey(const Key('scheduling-receipt')))
            .textDirection,
        TextDirection.ltr,
      );
    },
  );
  testWidgets(
    'reschedule explicit doctor and Arabic duration then audit view',
    (tester) async {
      final repo = ScheduleUiFake();
      await tester.pumpWidget(schedulingTestHost(repo));
      await tester.pumpAndSettle();
      await openBranch(tester);
      await openDailyDetails(tester);
      await visible(tester, find.byKey(const Key('reschedule-booking-a')));
      await tester.tap(find.byKey(const Key('reschedule-booking-a')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('change-doctor')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('طبيب ب — تدريب').last);
      await tester.pumpAndSettle();
      final duration = find.byKey(const Key('change-duration'));
      final reason = find.byKey(const Key('change-reason'));
      final confirm = find.byKey(const Key('change-confirm'));
      await tester.enterText(reason, 'نقل صناعي');
      for (final invalid in ['', 'abc', '٠', '٤٨١']) {
        await tester.enterText(duration, invalid);
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(repo.writes, 0, reason: 'Invalid duration: $invalid');
        expect(duration, findsOneWidget);
        expect(find.text('أدخل مدة من 1 إلى 480 دقيقة.'), findsOneWidget);
        expect(tester.widget<TextField>(reason).controller!.text, 'نقل صناعي');
      }
      await tester.enterText(duration, '٤٥');
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(repo.writes, 1);
      expect(repo.last!.reason, 'نقل صناعي');
      expect(repo.last!.doctorId, 'doctor-b');
      expect(repo.last!.minutes, 45);
      await visible(tester, find.byKey(const Key('history-booking-a')));
      await tester.tap(find.byKey(const Key('history-booking-a')));
      await tester.pumpAndSettle();
      await visible(tester, find.text('السبب: سبب صناعي'));
      expect(find.text('السبب: سبب صناعي'), findsOneWidget);
    },
  );
  testWidgets(
    'confirmed doctor conflict keeps the draft until explicit resubmission',
    (tester) async {
      final repo = ScheduleUiFake()..doctorConflict = true;
      await tester.pumpWidget(schedulingTestHost(repo));
      await tester.pumpAndSettle();
      await openBranch(tester);
      await openDailyDetails(tester);
      final reschedule = find.byKey(const Key('reschedule-booking-a'));
      await visible(tester, reschedule);
      await tester.tap(reschedule);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('change-doctor')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('طبيب ب — تدريب').last);
      await tester.pumpAndSettle();

      final reason = find.byKey(const Key('change-reason'));
      final duration = find.byKey(const Key('change-duration'));
      final confirm = find.byKey(const Key('change-confirm'));
      await tester.enterText(reason, 'سبب إعادة الجدولة');
      await tester.enterText(duration, '٤٥');
      await tester.tap(confirm);
      await tester.pumpAndSettle();

      final first = repo.attempts.single;
      expect(first.doctorId, 'doctor-b');
      expect(repo.writes, 0);
      expect(find.textContaining('تعارض مع موعد آخر للطبيب'), findsOneWidget);
      expect(tester.widget<TextField>(reason).controller!.text, first.reason);
      expect(tester.widget<TextField>(duration).controller!.text, '٤٥');
      expect(find.text('طبيب ب — تدريب').hitTestable(), findsOneWidget);

      repo.doctorConflict = false;
      await tester.pumpAndSettle();
      expect(repo.attempts, hasLength(1));

      await tester.enterText(duration, '');
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(repo.attempts, hasLength(1));

      await tester.enterText(duration, '٦٠');
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(repo.attempts, hasLength(2));
      final retry = repo.attempts.last;
      expect(retry.id, isNot(first.id));
      expect(retry.bookingId, first.bookingId);
      expect(retry.branchId, first.branchId);
      expect(retry.expectedRevision, first.expectedRevision);
      expect(retry.doctorId, first.doctorId);
      expect(retry.start, first.start);
      expect(retry.reason, first.reason);
      expect(retry.minutes, 60);
      expect(repo.commands.keys, [retry.id]);
      expect(find.byKey(const Key('change-reason')), findsNothing);
    },
  );

  testWidgets(
    'Arrived actions disabled and session invalidation clears nested dialogs',
    (tester) async {
      final repo = ScheduleUiFake()..state = 'arrived';
      await tester.pumpWidget(schedulingTestHost(repo));
      await tester.pumpAndSettle();
      await openBranch(tester);
      await openDailyDetails(tester);
      await visible(tester, find.byKey(const Key('cancel-booking-a')));
      expect(
        tester
            .widget<OutlinedButton>(find.byKey(const Key('cancel-booking-a')))
            .onPressed,
        isNull,
      );
      repo.state = 'booked';
      final cubit = tester
          .element(find.byKey(const Key('agenda-main')))
          .read<SchedulingCubit>();
      await cubit.load();
      await tester.pumpAndSettle();
      await visible(tester, find.byKey(const Key('reschedule-booking-a')));
      await tester.tap(find.byKey(const Key('reschedule-booking-a')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('change-date')));
      await tester.pumpAndSettle();
      repo.trainingSession.invalidateAuthorization();
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsNothing);
      expect(find.byKey(const Key('change-reason')), findsNothing);
      expect(find.textContaining('SN-1005'), findsNothing);
      expect(find.byType(SchedulingScreen), findsOneWidget);
    },
  );
  testWidgets('weekly interval editor and leave save with operation identity', (
    tester,
  ) async {
    final repo = ScheduleUiFake();
    await tester.pumpWidget(schedulingTestHost(repo));
    await tester.pumpAndSettle();
    await openBranch(tester);
    await visible(tester, find.text('جدول الطبيب'));
    await tester.tap(find.text('جدول الطبيب'));
    await tester.pumpAndSettle();
    await choose(tester, 'schedule-doctor', 'طبيب أ — تدريب');
    await visible(tester, find.byKey(const Key('schedule-weekly-ranges')));
    await tester.enterText(
      find.byKey(const Key('schedule-weekly-ranges')),
      '٠٩:٠٠-١١:٠٠،١٣:٠٠-١٦:٠٠',
    );
    await visible(tester, find.byKey(const Key('schedule-weekly-reason')));
    await tester.enterText(
      find.byKey(const Key('schedule-weekly-reason')),
      'جدول صناعي',
    );
    await visible(tester, find.byKey(const Key('schedule-save-weekly')));
    await tester.tap(find.byKey(const Key('schedule-save-weekly')));
    await tester.pumpAndSettle();
    expect(repo.last!.action, 'weekly');
    expect(repo.last!.intervals.map((e) => e.toList()), [
      [540, 660],
      [780, 960],
    ]);
    await visible(tester, find.byKey(const Key('schedule-exception-reason')));
    await tester.enterText(
      find.byKey(const Key('schedule-exception-reason')),
      'إجازة صناعية',
    );
    await visible(tester, find.byKey(const Key('schedule-save-exception')));
    await tester.tap(find.byKey(const Key('schedule-save-exception')));
    await tester.pumpAndSettle();
    expect(repo.last!.exceptionKind, 'leave');
    expect(repo.last!.id, isNotEmpty);
  });
  for (final loseAcknowledgement in [true, false]) {
    testWidgets(
      'unknown reschedule locks until reconciliation (lost ack: $loseAcknowledgement)',
      (tester) async {
        final repo = ScheduleUiFake(lost: loseAcknowledgement)
          ..conflictWhileRefreshing = !loseAcknowledgement;
        await tester.pumpWidget(schedulingTestHost(repo));
        await tester.pumpAndSettle();
        await openBranch(tester);
        final cubit = tester
            .element(find.byKey(const Key('agenda-main')))
            .read<SchedulingCubit>();
        await openDailyDetails(tester);
        final reschedule = find.byKey(const Key('reschedule-booking-a'));
        await visible(tester, reschedule);
        await tester.tap(reschedule);
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const Key('change-reason')), 'صناعي');
        await tester.tap(find.byKey(const Key('change-confirm')));
        await tester.pumpAndSettle();
        expect(cubit.state.phase, SchedulingPhase.unknown);
        expect(find.byKey(const Key('change-confirm')), findsNothing);
        final c = repo.attempts.single;
        expect(
          tester
              .widget<PopScope<Object?>>(
                find.byWidgetPredicate((w) => w is PopScope),
              )
              .canPop,
          isFalse,
        );
        await cubit.execute(c);
        expect(repo.attempts, hasLength(1));
        expect(repo.writes, 1);
        expect(cubit.state.message, contains('نتيجة العملية غير مؤكدة'));
        repo.conflictWhileRefreshing = false;
        await visible(
          tester,
          find.text('تحميل / استعلام آمن بدون إعادة إرسال'),
        );
        await tester.tap(find.text('تحميل / استعلام آمن بدون إعادة إرسال'));
        await tester.pumpAndSettle();
        expect(cubit.state.phase, SchedulingPhase.ready);
        expect(repo.attempts, hasLength(1));
        expect(repo.writes, 1);
      },
    );
  }
  testWidgets(
    'dirty schedule fields require explicit discard before branch changes',
    (tester) async {
      final repo = ScheduleUiFake();
      await tester.pumpWidget(schedulingTestHost(repo));
      await tester.pumpAndSettle();
      await openBranch(tester);
      await visible(tester, find.text('جدول الطبيب'));
      await tester.tap(find.text('جدول الطبيب'));
      await tester.pumpAndSettle();
      await choose(tester, 'schedule-doctor', 'طبيب أ — تدريب');
      await visible(tester, find.byKey(const Key('schedule-weekly-reason')));
      await tester.enterText(
        find.byKey(const Key('schedule-weekly-reason')),
        'مسودة صناعية',
      );
      await tester.pumpAndSettle();
      await choose(tester, 'agenda-branch', 'فرع ب');
      expect(find.text('تعديلات جدول غير محفوظة'), findsOneWidget);
      await tester.tap(find.text('كمّل التعديل'));
      await tester.pumpAndSettle();
      final cubit = tester
          .element(find.byKey(const Key('agenda-main')))
          .read<SchedulingCubit>();
      expect(cubit.state.branch, 'training-branch');
      await visible(tester, find.byKey(const Key('schedule-weekly-reason')));
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('schedule-weekly-reason')))
            .controller!
            .text,
        'مسودة صناعية',
      );
      await choose(tester, 'agenda-branch', 'فرع ب');
      await tester.tap(find.text('تجاهل المدخلات'));
      await tester.pumpAndSettle();
      expect(cubit.state.branch, 'training-branch-b');
      expect(repo.writes, 0);
    },
  );
  testWidgets('booking offers valid start choices after the date and doctor', (
    tester,
  ) async {
    final repo = ScheduleUiFake();
    await tester.pumpWidget(
      schedulingTestHost(
        repo,
        home: AppointmentScreen(
          repository: DoctorAppointmentAdapter(repo, 'training-branch'),
          reference: 'SN-1005',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await choose(tester, 'booking-doctor', 'طبيب ب — تدريب');
    final date = find.byKey(const Key('booking-date'));
    await visible(tester, date);
    await tester.tap(date);
    await tester.pumpAndSettle();
    final picker = tester.widget<DatePickerDialog>(
      find.byType(DatePickerDialog),
    );
    final ok = MaterialLocalizations.of(
      tester.element(find.byType(DatePickerDialog)),
    ).okButtonLabel;
    expect(picker.initialDate, isNotNull);
    await tester.tap(find.text(ok));
    await tester.pumpAndSettle();
    final action = find.byKey(const Key('booking-availability'));
    await visible(tester, action);
    await tester.tap(action);
    await tester.pumpAndSettle();
    final context = tester.element(action);
    final label = const TimeOfDay(hour: 9, minute: 15).format(context);
    await choose(tester, 'booking-available-start', label);
    expect(
      find.descendant(
        of: find.byKey(const Key('booking-time')),
        matching: find.text(label),
      ),
      findsOneWidget,
    );
    expect(repo.writes, 0);
  });

  testWidgets(
    'denied direct doctor-booking route never displays selected patient reference',
    (tester) async {
      final repo = ScheduleUiFake(allowed: false);
      await tester.pumpWidget(
        schedulingTestHost(
          repo,
          home: AppointmentScreen(
            repository: DoctorAppointmentAdapter(repo, 'training-branch'),
            reference: 'SN-1005',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('booking-save')), findsNothing);
      expect(find.textContaining('SN-1005'), findsNothing);
    },
  );
}
