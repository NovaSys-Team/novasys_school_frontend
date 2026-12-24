import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/driver_payment.dart';
import '../services/driver_payment_api.dart';

/// Driver payment screens, backed by the real NovaSys backend.
///
/// The screens read [students], [payouts] and [bank] straight inside their
/// build methods, so everything the backend sends is cached here and handed
/// back without waiting. The first read of a month that has not been fetched
/// starts the fetch, and the screen repaints when the answer arrives.
class DriverPaymentController extends ChangeNotifier {
  DriverPaymentController({DriverPaymentApi? api, this.delay = Duration.zero})
    : api = api ?? DriverPaymentApi();

  /// The backend client. Settable so a test can put a fake in its place
  /// without replacing the controller the screens are already listening to,
  /// the same way demoAuth.api works.
  DriverPaymentApi api;

  /// Kept so existing call sites still compile. Nothing is faked any more, so
  /// the only wait is the real network round trip.
  final Duration delay;

  /// "Overdue N days" on the students list counts from this date. It used to be
  /// a fixed demo day; now it is simply today. The name stays so the screen
  /// that reads it does not have to change.
  static DateTime get demoDate => DateTime.now();

  static DateTime _thisMonth() {
    final now = DateTime.now();
    return DateTime(now.year, now.month);
  }

  DateTime _month = _thisMonth();
  DateTime get month => _month;

  bool loading = false, savingBank = false;

  /// The last message the backend refused a request with, or null. The screens
  /// do not show it yet, but a failure is no longer swallowed in silence.
  String? error;

  bool _disposed = false;
  int _generation = 0;

  /// Which month the cached lists below belong to, and which one is in flight.
  String? _loadedMonth, _loadingMonth;

  /// The load already running, if there is one.
  Future<void>? _inFlight;

  List<DriverStudentPayment> _students = const [];
  List<DriverSettlementData> _settlements = const [];

  static const _noBank = DriverBank(
    name: '',
    holder: '',
    lastFour: '',
    branch: '',
  );
  DriverBank _bank = _noBank;
  bool _bankLoaded = false;

  DriverBank get bank {
    _ensureLoaded();
    return _bank;
  }

  final Set<String> _reminded = {};
  final Set<String> _sending = {};
  bool reminded(String id) => _reminded.contains(id);
  bool sending(String id) => _sending.contains(id);

  /// The backend wants the month as "2026-10".
  String get _monthKey =>
      '${_month.year}-${_month.month.toString().padLeft(2, '0')}';

  List<DriverStudentPayment> get students {
    _ensureLoaded();
    return List.unmodifiable(_students);
  }

  /// Filtering stays on the device, over the rows the backend already sent, so
  /// typing in the search box gives an answer on the same frame instead of
  /// firing a request per keystroke.
  List<DriverStudentPayment> filtered(
    String query,
    StudentPaymentStatus? status,
  ) => students
      .where(
        (s) =>
            (status == null || s.status == status) &&
            '${s.student} ${s.parent}'.toLowerCase().contains(
              query.trim().toLowerCase(),
            ),
      )
      .toList();

  int count(StudentPaymentStatus status) =>
      students.where((s) => s.status == status).length;

  List<DriverPayout> get payouts {
    _ensureLoaded();
    return List.unmodifiable(_settlements.map(_toPayout));
  }

  DriverPayout? get currentPayout {
    for (final p in payouts) {
      if (p.month == month) return p;
    }
    return null;
  }

  DriverPayout? payout(String id) {
    for (final p in payouts) {
      if (p.id == id) return p;
    }
    return null;
  }

  List<DriverPayout> get history =>
      payouts.where((p) => p.month.isBefore(month)).toList();

  Future<void> selectMonth(DateTime value) async {
    _month = DateTime(value.year, value.month);
    _students = const [];
    _settlements = const [];
    _loadedMonth = null;
    // Anything still in flight was fetching the month just left behind.
    _inFlight = null;
    await refresh();
  }

