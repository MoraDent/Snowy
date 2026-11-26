import '../scheduling/scheduling_repository.dart';
import '../scheduling/sqlite_scheduling_repository.dart';
import '../scheduling/doctor_appointment_adapter.dart';
import '../scheduling/scheduling_screen.dart';
import '../training/domain/training_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/local_database.dart';
import '../../core/common_widgets.dart';
import '../patients/domain/entities/patient.dart';
import '../training/training_workspace.dart';
import '../training/training_session_controls.dart';
import 'data/sqlite_registration_repository.dart';
import 'domain/registration_repository.dart';
import 'cubit/registration_cubit.dart';

class RegistrationHost extends StatelessWidget {
  const RegistrationHost({required this.store, super.key});
  final LocalDatabase store;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 650),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(24),
            children: [
              const Text(
                'Snowy M2.2 — TRAINING ONLY',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              const Text(
                'قاعدة التدريب المعزولة: snowy-training-m12.sqlite. بيانات التدريب المحفوظة مستمرة؛ ملفات M1.1 والعيادة السابقة لا يتم فتحها. لا توجد مصادقة أو صلاحيات إنتاجية. اختيار الشخصية يغيّر صلاحيات المحاكاة فقط.',
              ),
              for (final role in const {
                'reception': 'موظف تسجيل تدريبي',
                'reviewer': 'مراجع تدريبي',
                'alternate': 'مراجع بديل بنفس صلاحية التدريب',
                'observer': 'بحث فقط',
                'admin-reader': 'قراءة إدارية فقط — شخصية تدريب',
                'untrusted': 'مستخدم بدون صلاحية',
              }.entries)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) {
                          final access = SqliteRegistrationRepository(
                            store,
                            actorId: role.key,
                          );
                          final grants = role.key == 'reception'
                              ? SchedulingGrants(
                                  actorId: role.key,
                                  branches: {
                                    'training-branch',
                                    'training-branch-b',
                                  },
                                  agenda: true,
                                  book: true,
                                  cancel: true,
                                  reschedule: true,
                                )
                              : SchedulingGrants();
                          final scheduling = SqliteSchedulingRepository(
                            store,
                            access.trainingSession,
                            grants: grants,
                          );
                          return TrainingWorkspace(
                            repository: access,
                            appointments: DoctorAppointmentAdapter(
                              scheduling,
                              'training-branch',
                            ),
                            scheduling: scheduling,
                            legacyWorkspace: const SizedBox(),
                          );
                        },
                      ),
                    ),
                    child: Text(role.value),
                  ),
                ),
              for (final persona in const [
                'clinician',
                'manager',
                'manager-without-grants',
              ])
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) {
                          final actor = persona == 'clinician'
                              ? 'training-clinician'
                              : 'training-manager';
                          final session = TrainingSession(actor);
                          // Explicit fixture grants, never inferred by repository role name.
                          final grants = persona == 'manager-without-grants'
                              ? SchedulingGrants()
                              : SchedulingGrants(
                                  actorId: actor,
                                  branches: {
                                    'training-branch',
                                    'training-branch-b',
                                  },
                                  agenda: true,
                                  manage: persona == 'manager',
                                  cancel: persona == 'manager',
                                  reschedule: true,
                                );
                          return SchedulingScreen(
                            repository: SqliteSchedulingRepository(
                              store,
                              session,
                              grants: grants,
                            ),
                          );
                        },
                      ),
                    ),
                    child: Text(
                      persona == 'clinician'
                          ? 'طبيب تدريب — منحة أجندة ونقل فقط'
                          : persona == 'manager'
                          ? 'مدير فرع تدريب — منح أجندة وجداول وإلغاء ونقل'
                          : 'مدير فرع تدريب — بدون أي منحة',
                    ),
                  ),
                ),
              const Text(
                'منح الجدولة أعلاه صريحة للمحاكاة فقط؛ لا مصادقة أو إذن طبي/مالي. اسم الوظيفة لا يمنح الصلاحيات.',
              ),
              const SizedBox(height: 16),
              const Text(
                'الربط وتصحيح الهوية وربط سجلات الطوارئ غير متاحة. لا دمج أو قبول مركزي أو وصول طبي/مالي.',
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class RegistrationActions extends StatelessWidget {
  const RegistrationActions(this.repository, {super.key});
  final RegistrationRepository repository;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('شخصية التدريب: ${repository.actorId} — ليست هوية مستخدم موثّقة'),
      if (repository.canRegister)
        OutlinedButton(
          onPressed: () => Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) => RegistrationScreen(repository: repository),
            ),
          ),
          child: const Text('تسجيل تدريبي وعملياتي المحفوظة'),
        ),
      if (repository.canReview)
        OutlinedButton(
          onPressed: () => Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) => RegistrationScreen(repository: repository),
            ),
          ),
          child: const Text('طلبات مراجعة الهوية التدريبية'),
        ),
      const Text(
        'غير متاح: ربط هوية / ربط سجل طوارئ / تصحيح هوية / بيانات طبية أو مالية',
      ),
    ],
  );
}

