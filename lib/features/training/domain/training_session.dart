import 'package:flutter/foundation.dart';

/// In-process role simulation only. A new role session is an explicit training
/// grant; no credentials, production revocation or shared-device trust implied.
class TrainingSession extends ChangeNotifier {
  TrainingSession(this.actorId, {bool valid = true})
    : _valid = valid,
      _administrativeRead = actorId == 'admin-reader';
  final String actorId;
  bool _valid, _administrativeRead, _contextValid = true;
  int _revision = 0;
  int get revision => _revision;
  bool get valid => _valid;
  bool get contextValid => _contextValid;
  bool get administrativeRead => _valid && _contextValid && _administrativeRead;
  String get organizationId => 'training-org';
  String get branchId =>
      _contextValid ? 'training-branch' : 'unavailable-training-context';
  void _changed() {
    _revision++;
    notifyListeners();
  }

  void revokeAdministrativeRead() {
    if (!_administrativeRead) return;
    _administrativeRead = false;
    _changed();
  }

  void loseContext() {
    if (!_contextValid) return;
    _contextValid = false;
    _changed();
  }

  void restoreOriginalContext() {
    if (_contextValid || !_valid) return;
    _contextValid = true;
    _changed();
  }

  void invalidateAuthorization() {
    if (!_valid) return;
    _valid = false;
    _changed();
  }
}

abstract class TrainingSessionSource {
  TrainingSession get trainingSession;
}