  /// Fetches this month's students and settlements, plus the bank account the
  /// first time round.
  ///
  /// When a load is already running this JOINS it instead of starting a
  /// second, so awaiting refresh() always waits for an answer and a screen can
  /// never be left stuck on its spinner.
  Future<void> refresh() {
    final running = _inFlight;
    if (running != null) return running;

    late final Future<void> run;
    run = _load().whenComplete(() {
      if (identical(_inFlight, run)) _inFlight = null;
    });
    _inFlight = run;
    return run;
  }

  Future<void> _load() async {
    final key = _monthKey;
    final generation = ++_generation;
    _loadingMonth = key;
    loading = true;
    error = null;

    // A screen may ask for data while it is painting, and notifying listeners
    // during a build is not allowed, so the first repaint waits for the frame
    // in progress to finish.
    await Future<void>.delayed(Duration.zero);
    if (_stale(generation)) return;
    notifyListeners();

    try {
      // One call after another, on purpose: if the first one fails the rest are
      // never started, so there is no half-finished request left hanging.
      final rows = await api.students(key);
      final current = await api.settlement(key);
      final past = await api.settlementHistory();
      await _loadBank();
      if (_stale(generation)) return;

      _students = rows.map(_toStudent).toList();
      _settlements = _merge(current, past);
      _loadedMonth = key;
    } on DriverPaymentApiException catch (failure) {
      if (_stale(generation)) return;
      error = failure.message;
      _students = const [];
      _settlements = const [];
    }

    _loadingMonth = null;
    loading = false;
    notifyListeners();
  }

  // The month never changes without bumping the generation, so this only has
  // to guard against disposal and against an older request answering last.
  bool _stale(int generation) => _disposed || generation != _generation;

  void _ensureLoaded() {
    if (_disposed || _loadedMonth == _monthKey || _loadingMonth == _monthKey) {
      return;
    }
    unawaited(refresh());
  }

  Future<void> _loadBank() async {
    if (_bankLoaded) return;
    try {
      _applyBank(await api.bankAccount());
    } on DriverPaymentApiException catch (failure) {
      // A driver who has not added an account yet gets a 404. That is not a
      // failure to report - the bank screen simply starts empty.
      if (!failure.isNotFound) rethrow;
      _bank = _noBank;
      _bankLoaded = true;
    }
  }

  /// The history endpoint may or may not include the month being viewed, so the
  /// two lists are merged by settlement code and the freshly read month wins.
  List<DriverSettlementData> _merge(
    DriverSettlementData current,
    List<DriverSettlementData> past,
  ) {
    final byCode = <String, DriverSettlementData>{
      for (final s in past) s.settlementCode: s,
    };
    byCode[current.settlementCode] = current;
    final merged = byCode.values.toList()
      ..sort((a, b) => _monthOf(b).compareTo(_monthOf(a)));
    return merged;
  }

  DateTime _monthOf(DriverSettlementData s) {
    final value = s.settlementMonth;
    return value == null ? _month : DateTime(value.year, value.month);
  }

  DriverStudentPayment _toStudent(DriverStudentRow row) => DriverStudentPayment(
    id: row.invoiceLineId.toString(),
    student: row.studentName,
    parent: row.parentName,
    amount: row.amount.round(),
    distance: row.distanceKm,
    dueDate: row.dueDate ?? DateTime(_month.year, _month.month, 15),
    status: _studentStatus(row.status),
    trip: _tripText(row.tripOption),
  );

