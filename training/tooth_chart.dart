import 'dart:convert';
import 'package:flutter/material.dart';
import 'tooth_diagram.dart';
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
    this.revision = 0,
    super.key,
  });
  final bool english, readOnly;
  final int revision;
  final List<ToothEntry> entries;
  final ValueChanged<ToothEntry?> onChanged;

  @override
  State<ToothChart> createState() => _ToothChartState();
}

class _ToothChartState extends State<ToothChart>
    with AutomaticKeepAliveClientMixin {
  static const _upper = [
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
  static const _lower = [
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
  static const _scales = [1.0, 1.5, 2.0];

  @override
  bool get wantKeepAlive => true;
  int? tooth;
  String surface = 'whole';
  ChartKind kind = ChartKind.existing;
  int zoom = 0;
  final description = TextEditingController();
  final scroll = ScrollController();

  @override
  void didUpdateWidget(ToothChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.revision != oldWidget.revision) description.clear();
  }

  @override
  void dispose() {
    description.dispose();
    scroll.dispose();
    super.dispose();
  }

  void notify() {
    if (widget.readOnly) return;
    final selected = tooth;
    widget.onChanged(
      selected == null || description.text.trim().isEmpty
          ? null
          : ToothEntry(selected, surface, kind, description.text),
    );
  }

  String t(String ar, String en) => widget.english ? en : ar;
  String kindLabel(ChartKind value) =>
      widget.english ? value.english : value.arabic;
  String surfaceLabel(String code) => switch (code) {
    'M' => t('أنسي', 'Mesial'),
    'D' => t('بعيد', 'Distal'),
    'B' => t('شدقي', 'Buccal'),
    'L' => t('لساني / حنكي', 'Lingual / palatal'),
    'O' => t('إطباقي', 'Occlusal'),
    'I' => t('قاطعي', 'Incisal'),
    _ => t('السن بالكامل', 'Whole tooth'),
  };

  Color marker(ColorScheme colors, ChartKind value) => switch (value) {
    ChartKind.existing => colors.error,
    ChartKind.planned => colors.tertiary,
    ChartKind.performed => colors.primary,
  };

  Color overlay(ColorScheme colors, ChartKind value) => switch (value) {
    ChartKind.existing => colors.errorContainer,
    ChartKind.planned => colors.tertiaryContainer,
    ChartKind.performed => colors.primaryContainer,
  };

  Widget arch(
    List<int> teeth,
    Map<int, List<ToothEntry>> byTooth,
    ColorScheme colors,
  ) => Row(
    children: [
      for (final n in teeth)
        Expanded(
          child: Semantics(
            selected: tooth == n,
            child: TextButton(
              key: ValueKey('tooth-$n'),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                minimumSize: const Size(34, 48),
                backgroundColor: tooth == n ? colors.secondaryContainer : null,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () {
                setState(() {
                  tooth = n;
                  surface = 'whole';
                });
                notify();
              },
              child: Column(
                children: [
                  SizedBox(
                    width: 34 * _scales[zoom],
                    height: 52 * _scales[zoom],
                    child: CustomPaint(
                      painter: ToothSilhouette(
                        n % 10,
                        n ~/ 10 <= 2,
                        colors.surfaceContainerHigh,
                        colors.onSurface,
                      ),
                    ),
                  ),
                  Text('$n', style: TextStyle(fontSize: 12 * _scales[zoom])),
                  Wrap(
                    spacing: 3,
                    children: [
                      for (final status
                          in (byTooth[n] ?? const <ToothEntry>[])
                              .map((entry) => entry.kind)
                              .toSet())
                        Tooltip(
                          message: kindLabel(status),
                          child: _dot(marker(colors, status)),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );

  Widget _dot(Color color) => DecoratedBox(
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    child: const SizedBox(width: 7, height: 7),
  );

  void selectSurface(String value) {
    setState(() => surface = value);
    notify();
  }

  Widget crown(int n, List<ToothEntry> entries, ColorScheme colors) {
    final quadrant = n ~/ 10;
    final upper = quadrant <= 2;
    final mesialRight = quadrant == 1 || quadrant == 4;
    final anterior = n % 10 <= 3;
    final order = [
      upper ? 'B' : 'L',
      mesialRight ? 'M' : 'D',
      upper ? 'L' : 'B',
      mesialRight ? 'D' : 'M',
      anterior ? 'I' : 'O',
    ];
    const size = Size.square(120);
    final painter = CrownDiagram(
      order,
      {for (final entry in entries) entry.surface: overlay(colors, entry.kind)},
      surface,
      colors,
      anterior,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.fromSize(
          size: size,
          child: GestureDetector(
            key: const Key('tooth-crown'),
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapUp: (event) {
              if (painter.hit(event.localPosition, size) case final code?)
                selectSurface(code);
            },
            child: CustomPaint(
              painter: painter,
              child: Stack(
                children: [
                  for (final (i, align) in const [
                    (0, Alignment(0, -.69)),
                    (1, Alignment(.67, 0)),
                    (2, Alignment(0, .69)),
                    (3, Alignment(-.67, 0)),
                    (4, Alignment.center),
                  ])
                    Align(
                      alignment: align,
                      child: Text(
                        order[i],
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text('FDI $n', textDirection: TextDirection.ltr),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colors = Theme.of(context).colorScheme;
    final byTooth = <int, List<ToothEntry>>{};
    for (final entry in widget.entries) {
      (byTooth[entry.tooth] ??= []).add(entry);
    }
    final selected = tooth;
    return ExpansionTile(
      title: Text(
        t('مخطط الأسنان الدائمة · FDI', 'Permanent dental chart · FDI'),
      ),
      childrenPadding: const EdgeInsets.only(bottom: 12),
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            IconButton(
              tooltip: t('تصغير المخطط', 'Zoom out'),
              onPressed: zoom == 0 ? null : () => setState(() => zoom--),
              icon: const Icon(Icons.zoom_out),
            ),
            Text('${(_scales[zoom] * 100).round()}%'),
            IconButton(
              tooltip: t('تكبير المخطط', 'Zoom in'),
              onPressed: zoom == _scales.length - 1
                  ? null
                  : () => setState(() => zoom++),
              icon: const Icon(Icons.zoom_in),
            ),
            for (final value in ChartKind.values)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _dot(marker(colors, value)),
                  const SizedBox(width: 5),
                  Text(kindLabel(value)),
                ],
              ),
          ],
        ),
        Directionality(
          textDirection: TextDirection.ltr,
          child: LayoutBuilder(
            builder: (context, box) {
              final base = box.maxWidth < 640 ? 640.0 : box.maxWidth;
              return RepaintBoundary(
                child: Scrollbar(
                  controller: scroll,
                  child: SingleChildScrollView(
                    controller: scroll,
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: base * _scales[zoom],
                      child: Column(
                        children: [
                          arch(_upper, byTooth, colors),
                          const SizedBox(height: 6),
                          arch(_lower, byTooth, colors),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (selected != null) ...[
          const SizedBox(height: 10),
          crown(selected, byTooth[selected] ?? const [], colors),
          Wrap(
            spacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final code in ToothEntry.surfaces(selected))
                ChoiceChip(
                  key: ValueKey('surface-$code'),
                  tooltip: surfaceLabel(code),
                  label: Text(code == 'whole' ? surfaceLabel(code) : code),
                  selected: code == surface,
                  onSelected: (_) => selectSurface(code),
                ),
            ],
          ),
          if (!widget.readOnly) ...[
            DropdownButtonFormField<ChartKind>(
              initialValue: kind,
              decoration: InputDecoration(
                labelText: t(
                  'حالة السن أو الإجراء',
                  'Finding or treatment status',
                ),
              ),
              items: [
                for (final value in ChartKind.values)
                  DropdownMenuItem(value: value, child: Text(kindLabel(value))),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() => kind = value);
                notify();
              },
            ),
            TextField(
              key: const Key('tooth-description'),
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
        for (final entry in widget.entries)
          ListTile(
            title: Text(
              'FDI ${entry.tooth} · ${entry.surface} · ${kindLabel(entry.kind)}',
            ),
            subtitle: Text(entry.description),
          ),
      ],
    );
  }
}
