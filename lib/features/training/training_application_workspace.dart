import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/snowy_desktop.dart';
import '../../core/theme.dart';
import '../../core/workspace_exit_scope.dart';
import '../scheduling/appointment_actions.dart';
import 'cubit/training_startup_cubit.dart';
import 'domain/training_authorization.dart';

enum TrainingDailyRoute {
  agenda(
    TrainingOperation.agenda,
    Icons.calendar_today_outlined,
    'الأجندة',
    'Agenda',
  ),
  search(
    TrainingOperation.searchIdentity,
    Icons.search,
    'بحث المرضى',
    'Patient search',
  ),
  registration(
    TrainingOperation.createIdentity,
    Icons.person_add_outlined,
    'التسجيل',
    'Registration',
  );

  const TrainingDailyRoute(
    this.operation,
    this.icon,
    this.arabic,
    this.english,
  );

  final TrainingOperation operation;
  final IconData icon;
  final String arabic;
  final String english;

  String label(bool english) => english ? this.english : arabic;

  bool allows(EmployeeUse use, Object installation) =>
      TrainingAuthorization.evaluate(
        session: use.scope,
        operation: operation,
        actorId: use.profile.actorId,
        organizationId: use.branch.organizationId,
        branchId: use.branch.id,
        installation: installation,
        trainingConfigured: true,
        revision: use.scope.revision,
        permitted: true,
      ) ==
      null;
}

enum _SessionAction { pause, switchEmployee, end }

class TrainingApplicationWorkspace extends StatefulWidget {
  const TrainingApplicationWorkspace({
    required super.key,
    required this.use,
    required this.installation,
    required this.suspended,
    required this.english,
    required this.organization,
    required this.branch,
    required this.employee,
    required this.role,
    required this.avatar,
    required this.onLanguage,
    required this.onTheme,
    required this.onPause,
    required this.onEnd,
    required this.buildFeature,
  });

  final EmployeeUse use;
  final Object installation;
  final bool suspended;
  final bool english;
  final String organization;
  final String branch;
  final String employee;
  final String role;
  final IconData avatar;
  final VoidCallback onLanguage;
  final VoidCallback onTheme;
  final VoidCallback onPause;
  final ValueChanged<EmployeeExit> onEnd;
  final Widget Function(EmployeeUse, TrainingDailyRoute, bool) buildFeature;

  @override
  State<TrainingApplicationWorkspace> createState() =>
      TrainingApplicationWorkspaceState();
}

