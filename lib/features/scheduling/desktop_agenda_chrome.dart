import 'package:flutter/material.dart';

import '../../core/snowy_desktop.dart';
import 'agenda_strings.dart';

/// Desktop Weekly V2 groups the title with the filters, then dates with views.
class DesktopAgendaHeader extends StatelessWidget {
  const DesktopAgendaHeader({
    required this.title,
    required this.section,
    required this.filters,
    required this.dates,
    required this.views,
    super.key,
  });

  final String title, section;
  final List<Widget> filters;
  final Widget dates, views;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          section,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Semantics(
          header: true,
          child: Text(
            title,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            heading,
            Wrap(spacing: 8, runSpacing: 6, children: filters),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [dates, views],
        ),
      ],
    );
  }
}

class DesktopAgendaTopBar extends StatelessWidget
    implements PreferredSizeWidget {
  const DesktopAgendaTopBar({
    required this.strings,
    required this.search,
    required this.canSearch,
    required this.onBack,
    required this.onSettings,
    required this.role,
    super.key,
  });

  final AgendaStrings strings;
  final TextEditingController search;
  final bool canSearch;
  final VoidCallback? onBack;
  final VoidCallback onSettings;
  final String role;

  @override
  Size get preferredSize => const Size.fromHeight(61);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        gradient: dark ? SnowyDesktop.chrome : null,
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 16, 0),
          child: Row(
            children: [
              SizedBox(
                width: SnowyDesktop.railWidth - 12,
                child: Row(
                  children: [
                    if (onBack case final back?)
                      BackButton(onPressed: back)
                    else
                      const SizedBox(width: 48),
                    const SizedBox(
                      width: 27,
                      height: 25,
                      child: CustomPaint(painter: SnowyMark()),
                    ),
                    const SizedBox(width: 7),
                    const Flexible(
                      child: Text(
                        'Snowy',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 368),
                    child: DesktopAgendaSearch(
                      strings: strings,
                      controller: search,
                      enabled: canSearch,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              TextButton.icon(
                key: const Key('agenda-session-menu'),
                onPressed: onSettings,
                icon: CircleAvatar(
                  radius: 15,
                  backgroundColor: colors.surfaceContainerHigh,
                  child: Icon(
                    Icons.person_outline,
                    size: 18,
                    color: colors.onSurface,
                  ),
                ),
                label: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(role, style: theme.textTheme.labelLarge),
                    Text(
                      strings.trainingOnly,
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DesktopAgendaFilter extends StatelessWidget {
  const DesktopAgendaFilter({
    required this.label,
    required this.selection,
    required this.icon,
    required this.options,
    required this.onSelected,
    required this.width,
    super.key,
  });

  final String label, selection;
  final SnowyGlyph icon;
  final List<(String, String)> options;
  final ValueChanged<String>? onSelected;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: DesktopAgendaControl(
        child: PopupMenuButton<String>(
          tooltip: label,
          enabled: onSelected != null,
          onSelected: onSelected,
          itemBuilder: (context) => [
            for (final (id, text) in options)
              PopupMenuItem(value: id, child: Text(text)),
          ],
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 34),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              child: Row(
                children: [
                  SnowyOutlineIcon(icon, size: 15),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Tooltip(
                      message: selection,
                      child: Text(
                        selection,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ),
                  ),
                  const Icon(Icons.expand_more, size: 14),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DesktopAgendaControl extends StatelessWidget {
  const DesktopAgendaControl({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(9);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        gradient: theme.brightness == Brightness.dark
            ? SnowyDesktop.fieldGradient
            : null,
        borderRadius: radius,
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: radius,
        child: child,
      ),
    );
  }
}

class DesktopAgendaViews extends StatelessWidget {
  const DesktopAgendaViews({
    required this.strings,
    required this.days,
    required this.onChange,
    super.key,
  });
  final AgendaStrings strings;
  final int days;
  final ValueChanged<int>? onChange;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return DesktopAgendaControl(
      child: SegmentedButton<int>(
        key: const Key('agenda-view-segments'),
        showSelectedIcon: false,
        segments: [
          ButtonSegment(value: 1, label: Text(strings.english ? 'Day' : 'يوم')),
          ButtonSegment(
            value: 7,
            label: Text(strings.english ? 'Week' : 'أسبوع'),
          ),
          ButtonSegment(
            value: 30,
            enabled: false,
            tooltip: strings.english
                ? 'Month view is unavailable'
                : 'العرض الشهري غير متاح',
            label: Text(strings.english ? 'Month' : 'شهر'),
          ),
        ],
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(62, 36)),
          textStyle: WidgetStatePropertyAll(theme.textTheme.labelMedium),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 9),
          ),
          visualDensity: VisualDensity.compact,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          side: WidgetStatePropertyAll(
            BorderSide(color: colors.outlineVariant),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? (dark ? const Color(0xff0a664f) : colors.primaryContainer)
                : Colors.transparent,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => switch (states) {
              _ when states.contains(WidgetState.disabled) =>
                colors.onSurfaceVariant.withValues(alpha: .62),
              _ when states.contains(WidgetState.selected) =>
                dark ? Colors.white : colors.onPrimaryContainer,
              _ => colors.onSurface,
            },
          ),
          overlayColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.focused)
                ? colors.primary.withValues(alpha: .28)
                : null,
          ),
        ),
        selected: {days},
        onSelectionChanged: onChange == null
            ? null
            : (value) => onChange?.call(value.single),
      ),
    );
  }
}

class DesktopAgendaSearch extends StatelessWidget {
  const DesktopAgendaSearch({
    required this.strings,
    required this.controller,
    required this.enabled,
    super.key,
  });

  final AgendaStrings strings;
  final TextEditingController controller;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return TextField(
      key: const Key('agenda-local-search'),
      controller: controller,
      enabled: enabled,
      style: theme.textTheme.bodySmall,
      decoration: InputDecoration(
        hintText: strings.searchReferences,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(11)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
        prefixIcon: const Padding(
          padding: EdgeInsets.all(12),
          child: SnowyOutlineIcon(SnowyGlyph.search),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 38),
        filled: true,
        fillColor: colors.surfaceContainerHigh,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
      ),
    );
  }
}
