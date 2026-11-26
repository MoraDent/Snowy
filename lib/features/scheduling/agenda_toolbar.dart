import 'package:flutter/material.dart';

import '../../core/theme.dart';
import 'agenda_strings.dart';

class AgendaToolbar extends StatefulWidget {
  const AgendaToolbar({
    required this.branch,
    required this.doctor,
    required this.date,
    required this.view,
    required this.strings,
    required this.scope,
    required this.needsBranch,
    super.key,
  });

  final Widget branch;
  final Widget doctor;
  final Widget date;
  final Widget view;
  final AgendaStrings strings;
  final String? scope;
  final bool needsBranch;

  @override
  State<AgendaToolbar> createState() => _AgendaToolbarState();
}

class _AgendaToolbarState extends State<AgendaToolbar> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    const gap = SnowyUi.spaceSmall;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(gap),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            if (width >= 720) {
              return Row(
                children: [
                  Expanded(child: widget.branch),
                  const SizedBox(width: gap),
                  Expanded(child: widget.doctor),
                  const SizedBox(width: gap),
                  Expanded(child: widget.date),
                  const SizedBox(width: gap),
                  Expanded(child: widget.view),
                ],
              );
            }
            final half = width >= 265 ? (width - gap) / 2 : width;
            final expanded = _expanded || widget.needsBranch;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(width: half, child: widget.date),
                    SizedBox(width: half, child: widget.view),
                  ],
                ),
                if (!widget.needsBranch)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.scope ?? '',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      TextButton.icon(
                        key: const Key('agenda-filter-toggle'),
                        onPressed: () => setState(() => _expanded = !_expanded),
                        icon: Icon(_expanded ? Icons.expand_less : Icons.tune),
                        label: Text(widget.strings.filters),
                      ),
                    ],
                  ),
                if (expanded) ...[
                  const SizedBox(height: gap),
                  Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      SizedBox(
                        width: widget.needsBranch ? width : half,
                        child: widget.branch,
                      ),
                      if (!widget.needsBranch)
                        SizedBox(width: half, child: widget.doctor),
                    ],
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
