import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../../../core/number_normalization.dart';
import '../../../data/local_database.dart';
import '../domain/training_repository.dart';

class SqliteTrainingRepository implements TrainingRepository {
  SqliteTrainingRepository(this.store);
  final LocalDatabase store;

  TrainingBranch _branch(Map<String, Object?> r) => TrainingBranch(
    organizationId: r['organization_id'] as String,
    id: r['id'] as String,
    organizationName: r['organization_name'] as String,
    name: r['display_name'] as String,
  );

  @override
  Future<List<TrainingBranch>> branches() async =>
      (await (await store.database).rawQuery('''
    SELECT b.id, b.organization_id, b.display_name, o.display_name AS organization_name
    FROM branches b JOIN organizations o ON o.id = b.organization_id
    WHERE o.is_training = 1 ORDER BY b.id''')).map(_branch).toList();

  @override
  Future<TrainingBranch?> selectedBranch() async {
    final rows = await (await store.database).rawQuery('''
      SELECT b.id, b.organization_id, b.display_name, o.display_name AS organization_name
      FROM local_branch_context c JOIN branches b ON b.id = c.branch_id AND b.organization_id = c.organization_id
      JOIN organizations o ON o.id = b.organization_id
      WHERE c.singleton = 1 AND c.is_training = 1 AND o.is_training = 1''');
    return rows.isEmpty ? null : _branch(rows.single);
  }

  @override
  Future<void> selectBranch(TrainingBranch branch) async {
    final db = await store.database;
    await db.transaction((txn) async {
      final valid = await txn.rawQuery(
        '''SELECT b.id FROM branches b JOIN organizations o ON o.id = b.organization_id
        WHERE b.id = ? AND b.organization_id = ? AND o.is_training = 1''',
        [branch.id, branch.organizationId],
      );
      if (valid.length != 1) throw StateError('Unknown training branch');
      await txn.delete(
        'local_branch_context',
        where: 'singleton = ?',
        whereArgs: [1],
      );
      await txn.insert('local_branch_context', {
        'singleton': 1,
        'branch_id': branch.id,
        'organization_id': branch.organizationId,
        'is_training': 1,
      });
    });
  }

  String _digits(String sql) {
    for (var i = 0; i < 10; i++) {
      sql =
          "replace(replace($sql, '${String.fromCharCode(0x660 + i)}', '$i'), '${String.fromCharCode(0x6f0 + i)}', '$i')";
    }
    return sql;
  }

  String _phone() {
    var sql = _digits("coalesce(phone, '')");
    for (final char in [
      "' '",
      "'('",
      "')'",
      "'-'",
      'char(9)',
      'char(10)',
      'char(13)',
    ]) {
      sql = "replace($sql, $char, '')";
    }
    return sql;
  }

  @override
  Future<List<IdentityCandidate>> searchLocal(String query) async {
    if (await selectedBranch() == null)
      throw StateError('Select a training branch first');
    return projectLocal(await store.database, query);
  }

  Future<List<IdentityCandidate>> projectLocal(
    DatabaseExecutor db,
    String query, {
    bool syntheticOnly = false,
  }) async {
    final term = normalizeDigits(query.trim()).toLowerCase();
    final phoneTerm = normalizePhone(query.trim());
    final phone = _phone();
    // Only allowlisted columns cross the SQLite/repository boundary. Full phone
    // is used in the WHERE expression, never selected or materialized in Dart.
    final rows = await db.rawQuery(
      '''
      SELECT full_name AS name, file_number AS reference,
        CAST(substr(date_of_birth, 1, 4) AS INTEGER) AS birth_year,
        CASE WHEN length($phone) >= 4 THEN substr($phone, -4) ELSE NULL END AS phone_last_four
      FROM patients WHERE (${syntheticOnly ? 'id IN (SELECT patient_id FROM synthetic_patients)' : '1 = 1'}) AND (instr(lower(${_digits('full_name')}), ?) > 0
        OR instr(lower(${_digits('file_number')}), ?) > 0
        OR (? <> '' AND instr($phone, ?) > 0))
      ORDER BY created_at DESC, file_number DESC''',
      [term, term, phoneTerm, phoneTerm],
    );
    return List.unmodifiable(
      rows.map(
        (r) => IdentityCandidate(
          name: r['name'] as String,
          reference: r['reference'] as String,
          birthYear: r['birth_year'] as int?,
          phoneLastFour: r['phone_last_four'] as String?,
        ),
      ),
    );
  }
}
