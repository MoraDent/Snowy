import 'employee_usage_timeline.dart';
import 'training_repository.dart';

/// Internal write capability used by the training startup flow. No reporting,
/// export or identity-verification operations are exposed here.
abstract interface class EmployeeUsageStore {
  Future<void> initialize(DateTime observedAt);
  Future<void> confirmContext(TrainingBranch branch, DateTime observedAt);
  Future<void> append(EmployeeUsageTimeline timeline, EmployeeUsageEvent event);
  Future<void> close();
}
