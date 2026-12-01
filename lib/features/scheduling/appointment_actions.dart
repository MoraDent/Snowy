import 'package:flutter/widgets.dart';

import '../training/domain/training_session.dart';
import 'scheduling_repository.dart';

/// Optional actions supplied by the application entry point.
class AppointmentActions extends InheritedWidget {
  const AppointmentActions({
    required this.buildAction,
    required super.child,
    super.key,
  });
  final Widget Function(TrainingSession, AgendaItem, bool english) buildAction;

  static AppointmentActions? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppointmentActions>();

  @override
  bool updateShouldNotify(AppointmentActions oldWidget) =>
      buildAction != oldWidget.buildAction;
}
