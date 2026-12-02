import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../core/common_widgets.dart';
import '../../core/theme.dart';
import '../patients/domain/entities/patient.dart';
import '../patients/cubit/patients_cubit.dart';
import '../patients/cubit/patients_state.dart';
import 'cubit/dashboard_cubit.dart';
import 'cubit/dashboard_state.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    required this.onSeePatients,
    required this.onPatientTap,
    super.key,
  });
  final VoidCallback onSeePatients;
  final ValueChanged<Patient> onPatientTap;

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<PatientsCubit, PatientsState>(
    builder: (context, patients) => BlocBuilder<DashboardCubit, DashboardState>(
      builder: (context, dashboard) {
        final appointments = ContentPanel(
          title: 'المواعيد التدريبية المحفوظة',
          child: dashboard.status == LoadStatus.loading
              ? const DataStateView(
                  message: 'جاري تحميل المواعيد',
                  loading: true,
                )
              : dashboard.status == LoadStatus.error
              ? DataStateView(
                  message: 'تعذّر تحميل المواعيد',
                  onRetry: context.read<DashboardCubit>().load,
                )
              : Column(
                  children: [
                    const Text(
                      'مواعيد بتاريخ ثابت للتدريب؛ لا تمثل مواعيد اليوم.',
                    ),
                    if (dashboard.appointments.isEmpty)
                      const Text('لا توجد مواعيد محفوظة'),
                    ...dashboard.appointments.map((a) {
                      final matching = patients.patients.where(
                        (p) => p.id == a.patientId,
                      );
                      if (matching.isEmpty) return const SizedBox.shrink();
                      final patient = matching.first;
                      return ListTile(
                        title: Text(patient.fullName),
                        subtitle: Text(
                          '${DateFormat('yyyy-MM-dd HH:mm').format(a.date)} • ${a.service}',
                        ),
                        trailing: const Icon(Icons.chevron_left_rounded),
                        onTap: () => onPatientTap(patient),
                      );
                    }),
                  ],
                ),
        );
        final recent = ContentPanel(
          title: 'الملفات المحفوظة',
          child: Column(
            children: [
              if (patients.patients.isEmpty) const Text('لا توجد ملفات بعد'),
              ...patients.patients
                  .take(3)
                  .map(
                    (p) => PatientRow(patient: p, onTap: () => onPatientTap(p)),
                  ),
            ],
          ),
        );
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
                    subtitle: 'دي لمحة سريعة عن عيادتك.',
                  ),
                  const SizedBox(height: 18),
                  const DemoBadge(compact: true),
                  const SizedBox(height: 22),
                  if (patients.status == LoadStatus.loading)
                    const DataStateView(
                      message: 'جاري تحميل البيانات',
                      loading: true,
                    )
                  else if (patients.status == LoadStatus.error)
                    DataStateView(
                      message: patients.error!,
                      onRetry: context.read<PatientsCubit>().load,
                    )
                  else ...[
                    LayoutBuilder(
                      builder: (context, box) {
                        final count = box.maxWidth >= 900
                            ? 4
                            : box.maxWidth >= 340
                            ? 2
                            : 1;
                        final width = (box.maxWidth - 12 * (count - 1)) / count;
                        return Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            SizedBox(
                              width: width,
                              child: DashboardStatCard(
                                title: 'المواعيد المحفوظة',
                                value:
                                    dashboard.status == LoadStatus.success ||
                                        dashboard.status == LoadStatus.empty
                                    ? '${dashboard.appointments.length}'
                                    : '—',
                                note: 'مواعيد تدريبية بتاريخ ثابت',
                                icon: Icons.calendar_month_outlined,
                                color: const Color(0xFFE7F5F2),
                              ),
                            ),
                            SizedBox(
                              width: width,
                              child: DashboardStatCard(
                                title: 'إجمالي المرضى',
                                value: '${patients.patients.length}',
                                note: 'ملفات على الجهاز الحالي',
                                icon: Icons.people_alt_outlined,
                                color: const Color(0xFFEDEBFA),
                              ),
                            ),
                            SizedBox(
                              width: width,
                              child: const DashboardStatCard(
                                title: 'تحصيلات اليوم',
                                value: '—',
                                note: 'عرض تجريبي — غير مفعّل',
                                icon: Icons.account_balance_wallet_outlined,
                                color: Color(0xFFFFF1E2),
                              ),
                            ),
                            SizedBox(
                              width: width,
                              child: const DashboardStatCard(
                                title: 'تنبيه مخزون',
                                value: '—',
                                note: 'عرض تجريبي — غير مفعّل',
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
                      builder: (context, box) => box.maxWidth < 760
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
                            ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: SnowyButton(
                      text: 'عرض كل المرضى',
                      onPressed: onSeePatients,
                      variant: SnowyButtonVariant.secondary,
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

class DashboardStatCard extends StatelessWidget {
  const DashboardStatCard({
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
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),
            Text(
              value,
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w800,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              note,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
