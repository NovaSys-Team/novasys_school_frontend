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
  const PricingSetup({this.pricePerKm = 1200});

  /// Monthly fee in LKR for each km from home to school.
  final int pricePerKm;
}

class SchoolEntry {
  const SchoolEntry({
    required this.name,
    required this.arriveAt,
    required this.leaveAt,
  });

  final String name;
  final String arriveAt;
  final String leaveAt;
}

class RouteSetup {
  const RouteSetup({
    this.schools = demoSchools,
    this.areas = const ['Rajagiriya', 'Nawala', 'Kotte'],
    this.startPoint = 'Nugegoda',
  });

  static const demoSchools = [
    SchoolEntry(name: 'Visakha Vidyalaya', arriveAt: '07:25', leaveAt: '13:40'),
    SchoolEntry(name: 'Royal College', arriveAt: '07:35', leaveAt: '13:30'),
    SchoolEntry(
      name: 'St. Bridget’s Convent',
      arriveAt: '07:20',
      leaveAt: '13:45',
    ),
  ];

  final List<SchoolEntry> schools;
  final List<String> areas;
  final String startPoint;
}

class HomePointSetup {
  const HomePointSetup({
    this.latitude = 6.9067,
    this.longitude = 79.8947,
    this.address = '18 Obeysekara Rd, Rajagiriya',
  });

  final double latitude;
  final double longitude;
  final String address;
}
