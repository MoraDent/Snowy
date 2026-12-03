import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/common_widgets.dart';
import '../../core/snowy_desktop.dart';
import '../../core/theme.dart';
import '../scheduling/appointment_actions.dart';
import 'cubit/training_startup_cubit.dart';
import 'domain/employee_usage_store.dart';
import 'domain/training_repository.dart';

import 'training_application_workspace.dart';

export 'training_application_workspace.dart' show TrainingDailyRoute;

class TrainingStartup extends StatelessWidget {
  const TrainingStartup({
    required this.installation,
    required this.loadBranches,
    required this.confirmBranch,
    required this.buildDailyRoute,
    this.usageStore,
    super.key,
  });

  final Object installation;
  final EmployeeUsageStore? usageStore;
  final Future<List<TrainingBranch>> Function() loadBranches;
  final Future<void> Function(TrainingBranch) confirmBranch;
  final Widget Function(EmployeeUse, TrainingDailyRoute, bool) buildDailyRoute;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => TrainingStartupCubit(
      installation: installation,
      loadBranches: loadBranches,
      confirmBranch: confirmBranch,
      usageStore: usageStore,
      financeEnabled: AppointmentActions.of(context)?.managerBuilder != null,
      omarEnabled: AppointmentActions.of(context)?.omarProfileEnabled == true,
    )..initialize(),
    child: _StartupView(buildDailyRoute),
  );
}

class _StartupView extends StatefulWidget {
  const _StartupView(this.buildDailyRoute);
  final Widget Function(EmployeeUse, TrainingDailyRoute, bool) buildDailyRoute;

  @override
  State<_StartupView> createState() => _StartupViewState();
}

