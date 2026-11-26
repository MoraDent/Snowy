import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/snowy_desktop.dart';
import '../../core/theme.dart';
import 'agenda_strings.dart';
import 'scheduling_repository.dart';

const dailyTimelineWidth = 720.0;

class DailyAgenda extends StatefulWidget {
  const DailyAgenda({
    required this.items,
    required this.doctors,
    required this.doctorFilter,
    required this.english,
    required this.onOpen,
    required this.selected,
    this.weekStart,
    this.weekDay = 0,
    this.onWeekDay,
    this.desktopV2 = false,
    this.closedDays = const {},
    this.searchActive = false,
    super.key,
  });

  final List<AgendaItem> items;
  final List<TrainingDoctor> doctors;
  final String? doctorFilter;
  final bool english;
  final ValueChanged<AgendaItem> onOpen;
  final String? selected;
  final DateTime? weekStart;
  final int weekDay;
  final ValueChanged<int>? onWeekDay;
  final bool desktopV2, searchActive;
  final Set<String> closedDays;

  @override
  State<DailyAgenda> createState() => _DailyAgendaState();
}

class _DailyAgendaState extends State<DailyAgenda> {
  final _horizontal = ScrollController();
  bool _showList = false;

  @override
  void dispose() {
    _horizontal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AgendaStrings(widget.english);
    final start = widget.weekStart;
    final dates = [
      if (start != null)
        for (var i = 0; i < 7; i++)
          DateTime.utc(start.year, start.month, start.day + i),
    ];
    final entries = [for (final item in widget.items) _Entry(item)]
      ..sort((a, b) => a.date.compareTo(b.date));
    if (dates.isEmpty && entries.isEmpty) return const SizedBox.shrink();

    final byDate = <String, List<_Entry>>{};
    for (final entry in entries) {
      for (final date in dates) {
        final segment = entry.onDay(date);
        if (segment != null) (byDate[dayKey(date)] ??= []).add(segment);
      }
    }
    final gridEntries = dates.isEmpty
        ? entries
        : [for (final items in byDate.values) ...items];

    _TimelineGroup group(List<_Entry> items, {DateTime? date}) {
      final labels = <String?, String>{
        for (final doctor in widget.doctors)
          if (date == null && widget.doctorFilter == null ||
              doctor.id == widget.doctorFilter)
            doctor.id: strings.doctorName(doctor.name),
        for (final entry in items)
          entry.item.doctorId: strings.doctorName(
            entry.item.doctorName ?? strings.unassigned,
          ),
      };
      final byDoctor = <String?, List<_Entry>>{};
      for (final entry in items) {
        (byDoctor[entry.item.doctorId] ??= []).add(entry);
      }
      return _TimelineGroup(
        date,
        labels.isEmpty
            ? [_TimelineColumn('—', const [])]
            : [
                for (final label in labels.entries)
                  _TimelineColumn(label.value, byDoctor[label.key] ?? const []),
              ],
      );
    }

    Widget tile(_Entry entry, {double? height}) => _AppointmentTile(
      entry: entry,
      strings: strings,
      height: height,
      dense: dates.isNotEmpty && height != null,
      desktopV2: widget.desktopV2,
      selected: widget.selected == entry.item.id,
      onTap: () => widget.onOpen(entry.item),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide =
            constraints.maxWidth >=
            (widget.desktopV2 ? 650 : dailyTimelineWidth);
        final timeline = wide && !_showList;
        final visible = dates.isEmpty || timeline
            ? gridEntries
            : byDate[dayKey(dates[widget.weekDay])] ?? const <_Entry>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (wide && !widget.desktopV2)
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: SnowyUi.spaceMedium,
                children: [
                  if (timeline)
                    Text(
                      strings.blankCells,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  TextButton.icon(
                    key: const Key('agenda-toggle-timeline'),
                    onPressed: () => setState(() => _showList = !_showList),
                    icon: Icon(
                      timeline
                          ? Icons.view_list_outlined
                          : Icons.view_column_outlined,
                    ),
                    label: Text(
                      timeline ? strings.showList : strings.showTimeline,
                    ),
                  ),
                ],
              ),
            if (timeline)
              _Timeline(
                strings: strings,
                groups: dates.isEmpty
                    ? [group(entries)]
                    : [
                        for (final date in dates)
                          group(byDate[dayKey(date)] ?? const [], date: date),
                      ],
                entries: gridEntries,
                controller: _horizontal,
                appointment: (entry, height) => tile(entry, height: height),
                selectedDate: dates.isEmpty ? null : dates[widget.weekDay],
                onDaySelected: widget.onWeekDay,
                desktopV2: widget.desktopV2,
                hideDoctorRow:
                    widget.desktopV2 &&
                    dates.isNotEmpty &&
                    widget.doctorFilter != null,
                closedDays: widget.closedDays,
                emptyLabel: widget.searchActive
                    ? strings.noMatches
                    : strings.emptyWeek,
              )
            else ...[
              if (dates.isNotEmpty) ...[
                Wrap(
                  spacing: SnowyUi.spaceSmall,
                  runSpacing: SnowyUi.spaceSmall,
                  children: [
                    for (final (index, date) in dates.indexed)
                      ChoiceChip(
                        key: ValueKey('agenda-week-day-$index'),
                        label: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(strings.weekday(date.weekday)),
                            Text(
                              strings.shortDate(date),
                              textDirection: TextDirection.ltr,
                            ),
                          ],
                        ),
                        selected: widget.weekDay == index,
                        onSelected: widget.onWeekDay == null
                            ? null
                            : (_) => widget.onWeekDay?.call(index),
                      ),
                  ],
                ),
                const SizedBox(height: SnowyUi.spaceMedium),
              ],
              Column(
                key: Key(
                  dates.isEmpty ? 'agenda-daily-list' : 'agenda-week-list',
                ),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final entry in visible)
                    Padding(
                      padding: const EdgeInsets.only(
                        bottom: SnowyUi.spaceSmall,
                      ),
                      child: tile(entry),
                    ),
                ],
              ),
            ],
            if (dates.isNotEmpty &&
                visible.isEmpty &&
                (!widget.desktopV2 || !timeline))
              Padding(
                padding: const EdgeInsets.all(SnowyUi.spaceMedium),
                child: Text(
                  widget.searchActive
                      ? strings.noMatches
                      : (timeline ? strings.emptyWeek : strings.emptyDay),
                ),
              ),
            if (widget.desktopV2 && wide)
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                children: [
                  _AgendaLegend(
                    strings: strings,
                    showClosed: widget.closedDays.isNotEmpty,
                  ),
                  TextButton.icon(
                    key: const Key('agenda-toggle-timeline'),
                    onPressed: () => setState(() => _showList = !_showList),
                    icon: Icon(
                      timeline
                          ? Icons.view_list_outlined
                          : Icons.view_column_outlined,
                      size: 16,
                    ),
                    label: Text(
                      timeline ? strings.showList : strings.showTimeline,
                    ),
                  ),
                ],
              ),
          ],
        );
      },
    );
  }
}

