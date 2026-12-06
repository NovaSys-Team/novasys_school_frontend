enum StudentPaymentStatus { paid, due, overdue }

enum DriverPayoutStatus { scheduled, processing, paid, failed }

class DriverStudentPayment {
  const DriverStudentPayment({
    required this.id,
    required this.student,
    required this.parent,
    required this.amount,
    required this.distance,
    required this.dueDate,
    required this.status,
    this.trip = 'morning',
  });
  final String id, student, parent, trip;
  final int amount;
  final double distance;
  final DateTime dueDate;
  final StudentPaymentStatus status;
}

class DriverBank {
  const DriverBank({
    required this.name,
    required this.holder,
    required this.lastFour,
    required this.branch,
  });
  final String name, holder, lastFour, branch;
  String get masked => '$name ••$lastFour';
}

class DriverPayout {
  const DriverPayout({
    required this.id,
    required this.month,
    required this.date,
    required this.earnings,
    required this.unpaid,
    required this.paidCount,
    required this.unpaidCount,
    required this.status,
    required this.bank,
    this.note = '',
  });
  final String id, note;
  final DateTime month, date;
  final int earnings, unpaid, paidCount, unpaidCount;
  final DriverPayoutStatus status;
  final DriverBank bank;
  int get fee => (earnings * 5 / 100).round();
  int get net => earnings - fee;
}
