import 'dart:convert';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../../data/local_database.dart';
import '../appointments/appointment_repository.dart';
import '../appointments/booking_storage.dart';
import '../registration/domain/registration_repository.dart';
import '../training/data/synthetic_identity.dart';
import '../training/domain/training_session.dart';
import '../training/domain/training_authorization.dart';
import 'scheduling_repository.dart';

class SqliteSchedulingRepository implements DoctorSchedulingRepository {
  SqliteSchedulingRepository(
    this.store,
    this.trainingSession, {
    SchedulingGrants? grants,
    this.isolatedReception = false,
  }) : grants = grants ?? SchedulingGrants();
  final LocalDatabase store;
  final bool isolatedReception;
  @override
  final TrainingSession trainingSession;
  @override
  final SchedulingGrants grants;
  Future<void> _auth(
    DatabaseExecutor db,
    String branch,
    String action,
    int epoch,
  ) async {
    _requireScope(branch, action, epoch);
    if ((await db.query(
          'training_runtime',
          where: 'singleton = 1 AND synthetic_eligible = 1',
        )).isEmpty ||
        (await db.query(
          'branches',
          where: 'id = ? AND organization_id = ?',
          whereArgs: [branch, TrainingSession.trainingOrganization],
        )).isEmpty) {
      throw const BookingFailure('scheduling_denied');
    }
    _requireScope(branch, action, epoch);
  }

  void _requireScope(String branch, String action, int epoch) {
    final denial = TrainingAuthorization.evaluate(
      session: trainingSession,
      operation: isolatedReception && action == 'reschedule'
          ? TrainingOperation.rescheduleBookedTraining
          : TrainingOperation.scheduling(action),
      actorId: grants.actorId,
      organizationId: TrainingSession.trainingOrganization,
      branchId: branch,
      installation: store,
      trainingConfigured: store.syntheticTraining,
      revision: epoch,
      permitted: grants.branches.contains(branch) && grants.allows(action),
    );
    if (denial != null) throw const BookingFailure('scheduling_denied');
  }

  T _current<T>(T value, int epoch, {bool written = false}) {
    if (!trainingSession.valid ||
        !trainingSession.contextValid ||
        trainingSession.revision != epoch) {
      if (written)
        throw StateError('Reconcile scheduling operation after context change');
      throw const BookingFailure('scheduling_denied');
    }
    return value;
  }

  Future<T> _read<T>(
    String branch,
    String action,
    Future<T> Function(DatabaseExecutor) body,
  ) async {
    final epoch = trainingSession.revision;
    _requireScope(branch, action, epoch);
    final db = await store.database;
    final result = await db.transaction((tx) async {
      await _auth(tx, branch, action, epoch);
      final result = await body(tx);
      await _auth(tx, branch, action, epoch);
      return result;
    });
    return _current(result, epoch);
  }

  @override
  Future<List<SchedulingBranch>> branches() async {
    final result = <SchedulingBranch>[];
    for (final branch in grants.branches) {
      final rows = await _read(
        branch,
        grants.agenda || grants.manage
            ? 'schedule'
            : grants.book
            ? 'book'
            : grants.cancel
            ? 'cancel'
            : 'reschedule',
        (db) => db.query(
          'branches',
          columns: ['id', 'display_name'],
          where: 'id = ?',
          whereArgs: [branch],
        ),
      );
      for (final row in rows) {
        result.add(
          SchedulingBranch(row['id'] as String, row['display_name'] as String),
        );
      }
    }
    if (result.isEmpty) throw const BookingFailure('scheduling_denied');
    return List.unmodifiable(result);
  }

  Future<void> _member(
    DatabaseExecutor db,
    String branch,
    String? doctor,
  ) async {
    if (doctor == null ||
        (await db.query(
          'doctor_branches',
          where: 'doctor_id = ? AND branch_id = ?',
          whereArgs: [doctor, branch],
        )).isEmpty)
      throw const BookingFailure('doctor_unavailable');
  }