class _Entry {
  factory _Entry(AgendaItem item) {
    final date = item.start;
    final start = date.hour * 60 + date.minute;
    return _Entry._(
      item,
      date,
      start,
      start,
      math.min(1440, start + item.minutes),
    );
  }

  const _Entry._(
    this.item,
    this.date,
    this.originalStart,
    this.start,
    this.gridEnd,
  );
  final AgendaItem item;
  final DateTime date;
  final int originalStart;
  final int start;
  final int gridEnd;

  _Entry? onDay(DateTime day) {
    final minute = DateTime.utc(
      date.year,
      date.month,
      date.day,
      date.hour,
      date.minute,
    ).difference(day).inMinutes;
    final beginning = math.max(0, minute);
    final end = math.min(1440, minute + item.minutes);
    if (beginning >= end) return null;
    return _Entry._(item, day, originalStart, beginning, end);
  }
}

class _TimelineGroup {
  const _TimelineGroup(this.date, this.columns);

  final DateTime? date;
  final List<_TimelineColumn> columns;
}

class _TimelineColumn {
  _TimelineColumn(this.label, List<_Entry> entries) {
    for (final entry in entries) {
      final lane = lanes.indexWhere(
        (items) => items.last.gridEnd <= entry.start,
      );
      if (lane == -1) {
        lanes.add([entry]);
      } else {
        lanes[lane].add(entry);
      }
    }
  }

