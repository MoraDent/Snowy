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
  void didUpdateWidget(covariant DailyAgenda oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.weekStart == null) != (widget.weekStart == null)) {
      _showList = false;
    }
  }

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

    _TimelineGroup dailyGroup() {
      final labels = <String?, String>{
        for (final doctor in widget.doctors)
          if (widget.doctorFilter == null || doctor.id == widget.doctorFilter)
            doctor.id: strings.doctorName(doctor.name),
        for (final entry in entries)
          entry.item.doctorId: strings.doctorName(
            entry.item.doctorName ?? strings.unassigned,
          ),
      };
      final byDoctor = <String?, List<_Entry>>{};
      for (final entry in entries) {
        (byDoctor[entry.item.doctorId] ??= []).add(entry);
      }
      return _TimelineGroup(
        null,
        labels.isEmpty
            ? [_TimelineColumn('—', const [])]
            : [
                for (final label in labels.entries)
                  _TimelineColumn(label.value, byDoctor[label.key] ?? const []),
              ],
      );
    }

    final groups = dates.isEmpty
        ? [dailyGroup()]
        : [
            for (final date in dates)
              _TimelineGroup(date, [
                _TimelineColumn(
                  '',
                  byDate[dayKey(date)] ?? const [],
                  separateClusters: true,
                ),
              ]),
          ];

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
        final dayWidth =
            (constraints.maxWidth - _weekGutter(widget.desktopV2)) / 7;
        final crowded =
            dates.isNotEmpty &&
            groups.any(
              (group) => dayWidth < group.columns.single.maxLanes * 46,
            );
        final toggle = TextButton.icon(
          key: const Key('agenda-toggle-timeline'),
          onPressed: () => setState(() => _showList = !_showList),
          style: widget.desktopV2
              ? TextButton.styleFrom(minimumSize: const Size(0, 34))
              : null,
          icon: Icon(
            timeline ? Icons.view_list_outlined : Icons.view_column_outlined,
            size: widget.desktopV2 ? 16 : null,
          ),
          label: Text(timeline ? strings.showList : strings.showTimeline),
        );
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
                  toggle,
                ],
              ),
            if (wide && widget.desktopV2 && crowded)
              Align(alignment: AlignmentDirectional.centerEnd, child: toggle),
            if (timeline)
              _Timeline(
                strings: strings,
                groups: groups,
                entries: gridEntries,
                controller: _horizontal,
                appointment: (entry, height) => tile(entry, height: height),
                selectedDate: dates.isEmpty ? null : dates[widget.weekDay],
                onDaySelected: widget.onWeekDay,
                desktopV2: widget.desktopV2,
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
                  if (!crowded) toggle,
                ],
              ),
          ],
        );
      },
    );
  }
}

double _weekGutter(bool desktopV2) => desktopV2 ? 53 : 58;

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
  _TimelineColumn(
    this.label,
    List<_Entry> entries, {
    bool separateClusters = false,
  }) {
    var end = 0;
    for (final entry in entries) {
      if (blocks.isEmpty || (separateClusters && entry.start >= end)) {
        blocks.add(_TimelineBlock());
        end = 0;
      }
      final block = blocks.last;
      block.add(entry);
      end = math.max(end, entry.gridEnd);
      maxLanes = math.max(maxLanes, block.lanes.length);
    }
  }

  final String label;
  final blocks = <_TimelineBlock>[];
  int maxLanes = 0;
}

class _TimelineBlock {
  final lanes = <List<_Entry>>[];

  void add(_Entry entry) {
    final lane = lanes.indexWhere((items) => items.last.gridEnd <= entry.start);
    if (lane == -1) {
      lanes.add([entry]);
    } else {
      lanes[lane].add(entry);
    }
  }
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
  final bool desktopV2;
  final Set<String> closedDays;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final weekly = groups.first.date != null;
    final darkWeek = weekly && theme.brightness == Brightness.dark;
    final axisWidth = weekly ? _weekGutter(desktopV2) : 70.0;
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
    final minWidths = {
      for (final column in columns)
        column: math.max(202.0, 116.0 * column.maxLanes),
    };
    final total = minWidths.values.fold(axisWidth, (sum, width) => sum + width);