class RegistrationScreen extends StatelessWidget {
  const RegistrationScreen({required this.repository, super.key});
  final RegistrationRepository repository;
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => RegistrationCubit(repository)..load(),
    child: _RegistrationContent(repository),
  );
}

class _RegistrationContent extends StatefulWidget {
  const _RegistrationContent(this.repository);
  final RegistrationRepository repository;
  @override
  State<_RegistrationContent> createState() => _RegistrationContentState();
}

class _RegistrationContentState extends State<_RegistrationContent> {
  final _scroll = ScrollController();
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  TrainingEvidenceFixture? _fixture;
  bool _dirty = false, _allowPop = false, _asking = false;
  Future<void> _close() async {
    final phase = context.read<RegistrationCubit>().state.phase;
    if (_asking ||
        phase == RegistrationPhase.saving ||
        phase == RegistrationPhase.loading ||
        phase == RegistrationPhase.unknown)
      return;
    _asking = true;
    final discard =
        !(_dirty && context.read<RegistrationCubit>().state.current == null) ||
        await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('تغييرات غير محفوظة'),
                content: const Text(
                  'تجاهل مدخلات التدريب غير المرسلة؟ الطلبات المحفوظة ستظل موجودة.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('كمّل التعديل'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('تجاهل التغييرات'),
                  ),
                ],
              ),
            ) ==
            true;
    _asking = false;
    if (!mounted || !discard) return;
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  Patient? get _initial {
    final fixture = _fixture;
    if (fixture == null) return null;
    return Patient(
      id: 'unsaved-synthetic-form',
      fileNumber: 'غير محفوظ',
      fullName: fixture.input.fullName,
      phone: fixture.input.phone,
      dateOfBirth: fixture.input.dateOfBirth,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
  }

  Future<void> _showAudit(RegistrationView operation) async {
    // Reads/writes stay in Cubit: audit data is loaded before presentation.
    await context.read<RegistrationCubit>().loadAudit(operation.id);
    if (!mounted) return;
    final state = context.read<RegistrationCubit>().state;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('سجل تدقيق التدريب'),
        content: SingleChildScrollView(
          child: Text(
            state.auditEntries
                .map((e) => '${e.at}\n${e.actor}: ${e.action} — ${e.reason}')
                .join('\n\n'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocConsumer<RegistrationCubit, RegistrationState>(
    listener: (context, state) {
      if (state.phase == RegistrationPhase.unknown ||
          (state.phase == RegistrationPhase.ready && state.current != null)) {
        FocusManager.instance.primaryFocus?.unfocus();
        if (_scroll.hasClients)
          _scroll.animateTo(
            0,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          );
      }
    },
    builder: (context, state) {
      final busy =
          state.phase == RegistrationPhase.saving ||
          state.phase == RegistrationPhase.loading;
      final uncertain = state.phase == RegistrationPhase.unknown;
      return PopScope<void>(
        canPop: _allowPop,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _close();
        },
        child: Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            leading: IconButton(
              onPressed: busy || uncertain ? null : _close,
              icon: const Icon(Icons.arrow_back),
            ),
            title: Text(
              widget.repository.canReview ? 'مراجعة تدريبية' : 'تسجيل تدريبي',
            ),
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 850),
                child: ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.all(20),
                  children: [
                    const Text(
                      'تدريب محلي فقط — فرع التدريب المحلي — LOCAL COVERAGE ONLY',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const Text(
                      'لا تحقق هوية حقيقي أو قبول مركزي. البيانات صناعية فقط. المطابقة المحتملة والاختيار لا يمنحان وصولًا للملف.',
                    ),
                    TrainingSessionControls(widget.repository),
                    const SizedBox(height: 12),
                    if (busy)
                      const DataStateView(
                        message: 'جاري حفظ/استعلام نفس العملية',
                        loading: true,
                      ),
                    if (state.error != null)
                      Text(
                        state.error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    if (uncertain)
                      const Text(
                        'النتيجة غير مؤكدة. الخروج والإرسال الجديد متوقفان لحين الاستعلام عن العملية نفسها.',
                      ),
                    OutlinedButton(
                      onPressed: busy
                          ? null
                          : context.read<RegistrationCubit>().load,
                      child: Text(
                        uncertain
                            ? 'استعلام عن نفس العملية'
                            : 'تحديث العمليات المحفوظة',
                      ),
                    ),
                    if (widget.repository.canRegister &&
                        state.current == null &&
                        state.phase != RegistrationPhase.restricted) ...[
                      const Text(
                        'الاسم مطلوب وفق التحقق المحلي الحالي؛ متطلبات حقول الإنتاج ما زالت مفتوحة. اختيار سيناريو لا يثبت هوية حقيقية. سيناريو الأدلة لا يعمل إلا مع مدخلاته الصناعية المحددة؛ تعديلها يوقف التسجيل للمراجعة.',
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final fixture in TrainingEvidenceFixture.cases)
                            OutlinedButton(
                              onPressed: (_dirty || busy || uncertain)
                                  ? null
                                  : () => setState(() => _fixture = fixture),
                              child: Text(fixture.label),
                            ),
                        ],
                      ),
                      PatientForm(
                        key: ValueKey(_fixture?.id ?? 'empty'),
                        initial: _initial,
                        saving: busy,
                        blocked: uncertain,
                        newRegistration: true,
                        onDirtyChanged: (dirty) => _dirty = dirty,
                        onCancel: _close,
                        onSubmit: (input) => context
                            .read<RegistrationCubit>()
                            .submit(input, _fixture?.id ?? 'unconfigured'),
                      ),
                    ],
                    if (state.current != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        state.current!.status == 'committed'
                            ? 'محفوظ محليًا — غير مسجل مركزيًا: ${state.current!.resultReference}'
                            : 'العملية محفوظة؛ إنشاء المريض متوقف لحين استيفاء المراجعة والأدلة.',
                      ),
                    ],
                    const SizedBox(height: 20),
                    Text(
                      widget.repository.canReview
                          ? 'قائمة المراجعات — بيانات هوية محدودة'
                          : 'عملياتي — استئناف بنفس معرّف العملية',
                    ),
                    for (final operation in state.operations)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _candidate(operation.proposed),
                              Text(
                                'العملية: ${operation.id}\nالحالة: ${operation.status}\nالطالب: ${operation.requester}\nالفرع: ${operation.branchId}',
                              ),
                              if (operation.reviewId != null)
                                Text(
                                  'طلب المراجعة: ${operation.reviewId}\n${operation.reviewState} — ${operation.reason}\nإصدار القرار: ${operation.revision}',
                                ),
                              if (operation.evidenceSources.isNotEmpty)
                                Text(
                                  'مراجع أدلة صناعية: ${operation.evidenceSources.join(' / ')}',
                                ),
                              for (final candidate in operation.candidates)
                                _candidate(candidate),
                              if (widget.repository.canRegister &&
                                  operation.status != 'committed')
                                OutlinedButton(
                                  onPressed: busy || uncertain
                                      ? null
                                      : () => context
                                            .read<RegistrationCubit>()
                                            .resume(operation),
                                  child: const Text(
                                    'استئناف العملية المحفوظة — بدون طلب جديد',
                                  ),
                                ),
                              if (widget.repository.canReview &&
                                  operation.status != 'committed' &&
                                  operation.reviewState != 'rejected') ...[
                                const Text(
                                  'المراجعة منفصلة عن صلاحية الإنشاء. لا يتم فتح ملف أو إثبات هوية حقيقية. المراجع البديل له نفس نطاق وصلاحية المحاكاة.',
                                ),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    OutlinedButton(
                                      onPressed: busy
                                          ? null
                                          : () => context
                                                .read<RegistrationCubit>()
                                                .decide(
                                                  operation,
                                                  ReviewDecision.reviewed,
                                                  ReviewReason
                                                      .distinctSynthetic,
                                                ),
                                      child: const Text(
                                        'مراجعة: شخص صناعي مستقل',
                                      ),
                                    ),
                                    OutlinedButton(
                                      onPressed: busy
                                          ? null
                                          : () => context
                                                .read<RegistrationCubit>()
                                                .decide(
                                                  operation,
                                                  ReviewDecision.rejected,
                                                  ReviewReason
                                                      .suspectedDuplicate,
                                                ),
                                      child: const Text('رفض الإنشاء'),
                                    ),
                                    OutlinedButton(
                                      onPressed: busy
                                          ? null
                                          : () => context
                                                .read<RegistrationCubit>()
                                                .decide(
                                                  operation,
                                                  ReviewDecision.escalated,
                                                  ReviewReason
                                                      .unavailableReviewer,
                                                ),
                                      child: const Text(
                                        'تصعيد: المراجع غير متاح',
                                      ),
                                    ),
                                    OutlinedButton(
                                      onPressed: busy
                                          ? null
                                          : () => context
                                                .read<RegistrationCubit>()
                                                .decide(
                                                  operation,
                                                  ReviewDecision.escalated,
                                                  ReviewReason.disagreement,
                                                ),
                                      child: const Text(
                                        'تصعيد: اختلاف المراجعين',
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              TextButton(
                                onPressed: busy
                                    ? null
                                    : () => _showAudit(operation),
                                child: const Text('سجل تدقيق العملية'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    const Text(
                      'غير متاح: ربط أو دمج هويات، ربط سجل طوارئ، تصحيح هوية، معلومات طبية أو مالية.',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
  Widget _candidate(IdentityCandidate c) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(
      '${c.name}\n${c.reference} — سنة الميلاد: ${c.birthYear ?? 'غير متاحة'} — آخر ٤ أرقام: ${c.phoneLastFour ?? 'غير متاحة'}',
    ),
  );
}
