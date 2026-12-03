import '../scheduling/scheduling_repository.dart';
import '../scheduling/sqlite_scheduling_repository.dart';
import '../scheduling/doctor_appointment_adapter.dart';
import '../scheduling/scheduling_screen.dart';
import '../training/domain/training_session.dart';
import 'package:flutter/material.dart';

import '../../core/workspace_exit_scope.dart';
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
  const RegistrationScreen({
    required this.repository,
    this.manualSynthetic = false,
    this.dailyTraining = false,
    this.inWorkspace = false,
    super.key,
  });
  final RegistrationRepository repository;
  final bool manualSynthetic;
  final bool dailyTraining;
  final bool inWorkspace;
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) =>
        RegistrationCubit(repository, manualSynthetic: manualSynthetic)..load(),
    child: _RegistrationContent(
      repository,
      manualSynthetic: manualSynthetic,
      dailyTraining: dailyTraining,
      inWorkspace: inWorkspace,
    ),
  );
}

class _RegistrationContent extends StatefulWidget {
  const _RegistrationContent(
    this.repository, {
    required this.manualSynthetic,
    required this.dailyTraining,
    required this.inWorkspace,
  });
  final RegistrationRepository repository;
  final bool dailyTraining;
  final bool inWorkspace;
  final bool manualSynthetic;
  @override
  State<_RegistrationContent> createState() => _RegistrationContentState();
}

class _RegistrationContentState extends State<_RegistrationContent> {
  bool get _english =>
      widget.inWorkspace &&
      Localizations.localeOf(context).languageCode == 'en';

  String _t(String arabic, String english) => _english ? english : arabic;

  String _fixtureLabel(TrainingEvidenceFixture fixture) => !_english
      ? fixture.label
      : switch (fixture.id) {
          'independent-new' => 'Independent synthetic evidence — new record',
          'shared-phone' => 'Shared phone — review required',
          'dependent' => 'Dependent synthetic evidence — on hold',
          'sensitive' => 'High-risk synthetic case — unsupported',
          _ => 'Synthetic evidence scenario',
        };

  String _message(String error) => !_english
      ? error
      : switch (error) {
          'training_access_denied' || 'training_scope_denied' =>
            'Registration access is unavailable for this profile or branch.',
          'training_context_changed' || 'training_context_unavailable' =>
            'Confirm the original training branch before checking saved operations.',
          'تم حجب البيانات بعد تغيّر الصلاحية أو السياق. استعد السياق الأصلي ثم استعلم عن العمليات المحفوظة؛ لا تعيد الإرسال عشوائيًا.' =>
            'The session or branch changed. Restore the original context and check the saved operation before submitting again.',
          'operation_payload_mismatch' =>
            'The operation ID belongs to different saved inputs. Review the saved operation.',
          'راجع بيانات المريض المدخلة' =>
            'Review the patient details you entered.',
          'higher_risk_unsupported' =>
            'This high-risk scenario is unsupported in training.',
          'identity_unresolved' =>
            'Identity evidence is unresolved. Review the saved operation.',
          'تمت استعادة عملية غير مكتملة من التخزين. الاستئناف صريح بنفس المعرّف؛ لم يُنشأ مريض تلقائيًا.' =>
            'An incomplete operation was recovered. Resume it explicitly using the same ID.',
          'لم يتم العثور على عملية محفوظة مطابقة. المدخلات لم تُرسل مرة أخرى؛ أي محاولة صريحة تستخدم نفس المعرّف.' =>
            'No matching saved operation was found. Nothing was resent. An explicit retry uses the same ID.',
          'المعرّف مرتبط بمدخلات سابقة مختلفة. المعروض هو السجل المحفوظ؛ لم تُستبدل البيانات ولم يُنشأ مريض آخر.' =>
            'This ID belongs to different saved inputs. The saved record is shown and the original data was preserved.',
          _ =>
            'Check the status of the same operation before submitting again.',
        };

