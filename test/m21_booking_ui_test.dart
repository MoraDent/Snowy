import 'package:flutter_bloc/flutter_bloc.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snowy_clinic/core/theme.dart';
import 'package:snowy_clinic/features/appointments/appointment_repository.dart';
import 'package:snowy_clinic/features/appointments/appointment_cubit.dart';
import 'package:snowy_clinic/features/appointments/appointment_screen.dart';
import 'package:snowy_clinic/features/training/domain/training_session.dart';

class BookingFake implements AppointmentRepository {
  BookingFake({this.allowed = true});
  final bool allowed;
  @override
  final trainingSession = TrainingSession('reception');
  @override
  bool get canBook =>
      allowed && trainingSession.valid && trainingSession.contextValid;
  int writes = 0;
  BookingInput? input;
  Completer<void>? pending;
  bool lost = false;
  final rows = <TrainingBooking>[];
  @override
  Future<void> checkPatient(String ref) async {
    if (!canBook) throw const BookingFailure('training_access_denied');
    if (pending != null) await pending!.future;
  }

  @override
  Future<List<TrainingBooking>> bookings(String ref) async {
    if (!canBook) throw const BookingFailure('training_access_denied');
    return List.unmodifiable(rows);
  }

  @override
  Future<TrainingBooking> book(String id, BookingInput data) async {
    writes++;
    input = data;
    final row = TrainingBooking(
      operationId: id,
      reference: data.reference,
      branchId: data.branchId,
      startLocal: data.key,
      minutes: data.minutes,
    );
    rows.add(row);
    if (lost) throw StateError('unknown');
    return row;
  }

  @override
  Future<TrainingBooking?> reconcile(String id, BookingInput data) async =>
      rows.firstOrNull;
}

class DoctorBookingFake extends BookingFake implements DoctorSelectionSource {
  @override
  Future<List<BookingDoctor>> doctorsForBooking() async => [
    const BookingDoctor('doctor-a', 'طبيب التدريب'),
  ];
}

Widget bookingHost(BookingFake repo, {double scale = 1}) => MaterialApp(
  theme: buildSnowyTheme(),
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: Directionality(textDirection: TextDirection.rtl, child: child!),
  ),
  home: AppointmentScreen(repository: repo, reference: 'SN-1005'),
);
void main() {
  testWidgets('booking validation names the unselected doctor', (tester) async {
    final repo = DoctorBookingFake();
    await tester.pumpWidget(bookingHost(repo));
    await tester.pumpAndSettle();
    final save = find.byKey(const Key('booking-save'));
    await tester.scrollUntilVisible(
      save,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.textContaining('اختار طبيب الموعد'), findsOneWidget);
    expect(repo.writes, 0);
  });
  for (final width in [390.0, 699.0, 700.0, 849.0, 850.0, 1100.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('training booking layout $width scale $scale', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 1000);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(bookingHost(BookingFake(), scale: scale));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('booking-save')),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('booking-save')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
  testWidgets('direct denied route has no patient reference/form/details', (
    tester,
  ) async {
    await tester.pumpWidget(bookingHost(BookingFake(allowed: false)));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('booking-save')), findsNothing);
    expect(find.textContaining('SN-1005'), findsNothing);
    expect(find.textContaining('الصلاحية أو الفرع'), findsOneWidget);
  });
  testWidgets(
    'complete booking form validates selection and saves normalized Arabic duration',
    (tester) async {
      final repo = BookingFake();
      await tester.pumpWidget(bookingHost(repo));
      await tester.pumpAndSettle();
      Future<void> tapKey(String key) async {
        final f = find.byKey(Key(key));
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .jumpTo(0);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          f,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tapKey('booking-save');
      expect(repo.writes, 0);
      expect(find.text('اختار الفرع والتاريخ ووقت البداية'), findsOneWidget);
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byType(CheckboxListTile),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tapKey('booking-date');
      await tester.tap(find.text('حسنًا'));
      await tester.pumpAndSettle();
      await tapKey('booking-time');
      await tester.tap(find.text('حسنًا'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('booking-duration')), '٤٥');
      await tapKey('booking-save');
      expect(repo.writes, 1);
      expect(repo.input!.minutes, 45);
      expect(find.byKey(const Key('booking-confirmed')), findsOneWidget);
      expect(find.byKey(const Key('booking-save')), findsNothing);
      repo.trainingSession.invalidateAuthorization();
      await tester.pumpAndSettle();
      expect(find.textContaining('SN-1005'), findsNothing);
      expect(find.byKey(const Key('booking-confirmed')), findsNothing);
    },
  );
  test(
    'late eligibility reply cannot restore data after context loss',
    () async {
      final repo = BookingFake()..pending = Completer<void>();
      final cubit = AppointmentCubit(repo, 'SN-1005');
      final future = cubit.load();
      repo.trainingSession.loseContext();
      repo.pending!.complete();
      await future;
      expect(cubit.state.phase, BookingPhase.denied);
      expect(cubit.state.items, isEmpty);
      await cubit.close();
    },
  );
  testWidgets(
    'unknown outcome blocks navigation and repeat submission until reconciliation',
    (tester) async {
      final repo = BookingFake()..lost = true;
      await tester.pumpWidget(bookingHost(repo));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('booking-save')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      final cubit = tester
          .element(find.byKey(const Key('booking-save')))
          .read<AppointmentCubit>();
      final input = BookingInput(
        reference: 'SN-1005',
        branchId: 'training-branch',
        start: DateTime(2040),
        minutes: 30,
      );
      await cubit.submit(input);
      await tester.pumpAndSettle();
      await cubit.submit(input);
      expect(repo.writes, 1);
      expect(cubit.state.phase, BookingPhase.unknown);
      expect(
        tester
            .widget<PopScope<Object?>>(
              find.byWidgetPredicate((widget) => widget is PopScope),
            )
            .canPop,
        isFalse,
      );
      expect(find.byKey(const Key('booking-save')), findsNothing);
      await tester.scrollUntilVisible(
        find.text('استعلام آمن عن النتيجة والسياق'),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('استعلام آمن عن النتيجة والسياق'));
      await tester.pumpAndSettle();
      expect(cubit.state.phase, BookingPhase.saved);
      expect(repo.writes, 1);
    },
  );
}