    return LayoutBuilder(
      key: Key(weekly ? 'agenda-week-timeline' : 'agenda-daily-timeline'),
      builder: (context, constraints) {
        final width = weekly
            ? constraints.maxWidth
            : math.max(total, constraints.maxWidth);
        final extra = (width - total) / columns.length;
        double widthOf(_TimelineColumn column) => weekly
            ? (width - axisWidth) / columns.length
            : minWidths[column]! + extra;

        final grid = SizedBox(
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
                          width: widthOf(group.columns.single),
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
                if (!weekly)
                  ColoredBox(
                    color: colors.surfaceContainerHigh,
                    child: Row(
                      children: [
                        _Header(width: axisWidth, title: strings.time),
                        for (final column in columns)
                          _Header(width: widthOf(column), title: column.label),
                      ],
                    ),
                  ),
                if (entries.isNotEmpty || weekly)
                  SizedBox(
                    height: (last - first) * scale,
                    child: Stack(
                      children: [
                        for (var minute = first; minute < last; minute += 60)
                          PositionedDirectional(
                            start: 0,
                            end: 0,
                            top: (minute - first) * scale,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                border: Border(
                                  top: BorderSide(color: colors.outlineVariant),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  start: 8,
                                  top: 4,
                                ),
                                child: Align(
                                  alignment: AlignmentDirectional.centerStart,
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
                              _timelineColumn(
                                width: widthOf(column),
                                column: column,
                                first: first,
                                scale: scale,
                                border: colors.outlineVariant,
                                background: selectedColumns.contains(column)
                                    ? colors.primary.withValues(alpha: .07)
                                    : null,
                                closed: closedColumns.contains(column),
                                weekly: weekly,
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
                                          key: const Key('agenda-week-empty'),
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
        );
        if (weekly) return grid;
        return Scrollbar(
          controller: controller,
          thumbVisibility: width > constraints.maxWidth,
          child: SingleChildScrollView(
            controller: controller,
            primary: false,
            scrollDirection: Axis.horizontal,
            child: grid,
          ),
        );
      },
    );
  }

  Widget _timelineColumn({
    required double width,
    required _TimelineColumn column,
    required int first,
    required double scale,
    required Color border,
    required Color? background,
    required bool closed,
    required bool weekly,
  }) {
    Widget place(_Entry entry, int lane, double laneWidth) {
      final gutter = weekly ? math.min(3.0, laneWidth * .12) : 3.0;
      final height = (entry.gridEnd - entry.start) * scale;
      return PositionedDirectional(
        start: lane * laneWidth + gutter,
        top: (entry.start - first) * scale,
        width: laneWidth - 2 * gutter,
        height: height,
        child: appointment(entry, height),
      );
    }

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
                  showLabel: column.blocks.isEmpty,
                  ink: border,
                ),
              ),
            for (final block in column.blocks)
              for (final (index, lane) in block.lanes.indexed)
                for (final entry in lane)
                  place(entry, index, width / block.lanes.length),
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

class _DesktopWeekCard extends StatefulWidget {
  const _DesktopWeekCard({
    required this.id,
    required this.reference,
    required this.status,
    required this.booked,
    required this.doctor,
    required this.time,
    required this.startTime,
    required this.label,
    required this.accent,
    required this.fill,
    required this.foreground,
    required this.selected,
    required this.onTap,
  });

  final String id, reference, status, doctor, time, startTime, label;
  final Color accent, fill, foreground;
  final bool booked, selected;
  final VoidCallback onTap;

  @override
  State<_DesktopWeekCard> createState() => _DesktopWeekCardState();
}

class _DesktopWeekCardState extends State<_DesktopWeekCard> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const radius = BorderRadius.all(Radius.circular(7));
    final highlighted = _focused || widget.selected;
    final cardSide = BorderSide(
      color: highlighted
          ? colors.primary
          : Color.alphaBlend(widget.accent.withValues(alpha: .19), widget.fill),
      width: highlighted ? 2 : 1,
    );
    return Semantics(
      button: true,
      selected: widget.selected,
      focusable: true,
      focused: _focused,
      label: widget.label,
      excludeSemantics: true,
      onTap: widget.onTap,
      child: Tooltip(
        message: widget.label,
        excludeFromSemantics: true,
        child: Material(
          color: widget.fill,
          shape: RoundedRectangleBorder(borderRadius: radius, side: cardSide),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.alphaBlend(
                    widget.accent.withValues(alpha: .13),
                    widget.fill,
                  ),
                  widget.fill,
                  Color.alphaBlend(
                    colors.surface.withValues(alpha: .35),
                    widget.fill,
                  ),
                ],
                stops: const [0, .44, 1],
              ),
            ),
            child: InkWell(
              key: ValueKey('agenda-open-${widget.id}'),
              onTap: widget.onTap,
              onFocusChange: (focused) => setState(() => _focused = focused),
              hoverColor: widget.accent.withValues(alpha: .16),
              focusColor: widget.accent.withValues(alpha: .16),
              child: LayoutBuilder(
                builder: (context, bounds) {
                  const fontSize = 10.5;
                  final line =
                      MediaQuery.textScalerOf(context).scale(fontSize) * 1.1;
                  final stripe = math.min(3.0, bounds.maxWidth * .3);
                  final maxLines = ((bounds.maxHeight - 1) / line).floor();
                  final fitsLabel = bounds.maxWidth >= 37 && maxLines > 0;
                  final showIcon = bounds.maxWidth >= 88 && line <= 15;
                  final canFitRange =
                      bounds.maxWidth >= (showIcon ? 96 : 75) && maxLines >= 2;
                  final narrow = bounds.maxWidth < 55;
                  final showReference = widget.booked || maxLines >= 2;

                  Widget text(
                    String value, {
                    bool bold = false,
                    TextDirection? direction,
                  }) => Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textDirection: direction,
                    style: TextStyle(
                      color: widget.foreground,
                      fontSize: fontSize,
                      height: 1.1,
                      fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
                    ),
                  );

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: stripe,
                        child: ColoredBox(color: widget.accent),
                      ),
                      if (fitsLabel)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: .5,
                            ),
                            child: Row(
                              children: [
                                if (showIcon) ...[
                                  SnowyOutlineIcon(
                                    SnowyGlyph.tooth,
                                    size: 11,
                                    color: widget.accent,
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                Expanded(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      text(
                                        narrow
                                            ? widget.startTime
                                            : showReference
                                            ? widget.reference
                                            : widget.status,
                                        bold: true,
                                        direction: narrow || showReference
                                            ? TextDirection.ltr
                                            : null,
                                      ),
                                      if (canFitRange)
                                        widget.booked
                                            ? text(
                                                widget.time,
                                                direction: TextDirection.ltr,
                                              )
                                            : text(widget.status),
                                      if (canFitRange &&
                                          maxLines >= 3 &&
                                          bounds.maxWidth >= 98)
                                        text(widget.doctor),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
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
    const denseSize = 12.0;
    final denseLine = MediaQuery.textScalerOf(context).scale(denseSize) * 1.15;
    final line = MediaQuery.textScalerOf(context).scale(14) * 1.4;
    final showTime = availableHeight >= line + 6;
    final showDetails = availableHeight >= 2 * line + 8;
    final showStatus = availableHeight >= 3 * line + 8;
    final accent = selected ? colors.primary : tint;
    final label =
        '${AgendaStrings.fixedOrder(time)} · $status · $patient · $doctor';
    if (desktopV2 && dense) {
      return _DesktopWeekCard(
        id: item.id,
        reference: item.reference,
        status: status,
        booked: item.status == 'booked',
        doctor: doctor,
        time: time,
        startTime: agendaClock(entry.originalStart),
        label: label,
        accent: tint,
        fill: Color.alphaBlend(
          (darkWeek ? tint : background).withValues(
            alpha: darkWeek ? .18 : .72,
          ),
          colors.surface,
        ),
        foreground: darkWeek ? colors.onSurface : foreground,
        selected: selected,
        onTap: onTap,
      );
    }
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
                  horizontal: 8,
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
                              Row(
                                children: [
                                  if (MediaQuery.textScalerOf(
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
                                      availableHeight < 2 * denseLine + 4 &&
                                              item.status != 'booked'
                                          ? status
                                          : time,
                                      textDirection: TextDirection.ltr,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: denseSize,
                                        height: 1.15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            if (availableHeight >= 2 * denseLine + 4)
                              Text(
                                '$status · ${AgendaStrings.fixedOrder(item.reference)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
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
