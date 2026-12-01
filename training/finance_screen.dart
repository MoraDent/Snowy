import 'dart:async';
import 'dart:io';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:snowy_clinic/features/dashboard/dashboard_screen.dart';
import 'package:snowy_clinic/features/training/domain/training_session.dart';
import 'package:uuid/uuid.dart';

import 'clinical_store.dart';
import 'archive_controls.dart';
import 'training_backup.dart';
import 'money.dart';

typedef LedgerView = Map<String, List<VisitRow>>;
typedef FinanceState = ({LedgerView? view, bool busy, bool failed});

class FinanceCubit extends Cubit<FinanceState> {
  FinanceCubit(this.store, this.session)
    : revision = session.revision,
      super((view: null, busy: false, failed: false)) {
    session.addListener(lock);
  }
  final ClinicalTrainingStore store;
  final TrainingSession session;
  final int revision;
  Timer? timer;
  void lock() {
    timer?.cancel();
    if (!isClosed) emit((view: null, busy: false, failed: false));
  }

  Future<void> open() async {
    if (session.revision != revision || state.busy) return;
    timer?.cancel();
    timer = Timer(ClinicalTrainingStore.lifetime, lock);
    await run(const LedgerCommand(LedgerAction.read));
  }

  Future<bool> run(LedgerCommand command, {bool confirmed = false}) async {
    final current = timer;
    if (current?.isActive != true || state.busy || session.revision != revision)
      return false;
    emit((view: state.view, busy: true, failed: false));
    try {
      final rows = await store.ledger(
        store.ledgerGrant(session, command, confirmed: confirmed),
      );
      if (isClosed || current?.isActive != true || session.revision != revision)
        return false;
      emit((view: rows, busy: false, failed: false));
      return true;
    } catch (_) {
      if (!isClosed &&
          current?.isActive == true &&
          session.revision == revision)
        emit((view: null, busy: false, failed: true));
      return false;
    }
  }

  @override
  Future<void> close() {
    timer?.cancel();
    session.removeListener(lock);
    return super.close();
  }
}

class TrainingFinanceScreen extends StatelessWidget {
  const TrainingFinanceScreen(
    this.store,
    this.session,
    this.english, {
    super.key,
  });
  final ClinicalTrainingStore store;
  final TrainingSession session;
  final bool english;
  @override
  Widget build(BuildContext context) => BlocProvider(
    key: ObjectKey(session),
    create: (_) => FinanceCubit(store, session),
    child: BlocBuilder<FinanceCubit, FinanceState>(
      builder: (context, state) {
        final data = state.view;
        if (data == null)
          return Center(
            child: FilledButton(
              onPressed: state.busy ? null : context.read<FinanceCubit>().open,
              child: Text(
                english
                    ? (state.failed
                          ? 'Operation rejected · reopen training finance'
                          : 'Confirm training finance access')
                    : (state.failed
                          ? 'رُفضت العملية · أعد فتح مالية التدريب'
                          : 'تأكيد الوصول لمالية التدريب'),
              ),
            ),
          );
        return _LedgerForm(data, english, state.busy);
      },
    ),
  );
}

class _LedgerForm extends StatefulWidget {
  const _LedgerForm(this.data, this.en, this.busy);
  final LedgerView data;
  final bool en, busy;
  @override
  State<_LedgerForm> createState() => _LedgerFormState();
}

class _LedgerFormState extends State<_LedgerForm> {
  final amount = TextEditingController(), label = TextEditingController();
  LedgerCommand? pending;
  String? selected, error;
  String t(String ar, String en) => widget.en ? en : ar;
  @override
  void dispose() {
    amount.dispose();
    label.dispose();
    super.dispose();
  }

  String action(String name) => widget.en
      ? name
      : const {
              'read': 'قراءة',
              'currency': 'عملة',
              'price': 'سعر',
              'invoice': 'فاتورة',
              'payment': 'دفعة',
              'refund': 'استرداد',
              'correction': 'تصحيح رسوم',
              'discount': 'خصم',
            }[name] ??
            name;
  Future<void> post(
    LedgerAction op,
    String currency, {
    String item = '',
    String ref = '',
  }) async {
    if (widget.busy || pending != null) return;
    final value = op == LedgerAction.currency ? 0 : minorUnits(amount.text);
    if (value == null || (op != LedgerAction.currency && value == 0)) {
      setState(
        () => error = t('أدخل مبلغًا موجبًا', 'Enter a positive amount'),
      );
      return;
    }
    final cmd = LedgerCommand(
      op,
      id: const Uuid().v4(),
      item: item,
      reference: ref,
      amount: value,
      currency: currency,
      label: label.text.trim(),
    );
    if ((cmd.sensitive || op == LedgerAction.price) && cmd.label.isEmpty) {
      setState(
        () => error = t(
          'أدخل اسم الإجراء أو سبب التعديل',
          'Enter the procedure name or adjustment reason',
        ),
      );
      return;
    }
    if (cmd.sensitive) {
      setState(() {
        pending = cmd;
        error = null;
      });
      return;
    }
    await execute(cmd);
  }

