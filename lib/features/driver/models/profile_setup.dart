/// Driver personal and bank details, loaded from the backend.
///
/// Every field is nullable or empty by default — the backend fills them in,
/// not the model. Use [copyWith] to update a single field without rewriting
/// the whole object.
class DriverProfile {
  const DriverProfile({
    this.firstName = '',
    this.lastName = '',
    this.phone = '',
    this.email = '',
    this.nic = '',
    this.licenseNo = '',
    this.address = '',
    this.bankName = '',
    this.bankBranch = '',
    this.accountNumber = '',
    this.accountHolder = '',
    this.photoUrl,
  });

  final String firstName;
  final String lastName;
  final String phone;
  final String email;
  final String nic;
  final String licenseNo;
  final String address;
  final String bankName;
  final String bankBranch;
  final String accountNumber;
  final String accountHolder;
  final String? photoUrl;

  String get fullName => '$firstName $lastName'.trim();

  DriverProfile copyWith({
    String? firstName,
    String? lastName,
    String? phone,
    String? email,
    String? nic,
    String? licenseNo,
    String? address,
    String? bankName,
    String? bankBranch,
    String? accountNumber,
    String? accountHolder,
    String? photoUrl,
  }) => DriverProfile(
    firstName: firstName ?? this.firstName,
    lastName: lastName ?? this.lastName,
    phone: phone ?? this.phone,
    email: email ?? this.email,
    nic: nic ?? this.nic,
    licenseNo: licenseNo ?? this.licenseNo,
    address: address ?? this.address,
    bankName: bankName ?? this.bankName,
    bankBranch: bankBranch ?? this.bankBranch,
    accountNumber: accountNumber ?? this.accountNumber,
    accountHolder: accountHolder ?? this.accountHolder,
    photoUrl: photoUrl ?? this.photoUrl,
  );
}

class VehicleSetup {
  const VehicleSetup({
    this.make = '',
    this.model = '',
    this.year = '',
    this.plateNumber = '',
    this.color = '',
    this.seatCapacity = 0,
    this.availableSeats,
    this.vehicleType = '',
    this.acAvailable = false,
    this.femaleAttendant = false,
  });

  final String make;
  final String model;
  final String year;
  final String plateNumber;
  final String color;
  final int seatCapacity;

  /// How many seats the driver still has free. Null means the backend has
  /// not told us yet; the UI must not guess a number.
  final int? availableSeats;

  /// Backend enum string: SCHOOL_VAN, MINI_BUS or BUS. Empty when unknown.
  final String vehicleType;

  final bool acAvailable;
  final bool femaleAttendant;

  VehicleSetup copyWith({
    String? make,
    String? model,
    String? year,
    String? plateNumber,
    String? color,
    int? seatCapacity,
    int? availableSeats,
    String? vehicleType,
    bool? acAvailable,
    bool? femaleAttendant,
  }) => VehicleSetup(
    make: make ?? this.make,
    model: model ?? this.model,
    year: year ?? this.year,
    plateNumber: plateNumber ?? this.plateNumber,
    color: color ?? this.color,
    seatCapacity: seatCapacity ?? this.seatCapacity,
    availableSeats: availableSeats ?? this.availableSeats,
    vehicleType: vehicleType ?? this.vehicleType,
    acAvailable: acAvailable ?? this.acAvailable,
    femaleAttendant: femaleAttendant ?? this.femaleAttendant,
  );
}

class PricingSetup {
  const PricingSetup({this.pricePerKm = 0});

  /// Monthly fee in LKR for each km from home to school. Zero means
  /// "nothing saved yet".
  final int pricePerKm;
}

class SchoolEntry {
  const SchoolEntry({
    this.id,
    required this.name,
    required this.arriveAt,
    required this.leaveAt,
  });

  /// Primary key from the backend. `null` for an entry built from a picker
  /// before the server has assigned one.
  final int? id;
  final String name;
  final String arriveAt;
  final String leaveAt;
}

class RouteSetup {
  const RouteSetup({
    this.schools = const [],
    this.areas = const [],
    this.startPoint = '',
  });

  final List<SchoolEntry> schools;
  final List<String> areas;
  final String startPoint;
}

