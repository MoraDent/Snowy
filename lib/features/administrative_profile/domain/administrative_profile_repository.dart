/// Allowlisted administrative read projection; deliberately not a Patient.
class AdministrativeProfile {
  const AdministrativeProfile({
    required this.name,
    required this.reference,
    this.birthYear,
    this.phoneLastFour,
  });
  final String name;
  final String reference;
  final int? birthYear;
  final String? phoneLastFour;
}

enum AdministrativeReadStatus {
  ready,
  notFound,
  permissionDenied,
  identityUnresolved,
  contextUnavailable,
}

class AdministrativeReadResult {
  const AdministrativeReadResult.ready(AdministrativeProfile value)
    : status = AdministrativeReadStatus.ready,
      profile = value;
  const AdministrativeReadResult.notFound()
    : status = AdministrativeReadStatus.notFound,
      profile = null;
  const AdministrativeReadResult.permissionDenied()
    : status = AdministrativeReadStatus.permissionDenied,
      profile = null;
  const AdministrativeReadResult.identityUnresolved()
    : status = AdministrativeReadStatus.identityUnresolved,
      profile = null;
  const AdministrativeReadResult.contextUnavailable()
    : status = AdministrativeReadStatus.contextUnavailable,
      profile = null;
  final AdministrativeReadStatus status;
  final AdministrativeProfile? profile;
}

abstract class AdministrativeProfileRepository {
  bool get canReadAdministrativeProfile;

  /// Authorization and persisted synthetic identity context are rechecked even
  /// when called directly. Selection or a UI flag cannot authorize this read.
  Future<AdministrativeReadResult> readAdministrativeProfile(String reference);
}