  @override
  Future<List<TrainingDoctor>> doctors(String branch) => _read(
    branch,
    grants.agenda || grants.manage ? 'schedule' : 'book',
    (db) async => List<TrainingDoctor>.unmodifiable(
      (await db.rawQuery(
        'SELECT d.id,d.name FROM training_doctors d JOIN doctor_branches b ON b.doctor_id=d.id WHERE b.branch_id = ? ORDER BY d.id',
        [branch],
      )).map((r) => TrainingDoctor(r['id'] as String, r['name'] as String)),
    ),
  );
  Future<DoctorSchedule> _schedule(
    DatabaseExecutor db,
    String branch,
    String doctor,
  ) async {
    await _member(db, branch, doctor);
    final weekly = <int, WorkingPattern>{};
    final exceptions = <String, WorkingPattern>{};
    for (final row in await db.query(
      'doctor_weekly',
      where: 'doctor_id = ? AND branch_id = ?',
      whereArgs: [doctor, branch],
    )) {
      weekly[row['weekday'] as int] = WorkingPattern(
        List.unmodifiable(decodeIntervals(row['intervals_json'] as String)),
        row['revision'] as int,
      );
    }
    for (final row in await db.query(
      'doctor_exceptions',
      where: 'doctor_id = ? AND branch_id = ?',
      whereArgs: [doctor, branch],
    )) {
      exceptions[row['date'] as String] = WorkingPattern(
        List.unmodifiable(decodeIntervals(row['intervals_json'] as String)),
        row['revision'] as int,
        kind: row['kind'] as String,
      );
    }
    return DoctorSchedule(
      Map.unmodifiable(weekly),
      Map.unmodifiable(exceptions),
    );
  }

  @override
  Future<DoctorSchedule> schedule(String branch, String doctor) => _read(
    branch,
    grants.agenda || grants.manage ? 'schedule' : 'book',
    (db) => _schedule(db, branch, doctor),
  );
  Future<String> _patient(DatabaseExecutor db, String reference) async {
    try {
      return await resolvedSyntheticReference(db, reference);
    } on RegistrationFailure catch (e) {
      throw BookingFailure(e.code);
    }
  }

  @override
  Future<void> checkPatient(String branch, String reference) =>
      _read(branch, 'book', (db) async {
        await _patient(db, reference);
      });
  Future<List<Map<String, Object?>>> _rows(
    DatabaseExecutor db, {
    String? branch,
    int? begin,
    int? end,
    String? reference,
    String? patientId,
    String? booking,
    String? doctor,
  }) {
    final predicates = <String>[];
    final args = <Object?>[];
    if (branch != null) {
      predicates.add('b.branch_id = ?');
      args.add(branch);
    }
    if (booking != null) {
      predicates.add('b.operation_id = ?');
      args.add(booking);
    }
    if (patientId != null) {
      predicates.add('b.patient_id = ?');
      args.add(patientId);
    }
    if (reference != null) {
      predicates.add('b.patient_reference = ?');
      args.add(reference);
    }
    if (begin != null && end != null) {
      // Both duration columns are constrained to 1..480 minutes. Candidate
      // IDs include moves into the window; the final predicate checks the
      // latest revision so a later move out cannot reintroduce an old slot.
      final scope = branch == null ? 'IN (SELECT id FROM branches)' : '= ?';
      predicates.add(
        '''b.operation_id IN (
        SELECT operation_id FROM training_bookings
        WHERE branch_id $scope AND start_tick > ? AND start_tick < ?
        UNION SELECT booking_id FROM booking_changes
        WHERE start_tick > ? AND start_tick < ?
      ) AND COALESCE(c.start_tick,b.start_tick) < ?
        AND COALESCE(c.start_tick,b.start_tick) + COALESCE(c.duration_minutes,b.duration_minutes) > ?''',
      );
      args.addAll([
        if (branch != null) branch,
        begin - 480,
        end,
        begin - 480,
        end,
        end,
        begin,
      ]);
    }
    if (doctor != null) {
      predicates.add('COALESCE(c.doctor_id,a.doctor_id) = ?');
      args.add(doctor);
    }
    return db.rawQuery(
      """SELECT b.*, COALESCE(c.doctor_id,a.doctor_id) AS effective_doctor,
    COALESCE(c.start_local,b.start_local) AS effective_start,COALESCE(c.start_tick,b.start_tick) AS effective_tick,
    COALESCE(c.duration_minutes,b.duration_minutes) AS effective_minutes,COALESCE(c.status,'booked') AS status,COALESCE(c.revision,0) AS revision,d.name AS doctor_name
    FROM training_bookings b LEFT JOIN booking_doctors a ON a.booking_id=b.operation_id
    LEFT JOIN booking_changes c ON c.booking_id=b.operation_id AND c.revision=(SELECT MAX(revision) FROM booking_changes WHERE booking_id=b.operation_id)
    LEFT JOIN training_doctors d ON d.id=COALESCE(c.doctor_id,a.doctor_id)
    WHERE ${predicates.join(' AND ')} ORDER BY effective_tick,b.operation_id""",
      args,
    );
  }

