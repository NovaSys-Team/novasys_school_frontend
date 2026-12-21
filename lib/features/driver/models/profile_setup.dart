class DriverProfile {
  const DriverProfile({
    this.firstName = 'Ruwan',
    this.lastName = 'Jayasinghe',
    this.phone = '+94 77 123 4567',
    this.email = 'ruwan@novasys.lk',
    this.nic = '199012345678',
    this.licenseNo = 'B1234567',
    this.address = '42 Galle Road, Nugegoda',
    this.bankName = 'Bank of Ceylon',
    this.bankBranch = 'Nugegoda',
    this.accountNumber = '****4417',
    this.accountHolder = 'Ruwan Jayasinghe',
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

  String get fullName => '$firstName $lastName';
}

class VehicleSetup {
  const VehicleSetup({
    this.make = 'Toyota',
    this.model = 'HiAce',
    this.year = '2019',
    this.plateNumber = 'WP PH-4521',
    this.color = 'White',
    this.seatCapacity = 14,
    this.acAvailable = true,
    this.femaleAttendant = true,
  });

  final String make;
  final String model;
  final String year;
  final String plateNumber;
  final String color;
  final int seatCapacity;
  final bool acAvailable;
  final bool femaleAttendant;
}

class PricingSetup {
  const PricingSetup({
    this.baseFare = 3000,
    this.perKmRate = 60,
    this.monthlyRate = 7500,
  });

  final int baseFare;
  final int perKmRate;
  final int monthlyRate;
}

class SchoolEntry {
  const SchoolEntry({
    required this.name,
    required this.area,
  });

  final String name;
  final String area;
}

class RouteSetup {
  const RouteSetup({
    this.schools = const [
      SchoolEntry(name: 'Royal College', area: 'Colombo 07'),
      SchoolEntry(name: 'Visakha Vidyalaya', area: 'Colombo 05'),
    ],
    this.startPoint = 'Nugegoda',
  });

  final List<SchoolEntry> schools;
  final String startPoint;
}

class HomePointSetup {
  const HomePointSetup({
    this.latitude = 6.8649,
    this.longitude = 79.8997,
    this.address = '42 Galle Road, Nugegoda',
  });

  final double latitude;
  final double longitude;
  final String address;
}
