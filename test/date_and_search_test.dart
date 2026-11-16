import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snowy_clinic/core/common_widgets.dart';
import 'package:snowy_clinic/core/number_normalization.dart';
import 'package:snowy_clinic/features/patients/cubit/patients_state.dart';
import 'package:snowy_clinic/features/patients/domain/entities/patient.dart';
import 'package:snowy_clinic/features/patients/domain/patient_input.dart';

void main() {
  testWidgets(
    'PatientForm displays, clears and submits a date-only birth date with dirty tracking',
    (tester) async {
      final initial = Patient(
        id: 'a',
        fileNumber: 'SN-1',
        fullName: 'مريض اختبار',
        dateOfBirth: DateTime.utc(2000, 2, 29, 23),
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      PatientInput? submitted;
      bool? dirty;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
            body: SingleChildScrollView(
              child: PatientForm(
                initial: initial,
                saving: false,
                onSubmit: (value) => submitted = value,
                onCancel: () {},
                onDirtyChanged: (value) => dirty = value,
              ),
            ),
          ),
        ),
      );
      final field = tester.widget<SnowyDateField>(find.byType(SnowyDateField));
      expect(field.firstDate, DateTime(1900));
      expect(DateUtils.isSameDay(field.lastDate, DateTime.now()), true);
      await tester.ensureVisible(find.text('حفظ'));
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();
      expect(submitted!.dateOfBirth, DateTime(2000, 2, 29));
      await tester.ensureVisible(find.byTooltip('مسح التاريخ'));
      await tester.tap(find.byTooltip('مسح التاريخ'));
      await tester.pumpAndSettle();
      expect(dirty, true);
      await tester.ensureVisible(find.text('حفظ'));
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();
      expect(submitted!.dateOfBirth, isNull);
    },
  );
  test('normalization and partial phone search preserve stored values', () {
    const phone = '٠١٠ (١٢٣٤)-٥٦٧٨';
    final p = Patient(
      id: 'a',
      fileNumber: 'SN-١٢٣',
      fullName: 'مريم ٢',
      phone: phone,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    for (final query in [
      '0101234',
      '٠١٠١٢٣٤',
      '1234-567',
      '(١٢٣٤) ٥٦٧',
      'مريم',
      'مريم 2',
      'sn-123',
      'SN-١٢٣',
    ]) {
      expect(PatientsState(patients: [p], query: query).results, [
        p,
      ], reason: query);
    }
    expect(PatientsState(patients: [p], query: '---').results, isEmpty);
    expect(normalizeDigits('٠١٢٣٤٥٦٧٨٩ ۰۱۲۳۴۵۶۷۸۹'), '0123456789 0123456789');
    expect(PatientInput.validatePhone(phone), isNull);
    expect(PatientInput.validatePhone('010\t1234 5678'), isNull);
    expect(PatientInput.validatePhone('010abc1234'), isNotNull);
    expect(p.phone, phone);
  });
  testWidgets(
    'date picker cancels, confirms, clears and respects bounds and disabled state',
    (tester) async {
      DateTime? value;
      var enabled = true;
      var changes = 0;
      late StateSetter update;
      final key = GlobalKey<FormState>();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                update = setState;
                return Form(
                  key: key,
                  child: SnowyDateField(
                    label: 'تاريخ',
                    value: value,
                    firstDate: DateTime(1900),
                    lastDate: DateTime(2000, 2, 29),
                    enabled: enabled,
                    onChanged: (date) => setState(() {
                      value = date;
                      changes++;
                    }),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.tap(find.byType(TextFormField));
      await tester.pumpAndSettle();
      final dialog = tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );
      expect(dialog.firstDate, DateTime(1900));
      expect(dialog.lastDate, DateTime(2000, 2, 29));
      expect(dialog.initialDate, DateTime(2000, 2, 29));
      expect(value, isNull);
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();
      expect(changes, 0);
      await tester.tap(find.byType(TextFormField));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تأكيد'));
      await tester.pumpAndSettle();
      expect(value, DateTime(2000, 2, 29));
      await tester.tap(find.byType(TextFormField));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<DatePickerDialog>(find.byType(DatePickerDialog))
            .initialDate,
        value,
      );
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();
      expect(value, DateTime(2000, 2, 29));
      await tester.tap(find.byTooltip('مسح التاريخ'));
      await tester.pumpAndSettle();
      expect(value, isNull);
      update(() {
        value = DateTime(1899, 12, 31);
      });
      await tester.pump();
      expect(key.currentState!.validate(), false);
      await tester.pump();
      expect(find.text('التاريخ خارج النطاق المسموح'), findsOneWidget);
      update(() {
        value = DateTime(2000, 3);
      });
      await tester.pump();
      expect(key.currentState!.validate(), false);
      update(() {
        enabled = false;
        value = null;
      });
      await tester.pump();
      await tester.tap(find.byType(TextFormField));
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
