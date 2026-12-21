enum VehicleType { schoolVan, miniBus, bus }

enum VerificationStatus { draft, underReview, approved, rejected }

class RequiredDocument {
  const RequiredDocument({
    required this.id,
    required this.name,
    required this.meta,
    this.isNew = false,
    this.done = false,
    this.rejected = false,
  });

  final String id;
  final String name;
  final String meta;
  final bool isNew;
  final bool done;
  final bool rejected;

  RequiredDocument copyWith({bool? done, bool? rejected}) =>
      RequiredDocument(
        id: id,
        name: name,
        meta: meta,
        isNew: isNew,
        done: done ?? this.done,
        rejected: rejected ?? this.rejected,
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
