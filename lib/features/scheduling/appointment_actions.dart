import 'package:flutter/widgets.dart';

import '../training/domain/training_session.dart';
import 'scheduling_repository.dart';

/// Optional actions supplied by the application entry point.
class AppointmentActions extends InheritedWidget {
  const AppointmentActions({
    required this.buildAction,
    this.managerBuilder,
    this.dashboardBuilder,
    this.omarProfileEnabled = false,
    required super.child,
    super.key,
  });
  final bool omarProfileEnabled;
  final Widget Function(TrainingSession, AgendaItem, bool english) buildAction;
  final Widget Function(TrainingSession, bool english)? managerBuilder;
  final Widget Function(TrainingSession, bool english)? dashboardBuilder;

  static AppointmentActions? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppointmentActions>();

  @override
  bool updateShouldNotify(AppointmentActions oldWidget) =>
      omarProfileEnabled != oldWidget.omarProfileEnabled ||
      buildAction != oldWidget.buildAction ||
      managerBuilder != oldWidget.managerBuilder ||
      dashboardBuilder != oldWidget.dashboardBuilder;
}