  Future<void> execute(LedgerCommand c, {bool confirmed = false}) async {
    final saved = await context.read<FinanceCubit>().run(
      c,
      confirmed: confirmed,
    );
    if (saved && mounted)
      setState(() {
        pending = null;
        error = null;
        amount.clear();
        label.clear();
      });
  }

  String total(Object? value) => amountText(value as int);
  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final currency =
        data['settings']!.firstOrNull?['currency'] as String? ?? 'EGP';
    final history = data['history']!, accounts = data['accounts']!;
    final day = DateTime.now();
    final totals = <String, int>{}, outstanding = <String, int>{};
    for (final row in history) {
      final at = DateTime.parse(row['at'] as String).toLocal();
      if (DateUtils.isSameDay(day, at) &&
          ['refund', 'payment'].contains(row['action'])) {
        totals.update(
          row['currency'] as String,
          (v) =>
              v + (row['action'] == 'refund' ? -1 : 1) * (row['amount'] as int),
          ifAbsent: () =>
              (row['action'] == 'refund' ? -1 : 1) * (row['amount'] as int),
        );
      }
    }
    for (final r in accounts) {
      final key = r['currency'] as String;
      outstanding[key] = (outstanding[key] ?? 0) + (r['balance'] as int);
    }
    final patients = accounts.map((r) => r['patient'] as String).toSet();
    final patient = patients.contains(selected) ? selected : null;
    final items = accounts
        .where((r) => patient == null || r['patient'] == patient)
        .toList();
    final visible = items.map((r) => r['item']).toSet();
    final c = pending;
    if (c != null)
      return Center(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  t(
                    'تأكيد مالي منفصل في التدريب',
                    'Separate training financial confirmation',
                  ),
                ),
                Text(
                  '${action(c.action.name)} · ${amountText(c.amount)} ${c.currency}\n${c.label}',
                ),
                FilledButton(
                  onPressed: widget.busy
                      ? null
                      : () => execute(c, confirmed: true),
                  child: Text(t('تأكيد العملية', 'Confirm operation')),
                ),
                TextButton(
                  onPressed: widget.busy
                      ? null
                      : () => setState(() => pending = null),
                  child: Text(t('رجوع', 'Back')),
                ),
              ],
            ),
          ),
        ),
      );
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text(
          t('مالية التدريب', 'Training finance'),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        TextButton(
          onPressed: context.read<FinanceCubit>().lock,
          child: Text(t('إغلاق المالية', 'Lock finance')),
        ),
        for (final key in {currency, ...totals.keys, ...outstanding.keys})
          Wrap(
            spacing: 12,
            children: [
              for (final stat in [
                (
                  t('صافي التحصيل اليوم', 'Net collections today'),
                  totals[key] ?? 0,
                ),
                (
                  t('الرصيد المستحق', 'Outstanding balance'),
                  outstanding[key] ?? 0,
                ),
              ])
                SizedBox(
                  width: 220,
                  child: DashboardStatCard(
                    title: stat.$1,
                    value: '${amountText(stat.$2)} $key',
                    note: t('الفرع الحالي', 'Current branch'),
                    icon: Icons.account_balance_wallet_outlined,
                    color: Theme.of(context).colorScheme.secondaryContainer,
                  ),
                ),
            ],
          ),
        if (context.read<FinanceCubit>().session.branchId ==
            TrainingSession.primaryBranch)
          ArchiveControls(
            TrainingArchives(context.read<FinanceCubit>().store),
            context.read<FinanceCubit>().session,
            widget.en,
          ),
        DropdownButton<String>(
          value: currency,
          items: [
            for (final v in TrainingLedger.currencies)
              DropdownMenuItem(value: v, child: Text(v)),
          ],
          onChanged: widget.busy
              ? null
              : (v) {
                  if (v != null) post(LedgerAction.currency, v);
                },
        ),
        TextField(
          controller: amount,
          decoration: InputDecoration(labelText: t('المبلغ', 'Amount')),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        TextField(
          controller: label,
          decoration: InputDecoration(
            labelText: t(
              'اسم الإجراء أو سبب التعديل',
              'Procedure name or adjustment reason',
            ),
          ),
        ),
        if (error != null) Text(error!),
        TextButton(
          onPressed: widget.busy
              ? null
              : () => post(LedgerAction.price, currency),
          child: Text(t('حفظ سعر إجراء', 'Save procedure price')),
        ),
        for (final p in data['prices']!.where((r) => r['currency'] == currency))
          ListTile(
            title: Text('${p["label"]} · ${total(p["amount"])} $currency'),
            onTap: () {
              amount.text = total(p['amount']);
              label.text = p['label'] as String;
            },
          ),
        Text(
          t(
            'إجراءات مكتملة جاهزة للفوترة',
            'Completed procedures ready to invoice',
          ),
        ),
        for (final r in data['ready']!)
          ListTile(
            title: Text('${r["description"]} · ${r["patient"]}'),
            subtitle: Text(
              '${t("تقدير", "Estimate")} ${total(r["estimate"])} ${r["currency"]}',
            ),
            trailing: TextButton(
              onPressed: widget.busy
                  ? null
                  : () => post(
                      LedgerAction.invoice,
                      currency,
                      item: r['id'] as String,
                    ),
              child: Text(t('فوترة', 'Invoice')),
            ),
          ),
        DropdownButton<String>(
          isExpanded: true,
          value: patient,
          hint: Text(t('كل حسابات المرضى', 'All patient accounts')),
          items: [
            for (final id in patients)
              DropdownMenuItem(value: id, child: Text(id)),
          ],
          onChanged: (v) => setState(() => selected = v),
        ),
        if (patient != null)
          TextButton(
            onPressed: () => setState(() => selected = null),
            child: Text(t('كل الحسابات', 'Show all accounts')),
          ),
        for (final r in items)
          Card(
            child: ListTile(
              title: Text('${r["description"]} · ${r["patient"]}'),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${t("فاتورة", "Invoice")} ${total(r["amount"])} · ${t("متبقي", "Balance")} ${total(r["balance"])} ${r["currency"]}',
                  ),
                  Wrap(
                    children: [
                      for (final op in [
                        LedgerAction.payment,
                        LedgerAction.discount,
                      ])
                        TextButton(
                          onPressed: widget.busy
                              ? null
                              : () => post(
                                  op,
                                  r['currency'] as String,
                                  item: r['item'] as String,
                                ),
                          child: Text(action(op.name)),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        Text(t('الحركات المالية', 'Ledger history')),
        for (final r in history.where(
          (r) => patient == null || visible.contains(r['item']),
        ))
          ListTile(
            title: Text(
              '${action(r["action"] as String)} · ${total(r["amount"])} ${r["currency"]}',
            ),
            subtitle: Text('${r["at"]} · ${r["label"]}'),
            trailing: Wrap(
              children: [
                if (r['action'] == 'payment')
                  IconButton(
                    tooltip: t('طباعة إيصال', 'Print receipt'),
                    icon: const Icon(Icons.print),
                    onPressed: () => printReceipt(r),
                  ),
                if (r['action'] == 'payment' || r['action'] == 'invoice')
                  TextButton(
                    onPressed: widget.busy
                        ? null
                        : () => post(
                            r['action'] == 'payment'
                                ? LedgerAction.refund
                                : LedgerAction.correction,
                            r['currency'] as String,
                            item: r['item'] as String,
                            ref: r['id'] as String,
                          ),
                    child: Text(
                      r['action'] == 'payment'
                          ? action('refund')
                          : action('correction'),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> printReceipt(VisitRow row) async {
    final receipt =
        'Snowy · TRAINING\nPayment receipt / إيصال تدريب\n${row["id"]}\n${row["at"]}\n${total(row["amount"])} ${row["currency"]}\n${row["item"]}';
    final windows = Platform.environment['SystemRoot'];
    if (windows == null) return;
    try {
      final process = await Process.start(
        '$windows\\System32\\WindowsPowerShell\\v1.0\\powershell.exe',
        [
          '-NoProfile',
          '-STA',
          '-Command',
          r'''
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
$content=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String([Console]::In.ReadToEnd().Trim()))
$document=New-Object Drawing.Printing.PrintDocument
$font=New-Object Drawing.Font('Segoe UI',12)
$dialog=New-Object Windows.Forms.PrintDialog
try {
  $document.add_PrintPage({param($sender,$e) $e.Graphics.DrawString($content,$font,[Drawing.Brushes]::Black,$e.MarginBounds.Left,$e.MarginBounds.Top)})
  $dialog.Document=$document
  if($dialog.ShowDialog() -eq 'OK') {$document.Print()}
} finally {$dialog.Dispose();$document.Dispose();$font.Dispose()}
''',
        ],
      );
      process.stdin.write(base64.encode(utf8.encode(receipt)));
      await process.stdin.close();
      if (await process.exitCode != 0) throw StateError('Print failed');
    } catch (_) {
      if (mounted)
        setState(() => error = t('تعذرت الطباعة', 'Printing failed'));
    }
  }
}
