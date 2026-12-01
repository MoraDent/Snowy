part of 'clinical_store.dart';

Future<void> _createPlanTables(Database db) async {
  await db.execute(
    'CREATE TABLE plans(id TEXT PRIMARY KEY,title TEXT NOT NULL,origin TEXT NOT NULL REFERENCES encounters(booking))',
  );
  await db.execute(
    """CREATE TABLE plan_items(id TEXT PRIMARY KEY,plan_id TEXT NOT NULL REFERENCES plans(id),
    origin TEXT NOT NULL REFERENCES encounters(booking),done_at_visit TEXT REFERENCES encounters(booking),
    description TEXT NOT NULL,tooth INTEGER,surface TEXT,estimate INTEGER NOT NULL CHECK(estimate>=0),currency TEXT NOT NULL,
    status TEXT NOT NULL CHECK(status IN ('planned','ongoing','completed','cancelled')))""",
  );
  await db.execute('CREATE INDEX items_by_plan ON plan_items(plan_id)');
  await db.execute(
    '''CREATE TABLE treatment_events(id TEXT PRIMARY KEY,booking TEXT NOT NULL REFERENCES encounters(booking),
    plan_id TEXT NOT NULL REFERENCES plans(id),item_id TEXT REFERENCES plan_items(id),payload TEXT NOT NULL,
    employee TEXT NOT NULL,at TEXT NOT NULL)''',
  );
}

class TreatmentCommand {
  const TreatmentCommand(
    this.id,
    this.action,
    this.plan, {
    this.item,
    this.label = '',
    this.tooth,
    this.surface,
    this.estimate = 0,
    this.status = 'planned',
    this.currency = 'EGP',
  });
  final VisitAction action;
  final String id, plan, label, status, currency;
  final String? item, surface;
  final int? tooth;
  final int estimate;
  String get payload => jsonEncode([
    action.name,
    plan,
    item,
    label,
    tooth,
    surface,
    estimate,
    status,
    currency,
  ]);
}

extension TrainingPlans on ClinicalTrainingStore {
  Future<VisitRow> applyTreatment(TrainingVisitGrant g, TreatmentCommand c) {
    if (!const {
      VisitAction.createPlan,
      VisitAction.addItem,
      VisitAction.progressItem,
    }.contains(c.action))
      throw ArgumentError('Unknown treatment operation');
    return _run(g, c.action, (tx, patient, at) async {
      final row = await _read(tx, g, patient);
      final prior = await tx.query(
        'treatment_events',
        where: 'id=?',
        whereArgs: [c.id],
      );
      if (prior.isNotEmpty) {
        if (prior.single['booking'] != g.booking ||
            prior.single['payload'] != c.payload)
          throw StateError('Operation mismatch');
        return row;
      }
      if (row['completed'] != null || c.id.isEmpty || c.plan.isEmpty)
        throw StateError('Open encounter required');
      if (c.action != VisitAction.progressItem &&
          (c.label.trim().isEmpty || c.label.length > 500))
        throw const FormatException('Description required');
      if (c.action == VisitAction.createPlan) {
        await tx.insert('plans', {
          'id': c.plan,
          'title': c.label.trim(),
          'origin': g.booking,
        });
      } else {
        final accessible = (row['plans'] as List<VisitRow>).where(
          (r) => r['plan_id'] == c.plan,
        );
        if (accessible.isEmpty || c.item == null || c.item!.isEmpty)
          throw StateError('Treatment out of scope');
        if (c.action == VisitAction.addItem) {
          if (c.estimate < 0 ||
              c.estimate > 999999999999 ||
              !RegExp(r'^[A-Z]{3}$').hasMatch(c.currency))
            throw const FormatException('Invalid estimate');
          if (c.tooth != null) {
            ToothEntry(
              c.tooth!,
              c.surface ?? 'whole',
              ChartKind.planned,
              c.label,
            ).encode();
          } else if (c.surface != null) {
            throw const FormatException('Missing tooth');
          }
          await tx.insert('plan_items', {
            'id': c.item,
            'plan_id': c.plan,
            'origin': g.booking,
            'description': c.label.trim(),
            'tooth': c.tooth,
            'surface': c.tooth == null ? null : c.surface ?? 'whole',
            'estimate': c.estimate,
            'currency': c.currency,
            'status': 'planned',
          });
        } else {
          final item = accessible.singleWhere((r) => r['item_id'] == c.item);
          final old = item['status'];
          final allowed =
              (old == 'planned' && c.status == 'ongoing') ||
              (['planned', 'ongoing'].contains(old) &&
                  ['completed', 'cancelled'].contains(c.status));
          if (!allowed) throw StateError('Invalid transition');
          await tx.update(
            'plan_items',
            {
              'status': c.status,
              if (c.status == 'completed') 'done_at_visit': g.booking,
            },
            where: 'id=?',
            whereArgs: [c.item],
          );
          if (c.status == 'completed' && item['tooth'] != null) {
            final data =
                jsonDecode(row['content'] as String) as Map<String, dynamic>;
            data['chart'] = [
              ...?data['chart'] as List?,
              {
                ...ToothEntry(
                  item['tooth'] as int,
                  item['surface'] as String,
                  ChartKind.performed,
                  item['description'] as String,
                ).encode(),
                'treatmentItem': c.item,
              },
            ];
            await tx.update(
              'encounters',
              {
                'content': jsonEncode(data),
                'revision': (row['revision'] as int) + 1,
              },
              where: 'booking=?',
              whereArgs: [g.booking],
            );
          }
        }
      }
      await tx.insert('treatment_events', {
        'id': c.id,
        'booking': g.booking,
        'plan_id': c.plan,
        'item_id': c.item,
        'payload': c.payload,
        'employee': g.session.actorId,
        'at': at,
      });
      return _read(tx, g, patient);
    });
  }
}
