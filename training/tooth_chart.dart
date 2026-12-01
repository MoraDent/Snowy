import 'dart:convert';
import 'package:flutter/material.dart';
import 'tooth_entry.dart';

List<ToothEntry> recordedTeeth(String content) {
  final data = jsonDecode(content) as Map<String, dynamic>;
  return [
    for (final row in data['chart'] as List? ?? const [])
      ToothEntry.decode(row as Map<String, dynamic>),
  ];
}

class ToothChart extends StatefulWidget {
  const ToothChart({
    required this.english,
    required this.readOnly,
    required this.entries,
    required this.onChanged,
    super.key,
  });
  final bool english, readOnly;
  final List<ToothEntry> entries;
  final ValueChanged<ToothEntry?> onChanged;
  @override
  State<ToothChart> createState() => _ToothChartState();
}

class _ToothChartState extends State<ToothChart>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  int? tooth;
  String surface = 'whole';
  ChartKind kind = ChartKind.existing;
  final description = TextEditingController();
  @override
  void dispose() {
    description.dispose();
    super.dispose();
  }

  void notify() {
    final n = tooth;
    widget.onChanged(
      n == null || description.text.trim().isEmpty
          ? null
          : ToothEntry(n, surface, kind, description.text),
    );
  }

  String t(String ar, String en) => widget.english ? en : ar;
  Widget arch(List<int> teeth) => Row(
    children: [
      for (final n in teeth)
        Expanded(
          child: Semantics(
            selected: tooth == n,
            child: Tooltip(
              message: 'FDI $n',
              child: TextButton(
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(32, 44),
                  backgroundColor: tooth == n
                      ? Theme.of(context).colorScheme.secondaryContainer
                      : null,
                ),
                onPressed: widget.readOnly
                    ? null
                    : () {
                        setState(() {
                          tooth = n;
                          surface = 'whole';
                        });
                        notify();
                      },
                child: Text('$n'),
              ),
            ),
          ),
        ),
    ],
  );
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ExpansionTile(
      title: Text(
        t('مخطط الأسنان الدائمة · FDI', 'Permanent dental chart · FDI'),
      ),
      children: [
        for (final entry in widget.entries)
          ListTile(
            title: Text(
              '${entry.tooth} · ${entry.surface} · ${widget.english ? entry.kind.english : entry.kind.arabic}',
            ),
            subtitle: Text(entry.description),
          ),
        if (!widget.readOnly) ...[
          Directionality(
            textDirection: TextDirection.ltr,
            child: LayoutBuilder(
              builder: (ctx, box) {
                const upper = [
                  18,
                  17,
                  16,
                  15,
                  14,
                  13,
                  12,
                  11,
                  21,
                  22,
                  23,
                  24,
                  25,
                  26,
                  27,
                  28,
                ];
                const lower = [
                  48,
                  47,
                  46,
                  45,
                  44,
                  43,
                  42,
                  41,
                  31,
                  32,
                  33,
                  34,
                  35,
                  36,
                  37,
                  38,
                ];
                return Column(
                  children: [
                    for (final row in [upper, lower])
                      if (box.maxWidth >= 610)
                        arch(row)
                      else ...[
                        arch(row.sublist(0, 8)),
                        arch(row.sublist(8)),
                      ],
                  ],
                );
              },
            ),
          ),
          if (tooth != null) ...[
            Wrap(
              spacing: 8,
              children: [
                for (final s in ToothEntry.surfaces(tooth!))
                  ChoiceChip(
                    label: Text(
                      s == 'whole' ? t('السن بالكامل', 'Whole tooth') : s,
                    ),
                    selected: s == surface,
                    onSelected: (_) {
                      setState(() => surface = s);
                      notify();
                    },
                  ),
              ],
            ),
            DropdownButtonFormField<ChartKind>(
              initialValue: kind,
              items: [
                for (final k in ChartKind.values)
                  DropdownMenuItem(
                    value: k,
                    child: Text(widget.english ? k.english : k.arabic),
                  ),
              ],
              onChanged: (v) {
                if (v != null) {
                  setState(() => kind = v);
                  notify();
                }
              },
            ),
            TextField(
              controller: description,
              maxLength: 500,
              onChanged: (_) => notify(),
              decoration: InputDecoration(
                labelText: t(
                  'الوصف — يُضاف عند حفظ الزيارة',
                  'Description — appended when the visit is saved',
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }
}
