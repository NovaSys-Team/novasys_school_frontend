enum VehicleType { schoolVan, miniBus, bus }

class RequiredDocument {
  const RequiredDocument({
    required this.id,
    required this.name,
    required this.meta,
    this.isNew = false,
    this.done = false,
  });

  final String id;
  final String name;
  final String meta;
  final bool isNew;
  final bool done;

  RequiredDocument copyWith({bool? done}) =>
      RequiredDocument(
        id: id,
        name: name,
        meta: meta,
        isNew: isNew,
        done: done ?? this.done,
      );
}