  final String label;
  final lanes = <List<_Entry>>[];
}

class _Timeline extends StatelessWidget {
  const _Timeline({
    required this.strings,
    required this.groups,
    required this.entries,
    required this.controller,
    required this.appointment,
    required this.selectedDate,
    required this.onDaySelected,
    required this.desktopV2,
    required this.hideDoctorRow,
    required this.closedDays,
    required this.emptyLabel,
  });

  final AgendaStrings strings;
  final List<_TimelineGroup> groups;
  final List<_Entry> entries;
  final ScrollController controller;
  final Widget Function(_Entry, double) appointment;
  final DateTime? selectedDate;
  final ValueChanged<int>? onDaySelected;
  final bool desktopV2, hideDoctorRow;
  final Set<String> closedDays;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final weekly = groups.first.date != null;
    final darkWeek = weekly && theme.brightness == Brightness.dark;
    final axisWidth = weekly ? (desktopV2 ? 53.0 : 58.0) : 70.0;
    var first = weekly ? 8 * 60 : 1440;
    var last = weekly ? 18 * 60 : 0;
    for (final entry in entries) {
      first = math.min(first, math.max(0, entry.start ~/ 60 * 60 - 60));
      last = math.max(
        last,
        math.min(1440, ((entry.gridEnd + 59) ~/ 60 + 1) * 60),
      );
    }
    final textSize = MediaQuery.textScalerOf(context).scale(12);
    final scale = weekly && desktopV2
        ? math.max(.67, textSize / 18)
        : weekly
        ? math.max(entries.isEmpty ? .5 : .9, textSize / 14)
        : math.max(1.6, textSize / 8);
    final columns = [for (final group in groups) ...group.columns];
    final selectedColumns = groups
        .where((group) => group.date != null && group.date == selectedDate)
        .expand((group) => group.columns)
        .toSet();
    final closedColumns = {
      for (final group in groups)
        if (group.date != null && closedDays.contains(dayKey(group.date!)))
          ...group.columns,
    };
    final minimum = weekly ? (desktopV2 ? 84.0 : 106.0) : 202.0;
    final minWidths = {
      for (final column in columns)
        column: math.max(
          minimum,
          (weekly && desktopV2 ? 76.0 : 116.0) * column.lanes.length,
        ),
    };
    final total = minWidths.values.fold(axisWidth, (sum, width) => sum + width);

