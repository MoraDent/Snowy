import 'package:flutter_bloc/flutter_bloc.dart';
import '../../training/domain/training_session.dart';
import '../domain/administrative_profile_repository.dart';

enum AdministrativeProfilePhase {
  loading,
  ready,
  notFound,
  permissionDenied,
  identityUnresolved,
  contextUnavailable,
  error,
}

class AdministrativeProfileState {
  const AdministrativeProfileState({
    this.phase = AdministrativeProfilePhase.loading,
    this.profile,
  }) : assert((phase == AdministrativeProfilePhase.ready) == (profile != null));
  final AdministrativeProfilePhase phase;
  final AdministrativeProfile? profile;
}

class AdministrativeProfileCubit extends Cubit<AdministrativeProfileState> {
  AdministrativeProfileCubit(this.repository)
    : super(const AdministrativeProfileState()) {
    final source = repository;
    if (source is TrainingSessionSource) {
      _session = (source as TrainingSessionSource).trainingSession;
      _session!.addListener(_authorizationChanged);
    }
  }
  TrainingSession? _session;
  void _authorizationChanged() {
    _revision++;
    if (!isClosed)
      emit(
        AdministrativeProfileState(
          phase: _session?.contextValid == false
              ? AdministrativeProfilePhase.contextUnavailable
              : !repository.canReadAdministrativeProfile ||
                    _session?.valid == false
              ? AdministrativeProfilePhase.permissionDenied
              : AdministrativeProfilePhase.contextUnavailable,
        ),
      );
  }

  @override
  Future<void> close() {
    _session?.removeListener(_authorizationChanged);
    return super.close();
  }

  final AdministrativeProfileRepository repository;
  int _revision = 0;
  Future<void> load(String reference) async {
    final revision = ++_revision;
    emit(
      const AdministrativeProfileState(),
    ); // Never retain previously read data.
    try {
      final result = await repository.readAdministrativeProfile(reference);
      if (isClosed || revision != _revision) return;
      final phase = switch (result.status) {
        AdministrativeReadStatus.ready => AdministrativeProfilePhase.ready,
        AdministrativeReadStatus.notFound =>
          AdministrativeProfilePhase.notFound,
        AdministrativeReadStatus.permissionDenied =>
          AdministrativeProfilePhase.permissionDenied,
        AdministrativeReadStatus.identityUnresolved =>
          AdministrativeProfilePhase.identityUnresolved,
        AdministrativeReadStatus.contextUnavailable =>
          AdministrativeProfilePhase.contextUnavailable,
      };
      emit(AdministrativeProfileState(phase: phase, profile: result.profile));
    } catch (_) {
      if (!isClosed && revision == _revision)
        emit(
          const AdministrativeProfileState(
            phase: AdministrativeProfilePhase.error,
          ),
        );
    }
  }
}
