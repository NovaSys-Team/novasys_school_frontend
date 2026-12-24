import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../models/payment.dart';
import '../services/payment_api.dart';

enum PaymentStage { checkout, processing, confirmed, failed }

/// The payments screen still offers these as a menu, so the names stay.
/// Nothing is fabricated any more: every one of them simply loads again, and
/// an empty list or an error is whatever the backend actually answers.
enum PaymentDemoScenario { standard, noHistory, noSubscription, loadError }

/// The parent payment screens, backed by the real NovaSys backend.
///
/// The screens read [invoices], [history] and [outstanding] straight inside
/// their build methods, so what the backend sends is cached here and handed
/// back without waiting. The first read starts the load, and the screen
/// repaints when the answer arrives.
///
/// One mapping matters: the backend keeps ONE invoice per parent per month
/// with one LINE per child, while these screens show one row per child. Each
/// line therefore becomes one [PaymentInvoice], and the real invoice id is
/// kept aside in [_invoiceId] because paying needs it.
class PaymentController extends ChangeNotifier {
  PaymentController({
    PaymentApi? api,
    DateTime Function()? clock,
    this.processingDelay = Duration.zero,
  }) : api = api ?? PaymentApi(),
       clock = clock ?? DateTime.now;

  /// The backend client. Settable so a test can put a fake in its place
  /// without replacing the controller the screens are already listening to,
  /// the same way demoAuth.api works.
  PaymentApi api;

  /// Reads "now". Settable for the same reason as [api].
  DateTime Function() clock;

  /// Kept so existing call sites still compile. Nothing is faked any more, so
  /// the only wait is the real network round trip.
  final Duration processingDelay;

  List<PaymentInvoice> _invoices = [];
  List<PaymentTransaction> _history = [];
  List<PaymentInvoice> _selected = [];

  /// The backend's id for the invoice on screen. Paying needs it, because one
  /// invoice covers every child's line at once.
  int? _invoiceId;

  PaymentMethod method = PaymentMethod.card;
  PaymentStage stage = PaymentStage.checkout;
  bool simulateFailure = false;
  bool loading = false;
  String? error;
  int? historyMonth;
  int? historyYear;
  int _generation = 0;
  bool _disposed = false;

  /// True once a load has been started, so a failed one is not retried on
  /// every repaint.
  bool _attempted = false;

  /// The load already running, if there is one.
  Future<void>? _inFlight;

  PaymentTransaction? lastPayment;

  DateTime get now => clock();

  List<PaymentInvoice> get invoices {
    _ensureLoaded();
    return List.unmodifiable(_invoices);
  }

  List<PaymentInvoice> get selected => List.unmodifiable(_selected);

  List<PaymentTransaction> get history {
    _ensureLoaded();
    return List.unmodifiable(_history);
  }

  bool get processing => stage == PaymentStage.processing;

  /// What this screen can actually settle: the unpaid children on the invoice
  /// being shown. The Pay button and the amount charged therefore always
  /// agree.
  int get outstanding =>
      _invoices.where((i) => !i.paid).fold(0, (s, i) => s + i.amount);

  int get selectedAmount => _selected.fold(0, (s, i) => s + i.amount);

  List<int> get historyYears => ({
    now.year,
    ...history.expand((p) => p.invoices.map((i) => i.billingMonth.year)),
  }.toList()..sort((a, b) => b.compareTo(a)));

  List<PaymentTransaction> get filteredHistory => history
      .where(
        (p) => p.invoices.any(
          (i) =>
              (historyMonth == null || i.billingMonth.month == historyMonth) &&
              (historyYear == null || i.billingMonth.year == historyYear),
        ),
      )
      .toList();

  /// Forgets everything on screen and fetches it again.
  ///
  /// The scenario is ignored: there is nothing to invent now that the figures
  /// come from the server.
  void resetDemo([
    PaymentDemoScenario scenario = PaymentDemoScenario.standard,
  ]) {
    if (processing) return;
    _generation++;
    _invoices = [];
    _history = [];
    _selected = [];
    _invoiceId = null;
    lastPayment = null;
    stage = PaymentStage.checkout;
    method = PaymentMethod.card;
    simulateFailure = false;
    historyMonth = historyYear = null;
    loading = false;
    error = null;
    _attempted = false;
    // Anything still in flight belongs to the state just thrown away.
    _inFlight = null;
    notifyListeners();
  }