  AgendaItem _item(Map<String, Object?> r, {bool conflict = false}) =>
      AgendaItem(
        id: r['operation_id'] as String,
        reference: r['patient_reference'] as String,
        branchId: r['branch_id'] as String,
        startLocal: r['effective_start'] as String,
        minutes: r['effective_minutes'] as int,
        status: r['status'] as String,
        revision: r['revision'] as int,
        doctorId: r['effective_doctor'] as String?,
        doctorName: r['doctor_name'] as String?,
        scheduleConflict: conflict,
      );
  Future<bool> _fits(
    DatabaseExecutor db,
    String branch,
    String doctor,
    DateTime start,
    int minutes,
  ) async {
    final ranges = (await _schedule(db, branch, doctor)).availability(start);
    return _within(ranges, start, minutes);
  }

  bool _within(List<WorkInterval> ranges, DateTime start, int minutes) {
    final minute = start.hour * 60 + start.minute;
    return ranges.any((r) => r.start <= minute && r.end >= minute + minutes);
  }

  Future<void> _available(
    DatabaseExecutor db,
    String branch,
    String doctor,
    BookingInput input,
    String patient, {
    String? exclude,
  }) async {
    await _member(db, branch, doctor);
    input.validate();
    if (!await _fits(db, branch, doctor, input.start, input.minutes))
      throw const BookingFailure('outside_schedule');
    final conflict = _conflict(
      await _rows(db, begin: input.tick, end: input.tick + input.minutes),
      branch,
      doctor,
      input.tick,
      input.minutes,
      patient,
      exclude: exclude,
    );
    if (conflict != null) throw BookingFailure(conflict);
  }

  String? _conflict(
    Iterable<Map<String, Object?>> rows,
    String branch,
    String doctor,
    int start,
    int duration,
    String patient, {
    String? exclude,
  }) {
    for (final r in rows) {
      if (r['operation_id'] == exclude || r['status'] == 'cancelled') continue;
      final tick = r['effective_tick'] as int,
          minutes = r['effective_minutes'] as int;
      if (tick < start + duration && tick + minutes > start) {
        if (r['effective_doctor'] == doctor) return 'doctor_conflict';
        if (r['effective_doctor'] == null && r['branch_id'] == branch)
          return 'unassigned_legacy_conflict';
        if (r['patient_id'] == patient) return 'patient_conflict';
      }
    }
    return null;
  }

  @override
  Future<List<int>> availableStarts(BookingInput selection) =>
      _read(selection.branchId, 'book', (db) async {
        selection.validate();
        final branch = selection.branchId;
        final doctor = selection.doctorId;
        if (doctor == null) throw const BookingFailure('doctor_unavailable');
        final patient = await _patient(db, selection.reference);
        final day = DateTime.utc(
          selection.start.year,
          selection.start.month,
          selection.start.day,
        );
        final windows = (await _schedule(db, branch, doctor)).availability(day);
        if (windows.isEmpty) return const <int>[];
        final midnight = day.millisecondsSinceEpoch ~/ 60000;
        final rows = await _rows(db, begin: midnight, end: midnight + 1440);
        return List<int>.unmodifiable([
          for (final window in windows)
            for (
              var minute = window.start;
              minute + selection.minutes <= window.end;
              minute += 15
            )
              if (_conflict(
                    rows,
                    branch,
                    doctor,
                    midnight + minute,
                    selection.minutes,
                    patient,
                  ) ==
                  null)
                minute,
        ]);
      });