  final _scroll = ScrollController();
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool _confirmed = false;
  TrainingEvidenceFixture? _fixture;
  bool _dirty = false, _allowPop = false, _asking = false;
  WorkspaceExitGuard? _workspaceGuard;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.inWorkspace) return;
    _workspaceGuard = WorkspaceExitScope.maybeOf(context);
    _workspaceGuard?.isClear = () => mounted && !_hasDraft && !_leavingBlocked;
    _workspaceGuard?.confirm = _confirmLeave;
  }

  bool get _hasDraft =>
      _dirty && context.read<RegistrationCubit>().state.current == null;

  bool get _leavingBlocked {
    final cubit = context.read<RegistrationCubit>();
    final phase = cubit.state.phase;
    return _asking ||
        (widget.dailyTraining && cubit.requiresReconciliation) ||
        phase == RegistrationPhase.saving ||
        phase == RegistrationPhase.loading ||
        phase == RegistrationPhase.unknown;
  }

  Future<bool> _confirmLeave() async {
    if (!mounted || _leavingBlocked) return false;
    if (!_hasDraft) return true;
    _asking = true;
    final discard =
        await showDialog<bool>(
          useRootNavigator: false,
          context: context,
          builder: (context) => AlertDialog(
            title: Text(_t('تغييرات غير محفوظة', 'Unsaved changes')),
            content: Text(
              _t(
                'تجاهل مدخلات التدريب غير المرسلة؟ الطلبات المحفوظة ستظل موجودة.',
                'Discard the unsent training inputs? Saved requests will remain.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(_t('كمّل التعديل', 'Keep editing')),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(_t('تجاهل التغييرات', 'Discard changes')),
              ),
            ],
          ),
        ) ==
        true;
    _asking = false;
    return mounted && discard && !_leavingBlocked;
  }

  Future<void> _close() async {
    if (widget.inWorkspace) {
      _workspaceGuard?.requestBack?.call();
      return;
    }
    if (!await _confirmLeave() || !mounted) return;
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
      fileNumber: _t('غير محفوظ', 'Unsaved'),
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
      useRootNavigator: false,
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_t('سجل تدقيق التدريب', 'Training audit history')),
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
            child: Text(_t('إغلاق', 'Close')),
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
            leading: widget.inWorkspace
                ? null
                : IconButton(
                    onPressed: busy || uncertain ? null : _close,
                    icon: const Icon(Icons.arrow_back),
                  ),
            title: Text(
              widget.repository.canReview
                  ? _t('مراجعة تدريبية', 'Training review')
                  : _t('تسجيل تدريبي', 'Training registration'),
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
                    Text(
                      _t(
                        'تدريب محلي فقط — فرع التدريب المحلي',
                        'Local training only — Local Training Branch',
                      ),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      _t(
                        'لا تحقق هوية حقيقي أو قبول مركزي. البيانات صناعية فقط. المطابقة المحتملة والاختيار لا يمنحان وصولًا للملف.',
                        'Synthetic data only. Identity verification and central acceptance are unavailable. A possible match or selection does not grant access to a patient record.',
                      ),
                    ),
                    if (!widget.dailyTraining)
                      TrainingSessionControls(widget.repository),
                    const SizedBox(height: 12),
                    if (busy)
                      DataStateView(
                        message: _t(
                          'جاري حفظ/استعلام نفس العملية',
                          'Saving or checking the same operation',
                        ),
                        loading: true,
                      ),
                    if (state.error != null)
                      Text(
                        _message(state.error!),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    if (uncertain)
                      Text(
                        _t(
                          'النتيجة غير مؤكدة. الخروج والإرسال الجديد متوقفان لحين الاستعلام عن العملية نفسها.',
                          'The outcome is uncertain. Leaving or submitting again is blocked until you check the same operation.',
                        ),
                      ),
                    OutlinedButton(
                      onPressed: busy
                          ? null
                          : context.read<RegistrationCubit>().load,
                      child: Text(
                        uncertain
                            ? _t(
                                'استعلام عن نفس العملية',
                                'Check the same operation',
                              )
                            : _t(
                                'تحديث العمليات المحفوظة',
                                'Refresh saved operations',
                              ),
                      ),
                    ),
                    if (widget.repository.canRegister &&
                        state.current == null &&
                        state.phase != RegistrationPhase.restricted) ...[
                      if (widget.manualSynthetic)
                        CheckboxListTile(
                          value: _confirmed,
                          onChanged: busy || uncertain
                              ? null
                              : (v) => setState(() => _confirmed = v == true),
                          title: Text(
                            _t(
                              'أؤكد أن بيانات المريض صناعية ومخصصة للتدريب',
                              'I confirm these patient details are synthetic training data',
                            ),
                          ),
                        )
                      else ...[
                        Text(
                          _t(
                            'الاسم مطلوب وفق التحقق المحلي الحالي؛ متطلبات حقول الإنتاج ما زالت مفتوحة. اختيار سيناريو لا يثبت هوية حقيقية. سيناريو الأدلة لا يعمل إلا مع مدخلاته الصناعية المحددة؛ تعديلها يوقف التسجيل للمراجعة.',
                            'Local validation requires a name. Selecting a scenario does not verify identity. Evidence scenarios use their specified synthetic inputs. Changing them sends the registration for review.',
                          ),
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
                                child: Text(_fixtureLabel(fixture)),
                              ),
                          ],
                        ),
                      ],
                      PatientForm(
                        key: ValueKey(_fixture?.id ?? 'empty'),
                        initial: _initial,
                        saving: busy,
                        blocked: uncertain,
                        newRegistration: true,
                        english: _english,
                        onDirtyChanged: (dirty) => _dirty = dirty,
                        onCancel: _close,
                        onSubmit: (input) {
                          if (widget.manualSynthetic && !_confirmed) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  _t(
                                    'أكد أن البيانات صناعية قبل الحفظ',
                                    'Confirm the details are synthetic before saving',
                                  ),
                                ),
                              ),
                            );
                            return;
                          }
                          context.read<RegistrationCubit>().submit(
                            input,
                            widget.manualSynthetic
                                ? manualSyntheticCase
                                : _fixture?.id ?? 'unconfigured',
                          );
                        },
                      ),
                    ],
                    if (state.current != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        state.current!.status == 'committed'
                            ? _t(
                                'محفوظ محليًا — غير مسجل مركزيًا: ${state.current!.resultReference}',
                                'Saved locally — central registration pending: ${state.current!.resultReference}',
                              )
                            : _t(
                                'العملية محفوظة؛ إنشاء المريض متوقف لحين استيفاء المراجعة والأدلة.',
                                'Operation saved. Patient creation is on hold pending review and evidence.',
                              ),
                      ),
                      if (!widget.manualSynthetic &&
                          state.current!.reason == 'evidence_unavailable')
                        Text(
                          _t(
                            'مفيش رقم ملف للمريض، فالحجز مش متاح. لتجربة التسجيل المعتمد، ابدأ تسجيل مريض آخر واختار «أدلة مستقلة صناعية» وسيب بيانات السيناريو زي ما هي.',
                            'No patient file was created, so booking is unavailable. Start another registration and select the independent synthetic evidence scenario with its supplied details.',
                          ),
                        ),
                      if (widget.repository.canRegister &&
                          state.phase == RegistrationPhase.ready &&
                          const {
                            'committed',
                            'held',
                          }.contains(state.current!.status))
                        OutlinedButton(
                          onPressed: () {
                            setState(() {
                              _dirty = false;
                              _fixture = null;
                              _confirmed = false;
                            });
                            context.read<RegistrationCubit>().startAnother();
                          },
                          child: Text(
                            _t(
                              'بدء تسجيل مريض آخر',
                              'Start another patient registration',
                            ),
                          ),
                        ),
                    ],
                    const SizedBox(height: 20),
                    Text(
                      widget.repository.canReview
                          ? _t(
                              'قائمة المراجعات — بيانات هوية محدودة',
                              'Review queue — limited identity information',
                            )
                          : _t(
                              'عملياتي — استئناف بنفس معرّف العملية',
                              'My operations — resume using the same operation ID',
                            ),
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
                                _t(
                                  'العملية: ${operation.id}\nالحالة: ${operation.status}\nالطالب: ${operation.requester}\nالفرع: ${operation.branchId}',
                                  'Operation: ${operation.id}\nStatus: ${operation.status}\nRequested by: ${operation.requester}\nBranch: ${operation.branchId}',
                                ),
                              ),
                              if (operation.reviewId != null)
                                Text(
                                  _t(
                                    'طلب المراجعة: ${operation.reviewId}\n${operation.reviewState} — ${operation.reason}\nإصدار القرار: ${operation.revision}',
                                    'Review request: ${operation.reviewId}\n${operation.reviewState} — ${operation.reason}\nDecision revision: ${operation.revision}',
                                  ),
                                ),
                              if (operation.evidenceSources.isNotEmpty)
                                Text(
                                  _t(
                                    'مراجع أدلة صناعية: ${operation.evidenceSources.join(' / ')}',
                                    'Synthetic evidence references: ${operation.evidenceSources.join(' / ')}',
                                  ),
                                ),
                              for (final candidate in operation.candidates)
                                _candidate(candidate),
                              if (widget.manualSynthetic &&
                                  operation.status == 'held' &&
                                  operation.reason == 'evidence_unavailable')
                                Text(
                                  _t(
                                    'طلب محفوظ من غير رقم ملف. استخدم النموذج لتسجيل مريض تدريبي جديد.',
                                    'Saved request without a patient file. Use the form to register a new training patient.',
                                  ),
                                )
                              else if (widget.repository.canRegister &&
                                  operation.status != 'committed')
                                OutlinedButton(
                                  onPressed: busy || uncertain
                                      ? null
                                      : () => context
                                            .read<RegistrationCubit>()
                                            .resume(operation),
                                  child: Text(
                                    _t(
                                      'استئناف العملية المحفوظة — بدون طلب جديد',
                                      'Resume the saved operation without sending a new request',
                                    ),
                                  ),
                                ),
                              if (widget.repository.canReview &&
                                  operation.status != 'committed' &&
                                  operation.reviewState != 'rejected') ...[
                                Text(
                                  _t(
                                    'المراجعة منفصلة عن صلاحية الإنشاء. لا يتم فتح ملف أو إثبات هوية حقيقية. المراجع البديل له نفس نطاق وصلاحية المحاكاة.',
                                    'Review permission is separate from creation. The alternate reviewer has the same training scope.',
                                  ),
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
                                      child: Text(
                                        _t(
                                          'مراجعة: شخص صناعي مستقل',
                                          'Review: distinct synthetic person',
                                        ),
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
                                      child: Text(
                                        _t('رفض الإنشاء', 'Reject creation'),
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
                                                  ReviewReason
                                                      .unavailableReviewer,
                                                ),
                                      child: Text(
                                        _t(
                                          'تصعيد: المراجع غير متاح',
                                          'Escalate: reviewer unavailable',
                                        ),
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
                                      child: Text(
                                        _t(
                                          'تصعيد: اختلاف المراجعين',
                                          'Escalate: reviewers disagree',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              if (!widget.dailyTraining)
                                TextButton(
                                  onPressed: busy
                                      ? null
                                      : () => _showAudit(operation),
                                  child: Text(
                                    _t(
                                      'سجل تدقيق العملية',
                                      'Operation audit history',
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    Text(
                      _t(
                        'غير متاح: ربط أو دمج هويات، ربط سجل طوارئ، تصحيح هوية، معلومات طبية أو مالية.',
                        'Identity linking, merging, emergency record linking, identity correction, and clinical or financial information are unavailable.',
                      ),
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
      _t(
        '${c.name}\n${c.reference} — سنة الميلاد: ${c.birthYear ?? 'غير متاحة'} — آخر ٤ أرقام: ${c.phoneLastFour ?? 'غير متاحة'}',
        '${c.name}\n${c.reference} — Birth year: ${c.birthYear ?? 'Unavailable'} — Last four digits: ${c.phoneLastFour ?? 'Unavailable'}',
      ),
    ),
  );
}