  DriverPayout _toPayout(DriverSettlementData s) {
    final month = _monthOf(s);
    return DriverPayout(
      id: s.settlementCode,
      month: month,
      // NovaSys settles drivers on the 5th of the following month.
      date: s.settlementDate ?? DateTime(month.year, month.month + 1, 5),
      earnings: s.grossEarnings.round(),
      unpaid: s.unpaidAmount.round(),
      fee: s.feeAmount.round(),
      net: s.netAmount.round(),
      paidCount: s.paidCount,
      unpaidCount: s.unpaidCount,
      status: _payoutStatus(s.status),
      note: s.note,
      // The backend records the account each settlement paid into. It is empty
      // only for a settlement built before the driver had an account, and for
      // those the account on file today is the best we can say.
      bankName: s.maskedAccount.isEmpty ? _bank.name : s.bankName,
      maskedAccount: s.maskedAccount.isEmpty ? _bank.masked : s.maskedAccount,
      accountHolder: s.maskedAccount.isEmpty ? _bank.holder : s.accountHolder,
      branch: s.maskedAccount.isEmpty ? _bank.branch : s.branch,
    );
  }

  void _applyBank(DriverBankAccountData data) {
    // Only the masked value ever reaches the app. The full account number is
    // never stored on the device, in the backend, or in this object.
    _bank = DriverBank(
      name: data.bankName,
      holder: data.accountHolder,
      lastFour: data.lastFour,
      branch: data.branch,
    );
    _bankLoaded = true;
  }

  Future<bool> remind(String id) async {
    if (_reminded.contains(id) || _sending.contains(id)) return false;
    final matches = _students.where((s) => s.id == id);
    if (matches.isEmpty || matches.first.status == StudentPaymentStatus.paid) {
      return false;
    }
    final invoiceLineId = int.tryParse(id);
    if (invoiceLineId == null) return false;

    _sending.add(id);
    error = null;
    notifyListeners();
    try {
      await api.sendReminder(invoiceLineId);
    } on DriverPaymentApiException catch (failure) {
      if (_disposed) return false;
      _sending.remove(id);
      error = failure.message;
      notifyListeners();
      return false;
    }
    if (_disposed) return false;
    _sending.remove(id);
    _reminded.add(id);
    notifyListeners();
    return true;
  }

  static String? requiredText(String? value) =>
      (value?.trim().length ?? 0) < 2 ? 'Enter at least 2 characters.' : null;

  static String? accountError(String? value) =>
      RegExp(r'^\d{8,16}$').hasMatch(value?.trim() ?? '')
      ? null
      : 'Enter 8–16 digits for your account number.';

  Future<bool> changeBank({
    required String name,
    required String holder,
    required String number,
    required String branch,
  }) async {
    if (savingBank) return false;
    if ([name, holder, branch].any((s) => requiredText(s) != null) ||
        accountError(number) != null) {
      throw ArgumentError('Invalid bank details');
    }
    savingBank = true;
    error = null;
    notifyListeners();
    try {
      _applyBank(
        await api.updateBankAccount(
          bankName: name,
          accountHolder: holder,
          accountNumber: number,
          branch: branch,
        ),
      );
    } on DriverPaymentApiException catch (failure) {
      if (_disposed) return false;
      savingBank = false;
      error = failure.message;
      notifyListeners();
      return false;
    }
    if (_disposed) return false;
    savingBank = false;
    notifyListeners();
    return true;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

StudentPaymentStatus _studentStatus(String raw) => switch (raw.toUpperCase()) {
  'PAID' => StudentPaymentStatus.paid,
  'OVERDUE' => StudentPaymentStatus.overdue,
  _ => StudentPaymentStatus.due,
};

DriverPayoutStatus _payoutStatus(String raw) => switch (raw.toUpperCase()) {
  'DRAFT' => DriverPayoutStatus.draft,
  'PROCESSING' => DriverPayoutStatus.processing,
  'PAID' => DriverPayoutStatus.paid,
  'FAILED' => DriverPayoutStatus.failed,
  _ => DriverPayoutStatus.scheduled,
};

String _tripText(String raw) => switch (raw.toUpperCase()) {
  'BOTH_TRIPS' => 'both trips',
  'MORNING' => 'morning',
  'AFTERNOON' => 'afternoon',
  _ => raw.toLowerCase().replaceAll('_', ' '),
};

/// The instance every driver screen reads. It is a plain variable, not a final
/// one, so a test can put a controller built on a fake API in its place.
DriverPaymentController driverPayments = DriverPaymentController();