class TrainingApplicationWorkspaceState
    extends State<TrainingApplicationWorkspace> {
  var _navigator = GlobalKey<NavigatorState>();
  var _guard = WorkspaceExitGuard();
  TrainingDailyRoute? _selected;
  List<TrainingDailyRoute> _destinations = const [];
  late final _language = ValueNotifier(widget.english);
  bool _checking = false;
  final _sessionMenu = MenuController();
  final _headerFocus = FocusNode(debugLabel: 'workspace language');
  final _destinationFocus = {
    for (final route in TrainingDailyRoute.values)
      route: FocusNode(debugLabel: route.name),
  };

  String _t(String ar, String en) => widget.english ? en : ar;

  @override
  void initState() {
    super.initState();
    _focusShell();
  }

  void _focusShell() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      scheduleMicrotask(() {
        if (!mounted || widget.suspended) return;
        final destination = _destinationFocus[_selected];
        (destination?.context == null ? _headerFocus : destination!)
            .requestFocus();
      });
    });
  }

  @override
  void didUpdateWidget(TrainingApplicationWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.suspended) {
      _language.value = widget.english;
      if (oldWidget.suspended) _focusShell();
    } else if (_sessionMenu.isOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.suspended) _sessionMenu.close();
      });
    }
  }

  @override
  void dispose() {
    _language.dispose();
    _headerFocus.dispose();
    for (final node in _destinationFocus.values) {
      node.dispose();
    }
    super.dispose();
  }

  bool get canEndWithoutReview =>
      !_checking &&
      (_selected == null || _navigator.currentState?.canPop() == false) &&
      (_guard.isClear?.call() ?? true);

  Future<bool> confirmExit() async {
    if (_selected == null) return !_checking;
    if (_checking || _navigator.currentState?.canPop() != false) {
      if (!widget.suspended && mounted) {
        _showBlocked(
          _t(
            'ارجع من الشاشة المفتوحة قبل تغيير الوجهة أو إنهاء الجلسة.',
            'Return from the open screen before changing destination or ending the session.',
          ),
        );
      }
      return false;
    }
    if (widget.suspended) return canEndWithoutReview;
    final revision = widget.use.scope.revision;
    _checking = true;
    try {
      final allowed = await (_guard.confirm?.call() ?? Future.value(true));
      return mounted &&
          allowed &&
          !widget.suspended &&
          widget.use.scope.valid &&
          revision == widget.use.scope.revision &&
          _navigator.currentState?.canPop() == false;
    } finally {
      _checking = false;
    }
  }

  Future<bool> confirmWindowExit() async {
    if (_navigator.currentState?.canPop() != true) return confirmExit();
    if (_checking) return false;
    final active = _guard.windowExitChecks.entries
        .where((entry) => entry.key.isCurrent)
        .firstOrNull;
    if (active == null) return confirmExit();
    if (widget.suspended) return active.value.isClear?.call() == true;
    final revision = widget.use.scope.revision;
    _checking = true;
    try {
      final allowed = await active.value.confirm?.call() == true;
      return mounted &&
          allowed &&
          active.key.isCurrent &&
          !widget.suspended &&
          widget.use.scope.valid &&
          revision == widget.use.scope.revision;
    } finally {
      _checking = false;
    }
  }

  void _showBlocked(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _select(TrainingDailyRoute destination) async {
    if (destination == _selected ||
        widget.suspended ||
        !destination.allows(widget.use, widget.installation) ||
        !await confirmExit() ||
        !mounted ||
        !destination.allows(widget.use, widget.installation)) {
      return;
    }
    setState(() {
      _navigator = GlobalKey<NavigatorState>();
      _guard = WorkspaceExitGuard();
      _selected = destination;
    });
    _focusShell();
  }

  Future<void> _sessionAction(_SessionAction action) async {
    switch (action) {
      case _SessionAction.pause:
        widget.onPause();
      case _SessionAction.switchEmployee:
      case _SessionAction.end:
        if (await confirmExit() && mounted) {
          widget.onEnd(
            action == _SessionAction.end
                ? EmployeeExit.ended
                : EmployeeExit.switched,
          );
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.suspended) {
      _destinations = TrainingDailyRoute.values
          .where((route) => route.allows(widget.use, widget.installation))
          .toList(growable: false);
      _selected ??= _destinations.firstOrNull;
    }
    final selected = _selected;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final wide = width >= SnowyUi.wideNavigation;
        final compactRail = !wide && width >= 700;
        final rail = wide || compactRail;
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final dark = theme.brightness == Brightness.dark;
        return Scaffold(
          key: const Key('training-workspace'),
          body: Column(
            children: [
              _header(
                context,
                wide: wide && MediaQuery.textScalerOf(context).scale(16) <= 22,
                dark: dark,
              ),
              Expanded(
                child: Row(
                  children: [
                    if (rail && _destinations.isNotEmpty)
                      _sidebar(context, wide: wide, dark: dark),
                    Expanded(
                      child: selected == null
                          ? ((!widget.suspended &&
                                        widget.use.profile ==
                                            DailyTrainingProfile.financeManager)
                                    ? AppointmentActions.of(
                                        context,
                                      )?.managerBuilder?.call(
                                        widget.use.scope,
                                        widget.english,
                                      )
                                    : null) ??
                                Center(
                                  child: Text(
                                    _t(
                                      'مفيش وجهة متاحة للملف والفرع.',
                                      'No workspace destination is available for this profile and branch.',
                                    ),
                                  ),
                                )
                          : _content(selected),
                    ),
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar:
              selected == null || rail || _destinations.length <= 1
              ? null
              : NavigationBar(
                  key: const Key('workspace-mobile-navigation'),
                  selectedIndex: _destinations
                      .indexOf(selected)
                      .clamp(0, _destinations.length - 1),
                  onDestinationSelected: (index) =>
                      unawaited(_select(_destinations[index])),
                  destinations: [
                    for (final route in _destinations)
                      NavigationDestination(
                        key: ValueKey('startup-open-${route.name}'),
                        icon: Icon(route.icon),
                        label: route.label(widget.english),
                      ),
                  ],
                ),
          backgroundColor: colors.surface,
        );
      },
    );
  }

  Widget _content(TrainingDailyRoute selected) => WorkspaceExitScope(
    guard: _guard
      ..requestBack = () {
        final first = _destinations.firstOrNull;
        if (first != null) unawaited(_select(first));
      },
    child: NavigatorPopHandler<void>(
      enabled: !widget.suspended,
      onPopWithResult: (_) => _navigator.currentState?.maybePop(),
      child: Navigator(
        key: _navigator,
        routeTraversalEdgeBehavior: TraversalEdgeBehavior.parentScope,
        routeDirectionalTraversalEdgeBehavior:
            TraversalEdgeBehavior.parentScope,
        onGenerateRoute: (settings) => MaterialPageRoute<void>(
          settings: settings,
          requestFocus: settings.name != Navigator.defaultRouteName,
          builder: (context) => settings.name == Navigator.defaultRouteName
              ? ValueListenableBuilder<bool>(
                  valueListenable: _language,
                  builder: (_, english, _) =>
                      widget.buildFeature(widget.use, selected, english),
                )
              : Scaffold(
                  appBar: AppBar(),
                  body: Center(
                    child: Text(
                      _t('الوجهة غير متاحة', 'Destination unavailable'),
                    ),
                  ),
                ),
        ),
      ),
    ),
  );

  Widget _header(
    BuildContext context, {
    required bool wide,
    required bool dark,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final clock = MaterialLocalizations.of(context);
    final time = clock.formatTimeOfDay(
      TimeOfDay.fromDateTime(widget.use.startedAt),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    final scope = Tooltip(
      message: '${widget.organization} · ${widget.branch}',
      child: Column(
        key: const Key('workspace-context'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.branch,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelLarge,
          ),
          Text(
            widget.organization,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
    final training = Text(
      _t('تدريب فقط', 'Training only'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.bodySmall?.copyWith(
        color: colors.onSurfaceVariant,
      ),
    );
    final status = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.circle,
          size: 7,
          color: dark ? SnowyDesktop.mint : colors.primary,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            _t('جلسة نشطة', 'Active session'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
    final brand = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Snowy',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        training,
      ],
    );
    final identity = _employeeMenu(context, time: time, wide: wide);
    return DecoratedBox(
      key: const Key('workspace-header'),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        gradient: dark ? SnowyDesktop.chrome : null,
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 3, 8, 6),
        child: Column(
          children: [
            Row(
              children: [
                const SizedBox(
                  width: 28,
                  height: 25,
                  child: CustomPaint(painter: SnowyMark()),
                ),
                const SizedBox(width: 8),
                if (wide) brand else Expanded(child: brand),
                if (wide) ...[
                  const SizedBox(width: 24),
                  Expanded(child: scope),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 132),
                    child: status,
                  ),
                  const SizedBox(width: 10),
                ],
                IconButton(
                  key: const Key('workspace-language'),
                  focusNode: _headerFocus,
                  tooltip: _t('English', 'العربية'),
                  onPressed: widget.onLanguage,
                  icon: const Icon(Icons.language_outlined),
                ),
                if (!widget.suspended &&
                    _selected != null &&
                    widget.use.profile != DailyTrainingProfile.search &&
                    AppointmentActions.of(context)?.dashboardBuilder != null)
                  IconButton(
                    icon: const Icon(Icons.dashboard_outlined),
                    tooltip: _t('لوحة المتابعة', 'Dashboard'),
                    onPressed: () async {
                      final buildDashboard = AppointmentActions.of(
                        context,
                      )?.dashboardBuilder;
                      if (buildDashboard == null ||
                          !await confirmExit() ||
                          !mounted ||
                          widget.suspended)
                        return;
                      await _navigator.currentState?.push<void>(
                        MaterialPageRoute(
                          builder: (_) =>
                              buildDashboard(widget.use.scope, widget.english),
                        ),
                      );
                    },
                  ),
                IconButton(
                  key: const Key('workspace-theme'),
                  tooltip: dark
                      ? _t('المظهر الفاتح', 'Light mode')
                      : _t('المظهر الداكن', 'Dark mode'),
                  onPressed: widget.onTheme,
                  icon: Icon(
                    dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                  ),
                ),
                identity,
              ],
            ),
            if (!wide)
              Row(
                children: [
                  Expanded(child: scope),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 115),
                    child: status,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _employeeMenu(
    BuildContext context, {
    required String time,
    required bool wide,
  }) {
    final theme = Theme.of(context);
    final avatar = CircleAvatar(
      radius: 15,
      child: Icon(widget.avatar, size: 17),
    );
    return MenuAnchor(
      controller: _sessionMenu,
      menuChildren: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.employee),
              Text(widget.role),
              Text(
                '${_t('جلسة نشطة', 'Active session')} · $time',
                key: const Key('startup-started-at'),
              ),
            ],
          ),
        ),
        MenuItemButton(
          key: const Key('workspace-pause'),
          onPressed: () => unawaited(_sessionAction(_SessionAction.pause)),
          child: Text(_t('تعليق الجلسة', 'Pause session')),
        ),
        MenuItemButton(
          key: const Key('startup-switch'),
          onPressed: () =>
              unawaited(_sessionAction(_SessionAction.switchEmployee)),
          child: Text(_t('تبديل الموظف', 'Switch employee')),
        ),
        MenuItemButton(
          key: const Key('startup-end'),
          onPressed: () => unawaited(_sessionAction(_SessionAction.end)),
          child: Text(_t('إنهاء الجلسة', 'End session')),
        ),
      ],
      builder: (context, controller, child) => Semantics(
        key: const Key('startup-current-profile'),
        label:
            '${widget.employee}, ${widget.role}, ${_t('جلسة نشطة', 'Active session')}',
        child: Tooltip(
          message: _t('الموظف والجلسة', 'Employee and session'),
          child: InkWell(
            key: const Key('workspace-session-menu'),
            onTap: () =>
                controller.isOpen ? controller.close() : controller.open(),
            child: SizedBox(
              width: wide ? 172 : 48,
              height: 48,
              child: Row(
                mainAxisAlignment: wide
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
                children: [
                  avatar,
                  if (wide) ...[
                    const SizedBox(width: 7),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.employee,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelLarge,
                          ),
                          Text(
                            widget.role,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.expand_more, size: 16),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sidebar(
    BuildContext context, {
    required bool wide,
    required bool dark,
  }) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: wide ? SnowyDesktop.railWidth : 62,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          gradient: dark ? SnowyDesktop.rail : null,
          border: BorderDirectional(
            end: BorderSide(color: colors.outlineVariant),
          ),
        ),
        child: Stack(
          children: [
            if (dark && wide)
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 84,
                child: CustomPaint(painter: SnowyRailAccent()),
              ),
            ListView(
              key: Key(
                wide ? 'workspace-sidebar' : 'workspace-compact-navigation',
              ),
              padding: EdgeInsets.all(wide ? 11 : 5),
              children: [
                for (final route in _destinations)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Tooltip(
                      message: route.label(widget.english),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(11),
                          gradient: dark && _selected == route
                              ? SnowyDesktop.selection
                              : null,
                          color: !dark && _selected == route
                              ? colors.secondaryContainer
                              : null,
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: ListTile(
                            key: ValueKey('startup-open-${route.name}'),
                            focusNode: _destinationFocus[route],
                            minTileHeight: 46,
                            minLeadingWidth: 22,
                            horizontalTitleGap: 9,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: wide ? 9 : 5,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11),
                            ),
                            selected: _selected == route,
                            leading: wide ? Icon(route.icon, size: 19) : null,
                            title: wide
                                ? Text(
                                    route.label(widget.english),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  )
                                : Center(child: Icon(route.icon, size: 21)),
                            onTap: () => unawaited(_select(route)),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
