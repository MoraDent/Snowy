import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'package:snowy_clinic/core/number_normalization.dart';
import 'clinical_store.dart';
import 'money.dart';
import 'tooth_entry.dart';

class TreatmentPanel extends StatefulWidget {
  const TreatmentPanel({
    required this.rows,
    required this.english,
    required this.enabled,
    required this.send,
    super.key,
  });
  final List<VisitRow> rows;
  final bool english, enabled;
  final Future<void> Function(TreatmentCommand) send;
  @override
  State<TreatmentPanel> createState() => _TreatmentPanelState();
}

class _TreatmentPanelState extends State<TreatmentPanel> {
  final title = TextEditingController(),
      procedure = TextEditingController(),
      cost = TextEditingController(text: '0'),
      tooth = TextEditingController();
  String? selected, error;
  String surface = 'whole';
  String t(String ar, String en) => widget.english ? en : ar;
  @override
  void dispose() {
    for (final c in [title, procedure, cost, tooth]) {
      c.dispose();
    }
    super.dispose();
  }

  String id() => const Uuid().v4();
  @override
  Widget build(BuildContext context) {
    final plans = {
      for (final r in widget.rows) r['plan_id'] as String: r['title'] as String,
    };
    final plan = plans.containsKey(selected)
        ? selected
        : plans.keys.firstOrNull;
    final items = widget.rows
        .where((r) => r['plan_id'] == plan && r['item_id'] != null)
        .toList();
    final n = int.tryParse(normalizeDigits(tooth.text));
    final surfaces = ToothEntry.surfaces(n ?? 16);
    return ExpansionTile(
      title: Text(t('خطط العلاج', 'Treatment plans')),
      children: [
        if (widget.enabled)
          TextField(
            controller: title,
            decoration: InputDecoration(labelText: t('اسم الخطة', 'Plan name')),
          ),
        if (widget.enabled)
          TextButton(
            onPressed: () async {
              if (title.text.trim().isEmpty) return;
              final newPlan = id();
              await widget.send(
                TreatmentCommand(
                  newPlan,
                  VisitAction.createPlan,
                  newPlan,
                  label: title.text.trim(),
                ),
              );
              if (mounted)
                setState(() {
                  selected = newPlan;
                  title.clear();
                });
            },
            child: Text(t('إنشاء خطة', 'Create plan')),
          ),
        if (plan != null) ...[
          DropdownButton<String>(
            value: plan,
            isExpanded: true,
            items: [
              for (final e in plans.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: (v) => setState(() => selected = v),
          ),
          Text(
            '${t("مكتمل", "Completed")} ${items.where((r) => r['status'] == 'completed').length} · ${t("متبقي", "Remaining")} ${items.where((r) => ['planned', 'ongoing'].contains(r['status'])).length}',
          ),
          for (final r in items)
            ListTile(
              title: Text(r['description'] as String),
              subtitle: Text(
                [
                  if (r['tooth'] != null) 'FDI ${r['tooth']} · ${r['surface']}',
                  '${amountText(r['estimate'] as int)} ${r['currency']}',
                  statusLabel(r['status'] as String),
                ].join(' · '),
              ),
              trailing:
                  widget.enabled && ['planned', 'ongoing'].contains(r['status'])
                  ? PopupMenuButton<String>(
                      onSelected: (s) => widget.send(
                        TreatmentCommand(
                          id(),
                          VisitAction.progressItem,
                          plan,
                          item: r['item_id'] as String,
                          status: s,
                        ),
                      ),
                      itemBuilder: (_) => [
                        for (final s in [
                          if (r['status'] == 'planned') 'ongoing',
                          'completed',
                          'cancelled',
                        ])
                          PopupMenuItem(value: s, child: Text(statusLabel(s))),
                      ],
                    )
                  : null,
            ),
          if (widget.enabled) ...[
            TextField(
              controller: procedure,
              decoration: InputDecoration(
                labelText: t('الإجراء المخطط', 'Planned procedure'),
              ),
            ),
            TextField(
              controller: cost,
              decoration: InputDecoration(
                labelText: t(
                  'التكلفة التقديرية بالجنيه',
                  'Estimated cost in EGP',
                ),
              ),
            ),
            TextField(
              controller: tooth,
              decoration: InputDecoration(
                labelText: t('رقم السن FDI (اختياري)', 'FDI tooth (optional)'),
              ),
              onChanged: (_) => setState(() => surface = 'whole'),
            ),
            if (n != null)
              DropdownButton(
                value: surface,
                items: [
                  for (final s in surfaces)
                    DropdownMenuItem(
                      value: s,
                      child: Text(
                        s == 'whole' ? t('السن بالكامل', 'Whole tooth') : s,
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => surface = v ?? 'whole'),
              ),
            if (error != null) Text(error!),
            FilledButton(
              onPressed: () async {
                final amount = minorUnits(cost.text);
                try {
                  if (amount == null ||
                      procedure.text.trim().isEmpty ||
                      procedure.text.length > 500)
                    throw const FormatException();
                  if (tooth.text.isNotEmpty) {
                    if (n == null) throw const FormatException();
                    ToothEntry(
                      n,
                      surface,
                      ChartKind.planned,
                      procedure.text,
                    ).encode();
                  }
                } on FormatException {
                  setState(
                    () => error = t(
                      'راجع الإجراء والتقدير ورقم السن',
                      'Check procedure, estimate and tooth',
                    ),
                  );
                  return;
                }
                final item = id();
                await widget.send(
                  TreatmentCommand(
                    item,
                    VisitAction.addItem,
                    plan,
                    item: item,
                    label: procedure.text,
                    tooth: n,
                    surface: n == null ? null : surface,
                    estimate: amount,
                  ),
                );
                if (mounted)
                  setState(() {
                    procedure.clear();
                    error = null;
                  });
              },
              child: Text(t('إضافة الإجراء للخطة', 'Add treatment item')),
            ),
          ],
        ],
      ],
    );
  }

  String statusLabel(String status) => widget.english
      ? status
      : const {
              'planned': 'مخطط',
              'ongoing': 'جارٍ',
              'completed': 'مكتمل',
              'cancelled': 'ملغى',
            }[status] ??
            status;
}
