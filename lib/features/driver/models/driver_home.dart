import 'package:flutter/painting.dart';

/// The upcoming trip shown on the dark-teal card at the top of D02.
class DriverTrip {
  const DriverTrip({
    required this.type,
    required this.time,
    required this.studentCount,
    required this.schoolCount,
    required this.minutesUntilStart,
  });

  /// e.g. "Morning trip" or "Afternoon trip".
  final String type;

  /// Pickup clock time, e.g. "06:30".
  final String time;

  final int studentCount;
  final int schoolCount;
  final int minutesUntilStart;
}

/// One row of the "Absent today" list.
class AbsentStudent {
  const AbsentStudent({
    required this.name,
    required this.initial,
    required this.tripType,
    required this.reason,
    required this.stopInfo,
    required this.avatarColor,
  });

  final String name;
  final String initial;

  /// "morning" or "afternoon".
  final String tripType;

  /// e.g. "Sick".
  final String reason;

  /// e.g. "Pita Kotte stop skipped".
  final String stopInfo;

  final Color avatarColor;
}

/// The two numbers in the stat row at the bottom of D02.
class DriverHomeStats {
  const DriverHomeStats({required this.newRequests, required this.unpaidFees});

  final int newRequests;
  final int unpaidFees;
}
