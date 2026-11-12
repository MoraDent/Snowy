import 'package:flutter/material.dart';

import '../../core/common_widgets.dart';
import '../../core/theme.dart';
import '../../core/widgets/snowy_button.dart';
import '../../data/demo_data.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    required this.onSeePatients,
    required this.onPatientTap,
    super.key,
  });

  final VoidCallback onSeePatients;
  final ValueChanged<DemoPatient> onPatientTap;

  @override
  Widget build(BuildContext context) {
    final horizontalPadding = MediaQuery.sizeOf(context).width < 600
        ? 16.0
        : 28.0;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        22,
        horizontalPadding,
        28,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PageHeader(
                title: 'صباح الخير 👋',
                subtitle: 'دي لمحة سريعة عن عيادتك اليوم.',
              ),
              const SizedBox(height: 18),
              const DemoBadge(compact: true),
              const SizedBox(height: 22),
              LayoutBuilder(
                builder: (context, box) {
                  final count = box.maxWidth >= 900
                      ? 4
                      : box.maxWidth >= 340
                      ? 2
                      : 1;
                  const gap = 12.0;
                  final width = (box.maxWidth - gap * (count - 1)) / count;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      SizedBox(
                        width: width,
                        child: const _StatCard(
                          title: 'مواعيد النهارده',
                          value: '٨',
                          note: '٢ محتاجين تأكيد',
                          icon: Icons.calendar_month_outlined,
                          color: Color(0xFFE7F5F2),
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: const _StatCard(
                          title: 'إجمالي المرضى',
                          value: '١٢٤',
                          note: '٣ ملفات جديدة',
                          icon: Icons.people_alt_outlined,
                          color: Color(0xFFEDEBFA),
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: const _StatCard(
                          title: 'تحصيلات اليوم',
                          value: '٤٬٨٥٠ ج.م',
                          note: 'بيانات تدريبية',
                          icon: Icons.account_balance_wallet_outlined,
                          color: Color(0xFFFFF1E2),
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: const _StatCard(
                          title: 'تنبيه مخزون',
                          value: '٣ أصناف',
                          note: 'قربت تخلص',
                          icon: Icons.inventory_2_outlined,
                          color: Color(0xFFFFE9E8),
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 26),
              LayoutBuilder(
                builder: (context, box) {
                  final narrow = box.maxWidth < 760;
                  final appointments = _AppointmentsCard(
                    onPatientTap: onPatientTap,
                  );
                  final recent = _RecentPatientsCard(
                    onPatientTap: onPatientTap,
                  );
                  return narrow
                      ? Column(
                          children: [
                            appointments,
                            const SizedBox(height: 16),
                            recent,
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 6, child: appointments),
                            const SizedBox(width: 16),
                            Expanded(flex: 5, child: recent),
                          ],
                        );
                },
              ),
              const SizedBox(height: 18),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: SnowyButton(
                  variant: SnowyButtonVariant.secondary,
                  onPressed: onSeePatients,
                  icon: const Icon(Icons.arrow_back_rounded),
                  text: 'عرض كل المرضى',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.note,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final String note;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: SnowyColors.teal, size: 20),
                ),
                const Spacer(),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF687A77),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),
            Text(
              value,
              style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w800,
                color: SnowyColors.ink,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              note,
              style: const TextStyle(fontSize: 12, color: Color(0xFF7E8D8A)),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppointmentsCard extends StatelessWidget {
  const _AppointmentsCard({required this.onPatientTap});

  final ValueChanged<DemoPatient> onPatientTap;

  @override
  Widget build(BuildContext context) {
    return ContentPanel(
      title: 'مواعيد النهارده',
      trailing: const Text('اليوم', style: TextStyle(color: Color(0xFF71817F))),
      child: Column(
        children: [
          _AppointmentRow(
            time: '١٠:٠٠ ص',
            patient: demoPatients[0].name,
            service: 'متابعة تنظيف',
            color: const Color(0xFF138A83),
            onTap: () => onPatientTap(demoPatients[0]),
          ),
          const Divider(height: 1),
          _AppointmentRow(
            time: '١١:٣٠ ص',
            patient: demoPatients[1].name,
            service: 'كشف ومراجعة',
            color: const Color(0xFFE2A03B),
            onTap: () => onPatientTap(demoPatients[1]),
          ),
          const Divider(height: 1),
          _AppointmentRow(
            time: '١:٠٠ م',
            patient: demoPatients[2].name,
            service: 'جلسة علاج',
            color: const Color(0xFF8272C8),
            onTap: () => onPatientTap(demoPatients[2]),
          ),
        ],
      ),
    );
  }
}

class _AppointmentRow extends StatelessWidget {
  const _AppointmentRow({
    required this.time,
    required this.patient,
    required this.service,
    required this.color,
    required this.onTap,
  });

  final String time;
  final String patient;
  final String service;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Row(
            children: [
              Container(
                width: 3,
                height: 38,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 68,
                child: Text(
                  time,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: SnowyColors.ink,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      patient,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: SnowyColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      service,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF788784),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_left_rounded, color: Color(0xFF9AA8A5)),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentPatientsCard extends StatelessWidget {
  const _RecentPatientsCard({required this.onPatientTap});

  final ValueChanged<DemoPatient> onPatientTap;

  @override
  Widget build(BuildContext context) {
    return ContentPanel(
      title: 'ملفات اتفتحت مؤخرًا',
      child: Column(
        children: demoPatients.take(3).map((patient) {
          return PatientRow(
            patient: patient,
            onTap: () => onPatientTap(patient),
          );
        }).toList(),
      ),
    );
  }
}
