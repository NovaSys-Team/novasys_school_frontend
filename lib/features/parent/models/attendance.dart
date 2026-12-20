import 'driver_search.dart';

enum AttendanceTrip {
  morning('Morning pickup', 6, 30),
  afternoon('Afternoon return', 13, 0);

  const AttendanceTrip(this.label, this.hour, this.minute);
  final String label;
  final int hour;
  final int minute;

  DateTime cutoff(DateTime date) =>
      DateTime(date.year, date.month, date.day, hour, minute);
}

enum AbsencePeriod {
  morning('Morning pickup', [AttendanceTrip.morning]),
  afternoon('Afternoon return', [AttendanceTrip.afternoon]),
  wholeDay('Whole day', AttendanceTrip.values);

  const AbsencePeriod(this.label, this.trips);
  final String label;
  final List<AttendanceTrip> trips;
}

enum AbsenceReason {
  sick('Sick'),
  medical('Medical appointment'),
  family('Family event'),
  other('Other');

  const AbsenceReason(this.label);
  final String label;
}

enum TripStatus {
  travelled('Travelled'),
  absent('Absent'),
  holiday('Holiday'),
  scheduled('Scheduled'),
  unavailable('No trip');

  const TripStatus(this.label);
  final String label;
}

class AbsenceRecord {
  const AbsenceRecord(
    this.id,
    this.assignment,
    this.date,
    this.period,
    this.reason,
  );

  final int id;
  final SeatRequest assignment;
  final DateTime date;
  final AbsencePeriod period;
  final AbsenceReason reason;
}

class AttendanceLeg {
  const AttendanceLeg(this.status, {this.boarded, this.droppedOff});

  final TripStatus status;
  final DateTime? boarded;
  final DateTime? droppedOff;
}

class MonthlyDriverRating {
  const MonthlyDriverRating(this.stars, this.publishAfter);

  final int stars;
  final DateTime publishAfter;
}