  @override
  Future<List<AgendaItem>> agenda(
    String branch,
    DateTime first,
    int days, {
    String? doctor,
  }) => _read(branch, 'agenda', (db) async {
    if (days != 1 && days != 7) throw const BookingFailure('invalid_range');
    if (doctor != null) await _member(db, branch, doctor);
    final begin =
            DateTime.utc(
              first.year,
              first.month,
              first.day,
            ).millisecondsSinceEpoch ~/
            60000,
        end = begin + days * 1440;
    final result = <AgendaItem>[];
    final schedules = <String, DoctorSchedule>{};
    for (final row in await _rows(
      db,
      branch: branch,
      begin: begin,
      end: end,
      doctor: doctor,
    )) {
      final doc = row['effective_doctor'] as String?;
      var conflict = false;
      if (row['status'] != 'cancelled' && doc != null) {
        final schedule = schedules[doc] ??= await _schedule(db, branch, doc);
        final start = DateTime.parse(row['effective_start'] as String);
        conflict = !_within(
          schedule.availability(start),
          start,
          row['effective_minutes'] as int,
        );
      }
      result.add(_item(row, conflict: conflict));
    }
    return List.unmodifiable(result);
  });
  @override
  Future<List<AgendaItem>> patientBookings(String branch, String reference) =>
      _read(branch, 'book', (db) async {
        final patient = await _patient(db, reference);
        return List<AgendaItem>.unmodifiable(
          (await _rows(
            db,
            branch: branch,
            reference: reference,
            patientId: patient,
          )).map(_item),
        );
      });
  Future<Map<String, Object?>> _booking(
    DatabaseExecutor db,
    String branch,
    String id,
  ) async {
    final found = (await _rows(db, branch: branch, booking: id));
    if (found.length != 1)
      throw const BookingFailure('appointment_unavailable');
    return found.single;
  }

  Future<Map<String, Object?>?> _operation(
    DatabaseExecutor db,
    String id,
  ) async {
    final rows = await db.rawQuery(
      'SELECT * FROM scheduling_operations WHERE id = ? OR id = (SELECT canonical_id FROM scheduling_aliases WHERE id = ?)',
      [id, id],
    );
    return rows.singleOrNull;
  }

  SchedulingReceipt _receipt(Map<String, Object?> op) {
    final result =
        jsonDecode(op['result_json'] as String) as Map<String, dynamic>;
    return SchedulingReceipt(
      op['id'] as String,
      bookingId: result['booking_id'] as String?,
    );
  }

  void _payload(Map<String, Object?> op, SchedulingCommand c) {
    if (op['payload'] != c.payload || op['actor_id'] != trainingSession.actorId)
      throw const BookingFailure('operation_payload_mismatch');
  }

  @override
  Future<SchedulingReceipt?> recover(SchedulingCommand c) async {
    if (TrainingOperation.schedulingCommand(c.action) == null) {
      throw const BookingFailure('scheduling_denied');
    }
    return _read(c.branchId, c.action, (db) async {
      final op = await _operation(db, c.id);
      if (op == null) return null;
      _payload(op, c);
      return _receipt(op);
    });
  }

