part of 'clinical_store.dart';

enum LedgerAction {
  read,
  currency,
  price,
  invoice,
  payment,
  discount,
  refund,
  correction,
}

class LedgerCommand {
  const LedgerCommand(
    this.action, {
    this.id = '',
    this.item = '',
    this.label = '',
    this.amount = 0,
    this.currency = 'EGP',
    this.reference = '',
  });
  final LedgerAction action;
  final String id, item, label, currency, reference;
  final int amount;
  String get payload =>
      jsonEncode([action.name, item, label, amount, currency, reference]);
  bool get sensitive => [
    LedgerAction.discount,
    LedgerAction.refund,
    LedgerAction.correction,
  ].contains(action);
}

class TrainingLedgerGrant {
  TrainingLedgerGrant._(
    this.store,
    this.session,
    this.revision,
    this.expires,
    this.command,
  );
  final ClinicalTrainingStore store;
  final TrainingSession session;
  final int revision;
  final Duration expires;
  final LedgerCommand command;
  bool _used = false;
}

Future<void> _createFinanceTables(Database db) async {
  await db.execute(
    'CREATE TABLE finance_settings(org TEXT, branch TEXT, currency TEXT NOT NULL, PRIMARY KEY(org,branch))',
  );
  await db.execute(
    'CREATE TABLE prices(org TEXT,branch TEXT,label TEXT,currency TEXT,amount INTEGER NOT NULL CHECK(amount>=0),PRIMARY KEY(org,branch,label,currency))',
  );
  await db.execute(
    '''CREATE TABLE invoices(item TEXT PRIMARY KEY REFERENCES plan_items(id),
    patient TEXT NOT NULL,org TEXT NOT NULL,branch TEXT NOT NULL,currency TEXT NOT NULL,amount INTEGER NOT NULL CHECK(amount>0))''',
  );
  await db.execute(
    '''CREATE TABLE ledger(id TEXT PRIMARY KEY,org TEXT NOT NULL,branch TEXT NOT NULL,
    item TEXT REFERENCES invoices(item),action TEXT NOT NULL,amount INTEGER NOT NULL,currency TEXT NOT NULL,
    reference TEXT REFERENCES ledger(id),label TEXT NOT NULL,employee TEXT NOT NULL,payload TEXT NOT NULL,at TEXT NOT NULL)''',
  );
  await db.execute('CREATE INDEX ledger_by_item ON ledger(item,action)');
}

extension TrainingLedger on ClinicalTrainingStore {
  static const manager = 'training-finance-manager';
  static const currencies = {'EGP', 'EUR', 'USD'};

  TrainingLedgerGrant ledgerGrant(
    TrainingSession session,
    LedgerCommand command, {
    bool confirmed = false,
  }) {
    if (command.sensitive && !confirmed)
      throw StateError('Separate confirmation required');
    final grant = TrainingLedgerGrant._(
      this,
      session,
      session.revision,
      elapsed() + ClinicalTrainingStore.lifetime,
      command,
    );
    _checkLedger(grant);
    return grant;
  }

  void _checkLedger(TrainingLedgerGrant g) {
    final s = g.session;
    if (!identical(g.store, this) ||
        !s.valid ||
        !s.contextValid ||
        s.actorId != manager ||
        s.organizationId != TrainingSession.trainingOrganization ||
        s.branchId.isEmpty ||
        !identical(s.dailyScope?.installation, installation) ||
        g.revision != s.revision ||
        elapsed() >= g.expires)
      throw StateError('Financial access denied');
  }