    return LayoutBuilder(
      key: Key(weekly ? 'agenda-week-timeline' : 'agenda-daily-timeline'),
      builder: (context, constraints) {
        final width = math.max(total, constraints.maxWidth);
        final extra = (width - total) / columns.length;
        double widthOf(_TimelineColumn column) => minWidths[column]! + extra;

        return Scrollbar(
          controller: controller,
          thumbVisibility: width > constraints.maxWidth,
          child: SingleChildScrollView(
            controller: controller,
            primary: false,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: width,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: darkWeek ? SnowyDesktop.grid : colors.surface,
                  border: Border.all(color: colors.outlineVariant),
                  borderRadius: BorderRadius.circular(weekly ? 12 : 0),
                ),
                child: Column(
                  children: [
                    if (weekly)
                      Row(
                        children: [
                          SizedBox(width: axisWidth),
                          for (final (index, group) in groups.indexed)
                            SizedBox(
                              width: group.columns.fold<double>(
                                0.0,
                                (sum, col) => sum + widthOf(col),
                              ),
                              child: _WeekHeading(
                                date: group.date!,
                                strings: strings,
                                selected: group.date == selectedDate,
                                onSelected: onDaySelected == null
                                    ? null
                                    : () => onDaySelected?.call(index),
                              ),
                            ),
                        ],
                      ),
                    if (!hideDoctorRow)
                      ColoredBox(
                        color: colors.surfaceContainerHigh,
                        child: Row(
                          children: [
                            _Header(width: axisWidth, title: strings.time),
                            for (final column in columns)
                              _Header(
                                width: widthOf(column),
                                title: column.label,
                              ),
                          ],
                        ),
                      ),
                    if (entries.isNotEmpty || weekly)
                      SizedBox(
                        height: (last - first) * scale,
                        child: Stack(
                          children: [
                            for (
                              var minute = first;
                              minute < last;
                              minute += 60
                            )
                              PositionedDirectional(
                                start: 0,
                                end: 0,
                                top: (minute - first) * scale,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    border: Border(
                                      top: BorderSide(
                                        color: colors.outlineVariant,
                                      ),
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsetsDirectional.only(
                                      start: 8,
                                      top: 4,
                                    ),
                                    child: Align(
                                      alignment:
                                          AlignmentDirectional.centerStart,
                                      child: Text(
                                        agendaClock(minute),
                                        textDirection: TextDirection.ltr,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.labelMedium,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            Row(
                              children: [
                                SizedBox(width: axisWidth),
                                for (final column in columns)
                                  _doctorColumn(
                                    width: widthOf(column),
                                    lanes: column.lanes,
                                    first: first,
                                    scale: scale,
                                    border: colors.outlineVariant,
                                    background: selectedColumns.contains(column)
                                        ? colors.primary.withValues(alpha: .07)
                                        : null,
                                    closed: closedColumns.contains(column),
                                  ),
                              ],
                            ),
                            if (desktopV2 && weekly && entries.isEmpty)
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: Align(
                                    alignment: const Alignment(0, -.25),
                                    child: Material(
                                      color: colors.surfaceContainer,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(11),
                                        side: BorderSide(
                                          color: colors.outlineVariant,
                                        ),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(14),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const SnowyOutlineIcon(
                                              SnowyGlyph.calendar,
                                              size: 21,
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              emptyLabel,
                                              key: const Key(
                                                'agenda-week-empty',
                                              ),
                                            ),
                                            Text(
                                              strings.blankCells,
                                              style: theme.textTheme.bodySmall,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _doctorColumn({
    required double width,
    required List<List<_Entry>> lanes,
    required int first,
    required double scale,
    required Color border,
    required Color? background,
    required bool closed,
  }) {
    final laneWidth = width / math.max(1, lanes.length);
    return SizedBox(
      width: width,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          border: BorderDirectional(start: BorderSide(color: border)),
        ),
        child: Stack(
          children: [
            if (closed)
              Positioned.fill(
                child: _ClosedDay(
                  strings: strings,
                  showLabel: lanes.isEmpty,
                  ink: border,
                ),
              ),
            for (final (index, lane) in lanes.indexed)
              for (final entry in lane)
                PositionedDirectional(
                  start: index * laneWidth + 3,
                  top: (entry.start - first) * scale,
                  width: laneWidth - 6,
                  height: (entry.gridEnd - entry.start) * scale,
                  child: appointment(
                    entry,
                    (entry.gridEnd - entry.start) * scale,
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _WeekHeading extends StatelessWidget {
  const _WeekHeading({
    required this.date,
    required this.strings,
    required this.selected,
    required this.onSelected,
  });

  final DateTime date;
  final AgendaStrings strings;
  final bool selected;
  final VoidCallback? onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final text = selected
        ? (dark ? Colors.white : colors.onPrimaryContainer)
        : colors.onSurface;
    const radius = BorderRadius.vertical(top: Radius.circular(10));
    return Semantics(
      selected: selected,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: selected && dark ? SnowyDesktop.day : null,
          color: selected && !dark ? colors.primaryContainer : null,
          borderRadius: radius,
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: radius,
            onTap: onSelected,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: SnowyUi.controlHeight,
              ),
              child: Padding(
                padding: const EdgeInsets.all(SnowyUi.spaceSmall),
                child: Column(
                  key: ValueKey('agenda-week-date-${dayKey(date)}'),
                  children: [
                    Text(
                      strings.weekday(date.weekday),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleSmall?.copyWith(color: text),
                    ),
                    Text(
                      strings.shortDate(date),
                      textDirection: TextDirection.ltr,
                      style: theme.textTheme.labelMedium?.copyWith(color: text),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ClosedDay extends StatelessWidget {
  const _ClosedDay({
    required this.strings,
    required this.showLabel,
    required this.ink,
  });

  final AgendaStrings strings;
  final bool showLabel;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: strings.closedDay,
      excludeSemantics: true,
      child: CustomPaint(
        painter: _ClosedDayHatch(ink),
        child: showLabel
            ? Align(
                alignment: const Alignment(0, -.18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SnowyOutlineIcon(SnowyGlyph.calendar, size: 20),
                    const SizedBox(height: 5),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        strings.closedDay,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ),
                  ],
                ),
              )
            : const SizedBox.expand(),
      ),
    );
  }
}

class _ClosedDayHatch extends CustomPainter {
  const _ClosedDayHatch(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final paint = Paint()..color = color.withValues(alpha: .65);
    for (var line = -size.height; line < size.width; line += 7) {
      canvas.drawLine(
        Offset(line, size.height),
        Offset(line + size.height, 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ClosedDayHatch oldDelegate) => color != oldDelegate.color;
}

class _AgendaLegend extends StatelessWidget {
  const _AgendaLegend({required this.strings, required this.showClosed});

  final AgendaStrings strings;
  final bool showClosed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final labels = [
      (strings.status('booked'), dark ? SnowyDesktop.mint : colors.primary),
      (
        strings.status('arrived'),
        dark ? SnowyDesktop.appointmentAccent('arrived') : colors.tertiary,
      ),
      (
        strings.status('cancelled'),
        dark ? SnowyDesktop.appointmentAccent('cancelled') : colors.outline,
      ),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Wrap(
        spacing: 14,
        runSpacing: 4,
        children: [
          for (final (label, ink) in labels)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
                  child: const SizedBox.square(dimension: 7),
                ),
                const SizedBox(width: 5),
                Text(label, style: theme.textTheme.labelSmall),
              ],
            ),
          if (showClosed)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox.square(
                  dimension: 10,
                  child: CustomPaint(
                    painter: _ClosedDayHatch(colors.onSurfaceVariant),
                  ),
                ),
                const SizedBox(width: 5),
                Text(strings.closedDay, style: theme.textTheme.labelSmall),
              ],
            ),
          Text(strings.blankCells, style: theme.textTheme.labelSmall),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.width, required this.title});
  final double width;
  final String title;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Padding(
      padding: const EdgeInsets.all(SnowyUi.spaceSmall),
      child: Text(
        title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelLarge,
      ),
    ),
  );
}

class _AppointmentTile extends StatelessWidget {
  const _AppointmentTile({
    required this.entry,
    required this.strings,
    required this.height,
    required this.dense,
    required this.desktopV2,
    required this.selected,
    required this.onTap,
  });

  final _Entry entry;
  final AgendaStrings strings;
  final double? height;
  final bool dense;
  final bool desktopV2;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final item = entry.item;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (background, foreground) = switch (item.status) {
      'booked' => (colors.primaryContainer, colors.onPrimaryContainer),
      'arrived' => (colors.tertiaryContainer, colors.onTertiaryContainer),
      _ => (colors.surfaceContainerHighest, colors.onSurfaceVariant),
    };
    final darkWeek = dense && theme.brightness == Brightness.dark;
    final tint = darkWeek
        ? SnowyDesktop.appointmentAccent(item.status)
        : foreground;
    final patient = strings.reference(item.reference);
    final doctor = strings.doctorName(item.doctorName ?? strings.unassigned);
    final status = strings.status(item.status);
    final time = strings.range(
      entry.originalStart,
      entry.originalStart + item.minutes,
    );
    final compact = height != null;
    final availableHeight = height ?? double.infinity;
    final denseSize = desktopV2 ? 11.0 : 12.0;
    final denseLine = MediaQuery.textScalerOf(context).scale(denseSize) * 1.15;
    final line = MediaQuery.textScalerOf(context).scale(14) * 1.4;
    final showTime = availableHeight >= line + 6;
    final showDetails = availableHeight >= 2 * line + 8;
    final showStatus = availableHeight >= 3 * line + 8;
    final accent = selected ? colors.primary : tint;
    final label =
        '${AgendaStrings.fixedOrder(time)} · $status · $patient · $doctor';
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Material(
          color: Color.alphaBlend(
            darkWeek
                ? tint.withValues(alpha: .22)
                : background.withValues(alpha: .72),
            colors.surface,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              compact ? 7 : SnowyUi.spaceMedium,
            ),
            side: BorderSide(
              color: selected ? colors.primary : colors.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('agenda-open-${item.id}'),
            hoverColor: accent.withValues(alpha: .12),
            focusColor: accent.withValues(alpha: .24),
            onTap: onTap,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: BorderDirectional(
                  start: BorderSide(color: accent, width: 3),
                ),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: desktopV2 && dense ? 5 : 8,
                  vertical: dense
                      ? 2
                      : compact
                      ? 3
                      : 10,
                ),
                child: DefaultTextStyle.merge(
                  style: TextStyle(
                    color: darkWeek ? colors.onSurface : foreground,
                  ),
                  child: dense
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (availableHeight >= denseLine + 4)
                              LayoutBuilder(
                                builder: (context, bounds) => Row(
                                  children: [
                                    if ((!desktopV2 || bounds.maxWidth >= 73) &&
                                        MediaQuery.textScalerOf(
                                              context,
                                            ).scale(12) <=
                                            15) ...[
                                      SnowyOutlineIcon(
                                        SnowyGlyph.tooth,
                                        size: 12,
                                        color: tint,
                                      ),
                                      const SizedBox(width: 4),
                                    ],
                                    Flexible(
                                      child: Text(
                                        desktopV2 &&
                                                (item.status == 'booked' ||
                                                    availableHeight >=
                                                        2 * denseLine + 4)
                                            ? AgendaStrings.fixedOrder(
                                                item.reference,
                                              )
                                            : availableHeight <
                                                      2 * denseLine + 4 &&
                                                  item.status != 'booked'
                                            ? status
                                            : time,
                                        textDirection: desktopV2
                                            ? null
                                            : TextDirection.ltr,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: denseSize,
                                          height: 1.15,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (availableHeight >= 2 * denseLine + 4)
                              Text(
                                desktopV2
                                    ? (item.status == 'booked' ? time : status)
                                    : '$status · ${AgendaStrings.fixedOrder(item.reference)}',
                                textDirection:
                                    desktopV2 && item.status == 'booked'
                                    ? TextDirection.ltr
                                    : null,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: denseSize,
                                  height: 1.15,
                                ),
                              ),
                          ],
                        )
                      : showTime
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (compact)
                              Text(
                                time,
                                textDirection: TextDirection.ltr,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              )
                            else
                              Wrap(
                                spacing: SnowyUi.spaceSmall,
                                runSpacing: 4,
                                children: [
                                  Text(
                                    time,
                                    textDirection: TextDirection.ltr,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(strings.duration(item.minutes)),
                                  Text(status),
                                ],
                              ),
                            if (showDetails)
                              Text(
                                compact && !showStatus
                                    ? '$patient · $status'
                                    : patient,
                                maxLines: compact ? 1 : null,
                                overflow: compact
                                    ? TextOverflow.ellipsis
                                    : null,
                              ),
                            if (compact && showStatus)
                              Text(
                                status,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            if (!compact) Text(doctor),
                            if (!compact && item.scheduleConflict)
                              Text(strings.conflict),
                          ],
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
