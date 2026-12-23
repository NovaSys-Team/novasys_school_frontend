enum StudentPaymentStatus { paid, due, overdue }

// draft is the backend's first state for a settlement: a preview that is
// recalculated every time it is read, until an admin approves it and the
// figures are frozen.
enum DriverPayoutStatus { draft, scheduled, processing, paid, failed }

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
    required this.fee,
    required this.net,
    required this.paidCount,
    required this.unpaidCount,
    required this.status,
    this.note = '',
    this.bankName = '',
    this.maskedAccount = '',
    this.accountHolder = '',
    this.branch = '',
  });
  final String id, note;
  final DateTime month, date;
  final int earnings, unpaid, paidCount, unpaidCount;

  // fee and net are the BACKEND's figures, not a 5% sum worked out here.
  //
  // The backend decides what it actually transfers, and it is the only place
  // that knows the real service-fee percent. If the app did its own
  // "earnings x 5%" arithmetic the two could drift apart - the team changes the
  // percent, or a rounding of half a rupee lands the other way - and the driver
  // would read one amount on this screen and receive a different one in the
  // bank. One source of truth, so the app and the payout always agree.
  final int fee, net;

  final DriverPayoutStatus status;

  // The account THIS payout went into, as the backend recorded it when the
  // settlement was built - not whatever account the driver uses today. A
  // driver who changes banks must still see where last month's money actually
  // landed, so these travel with the payout instead of being read live.
  final String bankName, maskedAccount, accountHolder, branch;
}
