import 'package:flutter/material.dart';

import 'agenda_strings.dart';
import 'scheduling_repository.dart';

class ArrivedPatientQueue extends StatelessWidget {
  const ArrivedPatientQueue({
    required this.items,
    required this.strings,
    required this.onOpen,
    super.key,
  });

  final List<AgendaItem> items;
  final AgendaStrings strings;
  final ValueChanged<AgendaItem> onOpen;

  @override
  Widget build(BuildContext context) {
    final arrived = items.where((item) => item.status == 'arrived').toList();
    return ExpansionTile(
      key: const Key('agenda-arrived-queue'),
      leading: const Icon(Icons.groups_outlined),
      title: Text(
        strings.english
            ? 'Waiting patients (${arrived.length})'
            : 'المرضى في الانتظار (${arrived.length})',
      ),
      children: [
        if (arrived.isEmpty)
          ListTile(
            title: Text(
              strings.english
                  ? 'No arrivals in the selected agenda.'
                  : 'مفيش وصول مسجّل في الأجندة المختارة.',
            ),
          ),
        for (final item in arrived)
          ListTile(
            key: ValueKey('queue-open-${item.id}'),
            title: Text(strings.reference(item.reference)),
            subtitle: Text(
              [
                strings.doctorName(item.doctorName ?? strings.unassigned),
                MaterialLocalizations.of(context).formatShortDate(item.start),
                MaterialLocalizations.of(
                  context,
                ).formatTimeOfDay(TimeOfDay.fromDateTime(item.start)),
              ].join(' · '),
            ),
            onTap: () => onOpen(item),
          ),
      ],
    );
  }
}