class _StartupViewState extends State<_StartupView>
    with WidgetsBindingObserver {
  bool _english = false;
  Brightness? _brightness;
  bool _resumePending = false;
  bool _exitPending = false;
  bool _resumeFailed = false;
  TrainingBranch? _candidate;
  late final TrainingStartupCubit _startup;

  @override
  void initState() {
    super.initState();
    _startup = context.read<TrainingStartupCubit>();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_keyActivity);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_keyActivity);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  bool _keyActivity(KeyEvent event) {
    if (!event.synthesized &&
        (event is KeyDownEvent || event is KeyRepeatEvent)) {
      _startup.activity();
    }
    return false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    setState(() {});
    if (!foreground) _startup.suspend();
  }

  @override
  Future<AppExitResponse> didRequestAppExit() async {
    if (_exitPending) return AppExitResponse.cancel;
    _exitPending = true;
    try {
      final use = _startup.state.use;
      if (use != null &&
          await _navigatorKey(use).currentState?.confirmWindowExit() != true) {
        return AppExitResponse.cancel;
      }
      return await _startup.finishForExit()
          ? AppExitResponse.exit
          : AppExitResponse.cancel;
    } finally {
      _exitPending = false;
    }
  }

  String _t(String ar, String en) => _english ? en : ar;

  String _profile(DailyTrainingProfile profile) => switch (profile) {
    DailyTrainingProfile.financeManager => _t(
      'مدير مالي تدريبي',
      'Training finance manager',
    ),
    DailyTrainingProfile.reception => _t('موظف تسجيل', 'Reception'),
    DailyTrainingProfile.doctor ||
    DailyTrainingProfile.doctorOmar => _t('طبيب تدريب', 'Training clinician'),
    DailyTrainingProfile.search => _t('بحث فقط', 'Search only'),
  };

  String _name(DailyTrainingProfile profile) => switch (profile) {
    DailyTrainingProfile.financeManager => _t('سلمى عادل', 'Salma Adel'),
    DailyTrainingProfile.reception => _t('مريم سالم', 'Mariam Salem'),
    DailyTrainingProfile.doctor =>
      _startup.omarEnabled
          ? _t('د. سلمى', 'Dr. Salma')
          : _t('آدم فؤاد', 'Adam Fouad'),
    DailyTrainingProfile.doctorOmar => _t('د. عمر', 'Dr. Omar'),
    DailyTrainingProfile.search => _t('نور عادل', 'Nour Adel'),
  };

  IconData _avatar(DailyTrainingProfile profile) => switch (profile) {
    DailyTrainingProfile.financeManager =>
      Icons.account_balance_wallet_outlined,
    DailyTrainingProfile.reception => Icons.support_agent_outlined,
    DailyTrainingProfile.doctor ||
    DailyTrainingProfile.doctorOmar => Icons.medical_services_outlined,
    DailyTrainingProfile.search => Icons.manage_search_outlined,
  };

  GlobalObjectKey<TrainingApplicationWorkspaceState> _navigatorKey(
    EmployeeUse use,
  ) => GlobalObjectKey<TrainingApplicationWorkspaceState>(use.id);

  String _branch(TrainingBranch branch) {
    if (!_english) return branch.name;
    return branch.id == 'training-branch'
        ? 'Local training branch'
        : 'Synthetic branch B';
  }

  String _organization(TrainingBranch branch) =>
      _english ? 'Local training organization' : branch.organizationName;

  @override
  Widget build(BuildContext context) {
    final brightness = _brightness ?? MediaQuery.platformBrightnessOf(context);
    final wide = MediaQuery.sizeOf(context).width >= SnowyUi.wideNavigation;
    return Localizations.override(
      context: context,
      locale: Locale(_english ? 'en' : 'ar'),
      child: Directionality(
        textDirection: _english ? TextDirection.ltr : TextDirection.rtl,
        child: Theme(
          data: wide
              ? SnowyDesktop.theme(brightness, arabic: !_english)
              : buildSnowyTheme(brightness: brightness),
          child: Listener(
            onPointerDown: (_) => _startup.activity(),
            onPointerSignal: (_) => _startup.activity(),
            onPointerMove: (event) {
              if (event.buttons != 0) _startup.activity();
            },
            child: BlocBuilder<TrainingStartupCubit, TrainingStartupState>(
              builder: (context, state) {
                final use = state.use;
                final suspended = state.phase == StartupPhase.suspended;
                return Scaffold(
                  appBar: use == null || suspended
                      ? _toolbar(brightness)
                      : null,
                  body: PopScope(
                    canPop: !suspended,
                    child: SafeArea(
                      child: use == null
                          ? _setup(context, state)
                          : _session(context, use, suspended),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  AppBar _toolbar(Brightness brightness) => AppBar(
    automaticallyImplyLeading: false,
    title: Row(
      children: [
        const SizedBox(
          width: 26,
          height: 24,
          child: CustomPaint(painter: SnowyMark()),
        ),
        const SizedBox(width: SnowyUi.spaceSmall),
        Flexible(child: Text(_t('Snowy · تدريب فقط', 'Snowy · Training only'))),
      ],
    ),
    actions: [
      IconButton(
        tooltip: _t('English', 'العربية'),
        onPressed: () => setState(() => _english = !_english),
        icon: const Icon(Icons.language),
      ),
      IconButton(
        tooltip: brightness == Brightness.dark
            ? _t('المظهر الفاتح', 'Light mode')
            : _t('المظهر الداكن', 'Dark mode'),
        onPressed: () => _toggleTheme(brightness),
        icon: Icon(
          brightness == Brightness.dark
              ? Icons.light_mode_outlined
              : Icons.dark_mode_outlined,
        ),
      ),
    ],
  );

  void _toggleTheme(Brightness brightness) => setState(() {
    _brightness = brightness == Brightness.dark
        ? Brightness.light
        : Brightness.dark;
  });

  Widget _session(BuildContext context, EmployeeUse use, bool suspended) =>
      Stack(
        fit: StackFit.expand,
        children: [
          Visibility(
            visible: !suspended,
            maintainState: true,
            child: ExcludeFocus(
              excluding: suspended,
              child: TrainingApplicationWorkspace(
                key: _navigatorKey(use),
                use: use,
                installation: _startup.installation,
                suspended: suspended,
                english: _english,
                organization: _organization(use.branch),
                branch: _branch(use.branch),
                employee: _name(use.profile),
                role: _profile(use.profile),
                avatar: _avatar(use.profile),
                onLanguage: () => setState(() => _english = !_english),
                onTheme: () => _toggleTheme(Theme.of(context).brightness),
                onPause: _startup.suspend,
                onEnd: (reason) => unawaited(_startup.end(reason)),
                buildFeature: widget.buildDailyRoute,
              ),
            ),
          ),
          if (suspended) _paused(context, use),
        ],
      );

  Widget _paused(BuildContext context, EmployeeUse use) {
    final canEnd =
        _navigatorKey(use).currentState?.canEndWithoutReview ?? false;
    return _panel(context, [
      const _EntryAvatar(Icons.lock_outline),
      _heading(context, _t('الجلسة معلّقة', 'Session paused')),
      _employee(use.profile, current: true),
      _contextText(context, use.branch),
      Text(
        _t(
          'أكد نفس الملف التدريبي للرجوع إلى الجلسة.',
          'Confirm the same training profile to resume this session.',
        ),
      ),
      FilledButton.icon(
        key: const Key('startup-resume'),
        onPressed: _foreground && !_resumePending
            ? () => _resume(use.profile)
            : null,
        icon: const Icon(Icons.lock_open_outlined),
        label: Text(_t('استئناف الجلسة', 'Resume session')),
      ),
      if (canEnd)
        _exitActions(use, enabled: _foreground && !_resumePending)
      else
        Text(
          _t(
            'استأنف الجلسة وارجع من الشاشة المفتوحة قبل التبديل أو الإنهاء.',
            'Resume and return from the open screen before switching or ending.',
          ),
          key: const Key('startup-exit-guard'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      if (_resumeFailed)
        Semantics(
          liveRegion: true,
          child: Text(
            _t(
              'تعذر تأكيد سياق الفرع. جرّب تاني.',
              'The branch context could not be verified. Try again.',
            ),
          ),
        ),
    ]);
  }

  Future<void> _resume(DailyTrainingProfile profile) async {
    setState(() {
      _resumePending = true;
      _resumeFailed = false;
    });
    final resumed = await _startup.resume(
      profile,
      foreground: () => mounted && _foreground,
    );
    if (!mounted) return;
    setState(() {
      _resumePending = false;
      _resumeFailed = !resumed;
    });
  }

  bool get _foreground {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    return lifecycle == AppLifecycleState.resumed || lifecycle == null;
  }

  Widget _setup(BuildContext context, TrainingStartupState state) {
    final branch = state.branch;
    final candidate = _candidate;
    return _panel(context, [
      if (state.phase == StartupPhase.loading ||
          state.phase == StartupPhase.confirming) ...[
        _heading(context, _t('بدء Snowy', 'Starting Snowy')),
        DataStateView(
          message: _t(
            'جاري التحقق من سياق التدريب',
            'Checking the training context',
          ),
          loading: true,
        ),
      ],
      if (state.phase == StartupPhase.unavailable) ...[
        _heading(
          context,
          state.storageUnavailable
              ? _t('تعذّر حفظ سجل الاستخدام', 'Usage recording unavailable')
              : _t('سياق التدريب غير متاح', 'Training context unavailable'),
        ),
        DataStateView(
          message: _t(
            'تعذّر التحقق من قاعدة التدريب أو الفرع.',
            'The training database or branch could not be verified.',
          ),
        ),
        TextButton(
          onPressed: () {
            setState(() => _candidate = null);
            _startup.initialize();
          },
          child: Text(_t('إعادة المحاولة', 'Retry')),
        ),
      ],
      if (state.phase == StartupPhase.chooseBranch) ...[
        _heading(
          context,
          _t('أكد المؤسسة والفرع', 'Confirm organization and branch'),
        ),
        Text(
          _t(
            'اختار الفرع اللي هتشتغل فيه، وبعدها أكد الاختيار.',
            'Choose your working branch, then confirm your selection.',
          ),
        ),
        _cards(context, [
          for (final item in state.branches)
            _EntryCard(
              key: ValueKey('startup-branch-${item.id}'),
              title: _branch(item),
              subtitle: _organization(item),
              icon: Icons.domain_outlined,
              selected: identical(item, candidate),
              onTap: () => setState(() => _candidate = item),
            ),
        ]),
        FilledButton(
          key: const Key('startup-confirm-branch'),
          onPressed: candidate == null
              ? null
              : () => _startup.confirm(candidate),
          child: Text(_t('تأكيد الفرع', 'Confirm branch')),
        ),
      ],
      if (state.phase == StartupPhase.profiles && branch != null) ...[
        _heading(context, _t('اختار ملف الموظف', 'Choose an employee profile')),
        _contextText(context, branch),
        if (state.lastExit != null)
          Semantics(
            liveRegion: true,
            child: Text(
              _t(
                'تم إنهاء جلسة الاستخدام السابقة.',
                'The previous usage session ended.',
              ),
              key: const Key('startup-ended'),
            ),
          ),
        Text(
          _t(
            'ملفات صناعية للمحاكاة. الاختيار لا يثبت الهوية.',
            'Synthetic profiles for training. Selection does not verify identity.',
          ),
        ),
        _cards(context, [
          for (final profile in DailyTrainingProfile.values)
            if (profile != DailyTrainingProfile.doctorOmar ||
                _startup.omarEnabled && branch.id == 'training-branch')
              if (profile != DailyTrainingProfile.financeManager ||
                  _startup.financeEnabled)
                if (profile != DailyTrainingProfile.search ||
                    branch.id == 'training-branch')
                  _employee(profile, onTap: () => _startup.start(profile)),
        ]),
        TextButton(
          onPressed: () {
            setState(() => _candidate = null);
            _startup.changeBranch();
          },
          child: Text(_t('تغيير الفرع', 'Change branch')),
        ),
      ],
    ], wide: true);
  }

  Widget _employee(
    DailyTrainingProfile profile, {
    VoidCallback? onTap,
    bool current = false,
  }) => _EntryCard(
    key: current
        ? const Key('startup-current-profile')
        : ValueKey('startup-profile-${profile.name}'),
    title: _name(profile),
    subtitle: _profile(profile),
    icon: _avatar(profile),
    onTap: onTap,
  );

  Widget _exitActions(EmployeeUse use, {bool enabled = true}) => Wrap(
    spacing: SnowyUi.spaceMedium,
    runSpacing: SnowyUi.spaceSmall,
    children: [
      OutlinedButton.icon(
        key: const Key('startup-switch'),
        onPressed: enabled ? () => _end(use, EmployeeExit.switched) : null,
        icon: const Icon(Icons.switch_account_outlined),
        label: Text(_t('تبديل الموظف', 'Switch employee')),
      ),
      TextButton.icon(
        key: const Key('startup-end'),
        onPressed: enabled ? () => _end(use, EmployeeExit.ended) : null,
        icon: const Icon(Icons.logout_outlined),
        label: Text(_t('إنهاء الجلسة', 'End session')),
      ),
    ],
  );

  void _end(EmployeeUse use, EmployeeExit reason) {
    if (_resumePending ||
        !(_navigatorKey(use).currentState?.canEndWithoutReview ?? false))
      return;
    unawaited(_startup.end(reason));
    setState(() => _resumeFailed = false);
  }

  Widget _cards(BuildContext context, List<Widget> children) => LayoutBuilder(
    builder: (context, constraints) {
      final touchFirst = switch (Theme.of(context).platform) {
        TargetPlatform.android || TargetPlatform.iOS => true,
        _ => false,
      };
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      final minimum = (touchFirst ? 225 : 205) * scale.clamp(1, 1.6);
      const gap = SnowyUi.spaceMedium;
      final columns = ((constraints.maxWidth + gap) / (minimum + gap))
          .floor()
          .clamp(1, children.length);
      final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
      return FocusTraversalGroup(
        child: Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        ),
      );
    },
  );

  Widget _contextText(BuildContext context, TrainingBranch branch) => Text(
    '${_organization(branch)} · ${_branch(branch)}',
    style: Theme.of(context).textTheme.titleMedium,
  );

  Widget _heading(BuildContext context, String label) => Semantics(
    header: true,
    child: Text(label, style: Theme.of(context).textTheme.headlineSmall),
  );

  Widget _panel(
    BuildContext context,
    List<Widget> children, {
    bool wide = false,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: theme.brightness == Brightness.dark
            ? SnowyDesktop.workspace
            : LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: [colors.surfaceContainerLow, colors.surface],
              ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: wide ? 870 : 650),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(SnowyUi.spaceLarge),
            children: [
              Material(
                color: colors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                  side: BorderSide(color: colors.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(SnowyUi.spaceExtraLarge),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: SnowyUi.spaceMedium,
                    children: children,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EntryAvatar extends StatelessWidget {
  const _EntryAvatar(this.icon);
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: CircleAvatar(
        radius: 22,
        backgroundColor: colors.secondaryContainer,
        foregroundColor: colors.onSecondaryContainer,
        child: Icon(icon),
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.selected,
    this.onTap,
    super.key,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool? selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final chosen = selected == true;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: chosen ? colors.primary : colors.outlineVariant),
    );
    final content = Padding(
      padding: const EdgeInsets.all(SnowyUi.spaceLarge),
      child: Row(
        children: [
          _EntryAvatar(icon),
          const SizedBox(width: SnowyUi.spaceMedium),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (chosen) Icon(Icons.check_circle, color: colors.primary, size: 18),
        ],
      ),
    );
    return Semantics(
      button: onTap != null,
      selected: selected,
      child: Material(
        color: chosen
            ? colors.secondaryContainer.withValues(alpha: .32)
            : colors.surfaceContainerLow,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? content
            : InkWell(
                customBorder: shape,
                onTap: onTap,
                focusColor: colors.primary.withValues(alpha: .20),
                hoverColor: colors.primary.withValues(alpha: .09),
                child: content,
              ),
      ),
    );
  }
}
