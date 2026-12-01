import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:snowy_clinic/features/dashboard/dashboard_screen.dart';
import 'package:snowy_clinic/features/training/domain/training_session.dart';
import 'clinical_store.dart';

typedef SummaryState = ({Map<String, int>? data, bool denied});

class TrainingDashboardCubit extends Cubit<SummaryState> {
  TrainingDashboardCubit(this.store, this.session)
    : super((data: null, denied: false)) {
    session.addListener(lock);
  }
  final ClinicalTrainingStore store;
  final TrainingSession session;
  void lock() {
    if (!isClosed) emit((data: null, denied: true));
  }

  Future<void> refresh() async {
    if (state.denied) return;
    try {
      final data = await store.activitySummary(session);
      if (!isClosed && !state.denied) emit((data: data, denied: false));
    } catch (_) {
      lock();
    }
  }

  @override
  Future<void> close() {
    session.removeListener(lock);
    return super.close();
  }
}

class TrainingDashboard extends StatelessWidget {
  const TrainingDashboard(this.store, this.session, this.english, {super.key});
  final ClinicalTrainingStore store;
  final TrainingSession session;
  final bool english;
  static const labels = {
    'appointments': ('مواعيد اليوم', "Today's appointments"),
    'waiting': ('المرضى في الانتظار', 'Waiting patients'),
    'active': ('الزيارات المفتوحة', 'Active visits'),
    'completed': ('زيارات اكتملت اليوم', 'Visits completed today'),
    'pending': ('إجراءات علاج متبقية', 'Pending treatment items'),
    'registered': ('تسجيلات اليوم', 'New patients today'),
  };
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => TrainingDashboardCubit(store, session)..refresh(),
    child: BlocBuilder<TrainingDashboardCubit, SummaryState>(
      builder: (context, state) => Scaffold(
        appBar: AppBar(
          title: Text(english ? 'Dashboard' : 'لوحة المتابعة'),
          actions: [
            IconButton(
              onPressed: context.read<TrainingDashboardCubit>().refresh,
              icon: const Icon(Icons.refresh),
              tooltip: english ? 'Refresh' : 'تحديث',
            ),
          ],
        ),
        body: state.denied
            ? Center(child: Text(english ? 'Access closed' : 'انتهى الوصول'))
            : state.data == null
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final entry in state.data!.entries)
                      SizedBox(
                        width: 220,
                        child: DashboardStatCard(
                          title: english
                              ? labels[entry.key]!.$2
                              : labels[entry.key]!.$1,
                          value: entry.value.toString(),
                          note: english ? 'Current branch' : 'الفرع الحالي',
                          icon: Icons.assessment_outlined,
                          color: Theme.of(
                            context,
                          ).colorScheme.secondaryContainer,
                        ),
                      ),
                  ],
                ),
              ),
      ),
    ),
  );
}