  /// Loads the invoice to show, the amount owed, and the payment history.
  ///
  /// When a load is already running this JOINS it instead of returning early,
  /// so awaiting reload() always waits for an answer. Returning early used to
  /// leave a screen stuck on its spinner when something else - the
  /// notification inbox reading [invoices], for instance - had already started
  /// the fetch.
  Future<void> reload() {
    if (processing) return Future<void>.value();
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
    final generation = ++_generation;
    _attempted = true;
    loading = true;
    error = null;

    // A screen may ask for data while it is painting, and notifying listeners
    // during a build is not allowed, so the first repaint waits for the frame
    // in progress to finish.
    await Future<void>.delayed(Duration.zero);
    if (_stale(generation)) return;
    notifyListeners();

    try {
      // One call after another, on purpose: if the first one fails the rest
      // are never started, so no request is left hanging.
      final summary = await api.summary();
      final all = await api.invoices();
      final payments = await api.history();

      // The history list only carries references and totals. The receipt is
      // what names the children, and the screen groups by billing month, so
      // each confirmed payment is fetched in full.
      final receipts = <Receipt>[];
      for (final payment in payments.where((p) => p.isConfirmed)) {
        receipts.add(await api.receipt(payment.reference));
      }

      if (_stale(generation)) return;

      _applyInvoice(summary.currentInvoice ?? (all.isEmpty ? null : all.first));
      _history = [for (final receipt in receipts) _toTransaction(receipt)];
      _keepLastPaymentInHistory();
    } on PaymentApiException catch (failure) {
      if (_stale(generation)) return;
      // The backend's own words, so the screen can show what really went wrong.
      error = failure.message;
      _invoices = [];
      _history = [];
      _invoiceId = null;
    }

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

  /// Pays the invoice behind the selected children, then loads everything
  /// again so the screen shows what the backend now holds.
  Future<void> pay({required String parentName}) async {
    if (stage != PaymentStage.checkout || _selected.isEmpty) return;

    final invoiceId = _invoiceId;
    if (invoiceId == null) return;

    final ids = _selected.map((i) => i.id).toSet();
    if (_invoices.where((i) => ids.contains(i.id) && !i.paid).length !=
        ids.length) {
      return;
    }

    final selectedMethod = method;
    final generation = _generation;
    stage = PaymentStage.processing;
    notifyListeners();

    final PaymentRecord payment;
    try {
      // The amount is never sent. The backend takes it from the invoice, so
      // the app cannot ask to be charged a different figure.
      payment = await api.pay(
        invoiceId,
        _methodCode(selectedMethod),
        simulateFailure: simulateFailure,
      );
    } on PaymentApiException {
      if (_stale(generation)) return;
      // The invoice was not touched, so the balance stands and the parent can
      // try again. error is left alone: setting it would block checkout.
      stage = PaymentStage.failed;
      notifyListeners();
      return;
    }

    if (_stale(generation)) return;

    if (!payment.isConfirmed) {
      stage = PaymentStage.failed;
      notifyListeners();
      return;
    }

    lastPayment = PaymentTransaction(
      reference: payment.reference,
      paidAt: payment.paidAt ?? now,
      method: selectedMethod,
      parentName: parentName,
      invoices: _selected.map((i) => i.markPaid()).toList(),
    );
    _history.insert(0, lastPayment!);
    stage = PaymentStage.confirmed;
    notifyListeners();

    await reload();
  }

  bool _stale(int generation) => _disposed || generation != _generation;

  void _ensureLoaded() {
    if (_disposed || _attempted || loading) return;
    unawaited(reload());
  }

  /// Turns one backend invoice into one row per child.
  void _applyInvoice(InvoiceData? invoice) {
    if (invoice == null) {
      // Nothing billed at all: no transport assigned yet.
      _invoiceId = null;
      _invoices = [];
      return;
    }
    _invoiceId = invoice.id;
    _invoices = [for (final line in invoice.lines) _toInvoice(invoice, line)];
  }

  PaymentInvoice _toInvoice(InvoiceData invoice, InvoiceLineData line) {
    final month = invoice.billingMonth ?? now;
    return PaymentInvoice(
      id: line.studentId.toString(),
      childName: line.studentName,
      billingMonth: DateTime(month.year, month.month),
      dueDate: invoice.dueDate ?? month,
      amount: line.amount.round(),
      paid: invoice.status.toUpperCase() == 'PAID',
    );
  }

  PaymentTransaction _toTransaction(Receipt receipt) {
    final invoice = receipt.invoice;
    return PaymentTransaction(
      reference: receipt.reference,
      paidAt: receipt.paidAt ?? now,
      method: _methodOf(receipt.method),
      parentName: receipt.parentName,
      invoices: invoice == null
          ? const []
          : [for (final line in invoice.lines) _toInvoice(invoice, line)],
    );
  }

  /// A reload rebuilds the history from the backend, which would replace the
  /// payment the parent is looking at with an equal but different object. The
  /// receipt screen and the history list must show the SAME one, so the entry
  /// just paid is put back in place of its rebuilt copy.
  void _keepLastPaymentInHistory() {
    final payment = lastPayment;
    if (payment == null) return;
    for (var i = 0; i < _history.length; i++) {
      if (_history[i].reference == payment.reference) {
        _history[i] = payment;
        return;
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

String _methodCode(PaymentMethod method) => switch (method) {
  PaymentMethod.card => 'CARD',
  PaymentMethod.bank => 'BANK',
  PaymentMethod.wallet => 'WALLET',
};

PaymentMethod _methodOf(String raw) => switch (raw.toUpperCase()) {
  'BANK' => PaymentMethod.bank,
  'WALLET' => PaymentMethod.wallet,
  _ => PaymentMethod.card,
};

/// The instance every parent payment screen reads. It is a plain variable, not
/// a final one, so a test can put a controller built on a fake API in its
/// place.
PaymentController parentPayments = PaymentController();
