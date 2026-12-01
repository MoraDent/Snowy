import 'package:flutter/widgets.dart';

import '../training/domain/training_session.dart';
import 'scheduling_repository.dart';

/// Optional actions supplied by the application entry point.
class AppointmentActions extends InheritedWidget {
  const AppointmentActions({
    required this.buildAction,
    this.managerBuilder,
    required super.child,
    super.key,
  });
  final Widget Function(TrainingSession, AgendaItem, bool english) buildAction;
  final Widget Function(TrainingSession, bool english)? managerBuilder;

  static AppointmentActions? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppointmentActions>();

  @override
  bool updateShouldNotify(AppointmentActions oldWidget) =>
      buildAction != oldWidget.buildAction ||
      managerBuilder != oldWidget.managerBuilder;
}
