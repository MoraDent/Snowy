import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../core/common_widgets.dart';
import '../../core/theme.dart';
import 'domain/entities/patient.dart';
import 'domain/patient_repository.dart';
import 'presentation/patient_presentation.dart';
import 'cubit/patients_cubit.dart';
import 'cubit/patients_state.dart';
import 'cubit/patient_profile_cubit.dart';
import 'cubit/patient_profile_state.dart';
import 'patient_editor_screen.dart';

class PatientsScreen extends StatefulWidget {
  const PatientsScreen({required this.onPatientTap, super.key});
  final ValueChanged<Patient> onPatientTap;
  @override
  State<PatientsScreen> createState() => _PatientsScreenState();
}

class _PatientsScreenState extends State<PatientsScreen> {
  late final TextEditingController _searchController;
  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: context.read<PatientsCubit>().state.query,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final patient = await showPatientEditor(context);
    if (mounted && patient != null)
      context.read<PatientsCubit>().saved(patient);
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<PatientsCubit, PatientsState>(
        builder: (context, state) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1040),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 28),
              children: [
                const PageHeader(
                  title: 'المرضى',
                  subtitle: 'ملفات محفوظة على الجهاز الحالي.',
                ),
                const SizedBox(height: 18),
                const DemoBadge(compact: true),
                const SizedBox(height: 18),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SnowyButton(
                    text: 'إضافة مريض',
                    icon: const Icon(Icons.person_add_alt_1),
                    onPressed:
                        state.status == LoadStatus.loading ||
                            state.status == LoadStatus.error
                        ? null
                        : _add,
                  ),
                ),
                const SizedBox(height: 14),
                SnowyTextField(
                  controller: _searchController,
                  label: 'بحث عن مريض',
                  hint: 'اكتب الاسم أو رقم الملف أو التليفون',
                  prefixIcon: const Icon(Icons.search_rounded),
                  textInputAction: TextInputAction.search,
                  onChanged: context.read<PatientsCubit>().search,
                  suffixIcon: state.query.isEmpty
                      ? null
                      : const Icon(Icons.close_rounded),
                  suffixTooltip: 'مسح البحث',
                  onSuffixPressed: () {
                    _searchController.clear();
                    context.read<PatientsCubit>().search('');
                  },
                ),
                const SizedBox(height: 14),
                if (state.status == LoadStatus.loading)
                  const DataStateView(
                    message: 'جاري تحميل المرضى',
                    loading: true,
                  )
                else if (state.status == LoadStatus.error)
                  DataStateView(
                    message: state.error!,
                    onRetry: context.read<PatientsCubit>().load,
                  )
                else ...[
                  Text(
                    '${state.results.length} ملف من ${state.patients.length}',
                    style: const TextStyle(color: Color(0xFF71817F)),
                  ),
                  const SizedBox(height: 8),
                  ...state.results.map(
                    (p) => PatientRow(
                      patient: p,
                      onTap: () => widget.onPatientTap(p),
                      outlined: true,
                    ),
                  ),
                  if (state.results.isEmpty)
                    DataStateView(
                      message: state.patients.isEmpty
                          ? 'مفيش ملفات لسه. أضف أول مريض.'
                          : 'ملقيناش نتائج. جرّب اسم أو رقم ملف تاني.',
                    ),
                ],
              ],
            ),
          ),
        ),
      );
}

class PatientProfileScreen extends StatelessWidget {
  const PatientProfileScreen({
    required this.patientId,
    required this.onBack,
    required this.backLabel,
    super.key,
  });
  final String patientId, backLabel;
  final VoidCallback onBack;
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) =>
        PatientProfileCubit(context.read<PatientRepository>(), patientId)
          ..load(),
    child: _ProfileContent(onBack: onBack, backLabel: backLabel),
  );
}

class _ProfileContent extends StatelessWidget {
  const _ProfileContent({required this.onBack, required this.backLabel});
  final VoidCallback onBack;
  final String backLabel;
  Future<void> _edit(BuildContext context, Patient patient) async {
    final updated = await showPatientEditor(context, patient: patient);
    if (!context.mounted || updated == null) return;
    context.read<PatientsCubit>().saved(updated);
    await context.read<PatientProfileCubit>().load();
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<PatientProfileCubit, PatientProfileState>(
    builder: (context, state) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: SnowyButton(
                text: backLabel,
                onPressed: onBack,
                variant: SnowyButtonVariant.secondary,
                icon: const Icon(Icons.arrow_forward_rounded),
              ),
            ),
            const DemoBadge(compact: true),
            const SizedBox(height: 16),
            if (state.status == LoadStatus.loading)
              const DataStateView(message: 'جاري تحميل الملف', loading: true)
            else if (state.status == LoadStatus.error)
              DataStateView(
                message: 'تعذّر تحميل الملف',
                onRetry: context.read<PatientProfileCubit>().load,
              )
            else if (state.patient == null)
              const DataStateView(message: 'ملف المريض غير موجود')
            else ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 29,
                        backgroundColor: state.patient!.color,
                        child: Text(state.patient!.initials),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              state.patient!.fullName,
                              style: const TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                                color: SnowyColors.ink,
                              ),
                            ),
                            Text('رقم الملف ${state.patient!.fileNumber}'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: SnowyButton(
                  text: 'تعديل بيانات المريض',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _edit(context, state.patient!),
                ),
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (context, box) {
                  final contact = ContentPanel(
                    title: 'بيانات الملف',
                    child: Column(
                      children: [
                        _InfoLine(
                          label: 'رقم التواصل',
                          value: state.patient!.phone ?? 'غير مسجل',
                        ),
                        _InfoLine(
                          label: 'تاريخ الميلاد',
                          value: state.patient!.dateOfBirth == null
                              ? 'غير مسجل'
                              : DateFormat(
                                  'yyyy-MM-dd',
                                ).format(state.patient!.dateOfBirth!),
                        ),
                        _InfoLine(
                          label: 'النوع',
                          value: switch (state.patient!.gender) {
                            PatientGender.male => 'ذكر',
                            PatientGender.female => 'أنثى',
                            null => 'غير محدد',
                          },
                        ),
                        _InfoLine(
                          label: 'العنوان',
                          value: state.patient!.address ?? 'غير مسجل',
                        ),
                        _InfoLine(
                          label: 'حالة الملف',
                          value: state.patient!.isArchived ? 'مؤرشف' : 'نشط',
                        ),
                      ],
                    ),
                  );
                  const treatment = ContentPanel(
                    title: 'خطة العلاج',
                    child: Text(
                      'لا توجد خطة علاج محفوظة. إدارة العلاج خارج نطاق النسخة الحالية.',
                    ),
                  );
                  return box.maxWidth < 670
                      ? Column(
                          children: [
                            contact,
                            const SizedBox(height: 14),
                            treatment,
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: contact),
                            const SizedBox(width: 14),
                            const Expanded(child: treatment),
                          ],
                        );
                },
              ),
              const SizedBox(height: 14),
              ContentPanel(
                title: 'الزيارات المحفوظة',
                child: Column(
                  children: [
                    if (state.visits.isEmpty)
                      const Text('لا توجد زيارات محفوظة لهذا المريض.'),
                    ...state.visits.map(
                      (v) => ListTile(
                        title: Text(v.title),
                        subtitle: Text(DateFormat('yyyy-MM-dd').format(v.date)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(label, style: const TextStyle(color: Color(0xFF71817F))),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}
