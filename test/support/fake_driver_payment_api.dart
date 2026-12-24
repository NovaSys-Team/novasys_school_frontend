import 'package:novasys_school_frontend/features/driver/controllers/driver_payment_controller.dart';
import 'package:novasys_school_frontend/features/driver/services/driver_payment_api.dart';

/// Puts a fresh controller, backed by a fresh [FakeDriverPaymentApi], in place
/// of the global one every driver screen reads, and waits for [month] to load.
/// October 2026 is the month the team's verified figures belong to.
Future<FakeDriverPaymentApi> useFakeDriverPayments({DateTime? month}) async {
  final api = FakeDriverPaymentApi();
  driverPayments.api = api;
  await driverPayments.selectMonth(month ?? DateTime(2026, 10));
  return api;
}

/// A stand-in for the backend in driver payment tests.
///
/// It answers like the real `/api/driver/payments/**` endpoints: the month
/// summary and the settlement are WORKED OUT from the student lines, exactly as
/// the backend does it - earnings are only the paid lines, the fee is 5% of
/// those earnings, and net is earnings minus the fee. Nothing is hand-typed, so
/// a test that reconciles the two is testing the app's mapping, not a figure
/// someone wrote down twice.
///
/// The seeded month is October 2026, the figures the team verified against the
/// designs: 14 children, 12 paid, collected LKR 102,000, fee 5,100,
/// net 96,900, unpaid 12,456.
class FakeDriverPaymentApi extends DriverPaymentApi {
  FakeDriverPaymentApi() {
    for (var month = 6; month <= 11; month++) {
      seedMonth(2026, month);
    }
  }

  /// The service fee the backend keeps, as a percentage.
  static const feePercent = 5.0;

  /// Student lines per month key ("2026-10").
  final rows = <String, List<DriverStudentRow>>{};

  /// Settlement status per month key. Anything not listed is SCHEDULED.
  final statuses = <String, String>{
    '2026-06': 'FAILED',
    '2026-07': 'PROCESSING',
    '2026-08': 'PAID',
    '2026-09': 'PAID',
    '2026-10': 'SCHEDULED',
    '2026-11': 'DRAFT',
  };

  /// Every reminder sent, in order.
  final remindersSent = <int>[];

  /// The account the settlements were built against. Like the backend, this is
  /// frozen onto each settlement, so changing [account] later does NOT rewrite
  /// where past payouts went.
  DriverBankAccountData? settlementAccount = const DriverBankAccountData(
    bankName: 'Sample Bank',
    accountHolder: 'Ruwan Jayasinghe',
    maskedAccount: 'Sample Bank ••4417',
    branch: 'Nugegoda',
  );

  /// When set, every call fails with this.
  DriverPaymentApiException? failure;

  static const _names = [
    'Thisal G.',
    'Hiruni B.',
    'Sanuli P.',
    'Kavin P.',
    'Amaya S.',
    'Dinuka M.',
    'Sethmi K.',
    'Nethul D.',
    'Yenuli R.',
    'Thineth S.',
    'Ayesha F.',
    'Ravindu P.',
    'Dulani S.',
    'Senal W.',
  ];

  static const _amounts = [
    5616.0,
    6840.0,
    7680.0,
    7680.0,
    6120.0,
    8400.0,
    9600.0,
    9000.0,
    7800.0,
    8400.0,
    9600.0,
    9000.0,
    9600.0,
    9120.0,
  ];

  static String monthKey(int year, int month) =>
      '$year-${month.toString().padLeft(2, '0')}';

  /// Builds one month of student lines. In October the first child is overdue
  /// and the second is due; in November only the second is due; every other
  /// month is fully paid.
  void seedMonth(int year, int month) {
    final key = monthKey(year, month);
    rows[key] = [
      for (var i = 0; i < _names.length; i++)
        DriverStudentRow(
          // Invoice line ids are plain database ids. These are laid out as
          // <month><line> so a test can name one and still read it.
          invoiceLineId: month * 100 + i + 1,
          studentName: _names[i],
          parentName: switch (i) {
            0 => 'Chathura Gunawardena',
            1 => 'Nimali Bandara',
            _ => 'Parent of ${_names[i]}',
          },
          amount: _amounts[i],
          distanceKm: i == 0 ? 7.8 : 6.0 + i * 0.4,
          tripOption: i == 0 ? 'MORNING' : 'BOTH_TRIPS',
          dueDate: DateTime(year, month, i == 1 ? 22 : 15),
          status: switch (i) {
            0 when month == 10 => 'OVERDUE',
            1 when month == 10 || month == 11 => 'DUE',
            _ => 'PAID',
          },
        ),
    ];
  }

  List<DriverStudentRow> _rowsFor(String month) => rows[month] ?? const [];

  double _sum(Iterable<DriverStudentRow> lines) =>
      lines.fold(0.0, (total, line) => total + line.amount);

