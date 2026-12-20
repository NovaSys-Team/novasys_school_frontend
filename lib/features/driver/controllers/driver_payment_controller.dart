import 'package:flutter/foundation.dart';

import '../models/driver_payment.dart';

class DriverPaymentController extends ChangeNotifier {
  DriverPaymentController({this.delay = const Duration(milliseconds: 450)});
  final Duration delay;
  static final demoDate = DateTime(2026, 10, 19);
  DateTime _month = DateTime(2026, 10);
  DateTime get month => _month;
  bool loading = false, savingBank = false;
  bool _disposed = false;
  int _generation = 0;
  DriverBank _bank = const DriverBank(
    name: 'Bank of Ceylon',
    holder: 'Ruwan Jayasinghe',
    lastFour: '4417',
    branch: 'Nugegoda',
  );
  DriverBank get bank => _bank;
  static const originalBank = DriverBank(
    name: 'Bank of Ceylon',
    holder: 'Ruwan Jayasinghe',
    lastFour: '4417',
    branch: 'Nugegoda',
  );
  final Set<String> _reminded = {};
  final Set<String> _sending = {};
  bool reminded(String id) => _reminded.contains(id);
  bool sending(String id) => _sending.contains(id);
  List<DriverStudentPayment> get students {
    if (_month.year != 2026 || _month.month < 6 || _month.month > 11) {
      return const [];
    }
    const names = [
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
    const amounts = [
      5616,
      6840,
      7680,
      7680,
      6120,
      8400,
      9600,
      9000,
      7800,
      8400,
      9600,
      9000,
      9600,
      9120,
    ];
    final adjusted = amounts.toList();
    if (_month.month != 10) {
      final target = currentPayout!.earnings;
      final paidIndices = [
        for (var i = 0; i < names.length; i++)
          if (!(_month.month == 11 && i == 1)) i,
      ];
      final weight = paidIndices.fold(0, (sum, i) => sum + amounts[i]);
      var remaining = target;
      for (final i in paidIndices) {
        adjusted[i] = i == paidIndices.last
            ? remaining
            : (amounts[i] * target / weight).round();
        remaining -= adjusted[i];
      }
    }
    return List.unmodifiable(
      List.generate(
        names.length,
        (i) => DriverStudentPayment(
          id: 'DP-${_month.year}${_month.month.toString().padLeft(2, '0')}-${i + 1}',
          student: names[i],
          parent: i == 0
              ? 'Chathura Gunawardena'
              : i == 1
              ? 'Nimali Bandara'
              : 'Parent of ${names[i]}',
          amount: adjusted[i],
          distance: i == 0 ? 7.8 : 6.0 + i * .4,
          dueDate: DateTime(_month.year, _month.month, i == 1 ? 22 : 15),
          status: _month.month == 10 && i == 0
              ? StudentPaymentStatus.overdue
              : (_month.month == 10 || _month.month == 11) && i == 1
              ? StudentPaymentStatus.due
              : StudentPaymentStatus.paid,
        ),
      ),
    );
  }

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
  List<DriverPayout> get payouts => List.unmodifiable([
    DriverPayout(
      id: 'PO-202611',
      month: DateTime(2026, 11),
      date: DateTime(2026, 12, 5),
      earnings: 108000,
      unpaid: 6840,
      paidCount: 13,
      unpaidCount: 1,
      status: DriverPayoutStatus.processing,
      bank: originalBank,
      note: 'Demo transfer is being processed.',
    ),
    DriverPayout(
      id: 'PO-202610',
      month: DateTime(2026, 10),
      date: DateTime(2026, 11, 5),
      earnings: 102000,
      unpaid: 12456,
      paidCount: 12,
      unpaidCount: 2,
      status: DriverPayoutStatus.scheduled,
      bank: bank,
    ),
    DriverPayout(
      id: 'PO-202609',
      month: DateTime(2026, 9),
      date: DateTime(2026, 10, 5),
      earnings: 119000,
      unpaid: 0,
      paidCount: 14,
      unpaidCount: 0,
      status: DriverPayoutStatus.paid,
      bank: originalBank,
    ),
    DriverPayout(
      id: 'PO-202608',
      month: DateTime(2026, 8),
      date: DateTime(2026, 9, 5),
      earnings: 110500,
      unpaid: 0,
      paidCount: 14,
      unpaidCount: 0,
      status: DriverPayoutStatus.paid,
      bank: originalBank,
    ),
    DriverPayout(
      id: 'PO-202607',
      month: DateTime(2026, 7),
      date: DateTime(2026, 8, 9),
      earnings: 110500,
      unpaid: 0,
      paidCount: 14,
      unpaidCount: 0,
      status: DriverPayoutStatus.paid,
      bank: originalBank,
      note: 'Paid after bank retry.',
    ),
    DriverPayout(
      id: 'PO-202606',
      month: DateTime(2026, 6),
      date: DateTime(2026, 7, 5),
      earnings: 98000,
      unpaid: 0,
      paidCount: 14,
      unpaidCount: 0,
      status: DriverPayoutStatus.failed,
      bank: originalBank,
      note: 'Demo bank rejected the transfer. Report an issue for review.',
    ),
  ]);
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
    final generation = ++_generation;
    _month = DateTime(value.year, value.month);
    loading = true;
    notifyListeners();
    await Future<void>.delayed(delay);
    if (_disposed || generation != _generation) return;
    loading = false;
    notifyListeners();
  }

  Future<bool> remind(String id) async {
    if (_reminded.contains(id) ||
        _sending.contains(id) ||
        !students.any(
          (s) => s.id == id && s.status != StudentPaymentStatus.paid,
        )) {
      return false;
    }
    _sending.add(id);
    notifyListeners();
    await Future<void>.delayed(delay);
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
      : 'Enter 8–16 digits for the demo account.';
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
    notifyListeners();
    await Future<void>.delayed(delay);
    if (_disposed) return false;
    final trimmed = number.trim();
    _bank = DriverBank(
      name: name.trim(),
      holder: holder.trim(),
      lastFour: trimmed.substring(trimmed.length - 4),
      branch: branch.trim(),
    );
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

final driverPayments = DriverPaymentController();