  @override
  Future<SchedulingReceipt> execute(SchedulingCommand c) async {
    if (TrainingOperation.schedulingCommand(c.action) == null) {
      throw const BookingFailure('scheduling_denied');
    }
    final epoch = trainingSession.revision;
    _requireScope(c.branchId, c.action, epoch);
    final db = await store.database;
    final result = await db.transaction((tx) async {
      await _auth(tx, c.branchId, c.action, epoch);
      if (c.id.trim().isEmpty ||
          c.id.length > 128 ||
          c.reason.trim().isEmpty ||
          c.reason.length > 500 ||
          c.expectedRevision < 0)
        throw const BookingFailure('invalid_command');
      final old = await _operation(tx, c.id);
      if (old != null) {
        _payload(old, c);
        return _receipt(old);
      }
      if (c.action != 'book' &&
          (await tx.query(
            'training_bookings',
            columns: ['operation_id'],
            where: 'operation_id = ?',
            whereArgs: [c.id],
          )).isNotEmpty)
        throw const BookingFailure('operation_payload_mismatch');
      if (c.action == 'book') {
        c.bookingInput.validate();
        await _member(tx, c.branchId, c.doctorId);
        final canonical = await tx.query(
          'training_bookings',
          where:
              'branch_id = ? AND patient_reference = ? AND start_tick = ? AND duration_minutes = ?',
          whereArgs: [c.branchId, c.reference, c.bookingInput.tick, c.minutes],
        );
        if (canonical.isNotEmpty) {
          final op = await _operation(
            tx,
            canonical.single['operation_id'] as String,
          );
          if (op == null)
            throw const BookingFailure('legacy_appointment_unassigned');
          _payload(op, c);
          await tx.insert('scheduling_aliases', {
            'id': c.id,
            'canonical_id': op['id'],
          });
          await _auth(tx, c.branchId, c.action, epoch);
          return _receipt(op);
        }
      }
      final before = <String, Object?>{}, after = <String, Object?>{};
      String? bookingId;
      if (c.action == 'book') {
        if ((await tx.query(
          'training_bookings',
          where: 'operation_id = ?',
          whereArgs: [c.id],
        )).isNotEmpty)
          throw const BookingFailure('operation_payload_mismatch');
        final patient = await _patient(tx, c.reference ?? '');
        await _available(tx, c.branchId, c.doctorId!, c.bookingInput, patient);
        await insertTrainingBooking(
          tx,
          c.id,
          c.bookingInput,
          patient,
          trainingSession.actorId,
          'doctor_schedule_training_v1',
        );
        await tx.insert('booking_doctors', {
          'booking_id': c.id,
          'doctor_id': c.doctorId,
          'branch_id': c.branchId,
          'organization_id': 'training-org',
        });
        bookingId = c.id;
        after.addAll(_item(await _booking(tx, c.branchId, c.id)).snapshot());
      } else if (c.action == 'arrive' ||
          c.action == 'cancel' ||
          c.action == 'reschedule') {
        final row = await _booking(tx, c.branchId, c.bookingId ?? '');
        final current = _item(row);
        if (current.revision != c.expectedRevision)
          throw const BookingFailure('revision_conflict');
        if (current.status != 'booked')
          throw const BookingFailure('state_restricted');
        before.addAll(current.snapshot());
        var doctor = current.doctorId,
            start = current.startLocal,
            minutes = current.minutes;
        var tick = row['effective_tick'] as int;
        if (c.action == 'reschedule') {
          final data = BookingInput(
            reference: current.reference,
            branchId: c.branchId,
            start: c.start ?? DateTime(1900),
            minutes: c.minutes ?? 0,
          );
          data.validate();
          await _member(tx, c.branchId, c.doctorId);
          final patient = await _patient(tx, current.reference);
          await _available(
            tx,
            c.branchId,
            c.doctorId!,
            data,
            patient,
            exclude: current.id,
          );
          if (c.doctorId == doctor &&
              data.key == start &&
              data.minutes == minutes)
            throw const BookingFailure('no_change');
          doctor = c.doctorId;
          start = data.key;
          minutes = data.minutes;
          tick = data.tick;
        }
        bookingId = current.id;
        await tx.insert('booking_changes', {
          'operation_id': c.id,
          'booking_id': current.id,
          'revision': current.revision + 1,
          'doctor_id': doctor,
          'start_local': start,
          'start_tick': tick,
          'duration_minutes': minutes,
          'status': switch (c.action) {
            'arrive' => 'arrived',
            'cancel' => 'cancelled',
            _ => 'booked',
          },
        });
        after.addAll(
          _item(await _booking(tx, c.branchId, current.id)).snapshot(),
        );
      } else if (c.action == 'weekly' || c.action == 'exception') {
        await _member(tx, c.branchId, c.doctorId);
        final ranges = normalizeIntervals(c.intervals);
        final table = c.action == 'weekly'
            ? 'doctor_weekly'
            : 'doctor_exceptions';
        final where = c.action == 'weekly'
            ? 'doctor_id = ? AND branch_id = ? AND weekday = ?'
            : 'doctor_id = ? AND branch_id = ? AND date = ?';
        final target = c.action == 'weekly' ? c.weekday : c.date;
        if (c.action == 'weekly' &&
            (c.weekday == null || c.weekday! < 1 || c.weekday! > 7))
          throw const BookingFailure('invalid_command');
        if (c.action == 'exception') {
          final date = DateTime.tryParse(c.date ?? '');
          if (date == null ||
              dayKey(date) != c.date ||
              date.year < 2020 ||
              date.year > 2100 ||
              !const [
                'leave',
                'extra',
                'override',
                'inherit',
              ].contains(c.exceptionKind))
            throw const BookingFailure('invalid_command');
          if (const ['leave', 'inherit'].contains(c.exceptionKind) &&
                  ranges.isNotEmpty ||
              const ['extra', 'override'].contains(c.exceptionKind) &&
                  ranges.isEmpty)
            throw const BookingFailure('invalid_intervals');
          if (c.exceptionKind == 'extra' &&
              (await _schedule(
                    tx,
                    c.branchId,
                    c.doctorId!,
                  )).weekly[date.weekday]?.ranges.isNotEmpty ==
                  true)
            throw const BookingFailure('extra_requires_closed_day');
        }
        final rows = await tx.query(
          table,
          where: where,
          whereArgs: [c.doctorId, c.branchId, target],
        );
        final previous = rows.singleOrNull;
        final revision = previous?['revision'] as int? ?? 0;
        if (revision != c.expectedRevision)
          throw const BookingFailure('revision_conflict');
        final values = <String, Object?>{
          'doctor_id': c.doctorId,
          'branch_id': c.branchId,
          c.action == 'weekly' ? 'weekday' : 'date': target,
          'intervals_json': encodeIntervals(ranges),
          'revision': revision + 1,
          if (c.action == 'exception') 'kind': c.exceptionKind,
        };
        if (previous != null &&
            previous['intervals_json'] == values['intervals_json'] &&
            (c.action == 'weekly' || previous['kind'] == c.exceptionKind))
          throw const BookingFailure('no_change');
        if (previous != null) before.addAll(previous);
        after.addAll(values);
        await tx.insert(
          table,
          values,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      } else {
        throw const BookingFailure('unsupported_action');
      }
      await tx.insert('scheduling_operations', {
        'id': c.id,
        'action': c.action,
        'payload': c.payload,
        'actor_id': trainingSession.actorId,
        'organization_id': 'training-org',
        'branch_id': c.branchId,
        'reason': c.reason.trim(),
        'before_json': jsonEncode(before),
        'after_json': jsonEncode(after),
        'result_json': jsonEncode({'booking_id': bookingId}),
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      await _auth(tx, c.branchId, c.action, epoch);
      return SchedulingReceipt(c.id, bookingId: bookingId);
    });
    return _current(result, epoch, written: true);
  }

  Map<String, Object?> _safe(String raw) {
    const fields = {
      'id',
      'reference',
      'branch',
      'doctor',
      'start',
      'minutes',
      'status',
      'revision',
    };
    final value = jsonDecode(raw) as Map<String, dynamic>;
    return Map.unmodifiable(
      Map<String, Object?>.fromEntries(
        value.entries.where(
          (e) =>
              fields.contains(e.key) &&
              (const {'minutes', 'revision'}.contains(e.key)
                  ? e.value is int
                  : e.value == null || e.value is String),
        ),
      ),
    );
  }

  @override
  Future<List<SchedulingHistory>> history(
    String branch,
    String booking,
  ) => _read(branch, 'history', (db) async {
    await _booking(db, branch, booking);
    final rows = await db.rawQuery(
      'SELECT * FROM scheduling_operations WHERE branch_id = ? AND (id = ? OR id IN (SELECT operation_id FROM booking_changes WHERE booking_id = ?)) ORDER BY created_at,id',
      [branch, booking, booking],
    );
    return List<SchedulingHistory>.unmodifiable(
      rows.map(
        (r) => SchedulingHistory(
          operationId: r['id'] as String,
          action: r['action'] as String,
          actor: r['actor_id'] as String,
          time: r['created_at'] as String,
          reason: r['reason'] as String,
          before: _safe(r['before_json'] as String),
          after: _safe(r['after_json'] as String),
        ),
      ),
    );
  });
}