  Future<Map<String, List<VisitRow>>> ledger(TrainingLedgerGrant g) async {
    _checkLedger(g);
    if (g._used) throw StateError('Financial grant already consumed');
    g._used = true;
    final s = g.session, c = g.command;
    final scope = [s.organizationId, s.branchId];
    final source = await installation.database;
    if ((await source.rawQuery(
      '''SELECT 1 FROM training_runtime r JOIN local_branch_context b ON b.singleton=1
      WHERE r.singleton=1 AND r.synthetic_eligible=1 AND b.organization_id=? AND b.branch_id=?''',
      scope,
    )).isEmpty) {
      throw StateError('Synthetic installation required');
    }
    final references = {
      for (final row in await source.rawQuery(
        '''SELECT DISTINCT b.patient_id,b.patient_reference FROM training_bookings b
      JOIN synthetic_patients p ON p.patient_id=b.patient_id WHERE b.organization_id=? AND b.branch_id=?''',
        scope,
      ))
        row['patient_id']: row['patient_reference'],
    };
    final db = await (_opening ??= _open());
    final result = await db.transaction((tx) async {
      _checkLedger(g);
      if (c.action != LedgerAction.read) {
        if (c.id.isEmpty ||
            !currencies.contains(c.currency) ||
            c.amount < 0 ||
            c.amount > 999999999999 ||
            c.label.length > 500)
          throw const FormatException('Invalid financial entry');
        final previous = await tx.query(
          'ledger',
          where: 'id=?',
          whereArgs: [c.id],
        );
        if (previous.isNotEmpty) {
          final r = previous.single;
          if (r['org'] != scope.first ||
              r['branch'] != scope.last ||
              r['payload'] != c.payload)
            throw StateError('Operation mismatch');
        } else {
          String? invoice;
          switch (c.action) {
            case LedgerAction.currency:
              await tx.rawInsert(
                'INSERT OR REPLACE INTO finance_settings(org,branch,currency) VALUES(?,?,?)',
                [...scope, c.currency],
              );
            case LedgerAction.price:
              if (c.label.trim().isEmpty || c.amount <= 0)
                throw const FormatException('Procedure price required');
              await tx.rawInsert(
                'INSERT OR REPLACE INTO prices(org,branch,label,currency,amount) VALUES(?,?,?,?,?)',
                [...scope, c.label.trim(), c.currency, c.amount],
              );
            case LedgerAction.invoice:
              final performed = await tx.rawQuery(
                '''SELECT e.patient FROM plan_items i JOIN encounters e ON e.booking=i.done_at_visit WHERE e.organization=? AND e.branch=? AND i.id=? AND i.status='completed' ''',
                [...scope, c.item],
              );
              if (performed.length != 1 || c.amount <= 0)
                throw StateError('Completed scoped treatment required');
              invoice = c.item;
              await tx.insert('invoices', {
                'item': invoice,
                'patient': performed.single['patient'],
                'org': scope.first,
                'branch': scope.last,
                'currency': c.currency,
                'amount': c.amount,
              });
            case LedgerAction.payment ||
                LedgerAction.discount ||
                LedgerAction.refund ||
                LedgerAction.correction:
              final rows = await tx.rawQuery(
                _accounts +
                    ' WHERE f.org=? AND f.branch=? AND f.item=? AND f.currency=? GROUP BY f.item',
                [...scope, c.item, c.currency],
              );
              if (rows.length != 1 ||
                  c.amount <= 0 ||
                  (c.sensitive && c.label.trim().isEmpty))
                throw StateError('Invalid ledger posting');
              final row = rows.single;
              final balance = row['balance'] as int;
              if (c.action == LedgerAction.refund ||
                  c.action == LedgerAction.correction) {
                final target = await tx.query(
                  'ledger',
                  where: 'id=? AND item=? AND org=? AND branch=?',
                  whereArgs: [c.reference, c.item, ...scope],
                );
                final type = c.action == LedgerAction.refund
                    ? 'payment'
                    : 'invoice';
                if (target.length != 1 || target.single['action'] != type)
                  throw StateError('Invalid original transaction');
                final used =
                    (await tx.rawQuery(
                          'SELECT COALESCE(SUM(amount),0) AS used FROM ledger WHERE reference=?',
                          [c.reference],
                        )).single['used']
                        as int;
                if (c.amount > (target.single['amount'] as int) - used)
                  throw StateError('Amount exceeds original');
              }
              if (c.action != LedgerAction.refund && c.amount > balance)
                throw StateError('Amount exceeds balance');
              invoice = c.item;
            case LedgerAction.read:
              throw StateError('Unexpected command');
          }
          await tx.insert('ledger', {
            'id': c.id,
            'item': invoice,
            'org': scope.first,
            'branch': scope.last,
            'action': c.action.name,
            'amount': c.amount,
            'currency': c.currency,
            'reference': c.reference.isEmpty ? null : c.reference,
            'label': c.label.trim(),
            'employee': s.actorId,
            'payload': c.payload,
            'at': DateTime.now().toUtc().toIso8601String(),
          });
        }
      }
      final snapshot = {
        'settings': await tx.query(
          'finance_settings',
          where: 'org=? AND branch=?',
          whereArgs: scope,
        ),
        'prices': await tx.query(
          'prices',
          where: 'org=? AND branch=?',
          whereArgs: scope,
          orderBy: 'label',
        ),
        'ready': await tx.rawQuery(
          '''SELECT i.id,i.description,i.estimate,i.currency,e.booking,e.patient FROM plan_items i JOIN encounters e ON e.booking=i.done_at_visit LEFT JOIN invoices f ON f.item=i.id WHERE e.organization=? AND e.branch=? AND i.status='completed' AND f.item IS NULL''',
          scope,
        ),
        'accounts': await tx.rawQuery(
          _accounts + ' WHERE f.org=? AND f.branch=? GROUP BY f.item',
          scope,
        ),
        'history': await tx.query(
          'ledger',
          columns: [
            'id',
            'item',
            'action',
            'amount',
            'currency',
            'label',
            'at',
            'reference',
          ],
          where: 'org=? AND branch=?',
          whereArgs: scope,
          orderBy: 'rowid DESC',
        ),
      };
      _checkLedger(g);
      for (final key in ['ready', 'accounts']) {
        snapshot[key] = [
          for (final row in snapshot[key]!)
            {...row, 'patient': references[row['patient']] as String},
        ];
      }
      return snapshot;
    });
    _checkLedger(g);
    return result;
  }

  static const _accounts =
      """SELECT f.*,i.description,f.amount + COALESCE(SUM(CASE l.action
    WHEN 'payment' THEN -l.amount WHEN 'refund' THEN l.amount WHEN 'discount' THEN -l.amount
    WHEN 'correction' THEN -l.amount ELSE 0 END),0) AS balance FROM invoices f
    JOIN plan_items i ON i.id=f.item LEFT JOIN ledger l ON l.item=f.item""";
}
