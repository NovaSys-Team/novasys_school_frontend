import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../models/payment.dart';

enum PaymentStage { checkout, processing, confirmed, failed }

enum PaymentDemoScenario { standard, noHistory, noSubscription, loadError }

class PaymentController extends ChangeNotifier {
  PaymentController({
    DateTime Function()? clock,
    this.processingDelay = const Duration(seconds: 2),
  }) : _clock = clock ?? DateTime.now {
    resetDemo();
  }

  final DateTime Function() _clock;
  final Duration processingDelay;
  List<PaymentInvoice> _invoices = [];
  List<PaymentTransaction> _history = [];
  List<PaymentInvoice> _selected = [];
  PaymentMethod method = PaymentMethod.card;
  PaymentStage stage = PaymentStage.checkout;
  bool simulateFailure = false;
  bool loading = false;
  String? error;
  int? historyMonth;
  int? historyYear;
  int _sequence = 0;
  int _generation = 0;
  bool _disposed = false;
  PaymentTransaction? lastPayment;
  DateTime get now => _clock();
  List<PaymentInvoice> get invoices => List.unmodifiable(_invoices);
  List<PaymentInvoice> get selected => List.unmodifiable(_selected);
  List<PaymentTransaction> get history => List.unmodifiable(_history);
  bool get processing => stage == PaymentStage.processing;
  int get outstanding =>
      _invoices.where((i) => !i.paid).fold(0, (s, i) => s + i.amount);
  int get selectedAmount => _selected.fold(0, (s, i) => s + i.amount);
  List<int> get historyYears => ({
    now.year,
    ..._history.expand((p) => p.invoices.map((i) => i.billingMonth.year)),
  }.toList()..sort((a, b) => b.compareTo(a)));
  List<PaymentTransaction> get filteredHistory => _history
      .where(
        (p) => p.invoices.any(
          (i) =>
              (historyMonth == null || i.billingMonth.month == historyMonth) &&
              (historyYear == null || i.billingMonth.year == historyYear),
        ),
      )
      .toList();

  void resetDemo([
    PaymentDemoScenario scenario = PaymentDemoScenario.standard,
  ]) {
    if (processing) return;
    _generation++;
    final date = now;
    _invoices = scenario == PaymentDemoScenario.noSubscription
        ? []
        : [
            PaymentInvoice(
              id: 'demo-${date.year}-${date.month}-1',
              childName: 'Amaya Perera',
              billingMonth: DateTime(date.year, date.month),
              dueDate: DateTime(date.year, date.month, 1),
              amount: 8500,
            ),
            PaymentInvoice(
              id: 'demo-${date.year}-${date.month}-2',
              childName: 'Nethum Perera',
              billingMonth: DateTime(date.year, date.month),
              dueDate: DateTime(date.year, date.month, 10),
              amount: 7500,
            ),
          ];
    _history = scenario == PaymentDemoScenario.standard
        ? [
            for (var offset = 1; offset <= 3; offset++)
              PaymentTransaction(
                reference: 'DEMO-HISTORY-$offset',
                paidAt: DateTime(date.year, date.month - offset, 5, 9, 30),
                method: PaymentMethod.card,
                parentName: 'Demo Parent',
                invoices: [
                  for (final i in _invoices)
                    PaymentInvoice(
                      id: '${i.id}-history-$offset',
                      childName: i.childName,
                      billingMonth: DateTime(date.year, date.month - offset),
                      dueDate: DateTime(date.year, date.month - offset, 10),
                      amount: i.amount,
                      paid: true,
                    ),
                ],
              ),
          ]
        : [];
    _selected = [];
    lastPayment = null;
    stage = PaymentStage.checkout;
    method = PaymentMethod.card;
    simulateFailure = false;
    historyMonth = historyYear = null;
    loading = false;
    error = scenario == PaymentDemoScenario.loadError
        ? 'Payment information could not be loaded.'
        : null;
    notifyListeners();
  }

  Future<void> reload() async {
    if (loading || processing) return;
    loading = true;
    error = null;
    final generation = _generation;
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (_disposed || generation != _generation) return;
    loading = false;
    notifyListeners();
  }

  bool beginCheckout() {
    if (processing || outstanding == 0 || loading || error != null) {
      return false;
    }
    _selected = _invoices.where((i) => !i.paid).toList();
    stage = PaymentStage.checkout;
    lastPayment = null;
    notifyListeners();
    return true;
  }

  void openCheckout(GoRouter router) {
    if (beginCheckout()) router.push<void>(AppRoutes.checkout);
  }

  void backToPayments(GoRouter router) => router.go(AppRoutes.payments);
  void openReceipt(GoRouter router, PaymentTransaction payment) =>
      router.push<void>(AppRoutes.receipt, extra: payment);
  void selectMethod(PaymentMethod value) {
    if (!processing) {
      method = value;
      notifyListeners();
    }
  }

  void selectOutcome(bool fail) {
    if (!processing) {
      simulateFailure = fail;
      notifyListeners();
    }
  }

  void filterHistory({int? month, int? year}) {
    historyMonth = month;
    historyYear = year;
    notifyListeners();
  }

  void retry() {
    if (stage == PaymentStage.failed) {
      stage = PaymentStage.checkout;
      notifyListeners();
    }
  }

  Future<void> pay({required String parentName}) async {
    if (stage != PaymentStage.checkout || _selected.isEmpty) return;
    final ids = _selected.map((i) => i.id).toSet();
    if (_invoices.where((i) => ids.contains(i.id) && !i.paid).length !=
        ids.length) {
      return;
    }
    final fail = simulateFailure;
    final selectedMethod = method;
    final generation = _generation;
    stage = PaymentStage.processing;
    notifyListeners();
    await Future<void>.delayed(processingDelay);
    if (_disposed || generation != _generation) return;
    if (fail) {
      stage = PaymentStage.failed;
    } else {
      _invoices = _invoices
          .map((i) => ids.contains(i.id) ? i.markPaid() : i)
          .toList();
      lastPayment = PaymentTransaction(
        reference: 'DEMO-${now.microsecondsSinceEpoch}-${++_sequence}',
        paidAt: now,
        method: selectedMethod,
        parentName: parentName.isEmpty ? 'Demo Parent' : parentName,
        invoices: _selected.map((i) => i.markPaid()).toList(),
      );
      _history.insert(0, lastPayment!);
      stage = PaymentStage.confirmed;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

final parentPayments = PaymentController();
