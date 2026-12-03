import 'package:flutter/widgets.dart';

/// The mounted feature owns its draft and reconciliation decisions.
class WorkspaceExitGuard {
  bool Function()? isClear;
  Future<bool> Function()? confirm;
  VoidCallback? requestBack;
  final windowExitChecks = <ModalRoute<dynamic>, WorkspaceExitGuard>{};
}

class WorkspaceExitScope extends InheritedWidget {
  const WorkspaceExitScope({
    required this.guard,
    required super.child,
    super.key,
  });

  final WorkspaceExitGuard guard;

  static WorkspaceExitGuard? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WorkspaceExitScope>()?.guard;

  @override
  bool updateShouldNotify(WorkspaceExitScope oldWidget) =>
      !identical(guard, oldWidget.guard);
}
