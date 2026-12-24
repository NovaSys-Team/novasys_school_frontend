/// The vehicle type the driver picks at D01, matching the backend enum
/// (SCHOOL_VAN / MINI_BUS / BUS).
enum VehicleType {
  schoolVan('SCHOOL_VAN'),
  miniBus('MINI_BUS'),
  bus('BUS');

  const VehicleType(this.apiValue);

  final String apiValue;

  static VehicleType? fromApi(String? value) {
    for (final v in VehicleType.values) {
      if (v.apiValue == value) return v;
    }
    return null;
  }
}

/// Where the driver stands with admin review, matching the backend enum
/// (DRAFT / PENDING / VERIFIED / REJECTED).
enum VerificationStatus {
  draft('DRAFT'),
  underReview('PENDING'),
  approved('VERIFIED'),
  rejected('REJECTED');

  const VerificationStatus(this.apiValue);

  final String apiValue;

  static VerificationStatus fromApi(String? value) {
    for (final s in VerificationStatus.values) {
      if (s.apiValue == value) return s;
    }
    return VerificationStatus.draft;
  }
}

class RequiredDocument {
  const RequiredDocument({
    required this.id,
    required this.name,
    required this.meta,
    required this.apiType,
    this.isNew = false,
    this.done = false,
    this.rejected = false,
    this.rejectionNote,
    this.originalFileName,
  });

  /// Short id used by the screen widgets.
  final String id;
  final String name;
  final String meta;

  /// Backend enum value for POST /api/driver/verification/documents/{type}.
  /// Uppercase, matches DocumentType on the server.
  final String apiType;

  final bool isNew;

  /// True when the backend has a file for this document (any status).
  final bool done;

  /// True when the backend's status for this document is REJECTED.
  final bool rejected;

  /// The admin's note on a rejected document.
  final String? rejectionNote;

  /// The filename the driver originally uploaded, to show in the list.
  final String? originalFileName;

  RequiredDocument copyWith({
    bool? done,
    bool? rejected,
    String? rejectionNote,
    String? originalFileName,
  }) => RequiredDocument(
    id: id,
    name: name,
    meta: meta,
    apiType: apiType,
    isNew: isNew,
    done: done ?? this.done,
    rejected: rejected ?? this.rejected,
    rejectionNote: rejectionNote ?? this.rejectionNote,
    originalFileName: originalFileName ?? this.originalFileName,
  );
}

class AdminReview {
  const AdminReview({
    required this.note,
    required this.adminName,
    required this.reviewedAt,
  });

  final String note;
  final String adminName;
  final String reviewedAt;
}
