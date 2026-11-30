import 'package:flutter/material.dart';

import '../../core/snowy_desktop.dart';
import '../../core/theme.dart';

class SchedulingNavigation extends StatelessWidget {
  const SchedulingNavigation({
    required this.selected,
    required this.onSelected,
    required this.english,
    this.sidebar = false,
    this.branchName,
    this.desktopV2 = false,
    this.showSchedules = true,
    super.key,
  });

  final int selected;
  final ValueChanged<int>? onSelected;
  final bool english;
  final bool sidebar;
  final String? branchName;
  final bool desktopV2;
  final bool showSchedules;

  @override
  Widget build(BuildContext context) {
    final agenda = desktopV2
        ? (english ? 'Appointments' : 'المواعيد')
        : (english ? 'Agenda' : 'الأجندة');
    final schedules = english ? 'Doctor schedules' : 'جدول الطبيب';
    return Directionality(
      textDirection: english ? TextDirection.ltr : TextDirection.rtl,
      child: sidebar
          ? _Sidebar(
              agenda: agenda,
              schedules: showSchedules ? schedules : null,
              selected: selected,
              onSelected: onSelected,
              english: english,
              branchName: branchName,
              desktopV2: desktopV2,
            )
          : Wrap(
              spacing: SnowyUi.spaceSmall,
              runSpacing: SnowyUi.spaceSmall,
              children: [
                for (final (index, label) in [
                  agenda,
                  if (showSchedules) schedules,
                ].indexed)
                  ChoiceChip(
                    label: Text(label),
                    selected: selected == index,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: onSelected == null
                        ? null
                        : (_) => onSelected?.call(index),
                  ),
              ],
            ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.agenda,
    required this.schedules,
    required this.selected,
    required this.onSelected,
    required this.english,
    required this.branchName,
    required this.desktopV2,
  });

  final String agenda;
  final String? schedules;
  final int selected;
  final ValueChanged<int>? onSelected;
  final bool english;
  final String? branchName;
  final bool desktopV2;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return SizedBox(
      width: desktopV2 ? SnowyDesktop.railWidth : SnowyUi.sidebarWidth,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          gradient: dark ? SnowyDesktop.rail : null,
          border: BorderDirectional(
            end: BorderSide(color: colors.outlineVariant),
          ),
        ),
        child: Stack(
          children: [
            if (dark)
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 84,
                child: CustomPaint(painter: SnowyRailAccent()),
              ),
            ListView(
              padding: EdgeInsets.all(desktopV2 ? 11 : SnowyUi.spaceLarge),
              children: [
                if (!desktopV2)
                  Text(
                    english ? 'Scheduling' : 'الجدولة',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                if (!desktopV2) const SizedBox(height: SnowyUi.spaceMedium),
                for (final (index, label) in [agenda, ?schedules].indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: SnowyUi.spaceSmall),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(
                          SnowyUi.spaceMedium,
                        ),
                        gradient: dark && selected == index
                            ? SnowyDesktop.selection
                            : null,
                        border: dark && selected == index
                            ? Border.all(color: const Color(0xff2c725e))
                            : null,
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: ListTile(
                          minTileHeight: desktopV2 ? 39 : SnowyUi.controlHeight,
                          minVerticalPadding: desktopV2 ? 3 : null,
                          visualDensity: desktopV2
                              ? VisualDensity.compact
                              : null,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: SnowyUi.spaceSmall,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              SnowyUi.spaceMedium,
                            ),
                          ),
                          leading: SnowyOutlineIcon(
                            index == 0 ? SnowyGlyph.calendar : SnowyGlyph.tooth,
                            color: selected == index && dark
                                ? SnowyDesktop.mint
                                : null,
                            size: 19,
                          ),
                          title: Text(
                            label,
                            style: desktopV2 ? theme.textTheme.bodySmall : null,
                          ),
                          selected: selected == index,
                          selectedTileColor: dark
                              ? null
                              : colors.secondaryContainer,
                          selectedColor: dark
                              ? colors.onSurface
                              : colors.onSecondaryContainer,
                          enabled: onSelected != null,
                          onTap: onSelected == null
                              ? null
                              : () => onSelected?.call(index),
                        ),
                      ),
                    ),
                  ),
                if (!desktopV2 && branchName != null)
                  Padding(
                    padding: const EdgeInsets.only(top: SnowyUi.spaceLarge),
                    child: Card(
                      color: dark ? colors.surfaceContainer : null,
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(SnowyUi.spaceMedium),
                        child: Row(
                          children: [
                            const SnowyOutlineIcon(
                              SnowyGlyph.building,
                              size: 20,
                            ),
                            const SizedBox(width: SnowyUi.spaceSmall),
                            Expanded(child: Text(branchName ?? '')),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (desktopV2 && branchName != null)
              PositionedDirectional(
                start: 11,
                end: 11,
                bottom: 95,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: colors.outlineVariant),
                    color: colors.surfaceContainer,
                    gradient: dark ? SnowyDesktop.selection : null,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Row(
                      children: [
                        const SnowyOutlineIcon(SnowyGlyph.building, size: 19),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            branchName ?? '',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
