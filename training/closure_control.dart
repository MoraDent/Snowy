import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:snowy_clinic/features/scheduling/scheduling_repository.dart';
import 'package:snowy_clinic/features/training/domain/training_session.dart';

import 'clinical_store.dart';

class ClosureCubit extends Cubit<AdministrativeState> {
  ClosureCubit(this.store, this.session, this.item)
    : epoch = session.revision,
      super(AdministrativeState.unavailable) {
    session.addListener(lock);
  }
  final ClinicalTrainingStore store;
  final TrainingSession session;
  final AgendaItem item;
  final int epoch;
  bool busy = false;
  void lock() {
    if (!isClosed) emit(AdministrativeState.unavailable);
  }

  Future<void> run({bool commit = false}) async {
    if (busy ||
        epoch != session.revision ||
        (commit && state != AdministrativeState.ready))
      return;
    busy = true;
    try {
      final state =
          await (commit
              ? store.closeAdministratively
              : store.administrativeState)(
            session,
            item.branchId,
            item.id,
            item.reference,
          );
      if (!isClosed && epoch == session.revision) emit(state);
    } catch (_) {
      if (!isClosed && epoch == session.revision)
        emit(AdministrativeState.failed);
    } finally {
      busy = false;
    }
  }

  @override
  Future<void> close() {
    session.removeListener(lock);
    return super.close();
  }
}

class ClosureControl extends StatelessWidget {
  const ClosureControl(
    this.store,
    this.session,
    this.item,
    this.en, {
    super.key,
  });
  final ClinicalTrainingStore store;
  final TrainingSession session;
  final AgendaItem item;
  final bool en;
  @override
  Widget build(BuildContext context) => BlocProvider(
    key: ValueKey((session, item.id)),
    create: (_) => ClosureCubit(store, session, item)..run(),
    child: BlocBuilder<ClosureCubit, AdministrativeState>(
      builder: (context, state) => switch (state) {
        AdministrativeState.unavailable => const SizedBox.shrink(),
        AdministrativeState.failed => TextButton(
          onPressed: () => context.read<ClosureCubit>().run(),
          child: Text(
            en
                ? 'Could not verify closure. Retry'
                : 'تعذّر التحقق من الإغلاق. حاول تاني',
          ),
        ),
        AdministrativeState.closed => Text(
          en ? 'Administratively closed' : 'الزيارة مغلقة إداريًا',
        ),
        AdministrativeState.ready => FilledButton.tonal(
          key: const Key('training-administrative-closure'),
          onPressed: () => context.read<ClosureCubit>().run(commit: true),
          child: Text(
            en ? 'Close visit administratively' : 'إغلاق الزيارة إداريًا',
          ),
        ),
      },
    ),
  );
}