  Iterable<DriverStudentRow> _paid(String month) =>
      _rowsFor(month).where((line) => line.status.toUpperCase() == 'PAID');

  Iterable<DriverStudentRow> _unpaid(String month) =>
      _rowsFor(month).where((line) => line.status.toUpperCase() != 'PAID');

  void _checkFailure() {
    if (failure case final error?) throw error;
  }

  @override
  Future<DriverMonthSummary> monthSummary(String month) async {
    _checkFailure();
    final gross = _sum(_paid(month));
    final fee = gross * feePercent / 100;
    return DriverMonthSummary(
      month: month,
      grossEarnings: gross,
      feePercent: feePercent,
      feeAmount: fee,
      netAmount: gross - fee,
      paidCount: _paid(month).length,
      unpaidCount: _unpaid(month).length,
      unpaidAmount: _sum(_unpaid(month)),
    );
  }

  @override
  Future<List<DriverStudentRow>> students(
    String month, {
    String? query,
    String? status,
  }) async {
    _checkFailure();
    return _rowsFor(month)
        .where(
          (line) =>
              (status == null ||
                  line.status.toUpperCase() == status.toUpperCase()) &&
              (query == null ||
                  '${line.studentName} ${line.parentName}'
                      .toLowerCase()
                      .contains(query.toLowerCase())),
        )
        .toList();
  }

  @override
  Future<String> sendReminder(int invoiceLineId) async {
    _checkFailure();
    remindersSent.add(invoiceLineId);
    return 'Reminder sent.';
  }

  @override
  Future<DriverSettlementData> settlement(String month) async {
    _checkFailure();
    return _settlementFor(month);
  }

  @override
  Future<List<DriverSettlementData>> settlementHistory() async {
    _checkFailure();
    final keys = rows.keys.toList()..sort((a, b) => b.compareTo(a));
    return [for (final key in keys) _settlementFor(key)];
  }

  DriverSettlementData _settlementFor(String month) {
    final parts = month.split('-');
    final year = int.parse(parts[0]), number = int.parse(parts[1]);
    final gross = _sum(_paid(month));
    final fee = gross * feePercent / 100;
    return DriverSettlementData(
      settlementCode: 'PO-$year${parts[1]}',
      settlementMonth: DateTime(year, number),
      // NovaSys settles drivers on the 5th of the following month.
      settlementDate: DateTime(year, number + 1, 5),
      grossEarnings: gross,
      feePercent: feePercent,
      feeAmount: fee,
      netAmount: gross - fee,
      paidCount: _paid(month).length,
      unpaidCount: _unpaid(month).length,
      unpaidAmount: _sum(_unpaid(month)),
      // A month with no lines at all is still a DRAFT the backend made on
      // read, with every figure at zero.
      status: rows.containsKey(month)
          ? (statuses[month] ?? 'SCHEDULED')
          : 'DRAFT',
      note: '',
      bankName: settlementAccount?.bankName ?? '',
      maskedAccount: settlementAccount?.maskedAccount ?? '',
      accountHolder: settlementAccount?.accountHolder ?? '',
      branch: settlementAccount?.branch ?? '',
    );
  }

  /// The account the fake backend holds. Null until one is saved.
  DriverBankAccountData? account = const DriverBankAccountData(
    bankName: 'Sample Bank',
    accountHolder: 'Ruwan Jayasinghe',
    maskedAccount: '••••4417',
    branch: 'Nugegoda',
  );

  /// Every account number the app sent, in order. Tests check the full number
  /// never comes back out again.
  final accountNumbersSent = <String>[];

  @override
  Future<DriverBankAccountData> bankAccount() async {
    _checkFailure();
    if (account case final saved?) return saved;
    throw DriverPaymentApiException(
      'No bank account has been added yet.',
      statusCode: 404,
    );
  }

  @override
  Future<DriverBankAccountData> updateBankAccount({
    required String bankName,
    required String accountHolder,
    required String accountNumber,
    required String branch,
  }) async {
    _checkFailure();
    accountNumbersSent.add(accountNumber);
    final digits = accountNumber.trim();
    return account = DriverBankAccountData(
      bankName: bankName.trim(),
      accountHolder: accountHolder.trim(),
      // Like the backend: only the last four digits ever come back.
      maskedAccount: '••••${digits.substring(digits.length - 4)}',
      branch: branch.trim(),
    );
  }

  double pricePerKm = 1200;

  @override
  Future<DriverPricingData> pricing() async {
    _checkFailure();
    return DriverPricingData(pricePerKm: pricePerKm);
  }

  @override
  Future<DriverPricingData> updatePricing(num pricePerKm) async {
    _checkFailure();
    this.pricePerKm = pricePerKm.toDouble();
    return DriverPricingData(pricePerKm: this.pricePerKm);
  }
}
