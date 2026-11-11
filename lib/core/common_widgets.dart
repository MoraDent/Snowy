import 'package:flutter/material.dart';

import '../data/demo_data.dart';
import 'theme.dart';

class DemoBadge extends StatelessWidget {
  const DemoBadge({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF5DF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF5E4B9)),
      ),
      child: Row(
        mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
        children: [
          const Icon(
            Icons.science_outlined,
            size: 17,
            color: Color(0xFF966B13),
          ),
          const SizedBox(width: 7),
          if (compact)
            const Text(
              'بيانات تجريبية',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF795A1A),
              ),
            )
          else
            const Expanded(
              child: Text(
                'نسخة تجريبية — بيانات تدريبية فقط',
                softWrap: true,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF795A1A),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class PageHeader extends StatelessWidget {
  const PageHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.w800,
            color: SnowyColors.ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(subtitle, style: const TextStyle(color: Color(0xFF71817F))),
      ],
    );
    final branchTag = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE7EEEC)),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.location_on_outlined, size: 17, color: SnowyColors.teal),
          SizedBox(width: 5),
          Text('فرع تجريبي'),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 430) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              heading,
              const SizedBox(height: 12),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: branchTag,
              ),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: heading),
            branchTag,
          ],
        );
      },
    );
  }
}

class ContentPanel extends StatelessWidget {
  const ContentPanel({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: SnowyColors.ink,
                    ),
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}

class PatientRow extends StatelessWidget {
  const PatientRow({
    required this.patient,
    required this.onTap,
    this.outlined = false,
  });

  final DemoPatient patient;
  final VoidCallback onTap;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final row = ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      leading: CircleAvatar(
        backgroundColor: patient.color,
        child: Text(
          patient.initials,
          style: const TextStyle(
            color: SnowyColors.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      title: Text(
        patient.name,
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          color: SnowyColors.ink,
        ),
      ),
      subtitle: Text(
        '${patient.fileNumber}  •  آخر زيارة ${patient.lastVisit}',
        style: const TextStyle(fontSize: 12, color: Color(0xFF788784)),
      ),
      trailing: const Icon(
        Icons.chevron_left_rounded,
        color: Color(0xFF9AA8A5),
      ),
      onTap: onTap,
    );
    if (!outlined) return row;
    return Card(margin: const EdgeInsets.only(bottom: 9), child: row);
  }
}
