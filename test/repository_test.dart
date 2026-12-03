import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:snowy_clinic/data/local_database.dart';
import 'package:snowy_clinic/features/patients/data/sqlite_patient_repository.dart';
import 'package:snowy_clinic/features/patients/domain/entities/patient.dart';
import 'package:snowy_clinic/features/patients/domain/patient_input.dart';

void main() {
  sqfliteFfiInit();
  late Directory directory;
  late LocalDatabase store;
  late SqlitePatientRepository repository;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('snowy_test_');
    store = LocalDatabase(
      path: '${directory.path}/test.sqlite',
      factory: databaseFactoryFfi,
      syntheticTraining: true,
    );
    repository = SqlitePatientRepository(store);
  });
  tearDown(() async {
    await store.close();
    await directory.delete(recursive: true);
  });
  test(
    'fresh non-training database stays empty and ineligible on reopen',
    () async {
      final clean = LocalDatabase(
        path: '${directory.path}/clean.sqlite',
        factory: databaseFactoryFfi,
      );
      addTearDown(clean.close);
      for (var opening = 0; opening < 2; opening++) {
        final db = await clean.database;
        for (final table in [
          'patients',
          'visits',
          'appointments',
          'organizations',
          'branches',
          'synthetic_patients',
          'training_doctors',
          'training_bookings',
          'local_branch_context',
        ]) {
          expect(await db.query(table), isEmpty, reason: table);
        }
        expect(
          (await db.query('training_runtime')).single['synthetic_eligible'],
          0,
        );
        expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
        await clean.close();
      }
    },
  );
  test('create update retrieve and reopen without reseeding', () async {
    expect((await repository.getPatients()).length, 4);
    final patient = await repository.create(
      PatientInput(
        fullName: 'اختبار مريض',
        phone: '+201012345678',
        dateOfBirth: DateTime(2000, 2, 29),
        gender: PatientGender.female,
        address: 'عنوان تجريبي',
      ),
    );
    expect(patient.fileNumber, 'SN-1005');
    await store.close();
    expect(
      (await repository.getPatient(patient.id))!.dateOfBirth,
      DateTime(2000, 2, 29),
    );
    final updated = await repository.update(
      patient.id,
      const PatientInput(fullName: 'اسم معدل', isArchived: true),
    );
    expect(updated.fileNumber, patient.fileNumber);
    expect(updated.createdAt, patient.createdAt);
    expect(updated.phone, isNull);
    expect(updated.isArchived, true);
    await repository.update(
      'seed-patient-1',
      const PatientInput(fullName: 'تعديل بيانات التدريب'),
    );
    await store.close();
    expect((await repository.getPatient(patient.id))!.fullName, 'اسم معدل');
    expect((await repository.getPatient(patient.id))!.dateOfBirth, isNull);
    expect(
      (await repository.getPatient('seed-patient-1'))!.fullName,
      'تعديل بيانات التدريب',
    );
    expect((await repository.getPatients()).length, 5);
    expect((await repository.getAppointments()).length, 3);
    expect(await repository.getVisits(patient.id), isEmpty);
    expect(
      (await repository.getVisits('seed-patient-2')).single.patientId,
      'seed-patient-2',
    );
    expect(
      (await store.database).getVersion(),
      completion(LocalDatabase.version),
    );
  });
  test(
    'unique constraint, atomic allocation, foreign keys, safe lookup',
    () async {
      final db = await store.database;
      final original = (await db.query('patients')).first;
      await expectLater(
        db.insert('patients', {...original, 'id': 'duplicate'}),
        throwsA(isA<DatabaseException>()),
      );
      await expectLater(
        db.insert('visits', {
          'id': 'invalid',
          'patient_id': 'missing',
          'date': '2026-01-01',
          'title': 'test',
          'created_at': 'x',
          'updated_at': 'x',
        }),
        throwsA(isA<DatabaseException>()),
      );
      expect(await repository.getPatient("' OR 1=1 --"), isNull);
      final patients = await Future.wait(
        List.generate(
          8,
          (i) => repository.create(PatientInput(fullName: 'مريض $i')),
        ),
      );
      expect(patients.map((p) => p.fileNumber).toSet().length, 8);
      await db.execute(
        "CREATE TRIGGER fail_write BEFORE INSERT ON patients BEGIN SELECT RAISE(ABORT, 'test failure'); END",
      );
      await expectLater(
        repository.create(const PatientInput(fullName: 'لن يحفظ')),
        throwsA(isA<DatabaseException>()),
      );
      await db.execute('DROP TRIGGER fail_write');
      expect(
        (await repository.create(
          const PatientInput(fullName: 'نجاح لاحق'),
        )).fileNumber,
        'SN-1013',
      );
    },
  );
  test(
    'simulated v1 upgrade preserves patient edits and does not reseed',
    () async {
      final patient = await repository.create(
        const PatientInput(fullName: 'قبل الترقية'),
      );
      await repository.update(
        'seed-patient-1',
        const PatientInput(fullName: 'تعديل محفوظ'),
      );
      final db = await store.database;
      await db.execute('DROP TABLE scheduling_aliases');
      await db.execute('DROP TABLE booking_changes');
      await db.execute('DROP TABLE booking_doctors');
      await db.execute('DROP TABLE scheduling_operations');
      await db.execute('DROP TABLE doctor_exceptions');
      await db.execute('DROP TABLE doctor_weekly');
      await db.execute('DROP TABLE doctor_branches');
      await db.execute('DROP TABLE training_doctors');
      await db.execute('DROP TABLE booking_audit');
      await db.execute('DROP TABLE training_bookings');
      await db.execute('DROP TABLE registration_audit');
      await db.execute('DROP TABLE identity_reviews');
      await db.execute('DROP TABLE registration_operations');
      await db.execute('DROP TABLE synthetic_patients');
      await db.execute('DROP TABLE training_runtime');
      await db.execute('DROP TABLE patient_context');
      await db.execute('DROP TABLE local_branch_context');
      await db.execute('DROP TABLE branches');
      await db.execute('DROP TABLE organizations');
      await db.execute('DROP INDEX patients_name');
      await db.setVersion(1);
      await store.close();
      expect(
        (await repository.getPatient(patient.id))!.fullName,
        'قبل الترقية',
      );
      expect(
        (await repository.getPatient('seed-patient-1'))!.fullName,
        'تعديل محفوظ',
      );
      final reopened = await store.database;
      expect(await reopened.getVersion(), LocalDatabase.version);
      expect(
        await reopened.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'index' AND name = ?",
          ['patients_name'],
        ),
        hasLength(1),
      );
      expect(await repository.getPatients(), hasLength(5));
    },
  );
  test('repository rejects invalid input and missing patient', () async {
    await expectLater(
      repository.create(const PatientInput(fullName: ' ')),
      throwsA(isA<PatientFailure>()),
    );
    await expectLater(
      repository.create(const PatientInput(fullName: 'مريض', phone: 'wrong')),
      throwsA(isA<PatientFailure>()),
    );
    await expectLater(
      repository.update('missing', const PatientInput(fullName: 'مريض')),
      throwsA(isA<PatientFailure>()),
    );
  });
  test('validation of optional fields and dates', () {
    expect(PatientInput.validateName(' س '), isNotNull);
    expect(PatientInput.validatePhone(''), isNull);
    expect(PatientInput.validatePhone('0------'), isNotNull);
    expect(PatientInput.validatePhone('٠١٠١٢٣٤٥٦٧٨'), isNull);
    expect(PatientInput.validateBirthDate('2000-02-29'), isNull);
    expect(PatientInput.validateBirthDate('2001-02-29'), isNotNull);
    expect(PatientInput.validateBirthDate('3000-01-01'), isNotNull);
    expect(PatientInput.validateBirthDate(''), isNull);
  });
}
