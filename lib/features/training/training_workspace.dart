import '../scheduling/scheduling_repository.dart';
import '../scheduling/scheduling_screen.dart';
import '../appointments/appointment_repository.dart';
import '../appointments/appointment_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/common_widgets.dart';
import 'cubit/training_cubit.dart';
import 'training_session_controls.dart';
import '../registration/domain/registration_repository.dart';
import '../registration/registration_screen.dart';
import '../administrative_profile/domain/administrative_profile_repository.dart';
import '../administrative_profile/administrative_profile_screen.dart';

class TrainingWorkspace extends StatelessWidget {
  const TrainingWorkspace({
    required this.repository,
    required this.legacyWorkspace,
    this.allowLegacyAccess = false,
    this.appointments,
    this.scheduling,
    super.key,
  });
  final TrainingRepository repository;
  final AppointmentRepository? appointments;
  final DoctorSchedulingRepository? scheduling;
  final Widget legacyWorkspace;
  final bool allowLegacyAccess;
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => TrainingCubit(repository)..load(),
    child: BlocBuilder<TrainingCubit, TrainingState>(
      builder: (context, state) {
        if (state.status == TrainingStatus.ready)
          return BlocProvider(
            create: (_) => CandidateSearchCubit(repository)..search(''),
            child: _LocalSearch(
              branch: state.selected!,
              appointments: appointments,
              scheduling: scheduling,
              legacyWorkspace: legacyWorkspace,
              allowLegacyAccess: allowLegacyAccess,
              administrativeProfiles:
                  repository is AdministrativeProfileRepository
                  ? repository as AdministrativeProfileRepository
                  : null,
              registration: repository is RegistrationRepository
                  ? repository as RegistrationRepository
                  : null,
            ),
          );
        return Scaffold(
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(24),
                  children: [
                    const Text(
                      'Snowy — تدريب محلي فقط',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'قاعدة تدريب منفصلة. لا يتم فتح قاعدة العيادة الحالية. الاختيار ليس تسجيل دخول أو صلاحية إنتاجية.',
                    ),
                    const SizedBox(height: 16),
                    if (state.status == TrainingStatus.loading)
                      const DataStateView(
                        message: 'جاري فتح بيانات التدريب',
                        loading: true,
                      ),
                    if (state.status == TrainingStatus.error)
                      DataStateView(
                        message: state.error!,
                        onRetry: context.read<TrainingCubit>().load,
                      ),
                    if (state.status == TrainingStatus.chooseBranch) ...[
                      const Text(
                        'اختار سياق التدريب المحلي. الاختيار هيفضل محفوظ بعد إعادة التشغيل.',
                      ),
                      for (final branch in state.branches)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: OutlinedButton(
                            onPressed: () =>
                                context.read<TrainingCubit>().select(branch),
                            child: Text(
                              '${branch.organizationName} — ${branch.name}',
                            ),
                          ),
                        ),
                      if (state.branches.isEmpty)
                        const Text(
                          'لا يوجد فرع تدريب متاح. لم يتم افتراض فرع للمرضى الحاليين.',
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _LocalSearch extends StatefulWidget {
  const _LocalSearch({
    required this.branch,
    required this.legacyWorkspace,
    required this.allowLegacyAccess,
    this.registration,
    this.administrativeProfiles,
    this.appointments,
    this.scheduling,
  });
  final TrainingBranch branch;
  final AppointmentRepository? appointments;
  final DoctorSchedulingRepository? scheduling;
  final RegistrationRepository? registration;
  final AdministrativeProfileRepository? administrativeProfiles;
  final Widget legacyWorkspace;
  final bool allowLegacyAccess;
  @override
  State<_LocalSearch> createState() => _LocalSearchState();
}

class _LocalSearchState extends State<_LocalSearch> {
  final _controller = TextEditingController();
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _openTrainingManagement() async {
    if (!widget.allowLegacyAccess) return;
    final proceed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إدارة بيانات التدريب الكاملة'),
        content: const SingleChildScrollView(
          child: Text(
            'المسار القديم يعرض بيانات المريض الكاملة والزيارات التدريبية ويسمح بالتعديل. بيانات صناعية فقط؛ لا توجد صلاحيات إنتاجية أو تحقق هوية. فتحه لا يؤكد أي تطابق من نتائج البحث.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('فتح الإدارة التدريبية'),
          ),
        ],
      ),
    );
    if (!mounted || proceed != true) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                MaterialBanner(
                  content: Text(
                    'تدريب فقط — ${widget.branch.name} — بيانات كاملة؛ لا توجد صلاحيات إنتاجية',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('رجوع للبحث المحدود'),
                    ),
                  ],
                ),
                Expanded(child: widget.legacyWorkspace),
              ],
            ),
          ),
        ),
      ),
    );
    if (mounted)
      await context.read<CandidateSearchCubit>().search(_controller.text);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'بحث محلي محدود — تدريب فقط',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              TrainingSessionControls(
                context.read<CandidateSearchCubit>().repository,
              ),
              Text('${widget.branch.organizationName} — ${widget.branch.name}'),
              const Text(
                'اختيار محفوظ محليًا؛ ليس مصادقة مركزية أو منح صلاحية. لا ينسب المرضى القدامى لهذا الفرع.',
              ),
              const SizedBox(height: 12),
              const Text(
                'تغطية الجهاز المحلي فقط — LOCAL COVERAGE ONLY',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const Text(
                'يشمل ملفات محلية ذات منشأ غير معروف. عدم ظهور نتيجة لا يعني أن المريض غير موجود في فرع آخر. لا يوجد اتصال مركزي أو مزامنة.',
              ),
              if (widget.scheduling?.grants.agenda == true ||
                  widget.scheduling?.grants.manage == true)
                OutlinedButton(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => SchedulingScreen(
                        repository: widget.scheduling!,
                        canStartBooking: () =>
                            widget.appointments?.canBook == true,
                      ),
                    ),
                  ),
                  child: const Text(
                    'أجندة الأطباء وجداول العمل — صلاحيات مستقلة',
                  ),
                ),
              if (widget.registration != null)
                RegistrationActions(widget.registration!),
              const SizedBox(height: 16),
              SnowyTextField(
                controller: _controller,
                label: 'بحث محدود عن تطابق محتمل',
                hint: 'الاسم أو رقم الملف أو التليفون',
                prefixIcon: const Icon(Icons.search),
                onChanged: context.read<CandidateSearchCubit>().search,
              ),
              const SizedBox(height: 12),
              BlocBuilder<CandidateSearchCubit, CandidateState>(
                builder: (context, state) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (state.status == CandidateStatus.loading)
                      const DataStateView(
                        message: 'جاري البحث المحلي',
                        loading: true,
                      ),
                    if (state.status == CandidateStatus.restricted)
                      DataStateView(
                        message:
                            'تم حجب نتائج البحث والاختيار بعد تغيّر الصلاحية أو السياق.',
                        onRetry: () => context
                            .read<CandidateSearchCubit>()
                            .search(_controller.text),
                      ),
                    if (state.status == CandidateStatus.error)
                      DataStateView(
                        message: 'تعذّر البحث المحلي. جرّب تاني.',
                        onRetry: () => context
                            .read<CandidateSearchCubit>()
                            .search(_controller.text),
                      ),
                    if (state.status == CandidateStatus.ready &&
                        state.results.isEmpty)
                      const Text(
                        'لا توجد نتائج على الجهاز الحالي؛ الوجود في الفروع الأخرى غير معروف.',
                      ),
                    for (final candidate in state.results)
                      Card(
                        child: ListTile(
                          title: Text(candidate.name),
                          subtitle: Text(
                            '${candidate.reference}\nسنة الميلاد: ${candidate.birthYear ?? 'غير متاحة'}\nآخر ٤ أرقام تليفون: ${candidate.phoneLastFour ?? 'غير متاحة'}',
                          ),
                          isThreeLine: true,
                          onTap: () => context
                              .read<CandidateSearchCubit>()
                              .choose(candidate),
                        ),
                      ),
                    if (state.selected != null)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'تطابق محتمل مختار: ${state.selected!.name} — ${state.selected!.reference}',
                              ),
                              const Text(
                                'الاختيار لا يؤكد الهوية ولا يفتح ملفًا. تأكيد الهوية غير منفّذ لحين اعتماد معايير الأدلة والصلاحيات. لا دمج أو ربط أو تسجيل مركزي.',
                              ),
                              if (widget.appointments?.canBook == true)
                                OutlinedButton(
                                  onPressed: () =>
                                      Navigator.of(context).push<void>(
                                        MaterialPageRoute(
                                          builder: (_) => AppointmentScreen(
                                            repository: widget.appointments!,
                                            reference:
                                                state.selected!.reference,
                                          ),
                                        ),
                                      ),
                                  child: const Text(
                                    'طلب حجز موعد — فحص أهلية مستقل',
                                  ),
                                ),
                              if (widget.administrativeProfiles != null)
                                OutlinedButton(
                                  onPressed: () =>
                                      Navigator.of(context).push<void>(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              AdministrativeProfileScreen(
                                                repository: widget
                                                    .administrativeProfiles!,
                                                reference:
                                                    state.selected!.reference,
                                              ),
                                        ),
                                      ),
                                  child: const Text(
                                    'طلب عرض الملف الإداري — صلاحية مستقلة',
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              OutlinedButton(
                onPressed: widget.allowLegacyAccess
                    ? _openTrainingManagement
                    : null,
                child: const Text(
                  'إدارة بيانات التدريب الكاملة — المسار السابق',
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
